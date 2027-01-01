import CoreVideo
import SwiftUI
import Vision

// Coordinates are normalized to the oriented camera frame, with the origin at top left.
struct AnatomyPose {
    var imageSize: CGSize
    var body: [String: CGPoint] = [:]
    var hands: [[String: CGPoint]] = []

    var hasLandmarks: Bool { !body.isEmpty || !hands.isEmpty }

    static func detect(in buffer: CVPixelBuffer) -> AnatomyPose {
        let bodyRequest = VNDetectHumanBodyPoseRequest()
        let handRequest = VNDetectHumanHandPoseRequest()
        handRequest.maximumHandCount = 2
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up, options: [:])
        do {
            try handler.perform([bodyRequest, handRequest])
        } catch {
            return AnatomyPose(imageSize: .zero)
        }
        let size = CGSize(width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer))
        var pose = AnatomyPose(imageSize: size)
        func point(_ p: VNRecognizedPoint) -> CGPoint {
            CGPoint(x: p.location.x, y: 1 - p.location.y)
        }
        let bodyNames: [(String, VNHumanBodyPoseObservation.JointName)] = [
            ("nose", .nose), ("neck", .neck), ("root", .root),
            ("ls", .leftShoulder), ("rs", .rightShoulder),
            ("le", .leftElbow), ("re", .rightElbow),
            ("lw", .leftWrist), ("rw", .rightWrist),
            ("lh", .leftHip), ("rh", .rightHip),
            ("lk", .leftKnee), ("rk", .rightKnee),
            ("la", .leftAnkle), ("ra", .rightAnkle)
        ]
        if let observation = bodyRequest.results?.first,
           let points = try? observation.recognizedPoints(.all) {
            for (name, joint) in bodyNames {
                if let p = points[joint], p.confidence > 0.35 { pose.body[name] = point(p) }
            }
        }
        let handNames: [(String, VNHumanHandPoseObservation.JointName)] = [
            ("w", .wrist),
            ("t1", .thumbCMC), ("t2", .thumbMP), ("t3", .thumbIP), ("t4", .thumbTip),
            ("i1", .indexMCP), ("i2", .indexPIP), ("i3", .indexDIP), ("i4", .indexTip),
            ("m1", .middleMCP), ("m2", .middlePIP), ("m3", .middleDIP), ("m4", .middleTip),
            ("r1", .ringMCP), ("r2", .ringPIP), ("r3", .ringDIP), ("r4", .ringTip),
            ("l1", .littleMCP), ("l2", .littlePIP), ("l3", .littleDIP), ("l4", .littleTip)
        ]
        for observation in handRequest.results ?? [] {
            guard let points = try? observation.recognizedPoints(.all) else { continue }
            var hand: [String: CGPoint] = [:]
            for (name, joint) in handNames {
                if let p = points[joint], p.confidence > 0.35 { hand[name] = point(p) }
            }
            if hand.count >= 4 { pose.hands.append(hand) }
        }
        return pose
    }
}

// An illustrative drawing anchored to detected surface landmarks. It has no anatomical calibration.
struct AnatomyOverlay: View {
    var pose: AnatomyPose
    var zoom: Double

    var body: some View {
        Canvas { context, size in
            guard pose.imageSize.width > 0, pose.imageSize.height > 0 else { return }
            let scale = max(size.width / pose.imageSize.width, size.height / pose.imageSize.height)
            func map(_ p: CGPoint) -> CGPoint {
                let x = p.x * pose.imageSize.width * scale
                let y = p.y * pose.imageSize.height * scale
                return CGPoint(x: (x - pose.imageSize.width * scale / 2) * zoom + size.width / 2,
                               y: (y - pose.imageSize.height * scale / 2) * zoom + size.height / 2)
            }
            func line(_ a: CGPoint, _ b: CGPoint, width: CGFloat = 2) {
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                context.stroke(path, with: .color(.white.opacity(0.18)), style: StrokeStyle(lineWidth: width * 4, lineCap: .round))
                context.stroke(path, with: .color(.white.opacity(0.82)), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            func joint(_ p: CGPoint, radius: CGFloat = 3) {
                let rect = CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.85)))
            }
            func connect(_ points: [String: CGPoint], _ pairs: [(String, String)]) {
                for (a, b) in pairs {
                    if let p = points[a], let q = points[b] { line(map(p), map(q)) }
                }
            }
            connect(pose.body, [
                ("nose", "neck"), ("neck", "ls"), ("neck", "rs"), ("neck", "root"),
                ("ls", "le"), ("le", "lw"), ("rs", "re"), ("re", "rw"),
                ("root", "lh"), ("root", "rh"), ("lh", "lk"), ("lk", "la"),
                ("rh", "rk"), ("rk", "ra")
            ])
            if let ls = pose.body["ls"], let rs = pose.body["rs"],
               let lh = pose.body["lh"], let rh = pose.body["rh"] {
                let left = map(ls), right = map(rs)
                let hipL = map(lh), hipR = map(rh)
                func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
                    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                }
                let shoulder = mix(left, right, 0.5)
                let hip = mix(hipL, hipR, 0.5)
                // Curved ribs follow the shoulder and hip axis.
                for i in 1...6 {
                    let t = CGFloat(i) / 9
                    let center = mix(shoulder, hip, t)
                    let sideL = mix(left, hipL, t)
                    let sideR = mix(right, hipR, t)
                    for side in [sideL, sideR] {
                        var rib = Path()
                        rib.move(to: center)
                        let control = mix(center, side, 0.6)
                        let down = mix(center, hip, 0.14)
                        let bend = CGPoint(x: control.x + down.x - center.x,
                                           y: control.y + down.y - center.y)
                        rib.addQuadCurve(to: mix(center, side, 0.85), control: bend)
                        context.stroke(rib, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    }
                }
                for i in 1...9 { joint(mix(shoulder, hip, CGFloat(i) / 10), radius: 2.5) }
            }
            for p in pose.body.values { joint(map(p), radius: 2.5) }
            for hand in pose.hands {
                for finger in ["t", "i", "m", "r", "l"] {
                    connect(hand, [("w", finger + "1"), (finger + "1", finger + "2"),
                                   (finger + "2", finger + "3"), (finger + "3", finger + "4")])
                }
                connect(hand, [("i1", "m1"), ("m1", "r1"), ("r1", "l1")])
                for p in hand.values { joint(map(p), radius: 2) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
