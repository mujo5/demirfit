import Foundation
import SceneKit
import UIKit
import simd

struct RiggedAthlete {
    let armature: SCNNode
    let rootBone: SCNNode
    let bonesByName: [String: SCNNode]
    let boneParentMap: [String: String]
    let restQuats: [String: simd_quatf]
    let surfaceNode: SCNNode
    let jointsNode: SCNNode
    let surfaceMaterial: SCNMaterial
    let jointsMaterial: SCNMaterial

    // Retained skinning buffers for instant exercise muscle-mask rebuilds
    let surfacePositions: [SIMD3<Float>]
    let surfacePosSource: SCNGeometrySource
    let surfaceNormSource: SCNGeometrySource
    let surfaceElement: SCNGeometryElement
    let surfaceBones: [SCNNode]
    let surfaceInvBind: [NSValue]
    let surfaceWeightsSrc: SCNGeometrySource
    let surfaceIndicesSrc: SCNGeometrySource

    func applyMuscleMask(primary: [String], secondary: [String]) {
        let count = surfacePositions.count
        var colorData = Data(capacity: count * 16)
        colorData.withUnsafeMutableBytes { _ in }
        var floats = [Float](repeating: 0, count: count * 4)
        for i in 0..<count {
            let p = surfacePositions[i]
            let (pm, sm) = GLBSkinnedLoader.computeVertexMuscleMask(x: p.x, y: p.y, z: p.z, primary: primary, secondary: secondary)
            floats[i * 4] = pm
            floats[i * 4 + 1] = sm
            floats[i * 4 + 2] = 0
            floats[i * 4 + 3] = 1
        }
        colorData = floats.withUnsafeBytes { Data($0) }
        let colorSrc = SCNGeometrySource(
            data: colorData,
            semantic: .color,
            vectorCount: count,
            usesFloatComponents: true,
            componentsPerVector: 4,
            bytesPerComponent: 4,
            dataOffset: 0,
            dataStride: 16
        )
        let newGeo = SCNGeometry(sources: [surfacePosSource, surfaceNormSource, colorSrc], elements: [surfaceElement])
        newGeo.materials = [surfaceMaterial]
        surfaceNode.geometry = newGeo
        let skinner = SCNSkinner(
            baseGeometry: newGeo,
            bones: surfaceBones,
            boneInverseBindTransforms: surfaceInvBind,
            boneWeights: surfaceWeightsSrc,
            boneIndices: surfaceIndicesSrc
        )
        skinner.skeleton = rootBone
        surfaceNode.skinner = skinner
    }

