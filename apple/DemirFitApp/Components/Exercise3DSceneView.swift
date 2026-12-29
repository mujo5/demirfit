import DemirFitCore
import SceneKit
import SwiftUI
import UIKit
import simd

// MARK: - Quaternion & Node Orientation Helpers

private func alignCapsuleNode(_ node: SCNNode, from a: Vec3, to b: Vec3, radius: CGFloat) {
    let delta = b - a
    let dist = simd_length(delta)
    guard dist > 0.0005 else {
        node.isHidden = true
        return
    }
    node.isHidden = false
    let mid = (a + b) * 0.5
    node.simdPosition = mid
    if let cap = node.geometry as? SCNCapsule {
        cap.height = CGFloat(dist) + radius * 1.4
        cap.capRadius = radius
    } else if let cyl = node.geometry as? SCNCylinder {
        cyl.height = CGFloat(dist)
        cyl.radius = radius
    }
    let dir = delta / dist
    let up = Vec3(0, 1, 0)
    let dot = simd_dot(up, dir)
    if dot < -0.999 {
        node.simdOrientation = simd_quatf(angle: .pi, axis: Vec3(1, 0, 0))
    } else if dot > 0.999 {
        node.simdOrientation = simd_quatf(angle: 0, axis: Vec3(0, 1, 0))
    } else {
        let axis = simd_normalize(simd_cross(up, dir))
        let angle = acos(max(-1, min(1, dot)))
        node.simdOrientation = simd_quatf(angle: angle, axis: axis)
    }
}

private func makeCapsule(radius: CGFloat, material: SCNMaterial) -> SCNNode {
    let geo = SCNCapsule(capRadius: radius, height: 0.2)
    geo.radialSegmentCount = 12
    geo.materials = [material]
    return SCNNode(geometry: geo)
}

private func makeSphere(radius: CGFloat, material: SCNMaterial) -> SCNNode {
    let geo = SCNSphere(radius: radius)
    geo.segmentCount = 16
    geo.materials = [material]
    return SCNNode(geometry: geo)
}

private func makeBox(size: Vec3, material: SCNMaterial, pos: Vec3, rotX: Float = 0) -> SCNNode {
    let geo = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: 0.012)
    geo.materials = [material]
    let node = SCNNode(geometry: geo)
    node.simdPosition = pos
    node.simdEulerAngles = Vec3(rotX, 0, 0)
    return node
}

private func makeMaterial(_ color: UIColor, metalness: CGFloat = 0.2, roughness: CGFloat = 0.55, emission: UIColor? = nil) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = color
    m.metalness.contents = metalness
    m.roughness.contents = roughness
    if let e = emission {
        m.emission.contents = e
    }
    return m
}

// MARK: - Thread-Safe Snapshot for Render Delegate

private struct SceneControlState: Sendable {
    var exerciseID: String = ""
    var isPlaying: Bool = true
    var speed: Double = 1.0
    var autoRotate: Bool = false
    var showMuscles: Bool = true
    var manualPhase: Float? = nil
    var yaw: Float = 0.62
    var pitch: Float = 0.26
    var distance: Float = 3.25
    var target: Vec3 = Vec3(0, 0.92, 0)
    var cameraDirty: Bool = false
    var presetRequestID: Int = 0
}

// MARK: - UIViewRepresentable SceneKit View

