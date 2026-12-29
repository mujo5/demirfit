import DemirFitCore
import SceneKit
import SwiftUI
import UIKit
import simd

// MARK: - Procedural Sculpted Lathe Geometry Generator

private func makeLathedGeometry(profile: [(Float, Float)], segments: Int = 20, material: SCNMaterial) -> SCNGeometry {
    let rings = profile.count
    let segs = max(8, segments)
    let stride = segs + 1

    var vertices: [SCNVector3] = []
    var normals: [SCNVector3] = []
    var indices: [Int32] = []
    vertices.reserveCapacity(rings * stride)
    normals.reserveCapacity(rings * stride)

    for i in 0..<rings {
        let r = max(0.002, profile[i].0)
        let y = profile[i].1

        // Analytical profile tangent for smooth outward normals
        let prev = profile[max(0, i - 1)]
        let next = profile[min(rings - 1, i + 1)]
        let dr = next.0 - prev.0
        let dy = next.1 - prev.1
        var nr = dy
        var ny = -dr
        let nLen = sqrt(nr * nr + ny * ny)
        if nLen > 0.0001 {
            nr /= nLen
            ny /= nLen
        } else {
            nr = 1
            ny = 0
        }

        for j in 0...segs {
            let theta = Float(j) / Float(segs) * Float.pi * 2.0
            let ct = cos(theta)
            let st = sin(theta)
            vertices.append(SCNVector3(r * ct, y, r * st))
            normals.append(SCNVector3(nr * ct, ny, nr * st))
        }
    }

    for i in 0..<(rings - 1) {
        for j in 0..<segs {
            let a = Int32(i * stride + j)
            let b = Int32((i + 1) * stride + j)
            let c = Int32((i + 1) * stride + (j + 1))
            let d = Int32(i * stride + (j + 1))
            // Outward CCW winding
            indices.append(a); indices.append(d); indices.append(c)
            indices.append(a); indices.append(c); indices.append(b)
        }
    }

    let vSource = SCNGeometrySource(vertices: vertices)
    let nSource = SCNGeometrySource(normals: normals)
    let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
    let geo = SCNGeometry(sources: [vSource, nSource], elements: [element])
    geo.materials = [material]
    return geo
}

// MARK: - Quaternion & Node Orientation Helpers

private func alignLathedNode(_ node: SCNNode, from a: Vec3, to b: Vec3, sx: Float = 1.0, sz: Float = 1.0, lengthPad: Float = 0.02) {
    let delta = b - a
    let dist = simd_length(delta)
    guard dist > 0.001 else {
        node.isHidden = true
        return
    }
    node.isHidden = false
    node.simdPosition = (a + b) * 0.5
    node.simdScale = Vec3(sx, dist + lengthPad, sz)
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

private func alignCapsuleNode(_ node: SCNNode, from a: Vec3, to b: Vec3, radius: CGFloat) {
    let delta = b - a
    let dist = simd_length(delta)
    guard dist > 0.0005 else {
        node.isHidden = true
        return
    }
    node.isHidden = false
    node.simdPosition = (a + b) * 0.5
    if let cap = node.geometry as? SCNCapsule {
        cap.height = CGFloat(dist) + radius * 1.4
        cap.capRadius = radius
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
    geo.radialSegmentCount = 14
    geo.materials = [material]
    return SCNNode(geometry: geo)
}

private func makeSphere(radius: CGFloat, material: SCNMaterial) -> SCNNode {
    let geo = SCNSphere(radius: radius)
    geo.segmentCount = 20
    geo.materials = [material]
    return SCNNode(geometry: geo)
}

private func makeBox(size: Vec3, material: SCNMaterial, pos: Vec3, rotX: Float = 0, chamfer: CGFloat = 0.014) -> SCNNode {
    let geo = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: chamfer)
    geo.materials = [material]
    let node = SCNNode(geometry: geo)
    node.simdPosition = pos
    node.simdEulerAngles = Vec3(rotX, 0, 0)
    node.castsShadow = true
    return node
}

private func makeMaterial(
    _ color: UIColor,
    metalness: CGFloat = 0.2,
    roughness: CGFloat = 0.5,
    emission: UIColor? = nil,
    transparency: CGFloat = 1.0
) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = color
    m.metalness.contents = metalness
    m.roughness.contents = roughness
    m.transparency = transparency
    if let e = emission { m.emission.contents = e }
    return m
}

// MARK: - Thread-Safe Snapshot for Render Delegate

private struct SceneControlState: Sendable {
    var exerciseID: String = ""
    var layerMode: ModelLayerMode = .athletic
    var isPlaying: Bool = true
    var speed: Double = 1.0
    var autoRotate: Bool = false
    var showMuscles: Bool = true
    var manualPhase: Float? = nil
    var targetYaw: Float = 0.62
    var targetPitch: Float = 0.26
    var targetDistance: Float = 3.25
    var yaw: Float = 0.62
    var pitch: Float = 0.26
    var distance: Float = 3.25
    var target: Vec3 = Vec3(0, 0.92, 0)
    var presetRequestID: Int = 0
}

// MARK: - UIViewRepresentable SceneKit View