    func applyPose(_ pose: Pose3D, scale: Float = 0.0092, isProne: Bool = false) {
        // 1) Reset bones to rest pose & curl athletic grip fingers
        for (name, bone) in bonesByName {
            if let rq = restQuats[name] {
                bone.simdOrientation = rq
            }
            if name.contains("HandIndex") || name.contains("HandMiddle") || name.contains("HandRing") || name.contains("HandPinky") {
                let sign: Float = name.contains("Left") ? -1.0 : 1.0
                bone.simdOrientation = bone.simdOrientation * simd_quatf(angle: sign * 0.42, axis: SIMD3(0, 0, 1))
            } else if name.contains("HandThumb") {
                let sign: Float = name.contains("Left") ? -1.0 : 1.0
                bone.simdOrientation = bone.simdOrientation * simd_quatf(angle: sign * 0.22, axis: SIMD3(0, 1, 0))
            }
        }

        guard let hips = bonesByName["mixamorig:Hips"] else { return }

        // 2) Position Hips in armature local space (cm)
        hips.simdPosition = pose.pelvis / scale

        // 3) Right-handed torso orthonormal basis [left, up, fwd]
        // cross(left, up) => standing: +Z forward, supine bench: +Y upward above bench!
        let upV = Exercise3DKinematics.safeNorm(pose.chest - pose.pelvis, fallback: SIMD3(0, 1, 0))
        let leftRaw = pose.shoulderL - pose.shoulderR
        let leftV = simd_length(leftRaw) > 0.001 ? simd_normalize(leftRaw) : SIMD3<Float>(1, 0, 0)
        var fwdV = simd_cross(leftV, upV)
        fwdV = simd_length(fwdV) > 0.001 ? simd_normalize(fwdV) : SIMD3<Float>(0, 0, 1)
        if isProne && fwdV.y > 0 { fwdV = -fwdV }
        let orthLeft = simd_normalize(simd_cross(upV, fwdV))

        let rotMat = simd_float3x3(columns: (orthLeft, upV, fwdV))
        hips.simdOrientation = simd_quatf(rotMat)

        // Explicit world transform helper (avoids SceneKit lazy world-matrix lag inside render loop!)
        let armWorld = armature.simdTransform
        func worldMatrix(of name: String) -> simd_float4x4 {
            var chain: [SCNNode] = []
            var curName: String? = name
            while let cn = curName, let node = bonesByName[cn] {
                chain.append(node)
                curName = boneParentMap[cn]
            }
            var m = armWorld
            for node in chain.reversed() {
                m = simd_mul(m, node.simdTransform)
            }
            return m
        }

        func worldPos(of name: String) -> SIMD3<Float> {
            let m = worldMatrix(of: name)
            return SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        }

        func worldQuat(of name: String) -> simd_quatf {
            let m = worldMatrix(of: name)
            let c0 = simd_normalize(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z))
            let c1 = simd_normalize(SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z))
            let c2 = simd_normalize(SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))
            return simd_quatf(simd_float3x3(columns: (c0, c1, c2)))
        }

        func aim(_ boneName: String, child childName: String, target: SIMD3<Float>) {
            guard let bone = bonesByName[boneName], bonesByName[childName] != nil else { return }
            let curW = worldPos(of: boneName)
            let childW = worldPos(of: childName)
            let curD = childW - curW
            let tgtD = target - curW
            guard simd_length(curD) > 0.0008, simd_length(tgtD) > 0.0008 else { return }
            let cN = simd_normalize(curD)
            let tN = simd_normalize(tgtD)
            let dot = max(-1.0 as Float, min(1.0 as Float, simd_dot(cN, tN)))
            if dot > 0.9998 { return }

            let deltaQ: simd_quatf
            if dot < -0.9998 {
                deltaQ = simd_quatf(angle: .pi, axis: SIMD3(1, 0, 0))
            } else {
                let axis = simd_normalize(simd_cross(cN, tN))
                deltaQ = simd_quatf(angle: acos(dot), axis: axis)
            }

            let curWQ = worldQuat(of: boneName)
            let desiredWQ = simd_mul(deltaQ, curWQ)
            if let parentName = boneParentMap[boneName] {
                let pWQ = worldQuat(of: parentName)
                bone.simdOrientation = simd_normalize(simd_mul(pWQ.inverse, desiredWQ))
            } else {
                let armQ = simd_quatf(simd_float3x3(columns: (
                    simd_normalize(SIMD3(armWorld.columns.0.x, armWorld.columns.0.y, armWorld.columns.0.z)),
                    simd_normalize(SIMD3(armWorld.columns.1.x, armWorld.columns.1.y, armWorld.columns.1.z)),
                    simd_normalize(SIMD3(armWorld.columns.2.x, armWorld.columns.2.y, armWorld.columns.2.z))
                )))
                bone.simdOrientation = simd_normalize(simd_mul(armQ.inverse, desiredWQ))
            }
        }

        // 4) Top-down limb swing-aim retargeting
        aim("mixamorig:Neck", child: "mixamorig:Head", target: pose.head)
        aim("mixamorig:LeftArm", child: "mixamorig:LeftForeArm", target: pose.elbowL)
        aim("mixamorig:LeftForeArm", child: "mixamorig:LeftHand", target: pose.handL)
        aim("mixamorig:RightArm", child: "mixamorig:RightForeArm", target: pose.elbowR)
        aim("mixamorig:RightForeArm", child: "mixamorig:RightHand", target: pose.handR)
        aim("mixamorig:LeftUpLeg", child: "mixamorig:LeftLeg", target: pose.kneeL)
        aim("mixamorig:LeftLeg", child: "mixamorig:LeftFoot", target: pose.ankleL)
        aim("mixamorig:LeftFoot", child: "mixamorig:LeftToeBase", target: pose.footL)
        aim("mixamorig:RightUpLeg", child: "mixamorig:RightLeg", target: pose.kneeR)
        aim("mixamorig:RightLeg", child: "mixamorig:RightFoot", target: pose.ankleR)
        aim("mixamorig:RightFoot", child: "mixamorig:RightToeBase", target: pose.footR)
    }

    func liveBoneWorldPosition(_ name: String) -> SIMD3<Float>? {
        guard bonesByName[name] != nil else { return nil }
        var chain: [SCNNode] = []
        var curName: String? = name
        while let cn = curName, let node = bonesByName[cn] {
            chain.append(node)
            curName = boneParentMap[cn]
        }
        var m = armature.simdTransform
        for node in chain.reversed() {
            m = simd_mul(m, node.simdTransform)
        }
        return SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
    }
}