struct Exercise3DSceneKitView: UIViewRepresentable {
    let exercise: Exercise
    let isPlaying: Bool
    let speed: Double
    let autoRotate: Bool
    let showMuscles: Bool
    let manualPhase: Float?
    let cameraPreset: CameraPreset3D?
    let presetTrigger: Int
    let onTelemetry: (TempoSample3D, Float) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTelemetry: onTelemetry)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = UIColor(red: 0.04, green: 0.055, blue: 0.095, alpha: 1.0)
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.isPlaying = true
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false

        let scene = SCNScene()
        scene.background.contents = UIColor(red: 0.04, green: 0.055, blue: 0.095, alpha: 1.0)
        view.scene = scene
        view.delegate = context.coordinator

        context.coordinator.setupScene(scene, for: exercise)

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)

        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        let coord = context.coordinator
        coord.onTelemetry = onTelemetry
        coord.syncControls(
            exercise: exercise,
            isPlaying: isPlaying,
            speed: speed,
            autoRotate: autoRotate,
            showMuscles: showMuscles,
            manualPhase: manualPhase,
            cameraPreset: cameraPreset,
            presetTrigger: presetTrigger,
            scene: uiView.scene
        )
    }

    // MARK: - SceneKit Coordinator
    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        var onTelemetry: (TempoSample3D, Float) -> Void

        private let lock = NSLock()
        private var state = SceneControlState()
        private var config: Resolved3DConfig?
        private var timeline = Exercise3DKinematics.parseTempo("3-0-1-1", isIsometric: false, isCardio: false)
        private var primaryMuscles: [String] = []
        private var secondaryMuscles: [String] = []

        private var lastRenderTime: TimeInterval = 0
        private var elapsedTempo: Double = 0
        private var lastTelemetryTime: TimeInterval = 0
        private var lastSentPhaseID: TempoPhaseID?

        // Reusable Scene Nodes
        private let cameraNode = SCNNode()
        private let equipmentRoot = SCNNode()
        private let dynamicPropRoot = SCNNode()
        private let trajectoryRoot = SCNNode()
        private let bodyRoot = SCNNode()
        private let muscleRoot = SCNNode()

        private var bodySegments: [String: (SCNNode, CGFloat)] = [:]
        private var jointSpheres: [String: SCNNode] = [:]
        private var headNode: SCNNode!
        private var muscleNodes: [(SCNNode, Bool, Bool)] = [] // (node, isCapsule, isPrimary)

        // Dynamic equipment nodes reused per frame
        private var dynBarbellNode = SCNNode()
        private var dynBarbellAxis = SCNNode()
        private var dynPlateL = SCNNode()
        private var dynPlateR = SCNNode()
        private var dynDBLeft = SCNNode()
        private var dynDBRight = SCNNode()
        private var dynCableA = SCNNode()
        private var dynCableB = SCNNode()
        private var dynLeverA = SCNNode()
        private var dynLeverB = SCNNode()
        private var dynSled = SCNNode()
        private var dynRoller = SCNNode()
        private var dynPad = SCNNode()

        // Materials
        private let torsoMat = makeMaterial(UIColor(red: 0.30, green: 0.37, blue: 0.47, alpha: 1), metalness: 0.15, roughness: 0.62)
        private let limbMat = makeMaterial(UIColor(red: 0.56, green: 0.64, blue: 0.74, alpha: 1), metalness: 0.18, roughness: 0.50)
        private let jointMat = makeMaterial(UIColor(red: 0.80, green: 0.84, blue: 0.89, alpha: 1), metalness: 0.25, roughness: 0.42)
        private let frameMat = makeMaterial(UIColor(red: 0.20, green: 0.25, blue: 0.33, alpha: 1), metalness: 0.65, roughness: 0.38)
        private let padMat = makeMaterial(UIColor(red: 0.11, green: 0.14, blue: 0.20, alpha: 1), metalness: 0.1, roughness: 0.72)
        private let chromeMat = makeMaterial(UIColor(red: 0.82, green: 0.86, blue: 0.90, alpha: 1), metalness: 0.92, roughness: 0.20)
        private let cableMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1), metalness: 0.3, roughness: 0.35, emission: UIColor(red: 0.08, green: 0.45, blue: 0.30, alpha: 1))
        private let plateMat = makeMaterial(UIColor(red: 0.16, green: 0.20, blue: 0.27, alpha: 1), metalness: 0.55, roughness: 0.45)
        private let accentMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1), metalness: 0.2, roughness: 0.4, emission: UIColor(red: 0.10, green: 0.45, blue: 0.30, alpha: 1))
        private let primaryMuscleMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1), metalness: 0.08, roughness: 0.45, emission: UIColor(red: 0.12, green: 0.52, blue: 0.36, alpha: 1))
        private let secondaryMuscleMat = makeMaterial(UIColor(red: 0.98, green: 0.57, blue: 0.24, alpha: 1), metalness: 0.08, roughness: 0.48, emission: UIColor(red: 0.45, green: 0.20, blue: 0.05, alpha: 1))

        private var panStartYaw: Float = 0
        private var panStartPitch: Float = 0
        private var pinchStartDist: Float = 3.25

        init(onTelemetry: @escaping (TempoSample3D, Float) -> Void) {
            self.onTelemetry = onTelemetry
            super.init()
        }

        func setupScene(_ scene: SCNScene, for exercise: Exercise) {
            // 3-Point Studio Lighting
            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(red: 0.55, green: 0.62, blue: 0.72, alpha: 1)
            ambient.light?.intensity = 420
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor.white
            key.light?.intensity = 1050
            key.light?.castsShadow = true
            key.light?.shadowColor = UIColor(white: 0, alpha: 0.45)
            key.light?.shadowRadius = 4
            key.eulerAngles = SCNVector3(-0.85, 0.55, 0)
            scene.rootNode.addChildNode(key)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 0.20, green: 0.85, blue: 0.62, alpha: 1)
            rim.light?.intensity = 650
            rim.simdPosition = Vec3(-1.8, 2.2, -1.8)
            scene.rootNode.addChildNode(rim)

            // Studio Floor & Grid
            let floor = SCNFloor()
            floor.reflectivity = 0.06
            floor.firstMaterial = makeMaterial(UIColor(red: 0.06, green: 0.08, blue: 0.13, alpha: 1), metalness: 0.15, roughness: 0.85)
            scene.rootNode.addChildNode(SCNNode(geometry: floor))

            let gridMat = makeMaterial(UIColor(red: 0.35, green: 0.45, blue: 0.58, alpha: 0.35))
            let centerGridMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 0.55), emission: UIColor(red: 0.10, green: 0.45, blue: 0.32, alpha: 1))
            for i in -4...4 {
                let c = Float(i) * 0.4
                let m = i == 0 ? centerGridMat : gridMat
                let lineX = SCNBox(width: 3.2, height: 0.002, length: i == 0 ? 0.010 : 0.005, chamferRadius: 0)
                lineX.materials = [m]
                let nX = SCNNode(geometry: lineX)
                nX.simdPosition = Vec3(0, 0.002, c)
                scene.rootNode.addChildNode(nX)

                let lineZ = SCNBox(width: i == 0 ? 0.010 : 0.005, height: 0.002, length: 3.2, chamferRadius: 0)
                lineZ.materials = [m]
                let nZ = SCNNode(geometry: lineZ)
                nZ.simdPosition = Vec3(c, 0.002, 0)
                scene.rootNode.addChildNode(nZ)
            }

            // Camera
            let cam = SCNCamera()
            cam.fieldOfView = 44
            cam.zNear = 0.1
            cam.zFar = 40
            cameraNode.camera = cam
            scene.rootNode.addChildNode(cameraNode)

            // Root groups
            scene.rootNode.addChildNode(equipmentRoot)
            scene.rootNode.addChildNode(dynamicPropRoot)
            scene.rootNode.addChildNode(trajectoryRoot)
            scene.rootNode.addChildNode(bodyRoot)
            scene.rootNode.addChildNode(muscleRoot)

            buildBodyPool()
            buildDynamicPropPool()
            configureForExercise(exercise)
            applyCamera()
        }

        private func buildBodyPool() {
            let segSpecs: [(String, CGFloat, SCNMaterial)] = [
                ("pelvisWaist", 0.105, torsoMat),
                ("waistChest", 0.118, torsoMat),
                ("chestNeck", 0.068, torsoMat),
                ("shoulders", 0.072, torsoMat),
                ("hips", 0.072, torsoMat),
                ("upperArmL", 0.048, limbMat),
                ("forearmL", 0.039, limbMat),
                ("handL", 0.030, jointMat),
                ("upperArmR", 0.048, limbMat),
                ("forearmR", 0.039, limbMat),
                ("handR", 0.030, jointMat),
                ("thighL", 0.070, torsoMat),
                ("shinL", 0.050, limbMat),
                ("footL", 0.036, jointMat),
                ("thighR", 0.070, torsoMat),
                ("shinR", 0.050, limbMat),
                ("footR", 0.036, jointMat),
            ]
            for (k, r, m) in segSpecs {
                let n = makeCapsule(radius: r, material: m)
                bodyRoot.addChildNode(n)
                bodySegments[k] = (n, r)
            }
            for k in ["shoulderL", "shoulderR", "elbowL", "elbowR", "kneeL", "kneeR", "hipL", "hipR"] {
                let s = makeSphere(radius: k.contains("knee") || k.contains("hip") ? 0.048 : 0.044, material: jointMat)
                bodyRoot.addChildNode(s)
                jointSpheres[k] = s
            }
            headNode = makeSphere(radius: 0.105, material: jointMat)
            bodyRoot.addChildNode(headNode)
        }

        private func buildDynamicPropPool() {
            // Barbell
            dynBarbellAxis = makeCapsule(radius: 0.018, material: chromeMat)
            let pLGeo = SCNCylinder(radius: 0.18, height: 0.048)
            pLGeo.materials = [plateMat]
            let pRingL = SCNCylinder(radius: 0.08, height: 0.054)
            pRingL.materials = [accentMat]
            dynPlateL = SCNNode(geometry: pLGeo)
            dynPlateL.addChildNode(SCNNode(geometry: pRingL))
            dynPlateL.simdEulerAngles = Vec3(0, 0, .pi / 2)

            let pRGeo = SCNCylinder(radius: 0.18, height: 0.048)
            pRGeo.materials = [plateMat]
            let pRingR = SCNCylinder(radius: 0.08, height: 0.054)
            pRingR.materials = [accentMat]
            dynPlateR = SCNNode(geometry: pRGeo)
            dynPlateR.addChildNode(SCNNode(geometry: pRingR))
            dynPlateR.simdEulerAngles = Vec3(0, 0, .pi / 2)

            dynBarbellNode.addChildNode(dynBarbellAxis)
            dynBarbellNode.addChildNode(dynPlateL)
            dynBarbellNode.addChildNode(dynPlateR)
            dynamicPropRoot.addChildNode(dynBarbellNode)

            // Dumbbells
            func makeDBNode() -> SCNNode {
                let root = SCNNode()
                let bar = SCNCylinder(radius: 0.015, height: 0.22)
                bar.materials = [chromeMat]
                let barN = SCNNode(geometry: bar)
                barN.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                let h1 = SCNCylinder(radius: 0.055, height: 0.06)
                h1.materials = [plateMat]
                let h1N = SCNNode(geometry: h1)
                h1N.simdPosition = Vec3(0, 0, 0.09)
                h1N.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                let h2 = SCNCylinder(radius: 0.055, height: 0.06)
                h2.materials = [plateMat]
                let h2N = SCNNode(geometry: h2)
                h2N.simdPosition = Vec3(0, 0, -0.09)
                h2N.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                root.addChildNode(barN)
                root.addChildNode(h1N)
                root.addChildNode(h2N)
                return root
            }
            dynDBLeft = makeDBNode()
            dynDBRight = makeDBNode()
            dynamicPropRoot.addChildNode(dynDBLeft)
            dynamicPropRoot.addChildNode(dynDBRight)

            dynCableA = makeCapsule(radius: 0.009, material: cableMat)
            dynCableB = makeCapsule(radius: 0.009, material: cableMat)
            dynLeverA = makeCapsule(radius: 0.022, material: frameMat)
            dynLeverB = makeCapsule(radius: 0.022, material: frameMat)
            dynRoller = makeCapsule(radius: 0.042, material: accentMat)
            dynSled = makeBox(size: Vec3(0.60, 0.42, 0.08), material: padMat, pos: .zero, rotX: -0.78)
            dynPad = makeBox(size: Vec3(0.50, 0.08, 0.24), material: accentMat, pos: .zero)

            for n in [dynCableA, dynCableB, dynLeverA, dynLeverB, dynRoller, dynSled, dynPad] {
                dynamicPropRoot.addChildNode(n)
            }
        }

        private func resetDynamicProps() {
            for n in [dynBarbellNode, dynDBLeft, dynDBRight, dynCableA, dynCableB, dynLeverA, dynLeverB, dynRoller, dynSled, dynPad] {
                n.isHidden = true
            }
        }

        private func configureForExercise(_ exercise: Exercise) {
            let cfg = Exercise3DKinematics.resolve(for: exercise)
            let tl = Exercise3DKinematics.parseTempo(exercise.tempo, isIsometric: cfg.isIsometric, isCardio: cfg.isCardio)

            lock.lock()
            config = cfg
            timeline = tl
            primaryMuscles = exercise.primaryMuscles
            secondaryMuscles = exercise.secondaryMuscles
            state.exerciseID = exercise.id
            state.yaw = cfg.defaultYaw
            state.pitch = cfg.defaultPitch
            state.distance = cfg.defaultDistance
            state.target = cfg.defaultTarget
            state.cameraDirty = true
            elapsedTempo = 0
            lastSentPhaseID = nil
            lock.unlock()

            // Rebuild static equipment nodes ONCE per exercise change
            equipmentRoot.childNodes.forEach { $0.removeFromParentNode() }
            buildStaticEquipment(prop: cfg.prop)

            // Rebuild trajectory dots ONCE per exercise change
            trajectoryRoot.childNodes.forEach { $0.removeFromParentNode() }
            let pts = Exercise3DKinematics.sampleTrajectory(pattern: cfg.pattern, steps: 24)
            let dotMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 0.78), emission: UIColor(red: 0.14, green: 0.55, blue: 0.38, alpha: 1))
            let startMat = makeMaterial(UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1), emission: UIColor(red: 0.10, green: 0.45, blue: 0.70, alpha: 1))
            let endMat = makeMaterial(UIColor(red: 0.98, green: 0.44, blue: 0.52, alpha: 1), emission: UIColor(red: 0.65, green: 0.18, blue: 0.25, alpha: 1))
            for (idx, p) in pts.enumerated() {
                let r: CGFloat = (idx == 0 || idx == pts.count - 1) ? 0.024 : 0.012
                let m = idx == 0 ? startMat : (idx == pts.count - 1 ? endMat : dotMat)
                let dot = makeSphere(radius: r, material: m)
                dot.simdPosition = p
                trajectoryRoot.addChildNode(dot)
            }

            // Rebuild muscle overlay pad pool ONCE per exercise change
            muscleRoot.childNodes.forEach { $0.removeFromParentNode() }
            muscleNodes.removeAll()
            let sample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: 0.5)
            let specs = Exercise3DKinematics.musclePads(for: sample.pose, primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
            for spec in specs {
                let mat = spec.isPrimary ? primaryMuscleMat : secondaryMuscleMat
                let isCap = spec.end != nil
                let node = isCap ? makeCapsule(radius: CGFloat(spec.radius), material: mat) : makeSphere(radius: CGFloat(spec.radius), material: mat)
                muscleRoot.addChildNode(node)
                muscleNodes.append((node, isCap, spec.isPrimary))
            }

            updatePoseFrame(phase: 0.5, contraction: sample.contraction)
            applyCamera()
        }

        private func buildStaticEquipment(prop: EquipmentPropType) {
            func addBench(z: Float, len: Float, y: Float, deg: Float = 0) {
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.32, 0.075, len), material: padMat, pos: Vec3(0, y, z), rotX: -deg * .pi / 180))
                let p1 = makeCapsule(radius: 0.032, material: frameMat)
                alignCapsuleNode(p1, from: Vec3(0, 0, z - len * 0.32), to: Vec3(0, y - 0.02, z - len * 0.32), radius: 0.032)
                let p2 = makeCapsule(radius: 0.032, material: frameMat)
                alignCapsuleNode(p2, from: Vec3(0, 0, z + len * 0.32), to: Vec3(0, y - 0.02, z + len * 0.32), radius: 0.032)
                equipmentRoot.addChildNode(p1)
                equipmentRoot.addChildNode(p2)
            }
            func addTower(x: Float, z: Float, pulleyY: Float) {
                let post = makeCapsule(radius: 0.042, material: frameMat)
                alignCapsuleNode(post, from: Vec3(x, 0, z), to: Vec3(x, 2.08, z), radius: 0.042)
                equipmentRoot.addChildNode(post)
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.24, 0.65, 0.14), material: plateMat, pos: Vec3(x, 0.85, z - 0.14)))
                let pul = makeSphere(radius: 0.044, material: accentMat)
                pul.simdPosition = Vec3(x, pulleyY, z)
                equipmentRoot.addChildNode(pul)
            }

            switch prop {
            case .flatBenchBarbell, .flatBenchDumbbells: addBench(z: -0.10, len: 1.05, y: 0.45)
            case .floorMatDumbbells, .floorMat:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.75, 0.025, 1.70), material: padMat, pos: Vec3(0, 0.015, 0)))
            case .inclineBenchDumbbells: addBench(z: -0.14, len: 0.92, y: 0.62, deg: 34)
            case .smithInclineBench:
                addBench(z: -0.14, len: 0.92, y: 0.62, deg: 34)
                for x: Float in [0.62, -0.62] {
                    let rail = makeCapsule(radius: 0.026, material: frameMat)
                    alignCapsuleNode(rail, from: Vec3(x, 0, -0.28), to: Vec3(x, 2.05, -0.28), radius: 0.026)
                    equipmentRoot.addChildNode(rail)
                }
            case .chestPressMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.08, 0.40), material: padMat, pos: Vec3(0, 0.46, -0.04)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.34, 0.60, 0.08), material: padMat, pos: Vec3(0, 0.78, -0.22)))
            case .pecDeckMachine, .reversePecDeckMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.08, 0.40), material: padMat, pos: Vec3(0, 0.46, -0.04)))
                let p = makeCapsule(radius: 0.045, material: frameMat)
                alignCapsuleNode(p, from: Vec3(0, 0, -0.24), to: Vec3(0, 1.55, -0.24), radius: 0.045)
                equipmentRoot.addChildNode(p)
            case .cableCrossoverFly:
                addTower(x: 0.92, z: -0.22, pulleyY: 1.24)
                addTower(x: -0.92, z: -0.22, pulleyY: 1.24)
            case .dipStation:
                for x: Float in [0.28, -0.28] {
                    let v = makeCapsule(radius: 0.032, material: frameMat)
                    alignCapsuleNode(v, from: Vec3(x, 0, 0.02), to: Vec3(x, 1.18, 0.02), radius: 0.032)
                    let h = makeCapsule(radius: 0.022, material: chromeMat)
                    alignCapsuleNode(h, from: Vec3(x, 1.18, -0.24), to: Vec3(x, 1.18, 0.24), radius: 0.022)
                    equipmentRoot.addChildNode(v); equipmentRoot.addChildNode(h)
                }
            case .latPulldownRig:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.08, 0.36), material: padMat, pos: Vec3(0, 0.46, 0)))
                let p1 = makeCapsule(radius: 0.04, material: frameMat)
                alignCapsuleNode(p1, from: Vec3(0, 0, 0.42), to: Vec3(0, 2.08, 0.42), radius: 0.04)
                let p2 = makeCapsule(radius: 0.032, material: frameMat)
                alignCapsuleNode(p2, from: Vec3(0, 2.08, 0.42), to: Vec3(0, 2.08, 0.04), radius: 0.032)
                equipmentRoot.addChildNode(p1); equipmentRoot.addChildNode(p2)
            case .pullupRig, .assistedPullupRig:
                for x: Float in [-0.65, 0.65] {
                    let p = makeCapsule(radius: 0.035, material: frameMat)
                    alignCapsuleNode(p, from: Vec3(x, 0, 0), to: Vec3(x, 2.04, 0), radius: 0.035)
                    equipmentRoot.addChildNode(p)
                }
                let bar = makeCapsule(radius: 0.022, material: chromeMat)
                alignCapsuleNode(bar, from: Vec3(-0.65, 2.02, 0), to: Vec3(0.65, 2.02, 0), radius: 0.022)
                equipmentRoot.addChildNode(bar)
            case .seatedCableRow:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.08, 0.50), material: padMat, pos: Vec3(0, 0.46, -0.10)))
                addTower(x: 0, z: 0.88, pulleyY: 0.72)
            case .chestSupportedRowMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.08, 0.40), material: padMat, pos: Vec3(0, 0.46, -0.10)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.28, 0.44, 0.08), material: padMat, pos: Vec3(0, 0.76, 0.20)))
            case .benchOneDumbbell: addBench(z: 0.36, len: 0.78, y: 0.46)
            case .cableSideTower: addTower(x: 0.86, z: 0.18, pulleyY: 1.18)
            case .cableHighRope, .cableTricepsHigh: addTower(x: 0, z: 0.84, pulleyY: 1.72)
            case .cableLowSingle: addTower(x: -0.58, z: 0.04, pulleyY: 0.32)
            case .cableCrunchStation: addTower(x: 0, z: 0.76, pulleyY: 1.78)
            case .shoulderPressMachine, .uprightBenchDumbbells:
                addBench(z: -0.18, len: 0.46, y: 0.50)
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.32, 0.58, 0.08), material: padMat, pos: Vec3(0, 0.84, -0.22)))
            case .squatRackBarbell, .smithSquatRack:
                for x: Float in [0.62, -0.62] {
                    let r = makeCapsule(radius: 0.032, material: frameMat)
                    alignCapsuleNode(r, from: Vec3(x, 0, -0.14), to: Vec3(x, 2.04, -0.14), radius: 0.032)
                    equipmentRoot.addChildNode(r)
                }
            case .preacherCurlMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.34, 0.08, 0.34), material: padMat, pos: Vec3(0, 0.46, -0.06)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.46, 0.30, 0.07), material: padMat, pos: Vec3(0, 0.80, 0.26), rotX: -0.68))
            case .inclineCurlBench: addBench(z: -0.16, len: 0.90, y: 0.68, deg: 52)
            case .bulgarianBench: addBench(z: -0.52, len: 0.42, y: 0.42)
            case .hackSquatMachine:
                for x: Float in [0.36, -0.36] {
                    let r = makeCapsule(radius: 0.036, material: frameMat)
                    alignCapsuleNode(r, from: Vec3(x, 0, -0.56), to: Vec3(x, 1.85, 0.12), radius: 0.036)
                    equipmentRoot.addChildNode(r)
                }
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.58, 0.06, 0.46), material: padMat, pos: Vec3(0, 0.08, 0.24), rotX: 0.28))
            case .legPress45Machine:
                for x: Float in [0.38, -0.38] {
                    let r = makeCapsule(radius: 0.035, material: frameMat)
                    alignCapsuleNode(r, from: Vec3(x, 0.44, 0.18), to: Vec3(x, 1.88, 1.32), radius: 0.035)
                    equipmentRoot.addChildNode(r)
                }
            case .recumbentBike:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.40, 0.08, 0.42), material: padMat, pos: Vec3(0, 0.42, -0.18)))
                let wheel = makeSphere(radius: 0.18, material: plateMat)
                wheel.simdPosition = Vec3(0, 0.40, 0.58)
                equipmentRoot.addChildNode(wheel)
            case .legExtensionMachine, .legCurlMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.42, 0.08, 0.48), material: padMat, pos: Vec3(0, 0.48, -0.02)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.54, 0.08), material: padMat, pos: Vec3(0, 0.80, -0.26)))
            case .hyperextension45:
                let p = makeCapsule(radius: 0.04, material: frameMat)
                alignCapsuleNode(p, from: Vec3(0, 0, -0.52), to: Vec3(0, 0.68, 0.02), radius: 0.04)
                equipmentRoot.addChildNode(p)
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.42, 0.10, 0.24), material: padMat, pos: Vec3(0, 0.68, -0.02), rotX: 0.72))
            case .hipThrustBench: addBench(z: -0.34, len: 0.42, y: 0.44)
            case .calfRaiseMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.56, 0.10, 0.26), material: padMat, pos: Vec3(0, 0.05, 0.08)))
            case .treadmill:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.70, 0.10, 1.32), material: padMat, pos: Vec3(0, 0.14, 0), rotX: -0.14))
                for x: Float in [0.34, -0.34] {
                    let h = makeCapsule(radius: 0.028, material: frameMat)
                    alignCapsuleNode(h, from: Vec3(x, 0.12, 0.56), to: Vec3(x, 1.24, 0.50), radius: 0.028)
                    equipmentRoot.addChildNode(h)
                }
                let bar = makeCapsule(radius: 0.032, material: chromeMat)
                alignCapsuleNode(bar, from: Vec3(0.34, 1.22, 0.50), to: Vec3(-0.34, 1.22, 0.50), radius: 0.032)
                equipmentRoot.addChildNode(bar)
            case .elliptical:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.68, 0.08, 1.20), material: padMat, pos: Vec3(0, 0.08, 0.02)))
            case .declineAbBench: addBench(z: 0.06, len: 1.05, y: 0.40, deg: 22)
            case .barbellFloor, .resistanceBand, .dumbbellsStanding, .ezBarStanding, .gobletDumbbell, .farmerDumbbells:
                break
            }
        }

        private func updatePoseFrame(phase: Float, contraction: Float) {
            guard let cfg = config else { return }
            let sample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: phase)
            let p = sample.pose

            func seg(_ k: String, _ a: Vec3, _ b: Vec3) {
                if let (n, r) = bodySegments[k] { alignCapsuleNode(n, from: a, to: b, radius: r) }
            }
            seg("pelvisWaist", p.pelvis, p.waist)
            seg("waistChest", p.waist, p.chest)
            seg("chestNeck", p.chest, p.neck)
            seg("shoulders", p.shoulderL, p.shoulderR)
            seg("hips", p.hipL, p.hipR)
            seg("upperArmL", p.shoulderL, p.elbowL)
            seg("forearmL", p.elbowL, p.wristL)
            seg("handL", p.wristL, p.handL)
            seg("upperArmR", p.shoulderR, p.elbowR)
            seg("forearmR", p.elbowR, p.wristR)
            seg("handR", p.wristR, p.handR)
            seg("thighL", p.hipL, p.kneeL)
            seg("shinL", p.kneeL, p.ankleL)
            seg("footL", p.ankleL, p.footL)
            seg("thighR", p.hipR, p.kneeR)
            seg("shinR", p.kneeR, p.ankleR)
            seg("footR", p.ankleR, p.footR)

            jointSpheres["shoulderL"]?.simdPosition = p.shoulderL
            jointSpheres["shoulderR"]?.simdPosition = p.shoulderR
            jointSpheres["elbowL"]?.simdPosition = p.elbowL
            jointSpheres["elbowR"]?.simdPosition = p.elbowR
            jointSpheres["kneeL"]?.simdPosition = p.kneeL
            jointSpheres["kneeR"]?.simdPosition = p.kneeR
            jointSpheres["hipL"]?.simdPosition = p.hipL
            jointSpheres["hipR"]?.simdPosition = p.hipR
            headNode?.simdPosition = p.head

            // Update muscle pads & pulsing contraction color
            lock.lock()
            let showM = state.showMuscles
            lock.unlock()
            muscleRoot.isHidden = !showM
            if showM {
                let r = CGFloat(Exercise3DKinematics.lerp(0.20, 0.98, contraction))
                let g = CGFloat(Exercise3DKinematics.lerp(0.83, 0.44, contraction))
                let b = CGFloat(Exercise3DKinematics.lerp(0.60, 0.52, contraction))
                primaryMuscleMat.diffuse.contents = UIColor(red: r, green: g, blue: b, alpha: 1)
                primaryMuscleMat.emission.contents = UIColor(red: r * 0.65, green: g * 0.65, blue: b * 0.65, alpha: 1)
                let pads = Exercise3DKinematics.musclePads(for: p, primary: primaryMuscles, secondary: secondaryMuscles)
                for i in 0..<min(pads.count, muscleNodes.count) {
                    let spec = pads[i]
                    let (node, isCap, _) = muscleNodes[i]
                    if isCap, let end = spec.end {
                        alignCapsuleNode(node, from: spec.start, to: end, radius: CGFloat(spec.radius))
                    } else {
                        node.simdPosition = spec.start
                    }
                }
            }

            // Update dynamic equipment props in place
            resetDynamicProps()
            switch cfg.prop {
            case .flatBenchBarbell, .smithInclineBench, .barbellFloor, .squatRackBarbell, .smithSquatRack, .hipThrustBench, .ezBarStanding:
                dynBarbellNode.isHidden = false
                let axis = Exercise3DKinematics.safeNorm(p.handL - p.handR, fallback: Vec3(1, 0, 0))
                let mid = (p.handL + p.handR) * 0.5
                alignCapsuleNode(dynBarbellAxis, from: mid - axis * 0.72, to: mid + axis * 0.72, radius: 0.018)
                dynPlateL.simdPosition = mid + axis * 0.54
                dynPlateR.simdPosition = mid - axis * 0.54
                let scale: Float = cfg.prop == .ezBarStanding ? 0.58 : 1.0
                dynPlateL.simdScale = Vec3(repeating: scale)
                dynPlateR.simdScale = Vec3(repeating: scale)
            case .flatBenchDumbbells, .floorMatDumbbells, .inclineBenchDumbbells, .uprightBenchDumbbells, .dumbbellsStanding, .inclineCurlBench, .bulgarianBench, .farmerDumbbells:
                dynDBLeft.isHidden = false; dynDBRight.isHidden = false
                dynDBLeft.simdPosition = p.handL
                dynDBRight.simdPosition = p.handR
            case .gobletDumbbell:
                dynDBLeft.isHidden = false
                dynDBLeft.simdPosition = (p.handL + p.handR) * 0.5
            case .benchOneDumbbell:
                dynDBRight.isHidden = false
                dynDBRight.simdPosition = p.handR
            case .cableCrossoverFly:
                alignCapsuleNode(dynCableA, from: Vec3(0.92, 1.24, -0.22), to: p.handL, radius: 0.008)
                alignCapsuleNode(dynCableB, from: Vec3(-0.92, 1.24, -0.22), to: p.handR, radius: 0.008)
            case .latPulldownRig:
                let mid = (p.handL + p.handR) * 0.5
                alignCapsuleNode(dynCableA, from: Vec3(0, 2.08, 0.06), to: mid, radius: 0.009)
                alignCapsuleNode(dynLeverA, from: p.handL + Vec3(0.12, 0, 0), to: p.handR + Vec3(-0.12, 0, 0), radius: 0.018)
            case .seatedCableRow:
                alignCapsuleNode(dynCableA, from: Vec3(0, 0.72, 0.88), to: (p.handL + p.handR) * 0.5, radius: 0.009)
            case .cableSideTower:
                alignCapsuleNode(dynCableA, from: Vec3(0.86, 1.18, 0.18), to: (p.handL + p.handR) * 0.5, radius: 0.009)
            case .cableHighRope, .cableTricepsHigh:
                alignCapsuleNode(dynCableA, from: Vec3(0, 1.72, 0.84), to: p.handL, radius: 0.008)
                alignCapsuleNode(dynCableB, from: Vec3(0, 1.72, 0.84), to: p.handR, radius: 0.008)
            case .cableCrunchStation:
                alignCapsuleNode(dynCableA, from: Vec3(0, 1.78, 0.76), to: p.handL, radius: 0.008)
                alignCapsuleNode(dynCableB, from: Vec3(0, 1.78, 0.76), to: p.handR, radius: 0.008)
            case .cableLowSingle:
                alignCapsuleNode(dynCableA, from: Vec3(-0.58, 0.32, 0.04), to: p.handL, radius: 0.009)
            case .resistanceBand:
                alignCapsuleNode(dynCableA, from: p.handL, to: p.handR, radius: 0.012)
            case .chestPressMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0.30, 1.38, -0.22), to: p.handL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.30, 1.38, -0.22), to: p.handR, radius: 0.022)
            case .pecDeckMachine, .reversePecDeckMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0, 1.48, -0.24), to: p.handL, radius: 0.018)
                alignCapsuleNode(dynLeverB, from: Vec3(0, 1.48, -0.24), to: p.handR, radius: 0.018)
            case .chestSupportedRowMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0.24, 0.68, 0.62), to: p.handL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.24, 0.68, 0.62), to: p.handR, radius: 0.022)
            case .preacherCurlMachine, .shoulderPressMachine:
                alignCapsuleNode(dynLeverA, from: p.handL + Vec3(0.08, 0, 0), to: p.handR + Vec3(-0.08, 0, 0), radius: 0.018)
            case .assistedPullupRig:
                dynPad.isHidden = false
                dynPad.simdPosition = Vec3(0, p.kneeL.y - 0.04, 0.04)
            case .legPress45Machine:
                dynSled.isHidden = false
                dynSled.simdPosition = (p.ankleL + p.ankleR) * 0.5 + Vec3(0, 0.10, 0.10)
            case .legExtensionMachine, .legCurlMachine:
                alignCapsuleNode(dynLeverA, from: p.kneeL, to: p.ankleL, radius: 0.018)
                alignCapsuleNode(dynRoller, from: p.ankleL + Vec3(0.08, 0, 0), to: p.ankleR + Vec3(-0.08, 0, 0), radius: 0.040)
            case .calfRaiseMachine:
                dynPad.isHidden = false
                dynPad.simdPosition = Vec3(0, p.shoulderL.y + 0.04, 0.02)
            case .elliptical:
                alignCapsuleNode(dynLeverA, from: Vec3(0.24, 0.22, 0.42), to: p.handL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.24, 0.22, 0.42), to: p.handR, radius: 0.022)
            default: break
            }
        }

        private func applyCamera() {
            lock.lock()
            let y = state.yaw
            let p = state.pitch
            let d = state.distance
            let tgt = state.target
            state.cameraDirty = false
            lock.unlock()

            let pos = Vec3(
                tgt.x + d * cos(p) * sin(y),
                tgt.y + d * sin(p),
                tgt.z + d * cos(p) * cos(y)
            )
            cameraNode.simdPosition = pos
            cameraNode.simdLook(at: tgt, up: Vec3(0, 1, 0), localFront: Vec3(0, 0, -1))
        }

        func syncControls(
            exercise: Exercise,
            isPlaying: Bool,
            speed: Double,
            autoRotate: Bool,
            showMuscles: Bool,
            manualPhase: Float?,
            cameraPreset: CameraPreset3D?,
            presetTrigger: Int,
            scene: SCNScene?
        ) {
            lock.lock()
            let needsRebuild = state.exerciseID != exercise.id
            state.isPlaying = isPlaying
            state.speed = speed
            state.autoRotate = autoRotate
            state.showMuscles = showMuscles
            state.manualPhase = manualPhase
            if let preset = cameraPreset, state.presetRequestID != presetTrigger {
                state.presetRequestID = presetTrigger
                state.yaw = preset.yaw
                state.pitch = preset.pitch
                state.cameraDirty = true
            }
            lock.unlock()

            if needsRebuild, scene != nil {
                configureForExercise(exercise)
            }
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let t = gesture.translation(in: view)
            lock.lock()
            if gesture.state == .began {
                panStartYaw = state.yaw
                panStartPitch = state.pitch
            }
            state.yaw = panStartYaw - Float(t.x) * 0.012
            state.pitch = max(-0.18, min(1.18, panStartPitch + Float(t.y) * 0.008))
            state.cameraDirty = true
            lock.unlock()
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            lock.lock()
            if gesture.state == .began {
                pinchStartDist = state.distance
            }
            state.distance = max(2.0, min(5.2, pinchStartDist / Float(max(0.4, gesture.scale))))
            state.cameraDirty = true
            lock.unlock()
        }

        nonisolated func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            lock.lock()
            let dt = lastRenderTime == 0 ? 0.016 : min(0.05, max(0, time - lastRenderTime))
            lastRenderTime = time
            let playing = state.isPlaying
            let speed = state.speed
            let autoRot = state.autoRotate
            let manual = state.manualPhase
            let tl = timeline
            if autoRot {
                state.yaw += Float(dt) * 0.55
                state.cameraDirty = true
            }
            let camDirty = state.cameraDirty
            lock.unlock()

            if camDirty { applyCamera() }

            let sample: TempoSample3D
            if let m = manual {
                sample = TempoSample3D(
                    phase: m,
                    phaseID: m > 0.85 ? .topPause : (m < 0.15 ? .bottomPause : .concentric),
                    labelTR: "Manuel Kare · %\(Int(round(m * 100)))",
                    cueTR: "360° döndürerek formu incele",
                    accentRGB: SIMD3(0.22, 0.74, 0.97)
                )
            } else {
                if playing { elapsedTempo += dt * speed }
                sample = Exercise3DKinematics.sampleTempo(elapsed: elapsedTempo, timeline: tl)
            }

            guard let cfg = config else { return }
            let poseSample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: sample.phase)
            updatePoseFrame(phase: sample.phase, contraction: poseSample.contraction)

            // Throttle UI telemetry to ~10 Hz (or immediate discrete phase change)
            if sample.phaseID != lastSentPhaseID || time - lastTelemetryTime > 0.10 {
                lastSentPhaseID = sample.phaseID
                lastTelemetryTime = time
                let phaseValue = sample.phase
                DispatchQueue.main.async { [weak self] in
                    self?.onTelemetry(sample, phaseValue)
                }
            }
        }
    }
}