struct Exercise3DSceneKitView: UIViewRepresentable {
    let exercise: Exercise
    let layerMode: ModelLayerMode
    let isPlaying: Bool
    let speed: Double
    let autoRotate: Bool
    let showMuscles: Bool
    let manualPhase: Float?
    let cameraPreset: CameraPreset3D?
    let presetTrigger: Int
    let onTelemetry: (TempoSample3D, JointAngles3D, Float) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTelemetry: onTelemetry)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = UIColor(red: 0.025, green: 0.035, blue: 0.065, alpha: 1.0)
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.isPlaying = true
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false

        let scene = SCNScene()
        scene.background.contents = UIColor(red: 0.025, green: 0.035, blue: 0.065, alpha: 1.0)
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
            layerMode: layerMode,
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

    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        var onTelemetry: (TempoSample3D, JointAngles3D, Float) -> Void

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

        // Scene Hierarchy
        private let cameraNode = SCNNode()
        private let equipmentRoot = SCNNode()
        private let dynamicPropRoot = SCNNode()
        private let trajectoryRoot = SCNNode()
        private let bodyRoot = SCNNode()
        private let muscleRoot = SCNNode()
        private let bioRingsRoot = SCNNode()

        // Sculpted Body Pool (fallback if GLB missing)
        private var riggedAthlete: RiggedAthlete?
        private var bodyParts: [String: SCNNode] = [:]
        private var jointSpheres: [String: SCNNode] = [:]
        private var bioRings: [SCNNode] = []
        private var headNode: SCNNode!
        private var footLNode: SCNNode!
        private var footRNode: SCNNode!
        private var handLNode: SCNNode!
        private var handRNode: SCNNode!

        private var muscleNodes: [(SCNNode, Bool, Bool, Float)] = [] // (node, isCap, isPrimary, baseRadius)
        private var weightStacks: [(SCNNode, Float)] = []

        // Dynamic Equipment Pool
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

        // PBR Materials
        private let skinMat = makeMaterial(UIColor(red: 0.60, green: 0.66, blue: 0.74, alpha: 1), metalness: 0.22, roughness: 0.38)
        private let shortsMat = makeMaterial(UIColor(red: 0.08, green: 0.11, blue: 0.16, alpha: 1), metalness: 0.08, roughness: 0.72)
        private let shoeMat = makeMaterial(UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1), metalness: 0.15, roughness: 0.62)
        private let visorMat = makeMaterial(UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1), metalness: 0.90, roughness: 0.15, emission: UIColor(red: 0.08, green: 0.58, blue: 0.40, alpha: 1))
        private let jointMat = makeMaterial(UIColor(red: 0.80, green: 0.84, blue: 0.90, alpha: 1), metalness: 0.35, roughness: 0.34)
        private let frameMat = makeMaterial(UIColor(red: 0.18, green: 0.22, blue: 0.30, alpha: 1), metalness: 0.72, roughness: 0.40)
        private let padMat = makeMaterial(UIColor(red: 0.08, green: 0.10, blue: 0.16, alpha: 1), metalness: 0.08, roughness: 0.78)
        private let chromeMat = makeMaterial(UIColor(red: 0.86, green: 0.90, blue: 0.94, alpha: 1), metalness: 0.94, roughness: 0.16)
        private let cableMat = makeMaterial(UIColor(red: 0.20, green: 0.83, blue: 0.60, alpha: 1), metalness: 0.4, roughness: 0.3, emission: UIColor(red: 0.10, green: 0.55, blue: 0.36, alpha: 1))
        private let plateMat = makeMaterial(UIColor(red: 0.12, green: 0.15, blue: 0.22, alpha: 1), metalness: 0.58, roughness: 0.44)
        private let accentMat = makeMaterial(UIColor(red: 0.18, green: 0.85, blue: 0.59, alpha: 1), metalness: 0.28, roughness: 0.32, emission: UIColor(red: 0.08, green: 0.50, blue: 0.34, alpha: 1))
        private let primaryMuscleMat = makeMaterial(UIColor(red: 0.08, green: 0.73, blue: 0.51, alpha: 1), metalness: 0.08, roughness: 0.35, emission: UIColor(red: 0.08, green: 0.55, blue: 0.38, alpha: 1))
        private let secondaryMuscleMat = makeMaterial(UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1), metalness: 0.08, roughness: 0.42, emission: UIColor(red: 0.52, green: 0.26, blue: 0.03, alpha: 1))
        private let bioRingMat = makeMaterial(UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.85), metalness: 0.2, roughness: 0.25, emission: UIColor(red: 0.14, green: 0.55, blue: 0.85, alpha: 1))

        private var panStartYaw: Float = 0
        private var panStartPitch: Float = 0
        private var pinchStartDist: Float = 3.25

        init(onTelemetry: @escaping (TempoSample3D, JointAngles3D, Float) -> Void) {
            self.onTelemetry = onTelemetry
            super.init()
        }

        func setupScene(_ scene: SCNScene, for exercise: Exercise) {
            // Studio IBL Environment + 4-Point PBR Lighting
            scene.lightingEnvironment.contents = GLBSkinnedLoader.makeStudioIBLImage()
            scene.lightingEnvironment.intensity = 1.25

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = UIColor(red: 0.52, green: 0.62, blue: 0.78, alpha: 1)
            ambient.light?.intensity = 380
            scene.rootNode.addChildNode(ambient)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.color = UIColor(red: 1.0, green: 0.96, blue: 0.92, alpha: 1)
            key.light?.intensity = 1280
            key.light?.castsShadow = true
            key.light?.shadowMode = .deferred
            key.light?.shadowColor = UIColor(white: 0, alpha: 0.48)
            key.light?.shadowRadius = 4.5
            key.light?.shadowMapSize = CGSize(width: 1024, height: 1024)
            key.eulerAngles = SCNVector3(-0.85, 0.58, 0)
            scene.rootNode.addChildNode(key)

            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .directional
            fill.light?.color = UIColor(red: 0.54, green: 0.72, blue: 1.0, alpha: 1)
            fill.light?.intensity = 460
            fill.eulerAngles = SCNVector3(-0.35, -1.1, 0)
            scene.rootNode.addChildNode(fill)

            let rim = SCNNode()
            rim.light = SCNLight()
            rim.light?.type = .omni
            rim.light?.color = UIColor(red: 0.18, green: 0.85, blue: 0.59, alpha: 1)
            rim.light?.intensity = 780
            rim.simdPosition = Vec3(-1.7, 2.3, -2.0)
            scene.rootNode.addChildNode(rim)

            // Studio Floor + Glowing Halo Ring
            let floor = SCNFloor()
            floor.reflectivity = 0.08
            floor.firstMaterial = makeMaterial(UIColor(red: 0.04, green: 0.06, blue: 0.10, alpha: 1), metalness: 0.12, roughness: 0.86)
            scene.rootNode.addChildNode(SCNNode(geometry: floor))

            let haloGeo = SCNTorus(ringRadius: 1.18, pipeRadius: 0.012)
            haloGeo.materials = [accentMat]
            let halo = SCNNode(geometry: haloGeo)
            halo.simdPosition = Vec3(0, 0.004, 0)
            scene.rootNode.addChildNode(halo)

            let gridMat = makeMaterial(UIColor(red: 0.30, green: 0.38, blue: 0.52, alpha: 0.28))
            let centerGridMat = makeMaterial(UIColor(red: 0.18, green: 0.85, blue: 0.59, alpha: 0.45), emission: UIColor(red: 0.08, green: 0.42, blue: 0.28, alpha: 1))
            for i in -4...4 {
                let c = Float(i) * 0.4
                let m = i == 0 ? centerGridMat : gridMat
                let lineX = SCNBox(width: 3.2, height: 0.002, length: i == 0 ? 0.010 : 0.004, chamferRadius: 0)
                lineX.materials = [m]
                let nX = SCNNode(geometry: lineX)
                nX.simdPosition = Vec3(0, 0.002, c)
                scene.rootNode.addChildNode(nX)

                let lineZ = SCNBox(width: i == 0 ? 0.010 : 0.004, height: 0.002, length: 3.2, chamferRadius: 0)
                lineZ.materials = [m]
                let nZ = SCNNode(geometry: lineZ)
                nZ.simdPosition = Vec3(c, 0.002, 0)
                scene.rootNode.addChildNode(nZ)
            }

            // Camera
            let cam = SCNCamera()
            cam.fieldOfView = 42
            cam.zNear = 0.1
            cam.zFar = 35
            cameraNode.camera = cam
            scene.rootNode.addChildNode(cameraNode)

            scene.rootNode.addChildNode(equipmentRoot)
            scene.rootNode.addChildNode(dynamicPropRoot)
            scene.rootNode.addChildNode(trajectoryRoot)
            scene.rootNode.addChildNode(bodyRoot)
            scene.rootNode.addChildNode(muscleRoot)
            scene.rootNode.addChildNode(bioRingsRoot)

            buildSculptedBodyPool()
            buildDynamicPropPool()

            // Load TRUE 49K-triangle rigged skinned athlete from app bundle
            if let athlete = GLBSkinnedLoader.loadRiggedAthlete() {
                riggedAthlete = athlete
                scene.rootNode.addChildNode(athlete.armature)
                bodyRoot.isHidden = true
                muscleRoot.isHidden = true
            }

            configureForExercise(exercise)
            applyCamera()
        }

        private func buildSculptedBodyPool() {
            // Sculpted anatomical lathe profiles (unit height -0.5..+0.5)
            let upperArmGeo = makeLathedGeometry(profile: [(0.036, -0.5), (0.044, -0.32), (0.056, -0.05), (0.052, 0.22), (0.058, 0.42), (0.046, 0.5)], material: skinMat)
            let forearmGeo = makeLathedGeometry(profile: [(0.029, -0.5), (0.035, -0.22), (0.046, 0.24), (0.041, 0.46), (0.036, 0.5)], material: skinMat)
            let thighGeo = makeLathedGeometry(profile: [(0.054, -0.5), (0.066, -0.28), (0.084, 0.08), (0.089, 0.32), (0.082, 0.48), (0.065, 0.5)], material: shortsMat)
            let calfGeo = makeLathedGeometry(profile: [(0.034, -0.5), (0.038, -0.26), (0.059, 0.16), (0.054, 0.38), (0.047, 0.5)], material: skinMat)
            let ribcageGeo = makeLathedGeometry(profile: [(0.105, -0.5), (0.118, -0.22), (0.148, 0.18), (0.162, 0.38), (0.125, 0.49), (0.072, 0.5)], material: skinMat)
            let waistGeo = makeLathedGeometry(profile: [(0.108, -0.5), (0.102, -0.15), (0.106, 0.20), (0.115, 0.5)], material: shortsMat)
            let neckGeo = makeLathedGeometry(profile: [(0.062, -0.5), (0.056, 0.0), (0.052, 0.5)], material: skinMat)
            let shoulderSpanGeo = makeLathedGeometry(profile: [(0.048, -0.5), (0.072, -0.30), (0.078, 0.0), (0.072, 0.30), (0.048, 0.5)], material: skinMat)
            let hipSpanGeo = makeLathedGeometry(profile: [(0.074, -0.5), (0.095, -0.22), (0.098, 0.0), (0.095, 0.22), (0.074, 0.5)], material: shortsMat)

            let partGeos: [(String, SCNGeometry)] = [
                ("pelvisWaist", waistGeo),
                ("waistChest", ribcageGeo),
                ("chestNeck", neckGeo),
                ("shoulders", shoulderSpanGeo),
                ("hips", hipSpanGeo),
                ("upperArmL", upperArmGeo),
                ("forearmL", forearmGeo),
                ("upperArmR", upperArmGeo),
                ("forearmR", forearmGeo),
                ("thighL", thighGeo),
                ("shinL", calfGeo),
                ("thighR", thighGeo),
                ("shinR", calfGeo),
            ]
            for (k, geo) in partGeos {
                let n = SCNNode(geometry: geo)
                n.castsShadow = true
                bodyRoot.addChildNode(n)
                bodyParts[k] = n
            }

            for k in ["shoulderL", "shoulderR", "elbowL", "elbowR", "kneeL", "kneeR", "hipL", "hipR"] {
                let r: CGFloat = k.contains("shoulder") ? 0.054 : (k.contains("elbow") ? 0.040 : 0.050)
                let s = makeSphere(radius: r, material: jointMat)
                s.castsShadow = true
                bodyRoot.addChildNode(s)
                jointSpheres[k] = s
            }

            // Sculpted Head with athletic brow visor
            headNode = makeSphere(radius: 0.105, material: skinMat)
            headNode.simdScale = Vec3(0.92, 1.12, 0.98)
            headNode.castsShadow = true
            let visor = makeBox(size: Vec3(0.15, 0.024, 0.04), material: visorMat, pos: Vec3(0, 0.015, 0.095), chamfer: 0.008)
            headNode.addChildNode(visor)
            bodyRoot.addChildNode(headNode)

            // Gripping fists & athletic sneakers
            handLNode = makeSphere(radius: 0.040, material: skinMat)
            handRNode = makeSphere(radius: 0.040, material: skinMat)
            footLNode = makeBox(size: Vec3(0.09, 0.075, 0.21), material: shoeMat, pos: .zero, chamfer: 0.018)
            footRNode = makeBox(size: Vec3(0.09, 0.075, 0.21), material: shoeMat, pos: .zero, chamfer: 0.018)
            bodyRoot.addChildNode(handLNode)
            bodyRoot.addChildNode(handRNode)
            bodyRoot.addChildNode(footLNode)
            bodyRoot.addChildNode(footRNode)

            // Biomechanics joint rings
            for _ in 0..<4 {
                let rGeo = SCNTorus(ringRadius: 0.088, pipeRadius: 0.008)
                rGeo.materials = [bioRingMat]
                let ring = SCNNode(geometry: rGeo)
                bioRingsRoot.addChildNode(ring)
                bioRings.append(ring)
            }
        }

        private func buildDynamicPropPool() {
            dynBarbellAxis = makeCapsule(radius: 0.018, material: chromeMat)

            func makeBumperPlate() -> SCNNode {
                let g = SCNNode()
                let body = SCNCylinder(radius: 0.19, height: 0.052)
                body.materials = [plateMat]
                let rim = SCNTorus(ringRadius: 0.19, pipeRadius: 0.011)
                rim.materials = [accentMat]
                let rimNode = SCNNode(geometry: rim)
                rimNode.simdEulerAngles = Vec3(0, 0, .pi / 2)
                let hub = SCNCylinder(radius: 0.06, height: 0.060)
                hub.materials = [chromeMat]
                let bNode = SCNNode(geometry: body)
                bNode.castsShadow = true
                g.addChildNode(bNode)
                g.addChildNode(rimNode)
                g.addChildNode(SCNNode(geometry: hub))
                g.simdEulerAngles = Vec3(0, 0, .pi / 2)
                return g
            }
            dynPlateL = makeBumperPlate()
            dynPlateR = makeBumperPlate()
            dynBarbellNode.addChildNode(dynBarbellAxis)
            dynBarbellNode.addChildNode(dynPlateL)
            dynBarbellNode.addChildNode(dynPlateR)
            dynamicPropRoot.addChildNode(dynBarbellNode)

            func makeDBNode() -> SCNNode {
                let root = SCNNode()
                let bar = SCNCylinder(radius: 0.016, height: 0.24)
                bar.materials = [chromeMat]
                let barN = SCNNode(geometry: bar)
                barN.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                let h1 = SCNCylinder(radius: 0.058, height: 0.058)
                h1.radialSegmentCount = 6
                h1.materials = [plateMat]
                let h1N = SCNNode(geometry: h1)
                h1N.simdPosition = Vec3(0, 0, 0.095)
                h1N.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                let h2 = SCNCylinder(radius: 0.058, height: 0.058)
                h2.radialSegmentCount = 6
                h2.materials = [plateMat]
                let h2N = SCNNode(geometry: h2)
                h2N.simdPosition = Vec3(0, 0, -0.095)
                h2N.simdEulerAngles = Vec3(.pi / 2, 0, 0)
                root.addChildNode(barN); root.addChildNode(h1N); root.addChildNode(h2N)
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
            dynSled = makeBox(size: Vec3(0.64, 0.44, 0.08), material: padMat, pos: .zero, rotX: -0.78)
            dynPad = makeBox(size: Vec3(0.52, 0.08, 0.26), material: accentMat, pos: .zero)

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
            state.targetYaw = cfg.defaultYaw
            state.targetPitch = cfg.defaultPitch
            state.targetDistance = cfg.defaultDistance
            state.target = cfg.defaultTarget
            elapsedTempo = 0
            lastSentPhaseID = nil
            lock.unlock()

            equipmentRoot.childNodes.forEach { $0.removeFromParentNode() }
            weightStacks.removeAll()
            buildStaticEquipment(prop: cfg.prop)

            // Trajectory beads
            trajectoryRoot.childNodes.forEach { $0.removeFromParentNode() }
            let pts = Exercise3DKinematics.sampleTrajectory(pattern: cfg.pattern, steps: 28)
            let dotMat = makeMaterial(UIColor(red: 0.18, green: 0.85, blue: 0.59, alpha: 0.85), emission: UIColor(red: 0.12, green: 0.60, blue: 0.40, alpha: 1))
            let startMat = makeMaterial(UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1), emission: UIColor(red: 0.10, green: 0.48, blue: 0.78, alpha: 1))
            let endMat = makeMaterial(UIColor(red: 1.0, green: 0.23, blue: 0.36, alpha: 1), emission: UIColor(red: 0.75, green: 0.12, blue: 0.22, alpha: 1))
            for (idx, p) in pts.enumerated() {
                let r: CGFloat = (idx == 0 || idx == pts.count - 1) ? 0.024 : 0.011
                let m = idx == 0 ? startMat : (idx == pts.count - 1 ? endMat : dotMat)
                let dot = makeSphere(radius: r, material: m)
                dot.simdPosition = p
                trajectoryRoot.addChildNode(dot)
            }

            // Rebuild muscle overlay mask ONCE per exercise change
            if let athlete = riggedAthlete {
                athlete.applyMuscleMask(primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
            } else {
                muscleRoot.childNodes.forEach { $0.removeFromParentNode() }
                muscleNodes.removeAll()
                let sample0 = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: 0.5)
                let specs = Exercise3DKinematics.musclePads(for: sample0.pose, primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
                let fusiformGeoP = makeLathedGeometry(profile: [(0.42, -0.5), (0.94, -0.25), (1.0, 0.0), (0.94, 0.25), (0.42, 0.5)], segments: 16, material: primaryMuscleMat)
                let fusiformGeoS = makeLathedGeometry(profile: [(0.42, -0.5), (0.94, -0.25), (1.0, 0.0), (0.94, 0.25), (0.42, 0.5)], segments: 16, material: secondaryMuscleMat)

                for spec in specs {
                    let mat = spec.isPrimary ? primaryMuscleMat : secondaryMuscleMat
                    let isCap = spec.end != nil
                    let node: SCNNode
                    if isCap {
                        node = SCNNode(geometry: spec.isPrimary ? fusiformGeoP : fusiformGeoS)
                    } else {
                        node = makeSphere(radius: 1.0, material: mat)
                    }
                    muscleRoot.addChildNode(node)
                    muscleNodes.append((node, isCap, spec.isPrimary, spec.radius))
                }
            }

            let sample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: 0.5)
            updatePoseFrame(phase: 0.5, contraction: sample.contraction)
            applyCamera()
        }

        private func buildStaticEquipment(prop: EquipmentPropType) {
            func addBench(z: Float, len: Float, y: Float, deg: Float = 0) {
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.34, 0.08, len), material: padMat, pos: Vec3(0, y, z), rotX: -deg * .pi / 180))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.015, len + 0.02), material: accentMat, pos: Vec3(0, y - 0.04, z), rotX: -deg * .pi / 180, chamfer: 0.004))
                let p1 = makeCapsule(radius: 0.034, material: frameMat)
                alignCapsuleNode(p1, from: Vec3(0, 0, z - len * 0.34), to: Vec3(0, y - 0.03, z - len * 0.34), radius: 0.034)
                let p2 = makeCapsule(radius: 0.034, material: frameMat)
                alignCapsuleNode(p2, from: Vec3(0, 0, z + len * 0.34), to: Vec3(0, y - 0.03, z + len * 0.34), radius: 0.034)
                equipmentRoot.addChildNode(p1); equipmentRoot.addChildNode(p2)
            }
            func addTower(x: Float, z: Float, pulleyY: Float) {
                let post = makeCapsule(radius: 0.044, material: frameMat)
                alignCapsuleNode(post, from: Vec3(x, 0, z), to: Vec3(x, 2.12, z), radius: 0.044)
                equipmentRoot.addChildNode(post)
                let r1 = makeCapsule(radius: 0.012, material: chromeMat)
                alignCapsuleNode(r1, from: Vec3(x - 0.11, 0.04, z - 0.16), to: Vec3(x - 0.11, 1.92, z - 0.16), radius: 0.012)
                let r2 = makeCapsule(radius: 0.012, material: chromeMat)
                alignCapsuleNode(r2, from: Vec3(x + 0.11, 0.04, z - 0.16), to: Vec3(x + 0.11, 1.92, z - 0.16), radius: 0.012)
                equipmentRoot.addChildNode(r1); equipmentRoot.addChildNode(r2)
                let stack = makeBox(size: Vec3(0.24, 0.56, 0.13), material: plateMat, pos: Vec3(x, 0.62, z - 0.16))
                equipmentRoot.addChildNode(stack)
                weightStacks.append((stack, 0.62))
                let wheel = SCNTorus(ringRadius: 0.055, pipeRadius: 0.014)
                wheel.materials = [accentMat]
                let wNode = SCNNode(geometry: wheel)
                wNode.simdPosition = Vec3(x, pulleyY, z)
                wNode.simdEulerAngles = Vec3(0, 0, .pi / 2)
                equipmentRoot.addChildNode(wNode)
            }

            switch prop {
            case .flatBenchBarbell, .flatBenchDumbbells: addBench(z: -0.10, len: 1.08, y: 0.45)
            case .floorMatDumbbells, .floorMat:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.80, 0.022, 1.76), material: padMat, pos: Vec3(0, 0.011, 0)))
            case .inclineBenchDumbbells: addBench(z: -0.14, len: 0.94, y: 0.62, deg: 34)
            case .smithInclineBench:
                addBench(z: -0.14, len: 0.94, y: 0.62, deg: 34)
                for x: Float in [0.64, -0.64] {
                    let rail = makeCapsule(radius: 0.026, material: chromeMat)
                    alignCapsuleNode(rail, from: Vec3(x, 0, -0.28), to: Vec3(x, 2.08, -0.28), radius: 0.026)
                    equipmentRoot.addChildNode(rail)
                }
            case .chestPressMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.40, 0.08, 0.42), material: padMat, pos: Vec3(0, 0.46, -0.04)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.62, 0.08), material: padMat, pos: Vec3(0, 0.78, -0.22)))
            case .pecDeckMachine, .reversePecDeckMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.40, 0.08, 0.42), material: padMat, pos: Vec3(0, 0.46, -0.04)))
                let p = makeCapsule(radius: 0.046, material: frameMat)
                alignCapsuleNode(p, from: Vec3(0, 0, -0.24), to: Vec3(0, 1.60, -0.24), radius: 0.046)
                equipmentRoot.addChildNode(p)
            case .cableCrossoverFly:
                addTower(x: 0.92, z: -0.22, pulleyY: 1.24)
                addTower(x: -0.92, z: -0.22, pulleyY: 1.24)
                let top = makeCapsule(radius: 0.032, material: frameMat)
                alignCapsuleNode(top, from: Vec3(-0.92, 2.12, -0.22), to: Vec3(0.92, 2.12, -0.22), radius: 0.032)
                equipmentRoot.addChildNode(top)
            case .dipStation:
                for x: Float in [0.28, -0.28] {
                    let v = makeCapsule(radius: 0.032, material: frameMat)
                    alignCapsuleNode(v, from: Vec3(x, 0, 0.02), to: Vec3(x, 1.18, 0.02), radius: 0.032)
                    let h = makeCapsule(radius: 0.024, material: chromeMat)
                    alignCapsuleNode(h, from: Vec3(x, 1.18, -0.26), to: Vec3(x, 1.18, 0.26), radius: 0.024)
                    equipmentRoot.addChildNode(v); equipmentRoot.addChildNode(h)
                }
            case .latPulldownRig:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.08, 0.38), material: padMat, pos: Vec3(0, 0.46, 0)))
                addTower(x: 0, z: 0.50, pulleyY: 2.08)
            case .pullupRig, .assistedPullupRig:
                for x: Float in [-0.66, 0.66] {
                    let p = makeCapsule(radius: 0.036, material: frameMat)
                    alignCapsuleNode(p, from: Vec3(x, 0, 0), to: Vec3(x, 2.06, 0), radius: 0.036)
                    equipmentRoot.addChildNode(p)
                }
                let bar = makeCapsule(radius: 0.022, material: chromeMat)
                alignCapsuleNode(bar, from: Vec3(-0.66, 2.02, 0), to: Vec3(0.66, 2.02, 0), radius: 0.022)
                equipmentRoot.addChildNode(bar)
            case .seatedCableRow:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.08, 0.52), material: padMat, pos: Vec3(0, 0.46, -0.10)))
                addTower(x: 0, z: 0.90, pulleyY: 0.72)
            case .chestSupportedRowMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.08, 0.42), material: padMat, pos: Vec3(0, 0.46, -0.10)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.30, 0.46, 0.08), material: padMat, pos: Vec3(0, 0.76, 0.20)))
            case .benchOneDumbbell: addBench(z: 0.36, len: 0.80, y: 0.46)
            case .cableSideTower: addTower(x: 0.86, z: 0.18, pulleyY: 1.18)
            case .cableHighRope, .cableTricepsHigh: addTower(x: 0, z: 0.86, pulleyY: 1.72)
            case .cableLowSingle: addTower(x: -0.58, z: 0.04, pulleyY: 0.32)
            case .cableCrunchStation: addTower(x: 0, z: 0.78, pulleyY: 1.78)
            case .shoulderPressMachine, .uprightBenchDumbbells:
                addBench(z: -0.18, len: 0.48, y: 0.50)
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.34, 0.60, 0.08), material: padMat, pos: Vec3(0, 0.84, -0.22)))
            case .squatRackBarbell, .smithSquatRack:
                for x: Float in [0.64, -0.64] {
                    let r = makeCapsule(radius: 0.032, material: prop == .smithSquatRack ? chromeMat : frameMat)
                    alignCapsuleNode(r, from: Vec3(x, 0, -0.14), to: Vec3(x, 2.08, -0.14), radius: 0.032)
                    equipmentRoot.addChildNode(r)
                }
            case .preacherCurlMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.36, 0.08, 0.36), material: padMat, pos: Vec3(0, 0.46, -0.06)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.48, 0.32, 0.07), material: padMat, pos: Vec3(0, 0.80, 0.26), rotX: -0.68))
            case .inclineCurlBench: addBench(z: -0.16, len: 0.92, y: 0.68, deg: 52)
            case .bulgarianBench: addBench(z: -0.52, len: 0.44, y: 0.42)
            case .hackSquatMachine:
                for x: Float in [0.36, -0.36] {
                    let r = makeCapsule(radius: 0.036, material: chromeMat)
                    alignCapsuleNode(r, from: Vec3(x, 0, -0.56), to: Vec3(x, 1.88, 0.12), radius: 0.036)
                    equipmentRoot.addChildNode(r)
                }
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.60, 0.06, 0.48), material: padMat, pos: Vec3(0, 0.08, 0.24), rotX: 0.28))
            case .legPress45Machine:
                for x: Float in [0.38, -0.38] {
                    let r = makeCapsule(radius: 0.035, material: chromeMat)
                    alignCapsuleNode(r, from: Vec3(x, 0.44, 0.18), to: Vec3(x, 1.92, 1.34), radius: 0.035)
                    equipmentRoot.addChildNode(r)
                }
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.42, 0.08, 0.50), material: padMat, pos: Vec3(0, 0.42, -0.08), rotX: -0.45))
            case .recumbentBike:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.42, 0.08, 0.44), material: padMat, pos: Vec3(0, 0.42, -0.18)))
                let wheel = SCNCylinder(radius: 0.19, height: 0.12)
                wheel.materials = [plateMat]
                let wn = SCNNode(geometry: wheel)
                wn.simdPosition = Vec3(0, 0.40, 0.58)
                wn.simdEulerAngles = Vec3(0, 0, .pi / 2)
                equipmentRoot.addChildNode(wn)
            case .legExtensionMachine, .legCurlMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.44, 0.08, 0.50), material: padMat, pos: Vec3(0, 0.48, -0.02)))
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.38, 0.56, 0.08), material: padMat, pos: Vec3(0, 0.80, -0.26)))
            case .hyperextension45:
                let p = makeCapsule(radius: 0.04, material: frameMat)
                alignCapsuleNode(p, from: Vec3(0, 0, -0.52), to: Vec3(0, 0.68, 0.02), radius: 0.04)
                equipmentRoot.addChildNode(p)
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.44, 0.10, 0.24), material: padMat, pos: Vec3(0, 0.68, -0.02), rotX: 0.72))
            case .hipThrustBench: addBench(z: -0.34, len: 0.44, y: 0.44)
            case .calfRaiseMachine:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.58, 0.10, 0.28), material: padMat, pos: Vec3(0, 0.05, 0.08)))
            case .treadmill:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.72, 0.10, 1.36), material: padMat, pos: Vec3(0, 0.14, 0), rotX: -0.14))
                for x: Float in [0.35, -0.35] {
                    let h = makeCapsule(radius: 0.028, material: frameMat)
                    alignCapsuleNode(h, from: Vec3(x, 0.12, 0.58), to: Vec3(x, 1.24, 0.50), radius: 0.028)
                    equipmentRoot.addChildNode(h)
                }
                let bar = makeCapsule(radius: 0.034, material: chromeMat)
                alignCapsuleNode(bar, from: Vec3(0.35, 1.22, 0.50), to: Vec3(-0.35, 1.22, 0.50), radius: 0.034)
                equipmentRoot.addChildNode(bar)
            case .elliptical:
                equipmentRoot.addChildNode(makeBox(size: Vec3(0.70, 0.08, 1.24), material: padMat, pos: Vec3(0, 0.08, 0.02)))
            case .declineAbBench: addBench(z: 0.06, len: 1.08, y: 0.40, deg: 22)
            case .barbellFloor, .resistanceBand, .dumbbellsStanding, .ezBarStanding, .gobletDumbbell, .farmerDumbbells:
                break
            }
        }

        private func updatePoseFrame(phase: Float, contraction: Float) {
            guard let cfg = config else { return }
            let sample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: phase)
            let p = sample.pose

            lock.lock()
            let mode = state.layerMode
            let showM = state.showMuscles
            lock.unlock()

            let isAnatomy = mode == .anatomy
            let isBio = mode == .biomechanics

            var hL = p.handL
            var hR = p.handR
            var aL = p.ankleL
            var aR = p.ankleR
            var kL = p.kneeL
            var kR = p.kneeR
            var eL = p.elbowL
            var eR = p.elbowR

            if let athlete = riggedAthlete {
                athlete.applyPose(p, isProne: cfg.pattern == .plank)
                athlete.surfaceMaterial.transparency = isBio ? 0.28 : 1.0
                athlete.surfaceMaterial.writesToDepthBuffer = !isBio
                athlete.jointsMaterial.transparency = isBio ? 0.35 : 1.0
                athlete.surfaceMaterial.setValue(NSNumber(value: contraction), forKey: "uContraction")
                athlete.surfaceMaterial.setValue(NSNumber(value: (showM || isAnatomy) ? 1.0 : 0.0), forKey: "uShowMuscles")
                athlete.surfaceMaterial.setValue(NSNumber(value: isAnatomy ? 1.0 : 0.0), forKey: "uAnatomyMode")

                if let lh = athlete.liveBoneWorldPosition("mixamorig:LeftHand"),
                   let rh = athlete.liveBoneWorldPosition("mixamorig:RightHand") {
                    hL = lh; hR = rh
                }
                if let la = athlete.liveBoneWorldPosition("mixamorig:LeftFoot"),
                   let ra = athlete.liveBoneWorldPosition("mixamorig:RightFoot") {
                    aL = la; aR = ra
                }
                if let lk = athlete.liveBoneWorldPosition("mixamorig:LeftLeg"),
                   let rk = athlete.liveBoneWorldPosition("mixamorig:RightLeg") {
                    kL = lk; kR = rk
                }
                if let le = athlete.liveBoneWorldPosition("mixamorig:LeftForeArm"),
                   let re = athlete.liveBoneWorldPosition("mixamorig:RightForeArm") {
                    eL = le; eR = re
                }
                bioRingsRoot.isHidden = !isBio
                if isBio && bioRings.count == 4 {
                    bioRings[0].simdPosition = eL
                    bioRings[1].simdPosition = eR
                    bioRings[2].simdPosition = kL
                    bioRings[3].simdPosition = kR
                }
            } else {
                let ls: Float = isBio ? 0.50 : 1.0
                skinMat.transparency = isAnatomy ? 0.24 : 1.0
                skinMat.writesToDepthBuffer = !isAnatomy
                shortsMat.transparency = isAnatomy ? 0.28 : 1.0
                shortsMat.writesToDepthBuffer = !isAnatomy
                bioRingsRoot.isHidden = !isBio

                func place(_ k: String, _ a: Vec3, _ b: Vec3, sx: Float, sz: Float, pad: Float = 0.03) {
                    if let n = bodyParts[k] { alignLathedNode(n, from: a, to: b, sx: sx, sz: sz, lengthPad: pad) }
                }
                place("pelvisWaist", p.pelvis, p.waist, sx: isBio ? 0.55 : 1.02, sz: isBio ? 0.55 : 0.84, pad: 0.04)
                place("waistChest", p.waist, p.chest, sx: isBio ? 0.58 : 1.08, sz: isBio ? 0.58 : 0.86, pad: 0.06)
                place("chestNeck", p.chest, p.neck, sx: ls, sz: ls, pad: 0.04)
                place("shoulders", p.shoulderL, p.shoulderR, sx: isBio ? 0.5 : 0.92, sz: isBio ? 0.5 : 0.95, pad: 0.04)
                place("hips", p.hipL, p.hipR, sx: isBio ? 0.5 : 1.05, sz: isBio ? 0.5 : 0.98, pad: 0.04)
                place("upperArmL", p.shoulderL, p.elbowL, sx: ls, sz: ls)
                place("forearmL", p.elbowL, p.wristL, sx: ls, sz: ls)
                place("upperArmR", p.shoulderR, p.elbowR, sx: ls, sz: ls)
                place("forearmR", p.elbowR, p.wristR, sx: ls, sz: ls)
                place("thighL", p.hipL, p.kneeL, sx: ls, sz: ls)
                place("shinL", p.kneeL, p.ankleL, sx: ls, sz: ls)
                place("thighR", p.hipR, p.kneeR, sx: ls, sz: ls)
                place("shinR", p.kneeR, p.ankleR, sx: ls, sz: ls)

                jointSpheres["shoulderL"]?.simdPosition = p.shoulderL
                jointSpheres["shoulderR"]?.simdPosition = p.shoulderR
                jointSpheres["elbowL"]?.simdPosition = p.elbowL
                jointSpheres["elbowR"]?.simdPosition = p.elbowR
                jointSpheres["kneeL"]?.simdPosition = p.kneeL
                jointSpheres["kneeR"]?.simdPosition = p.kneeR
                jointSpheres["hipL"]?.simdPosition = p.hipL
                jointSpheres["hipR"]?.simdPosition = p.hipR
                headNode?.simdPosition = p.head
                handLNode?.simdPosition = p.handL
                handRNode?.simdPosition = p.handR
                footLNode?.simdPosition = Vec3((p.ankleL.x + p.footL.x) * 0.5, p.footL.y, (p.ankleL.z + p.footL.z) * 0.5)
                footRNode?.simdPosition = Vec3((p.ankleR.x + p.footR.x) * 0.5, p.footR.y, (p.ankleR.z + p.footR.z) * 0.5)

                if isBio && bioRings.count == 4 {
                    bioRings[0].simdPosition = p.elbowL
                    bioRings[1].simdPosition = p.elbowR
                    bioRings[2].simdPosition = p.kneeL
                    bioRings[3].simdPosition = p.kneeR
                }

                muscleRoot.isHidden = !(showM || isAnatomy)
                if !muscleRoot.isHidden {
                    let r = CGFloat(Exercise3DKinematics.lerp(0.06, 1.00, contraction))
                    let g = CGFloat(Exercise3DKinematics.lerp(0.73, 0.23, contraction))
                    let b = CGFloat(Exercise3DKinematics.lerp(0.51, 0.36, contraction))
                    primaryMuscleMat.diffuse.contents = UIColor(red: r, green: g, blue: b, alpha: 1)
                    let emGain: CGFloat = isAnatomy ? 0.90 : 0.65
                    primaryMuscleMat.emission.contents = UIColor(red: r * emGain, green: g * emGain, blue: b * emGain, alpha: 1)

                    let swell: Float = 1.0 + contraction * 0.09
                    let pads = Exercise3DKinematics.musclePads(for: p, primary: primaryMuscles, secondary: secondaryMuscles)
                    for i in 0..<min(pads.count, muscleNodes.count) {
                        let spec = pads[i]
                        let (node, isCap, isPrimary, baseR) = muscleNodes[i]
                        let rad = baseR * (isPrimary ? swell : 1.0)
                        if isCap, let end = spec.end {
                            alignLathedNode(node, from: spec.start, to: end, sx: rad, sz: rad, lengthPad: 0.02)
                        } else {
                            node.isHidden = false
                            node.simdPosition = spec.start
                            node.simdScale = Vec3(rad, rad * 1.15, rad * 0.88)
                        }
                    }
                }
            }

            // Animate cable weight stacks
            for (stack, baseY) in weightStacks {
                stack.simdPosition.y = baseY + phase * 0.32
            }

            resetDynamicProps()
            switch cfg.prop {
            case .flatBenchBarbell, .smithInclineBench, .barbellFloor, .squatRackBarbell, .smithSquatRack, .hipThrustBench, .ezBarStanding:
                dynBarbellNode.isHidden = false
                let axis = Exercise3DKinematics.safeNorm(hL - hR, fallback: Vec3(1, 0, 0))
                let mid = (hL + hR) * 0.5
                alignCapsuleNode(dynBarbellAxis, from: mid - axis * 0.78, to: mid + axis * 0.78, radius: 0.019)
                dynPlateL.simdPosition = mid + axis * 0.56
                dynPlateR.simdPosition = mid - axis * 0.56
                let sc: Float = cfg.prop == .ezBarStanding ? 0.58 : 1.0
                dynPlateL.simdScale = Vec3(repeating: sc)
                dynPlateR.simdScale = Vec3(repeating: sc)
            case .flatBenchDumbbells, .floorMatDumbbells, .inclineBenchDumbbells, .uprightBenchDumbbells, .dumbbellsStanding, .inclineCurlBench, .bulgarianBench, .farmerDumbbells:
                dynDBLeft.isHidden = false; dynDBRight.isHidden = false
                dynDBLeft.simdPosition = hL
                dynDBRight.simdPosition = hR
            case .gobletDumbbell:
                dynDBLeft.isHidden = false
                dynDBLeft.simdPosition = (hL + hR) * 0.5
            case .benchOneDumbbell:
                dynDBRight.isHidden = false
                dynDBRight.simdPosition = hR
            case .cableCrossoverFly:
                alignCapsuleNode(dynCableA, from: Vec3(0.92, 1.24, -0.22), to: hL, radius: 0.009)
                alignCapsuleNode(dynCableB, from: Vec3(-0.92, 1.24, -0.22), to: hR, radius: 0.009)
            case .latPulldownRig:
                alignCapsuleNode(dynCableA, from: Vec3(0, 2.08, 0.50), to: (hL + hR) * 0.5, radius: 0.009)
                alignCapsuleNode(dynLeverA, from: hL + Vec3(0.14, 0, 0), to: hR + Vec3(-0.14, 0, 0), radius: 0.018)
            case .seatedCableRow:
                alignCapsuleNode(dynCableA, from: Vec3(0, 0.72, 0.90), to: (hL + hR) * 0.5, radius: 0.009)
            case .cableSideTower:
                alignCapsuleNode(dynCableA, from: Vec3(0.86, 1.18, 0.18), to: (hL + hR) * 0.5, radius: 0.009)
            case .cableHighRope, .cableTricepsHigh:
                alignCapsuleNode(dynCableA, from: Vec3(0, 1.72, 0.86), to: hL, radius: 0.008)
                alignCapsuleNode(dynCableB, from: Vec3(0, 1.72, 0.86), to: hR, radius: 0.008)
            case .cableCrunchStation:
                alignCapsuleNode(dynCableA, from: Vec3(0, 1.78, 0.78), to: hL, radius: 0.008)
                alignCapsuleNode(dynCableB, from: Vec3(0, 1.78, 0.78), to: hR, radius: 0.008)
            case .cableLowSingle:
                alignCapsuleNode(dynCableA, from: Vec3(-0.58, 0.32, 0.04), to: hL, radius: 0.009)
            case .resistanceBand:
                alignCapsuleNode(dynCableA, from: hL, to: hR, radius: 0.012)
            case .chestPressMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0.30, 1.38, -0.22), to: hL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.30, 1.38, -0.22), to: hR, radius: 0.022)
            case .pecDeckMachine, .reversePecDeckMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0, 1.48, -0.24), to: hL, radius: 0.018)
                alignCapsuleNode(dynLeverB, from: Vec3(0, 1.48, -0.24), to: hR, radius: 0.018)
            case .chestSupportedRowMachine:
                alignCapsuleNode(dynLeverA, from: Vec3(0.24, 0.68, 0.62), to: hL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.24, 0.68, 0.62), to: hR, radius: 0.022)
            case .preacherCurlMachine, .shoulderPressMachine:
                alignCapsuleNode(dynLeverA, from: hL + Vec3(0.08, 0, 0), to: hR + Vec3(-0.08, 0, 0), radius: 0.018)
            case .assistedPullupRig:
                dynPad.isHidden = false
                dynPad.simdPosition = Vec3(0, kL.y - 0.04, 0.04)
            case .legPress45Machine:
                dynSled.isHidden = false
                dynSled.simdPosition = (aL + aR) * 0.5 + Vec3(0, 0.10, 0.10)
            case .legExtensionMachine, .legCurlMachine:
                alignCapsuleNode(dynLeverA, from: kL, to: aL, radius: 0.018)
                alignCapsuleNode(dynRoller, from: aL + Vec3(0.08, 0, 0), to: aR + Vec3(-0.08, 0, 0), radius: 0.042)
            case .calfRaiseMachine:
                dynPad.isHidden = false
                dynPad.simdPosition = Vec3(0, p.shoulderL.y + 0.04, 0.02)
            case .elliptical:
                alignCapsuleNode(dynLeverA, from: Vec3(0.24, 0.22, 0.42), to: hL, radius: 0.022)
                alignCapsuleNode(dynLeverB, from: Vec3(-0.24, 0.22, 0.42), to: hR, radius: 0.022)
            default: break
            }
        }

        private func applyCamera() {
            lock.lock()
            let y = state.yaw
            let p = state.pitch
            let d = state.distance
            let tgt = state.target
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
            layerMode: ModelLayerMode,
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
            state.layerMode = layerMode
            state.isPlaying = isPlaying
            state.speed = speed
            state.autoRotate = autoRotate
            state.showMuscles = showMuscles
            state.manualPhase = manualPhase
            if let preset = cameraPreset, state.presetRequestID != presetTrigger {
                state.presetRequestID = presetTrigger
                state.targetYaw = preset.yaw
                state.targetPitch = preset.pitch
            }
            lock.unlock()
            if needsRebuild, scene != nil { configureForExercise(exercise) }
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let t = gesture.translation(in: view)
            lock.lock()
            if gesture.state == .began {
                panStartYaw = state.targetYaw
                panStartPitch = state.targetPitch
            }
            state.targetYaw = panStartYaw - Float(t.x) * 0.012
            state.targetPitch = max(-0.18, min(1.18, panStartPitch + Float(t.y) * 0.008))
            lock.unlock()
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            lock.lock()
            if gesture.state == .began { pinchStartDist = state.targetDistance }
            state.targetDistance = max(1.9, min(5.2, pinchStartDist / Float(max(0.4, gesture.scale))))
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
            if autoRot { state.targetYaw += Float(dt) * 0.52 }
            let damp = Float(min(1.0, dt * 10.0))
            state.yaw += (state.targetYaw - state.yaw) * damp
            state.pitch += (state.targetPitch - state.pitch) * damp
            state.distance += (state.targetDistance - state.distance) * damp
            lock.unlock()

            applyCamera()

            let sample: TempoSample3D
            if let m = manual {
                sample = TempoSample3D(
                    phase: m,
                    phaseID: m > 0.85 ? .topPause : (m < 0.15 ? .bottomPause : .concentric),
                    labelTR: "Manuel Kare · %\(Int(round(m * 100)))",
                    cueTR: "360° döndürerek eklem açılarını incele",
                    accentRGB: SIMD3(0.22, 0.74, 0.97)
                )
            } else {
                if playing { elapsedTempo += dt * speed }
                sample = Exercise3DKinematics.sampleTempo(elapsed: elapsedTempo, timeline: tl)
            }

            guard let cfg = config else { return }
            let poseSample = Exercise3DKinematics.samplePose(pattern: cfg.pattern, rawPhase: sample.phase)
            updatePoseFrame(phase: sample.phase, contraction: poseSample.contraction)

            if sample.phaseID != lastSentPhaseID || time - lastTelemetryTime > 0.10 {
                lastSentPhaseID = sample.phaseID
                lastTelemetryTime = time
                let angles = Exercise3DKinematics.computeJointAngles(for: poseSample.pose)
                let phaseValue = sample.phase
                DispatchQueue.main.async { [weak self] in
                    self?.onTelemetry(sample, angles, phaseValue)
                }
            }
        }
    }
}