enum GLBSkinnedLoader {
    // MARK: - GLTF JSON Models
    private struct GLTFDoc: Decodable {
        let nodes: [GLTFNode]
        let meshes: [GLTFMesh]
        let skins: [GLTFSkin]
        let accessors: [GLTFAccessor]
        let bufferViews: [GLTFBufferView]
    }
    private struct GLTFNode: Decodable {
        let name: String?
        let children: [Int]?
        let translation: [Float]?
        let rotation: [Float]?
        let scale: [Float]?
        let mesh: Int?
        let skin: Int?
    }
    private struct GLTFMesh: Decodable {
        let name: String?
        let primitives: [GLTFPrimitive]
    }
    private struct GLTFPrimitive: Decodable {
        let attributes: [String: Int]
        let indices: Int
    }
    private struct GLTFSkin: Decodable {
        let joints: [Int]
        let inverseBindMatrices: Int
    }
    private struct GLTFAccessor: Decodable {
        let bufferView: Int
        let byteOffset: Int?
        let componentType: Int
        let count: Int
        let type: String
    }
    private struct GLTFBufferView: Decodable {
        let byteOffset: Int?
        let byteLength: Int
    }

    // MARK: - Procedural Studio IBL Environment
    static func makeStudioIBLImage(width: Int = 256, height: Int = 128) -> UIImage {
        let size = CGSize(width: width, height: height)
        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)
        guard let ctx = UIGraphicsGetCurrentContext() else { return UIImage() }

        let colors = [
            UIColor(red: 0.72, green: 0.80, blue: 0.92, alpha: 1).cgColor,
            UIColor(red: 0.16, green: 0.22, blue: 0.34, alpha: 1).cgColor,
            UIColor(red: 0.05, green: 0.08, blue: 0.13, alpha: 1).cgColor,
            UIColor(red: 0.04, green: 0.06, blue: 0.10, alpha: 1).cgColor,
        ] as CFArray
        let locs: [CGFloat] = [0.0, 0.36, 0.62, 1.0]
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
        // Softbox overhead highlight
        let w = CGFloat(width)
        let h = CGFloat(height)
        ctx.setFillColor(UIColor(red: 1.0, green: 0.98, blue: 0.94, alpha: 0.85).cgColor)
        ctx.fillEllipse(in: CGRect(x: w * 0.22, y: h * 0.06, width: w * 0.28, height: h * 0.18))
        // Emerald studio rim panel
        ctx.setFillColor(UIColor(red: 0.18, green: 0.85, blue: 0.59, alpha: 0.52).cgColor)
        ctx.fillEllipse(in: CGRect(x: w * 0.68, y: h * 0.24, width: w * 0.22, height: h * 0.24))