// MARK: - Full Interactive SwiftUI Card

struct Exercise3DModelCard: View {
    let exercise: Exercise
    var height: CGFloat = 290
    var showFullscreenButton: Bool = true

    @State private var isPlaying = true
    @State private var speedIndex = 1 // 1.0×
    @State private var autoRotate = false
    @State private var showMuscles = true
    @State private var manualPhase: Float? = nil
    @State private var scrubberValue: Double = 0
    @State private var selectedPreset: CameraPreset3D? = .threeQuarter
    @State private var presetTrigger = 0
    @State private var showFullscreen = false
    @State private var telemetry = TempoSample3D(
        phase: 0.5,
        phaseID: .concentric,
        labelTR: "Konsantrik · Güçlü İt / Çek",
        cueTR: "Nefes ver · Hedef kası aktif et",
        accentRGB: SIMD3(0.20, 0.83, 0.60)
    )

    private let speeds: [Double] = [0.5, 1.0, 1.5]
    private var phaseColor: Color {
        Color(red: Double(telemetry.accentRGB.x), green: Double(telemetry.accentRGB.y), blue: Double(telemetry.accentRGB.z))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Label("3D Form", systemImage: "cube.transparent.fill")
                    .font(.caption.bold())
                    .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                Text("Tempo \(exercise.tempo)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showMuscles.toggle()
                } label: {
                    Text("Kas")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(showMuscles ? Color.green.opacity(0.22) : Color.secondary.opacity(0.18))
                        .foregroundStyle(showMuscles ? Color(red: 0.20, green: 0.83, blue: 0.60) : .secondary)
                        .clipShape(Capsule())
                }
                if showFullscreenButton {
                    Button {
                        showFullscreen = true
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption.bold())
                            .padding(6)
                            .background(Color.secondary.opacity(0.18))
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 0.05, green: 0.07, blue: 0.11))