// MARK: - Full Interactive SwiftUI Card

struct Exercise3DModelCard: View {
    let exercise: Exercise
    var height: CGFloat = 310
    var showFullscreenButton: Bool = true

    @State private var layerMode: ModelLayerMode = .athletic
    @State private var isPlaying = true
    @State private var speedIndex = 1
    @State private var autoRotate = false
    @State private var showMuscles = true
    @State private var manualPhase: Float? = nil
    @State private var scrubberValue: Double = 0
    @State private var selectedPreset: CameraPreset3D? = .threeQuarter
    @State private var presetTrigger = 0
    @State private var showFullscreen = false
    @State private var angles = JointAngles3D(elbowDeg: 90, kneeDeg: 170, hipDeg: 170, torsoLeanDeg: 5)
    @State private var telemetry = TempoSample3D(
        phase: 0.5,
        phaseID: .concentric,
        labelTR: "Konsantrik · Güçlü İt / Çek",
        cueTR: "Nefes ver · Hedef kası aktif et",
        accentRGB: SIMD3(0.18, 0.85, 0.59)
    )

    private let speeds: [Double] = [0.5, 1.0, 1.5]
    private var phaseColor: Color {
        Color(red: Double(telemetry.accentRGB.x), green: Double(telemetry.accentRGB.y), blue: Double(telemetry.accentRGB.z))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Label("3D Stüdyo", systemImage: "cube.transparent.fill")
                    .font(.caption.bold())
                    .foregroundStyle(Color(red: 0.18, green: 0.85, blue: 0.59))
                Text("Tempo \(exercise.tempo)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showMuscles.toggle()
                } label: {
                    Text("Kas")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(showMuscles ? Color(red: 0.18, green: 0.85, blue: 0.59).opacity(0.20) : Color.white.opacity(0.08))
                        .foregroundStyle(showMuscles ? Color(red: 0.18, green: 0.85, blue: 0.59) : .secondary)
                        .clipShape(Capsule())
                }
                if showFullscreenButton {
                    Button {
                        showFullscreen = true
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption2.bold())
                            .padding(6)
                            .background(Color.white.opacity(0.09))
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 0.04, green: 0.055, blue: 0.095))