        let img = UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
        UIGraphicsEndImageContext()
        return img
    }

    // MARK: - 17-Muscle Vertex Classifier (Mirrors Web Exercise3DEngine)
    private static func smoothBox(_ val: Float, _ minV: Float, _ maxV: Float, _ feather: Float) -> Float {
        if val <= minV - feather || val >= maxV + feather { return 0 }
        var w: Float = 1
        if val < minV { w = min(w, (val - (minV - feather)) / feather) }
        if val > maxV { w = min(w, (maxV + feather - val) / feather) }
        return w * w * (3 - 2 * w)
    }

    private static func muscleWeight(_ muscle: String, _ x: Float, _ y: Float, _ z: Float) -> Float {
        let ax = abs(x)
        switch muscle {
        case "chest": return smoothBox(y, 1.26, 1.44, 0.045) * smoothBox(ax, 0.01, 0.20, 0.04) * smoothBox(z, 0.03, 0.22, 0.035)
        case "upper_chest": return smoothBox(y, 1.38, 1.50, 0.04) * smoothBox(ax, 0.01, 0.19, 0.04) * smoothBox(z, 0.02, 0.22, 0.035)
        case "abs": return smoothBox(y, 1.03, 1.29, 0.045) * smoothBox(ax, 0, 0.11, 0.035) * smoothBox(z, 0.05, 0.22, 0.035)
        case "obliques": return smoothBox(y, 1.04, 1.28, 0.045) * smoothBox(ax, 0.09, 0.20, 0.035) * smoothBox(z, -0.04, 0.14, 0.035)
        case "lats": return smoothBox(y, 1.14, 1.40, 0.05) * smoothBox(ax, 0.09, 0.22, 0.04) * smoothBox(z, -0.18, 0.01, 0.035)
        case "upper_back": return smoothBox(y, 1.32, 1.55, 0.045) * smoothBox(ax, 0, 0.21, 0.04) * smoothBox(z, -0.20, -0.02, 0.035)
        case "lower_back": return smoothBox(y, 1.02, 1.22, 0.045) * smoothBox(ax, 0, 0.14, 0.035) * smoothBox(z, -0.18, -0.03, 0.035)
        case "front_delts": return smoothBox(ax, 0.16, 0.30, 0.04) * smoothBox(y, 1.36, 1.54, 0.04) * smoothBox(z, 0.01, 0.18, 0.035)
        case "side_delts": return smoothBox(ax, 0.18, 0.31, 0.04) * smoothBox(y, 1.38, 1.55, 0.04) * smoothBox(z, -0.06, 0.06, 0.035)
        case "rear_delts": return smoothBox(ax, 0.16, 0.30, 0.04) * smoothBox(y, 1.36, 1.54, 0.04) * smoothBox(z, -0.16, -0.02, 0.035)
        case "biceps": return smoothBox(ax, 0.27, 0.50, 0.045) * smoothBox(y, 1.35, 1.54, 0.04) * smoothBox(z, -0.01, 0.14, 0.035)
        case "triceps": return smoothBox(ax, 0.27, 0.50, 0.045) * smoothBox(y, 1.34, 1.52, 0.04) * smoothBox(z, -0.16, -0.01, 0.035)
        case "forearms": return smoothBox(ax, 0.49, 0.76, 0.045) * smoothBox(y, 1.34, 1.54, 0.045)
        case "glutes": return smoothBox(y, 0.88, 1.06, 0.045) * smoothBox(ax, 0, 0.22, 0.04) * smoothBox(z, -0.20, -0.02, 0.035)
        case "quads": return smoothBox(y, 0.54, 0.94, 0.05) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.01, 0.20, 0.04)
        case "hamstrings": return smoothBox(y, 0.54, 0.92, 0.05) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.20, -0.01, 0.04)
        case "calves": return smoothBox(y, 0.16, 0.49, 0.045) * smoothBox(ax, 0.01, 0.22, 0.04) * smoothBox(z, -0.18, 0.01, 0.035)
        default: return 0
        }
    }

    static func computeVertexMuscleMask(x: Float, y: Float, z: Float, primary: [String], secondary: [String]) -> (Float, Float) {
        var pMax: Float = 0
        for m in primary {
            let w = muscleWeight(m, x, y, z)
            if w > pMax { pMax = w }
        }
        var sMax: Float = 0
        for m in secondary {
            let w = muscleWeight(m, x, y, z)
            if w > sMax { sMax = w }
        }
        return (pMax, sMax)
    }

    // MARK: - GLB Parser
    static func loadRiggedAthlete() -> RiggedAthlete? {
        guard let url = Bundle.main.url(forResource: "athlete_rigged", withExtension: "glb"),
              let raw = try? Data(contentsOf: url),
              raw.count >= 28 else { return nil }

        let magic = raw.withUnsafeBytes { $0.load(fromByteOffset: 0, as: UInt32.self).littleEndian }
        guard magic == 0x46546C67 else { return nil }
        let jsonLen = Int(raw.withUnsafeBytes { $0.load(fromByteOffset: 12, as: UInt32.self).littleEndian })
        let jsonData = raw.subdata(in: 20..<(20 + jsonLen))
        let binOff = 20 + jsonLen + 8
        guard binOff < raw.count else { return nil }
        let binData = raw.subdata(in: binOff..<raw.count)

        guard let doc = try? JSONDecoder().decode(GLTFDoc.self, from: jsonData),
              let skin = doc.skins.first else { return nil }

        func slice(_ accessorIndex: Int) -> Data {
            let acc = doc.accessors[accessorIndex]
            let bv = doc.bufferViews[acc.bufferView]
            let start = (bv.byteOffset ?? 0) + (acc.byteOffset ?? 0)
            let compBytes: Int
            switch acc.componentType {
            case 5120, 5121: compBytes = 1
            case 5122, 5123: compBytes = 2
            default: compBytes = 4
            }
            let comps: Int
            switch acc.type {
            case "VEC2": comps = 2
            case "VEC3": comps = 3
            case "VEC4": comps = 4
            case "MAT4": comps = 16
            default: comps = 1
            }
            let length = acc.count * comps * compBytes
            return binData.subdata(in: start..<(start + length))
        }

        // Build all nodes
        var scNodes: [SCNNode] = []
        var bonesByName: [String: SCNNode] = [:]
        var boneParentMap: [String: String] = [:]
        var restQuats: [String: simd_quatf] = [:]

        for gNode in doc.nodes {
            let n = SCNNode()
            n.name = gNode.name
            if let t = gNode.translation, t.count == 3 {
                n.simdPosition = SIMD3(t[0], t[1], t[2])
            }
            if let r = gNode.rotation, r.count == 4 {
                n.simdOrientation = simd_normalize(simd_quatf(ix: r[0], iy: r[1], iz: r[2], r: r[3]))
            }
            if let s = gNode.scale, s.count == 3 {
                n.simdScale = SIMD3(s[0], s[1], s[2])
            }
            scNodes.append(n)
            if let nm = gNode.name {
                bonesByName[nm] = n
                restQuats[nm] = n.simdOrientation
            }
        }

        for (pIdx, gNode) in doc.nodes.enumerated() {
            let pName = gNode.name
            for cIdx in gNode.children ?? [] {
                scNodes[pIdx].addChildNode(scNodes[cIdx])
                if let cn = doc.nodes[cIdx].name, let pn = pName, pn.hasPrefix("mixamorig:") {
                    boneParentMap[cn] = pn
                }
            }
        }

        guard let armature = bonesByName["Armature"],
              let rootBone = bonesByName["mixamorig:Hips"] else { return nil }
        armature.simdScale = SIMD3(repeating: 0.0092)

        let skinBones = skin.joints.map { scNodes[$0] }
        let ibmRaw = slice(skin.inverseBindMatrices)
        var invBindTransforms: [NSValue] = []
        invBindTransforms.reserveCapacity(skinBones.count)
        ibmRaw.withUnsafeBytes { ptr in
            for i in 0..<skinBones.count {
                let off = i * 64
                var cols = [SIMD4<Float>]()
                for c in 0..<4 {
                    let b = off + c * 16
                    cols.append(SIMD4(
                        ptr.load(fromByteOffset: b + 0, as: Float.self),
                        ptr.load(fromByteOffset: b + 4, as: Float.self),
                        ptr.load(fromByteOffset: b + 8, as: Float.self),
                        ptr.load(fromByteOffset: b + 12, as: Float.self)
                    ))
                }
                let m = simd_float4x4(columns: (cols[0], cols[1], cols[2], cols[3]))
                invBindTransforms.append(NSValue(scnMatrix4: SCNMatrix4(m)))
            }
        }

        func buildSkinnedData(meshIdx: Int) -> (SCNGeometry, [SIMD3<Float>], SCNGeometrySource, SCNGeometrySource, SCNGeometryElement, SCNGeometrySource, SCNGeometrySource)? {
            guard let prim = doc.meshes[meshIdx].primitives.first,
                  let posIdx = prim.attributes["POSITION"],
                  let normIdx = prim.attributes["NORMAL"],
                  let jntIdx = prim.attributes["JOINTS_0"],
                  let wgtIdx = prim.attributes["WEIGHTS_0"] else { return nil }

            let vCount = doc.accessors[posIdx].count
            let idxCount = doc.accessors[prim.indices].count
            let posData = slice(posIdx)
            let normData = slice(normIdx)
            let jntData = slice(jntIdx)
            let wgtData = slice(wgtIdx)
            let idxData = slice(prim.indices)

            var posArray = [SIMD3<Float>]()
            posArray.reserveCapacity(vCount)
            posData.withUnsafeBytes { ptr in
                for i in 0..<vCount {
                    let b = i * 12
                    posArray.append(SIMD3(
                        ptr.load(fromByteOffset: b, as: Float.self),
                        ptr.load(fromByteOffset: b + 4, as: Float.self),
                        ptr.load(fromByteOffset: b + 8, as: Float.self)
                    ))
                }
            }

            let posSrc = SCNGeometrySource(data: posData, semantic: .vertex, vectorCount: vCount, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            let normSrc = SCNGeometrySource(data: normData, semantic: .normal, vectorCount: vCount, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            let wgtSrc = SCNGeometrySource(data: wgtData, semantic: .boneWeights, vectorCount: vCount, usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16)
            let jntSrc = SCNGeometrySource(data: jntData, semantic: .boneIndices, vectorCount: vCount, usesFloatComponents: false, componentsPerVector: 4, bytesPerComponent: 2, dataOffset: 0, dataStride: 8)
            let elem = SCNGeometryElement(data: idxData, primitiveType: .triangles, primitiveCount: idxCount / 3, bytesPerIndex: 2)
            let geo = SCNGeometry(sources: [posSrc, normSrc], elements: [elem])
            return (geo, posArray, posSrc, normSrc, elem, wgtSrc, jntSrc)
        }

        guard let jointsNode = bonesByName["Beta_Joints"],
              let surfaceNode = bonesByName["Beta_Surface"],
              let jointsData = buildSkinnedData(meshIdx: 0),
              let surfaceData = buildSkinnedData(meshIdx: 1) else { return nil }

        // Materials: Metal .surface Shader Modifier drives real-time muscle heat-map at zero CPU cost!
        let jointsMat = SCNMaterial()
        jointsMat.lightingModel = .physicallyBased
        jointsMat.diffuse.contents = UIColor(red: 0.12, green: 0.16, blue: 0.23, alpha: 1)
        jointsMat.metalness.contents = 0.72
        jointsMat.roughness.contents = 0.28
        jointsMat.emission.contents = UIColor(red: 0.02, green: 0.25, blue: 0.18, alpha: 1)
        jointsData.0.materials = [jointsMat]
        jointsNode.geometry = jointsData.0
        jointsNode.castsShadow = true
        let jSkinner = SCNSkinner(baseGeometry: jointsData.0, bones: skinBones, boneInverseBindTransforms: invBindTransforms, boneWeights: jointsData.5, boneIndices: jointsData.6)
        jSkinner.skeleton = rootBone
        jointsNode.skinner = jSkinner

        let surfaceMat = SCNMaterial()
        surfaceMat.lightingModel = .physicallyBased
        surfaceMat.diffuse.contents = UIColor.white
        surfaceMat.metalness.contents = 0.26
        surfaceMat.roughness.contents = 0.36
        surfaceMat.setValue(NSNumber(value: 0.5), forKey: "uContraction")
        surfaceMat.setValue(NSNumber(value: 1.0), forKey: "uShowMuscles")
        surfaceMat.setValue(NSNumber(value: 0.0), forKey: "uAnatomyMode")
        surfaceMat.shaderModifiers = [
            .surface: """
            #pragma arguments
            float uContraction;
            float uShowMuscles;
            float uAnatomyMode;
            #pragma body
            float pMask = _surface.diffuse.r * uShowMuscles;
            float sMask = _surface.diffuse.g * uShowMuscles;
            float3 baseCol = mix(float3(0.56, 0.62, 0.72), float3(0.11, 0.14, 0.20), uAnatomyMode);
            float3 primCol = mix(float3(0.06, 0.78, 0.52), float3(1.00, 0.18, 0.34), clamp(uContraction, 0.0, 1.0));
            float3 secCol = float3(0.96, 0.62, 0.04);
            float sBlend = sMask * mix(0.70, 0.94, uAnatomyMode);
            float pBlend = pMask * mix(0.88, 0.98, uAnatomyMode);
            float3 col = mix(baseCol, secCol, sBlend);
            col = mix(col, primCol, pBlend);
            _surface.diffuse.rgb = col;
            _surface.emission.rgb = primCol * pMask * (0.28 + 0.58 * uContraction) + secCol * sMask * 0.22;
            """
        ]

        surfaceNode.castsShadow = true
        let athlete = RiggedAthlete(
            armature: armature,
            rootBone: rootBone,
            bonesByName: bonesByName,
            boneParentMap: boneParentMap,
            restQuats: restQuats,
            surfaceNode: surfaceNode,
            jointsNode: jointsNode,
            surfaceMaterial: surfaceMat,
            jointsMaterial: jointsMat,
            surfacePositions: surfaceData.1,
            surfacePosSource: surfaceData.2,
            surfaceNormSource: surfaceData.3,
            surfaceElement: surfaceData.4,
            surfaceBones: skinBones,
            surfaceInvBind: invBindTransforms,
            surfaceWeightsSrc: surfaceData.5,
            surfaceIndicesSrc: surfaceData.6
        )
        athlete.applyMuscleMask(primary: [], secondary: [])
        return athlete
    }
}