            // 3D SceneKit Viewport
            ZStack(alignment: .topLeading) {
                Exercise3DSceneKitView(
                    exercise: exercise,
                    isPlaying: isPlaying,
                    speed: speeds[speedIndex],
                    autoRotate: autoRotate,
                    showMuscles: showMuscles,
                    manualPhase: manualPhase,
                    cameraPreset: selectedPreset,
                    presetTrigger: presetTrigger
                ) { sample, phase in
                    telemetry = sample
                    if manualPhase == nil {
                        scrubberValue = Double(phase * 100)
                    }
                }
                .frame(height: height)

                // Phase badge
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle().fill(phaseColor).frame(width: 7, height: 7)
                        Text(telemetry.labelTR)
                            .font(.caption2.bold())
                            .foregroundStyle(phaseColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())

                    Text(telemetry.cueTR)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .padding(10)
                .allowsHitTesting(false)

                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text("Sürükle · 360° Döndür · Kıstır Zoom")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.45))
                            .clipShape(Capsule())
                    }
                }
                .padding(8)
                .allowsHitTesting(false)
            }

            // Camera Presets + Playback Bar
            HStack(spacing: 6) {
                ForEach(CameraPreset3D.allCases) { preset in
                    Button {
                        selectedPreset = preset
                        presetTrigger += 1
                        autoRotate = false
                    } label: {
                        Text(preset.rawValue)
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(selectedPreset == preset ? Color.green.opacity(0.22) : Color.secondary.opacity(0.16))
                            .foregroundStyle(selectedPreset == preset ? Color(red: 0.20, green: 0.83, blue: 0.60) : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
                Button {
                    autoRotate.toggle()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption2.bold())
                        .padding(5)
                        .background(autoRotate ? Color.green.opacity(0.22) : Color.secondary.opacity(0.16))
                        .foregroundStyle(autoRotate ? Color(red: 0.20, green: 0.83, blue: 0.60) : .secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                Spacer()
                Button {
                    speedIndex = (speedIndex + 1) % speeds.count
                } label: {
                    Text(String(format: "%.1f×", speeds[speedIndex]))
                        .font(.caption2.monospacedDigit().bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                Button {
                    manualPhase = nil
                    isPlaying.toggle()
                } label: {
                    Image(systemName: (isPlaying && manualPhase == nil) ? "pause.fill" : "play.fill")
                        .font(.caption.bold())
                        .frame(width: 28, height: 26)
                        .background(Color(red: 0.20, green: 0.83, blue: 0.60).opacity(0.22))
                        .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(red: 0.05, green: 0.07, blue: 0.11))

            // Phase Scrubber
            HStack(spacing: 8) {
                Text("FAZ")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { scrubberValue },
                        set: { val in
                            scrubberValue = val
                            isPlaying = false
                            manualPhase = Float(val / 100.0)
                        }
                    ),
                    in: 0...100
                )
                .tint(Color(red: 0.20, green: 0.83, blue: 0.60))
                Text("%\(Int(round(scrubberValue)))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 34, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .background(Color(red: 0.05, green: 0.07, blue: 0.11))

            // Muscle legend pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(exercise.primaryMuscles, id: \.self) { m in
                        Text("● \(MuscleCatalog.labelsTR[m] ?? m)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.60))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.green.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    ForEach(exercise.secondaryMuscles, id: \.self) { m in
                        Text("● \(MuscleCatalog.labelsTR[m] ?? m)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.orange.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .background(Color(red: 0.04, green: 0.055, blue: 0.095))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.09), lineWidth: 1)
        )
        .sheet(isPresented: $showFullscreen) {
            Exercise3DFullscreenSheet(exercise: exercise)
        }
    }
}

struct Exercise3DFullscreenSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Exercise3DModelCard(exercise: exercise, height: 420, showFullscreenButton: false)

                    GroupBox {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(exercise.breathing, systemImage: "wind")
                                .font(.subheadline)
                                .foregroundStyle(.cyan)
                            Text("Koltuk / Yükseklik: \(exercise.machineSetup.seatHeight)")
                                .font(.caption)
                            Text("Tutuş & Duruş: \(exercise.machineSetup.gripAndStance)")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } label: {
                        Label("Kurulum & Nefes İpuçları", systemImage: "gearshape.2.fill")
                    }
                }
                .padding()
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}