            // Layer Mode Segmented Switcher
            HStack(spacing: 6) {
                ForEach(ModelLayerMode.allCases) { m in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { layerMode = m }
                    } label: {
                        Text(m.rawValue)
                            .font(.caption2.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                layerMode == m
                                    ? Color(red: 0.18, green: 0.85, blue: 0.59).opacity(0.20)
                                    : Color.clear
                            )
                            .foregroundStyle(layerMode == m ? Color(red: 0.18, green: 0.85, blue: 0.59) : .secondary)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
            }
            .padding(5)
            .background(Color(red: 0.035, green: 0.045, blue: 0.08))

            // 3D SceneKit Viewport
            ZStack(alignment: .topLeading) {
                Exercise3DSceneKitView(
                    exercise: exercise,
                    layerMode: layerMode,
                    isPlaying: isPlaying,
                    speed: speeds[speedIndex],
                    autoRotate: autoRotate,
                    showMuscles: showMuscles,
                    manualPhase: manualPhase,
                    cameraPreset: selectedPreset,
                    presetTrigger: presetTrigger
                ) { sample, nextAngles, phase in
                    telemetry = sample
                    angles = nextAngles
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

                // Bottom-left Live Biomechanical Angle HUD
                VStack {
                    Spacer()
                    HStack {
                        HStack(spacing: 6) {
                            Text("Dirsek \(angles.elbowDeg)°").foregroundStyle(.cyan)
                            Text("·").foregroundStyle(.white.opacity(0.25))
                            Text("Diz \(angles.kneeDeg)°").foregroundStyle(Color(red: 0.18, green: 0.85, blue: 0.59))
                            Text("·").foregroundStyle(.white.opacity(0.25))
                            Text("Gövde \(angles.torsoLeanDeg)°").foregroundStyle(.orange)
                        }
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        Spacer()
                    }
                }
                .padding(9)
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
                            .padding(.vertical, 5)
                            .background(selectedPreset == preset && !autoRotate ? Color(red: 0.18, green: 0.85, blue: 0.59).opacity(0.20) : Color.white.opacity(0.07))
                            .foregroundStyle(selectedPreset == preset && !autoRotate ? Color(red: 0.18, green: 0.85, blue: 0.59) : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
                Button {
                    autoRotate.toggle()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption2.bold())
                        .padding(6)
                        .background(autoRotate ? Color(red: 0.18, green: 0.85, blue: 0.59).opacity(0.20) : Color.white.opacity(0.07))
                        .foregroundStyle(autoRotate ? Color(red: 0.18, green: 0.85, blue: 0.59) : .secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                Spacer()
                Button {
                    speedIndex = (speedIndex + 1) % speeds.count
                } label: {
                    Text(String(format: "%.1f×", speeds[speedIndex]))
                        .font(.caption2.monospacedDigit().bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                Button {
                    manualPhase = nil
                    isPlaying.toggle()
                } label: {
                    Image(systemName: (isPlaying && manualPhase == nil) ? "pause.fill" : "play.fill")
                        .font(.caption.bold())
                        .frame(width: 30, height: 28)
                        .background(Color(red: 0.18, green: 0.85, blue: 0.59).opacity(0.22))
                        .foregroundStyle(Color(red: 0.18, green: 0.85, blue: 0.59))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(red: 0.04, green: 0.055, blue: 0.095))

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
                .tint(Color(red: 0.18, green: 0.85, blue: 0.59))
                Text("%\(Int(round(scrubberValue)))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 36, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .background(Color(red: 0.04, green: 0.055, blue: 0.095))

            // Muscle legend pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(exercise.primaryMuscles, id: \.self) { m in
                        Text("● \(MuscleCatalog.labelsTR[m] ?? m)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color(red: 0.18, green: 0.85, blue: 0.59))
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
            .background(Color(red: 0.03, green: 0.04, blue: 0.075))
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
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
                    Exercise3DModelCard(exercise: exercise, height: 430, showFullscreenButton: false)

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Kurulum & Nefes İpuçları", systemImage: "gearshape.2.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color(red: 0.18, green: 0.85, blue: 0.59))
                        Label(exercise.breathing, systemImage: "wind")
                            .font(.subheadline)
                            .foregroundStyle(.cyan)
                        Text("Koltuk / Yükseklik: \(exercise.machineSetup.seatHeight)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Tutuş & Duruş: \(exercise.machineSetup.gripAndStance)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.055, green: 0.07, blue: 0.11))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
                .padding()
            }
            .background(Color(red: 0.02, green: 0.028, blue: 0.048).ignoresSafeArea())
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
