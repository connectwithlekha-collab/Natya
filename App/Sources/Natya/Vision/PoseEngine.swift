import Vision
import CoreGraphics
import Foundation
import Observation

typealias HandJoint = VNHumanHandPoseObservation.JointName
typealias BodyJoint = VNHumanBodyPoseObservation.JointName

/// All points are normalised image coordinates of the UNMIRRORED frame,
/// origin top-left, x right, y down. `aspect` = width / height, used to make
/// distances isotropic.
struct HandPose {
    enum Side { case left, right, unknown }
    var side: Side
    var points: [HandJoint: CGPoint]
    var aspect: CGFloat

    subscript(_ j: HandJoint) -> CGPoint? { points[j] }

    /// Point scaled so x and y share a unit (the frame height).
    func m(_ j: HandJoint) -> CGPoint? {
        guard let p = points[j] else { return nil }
        return CGPoint(x: p.x * aspect, y: p.y)
    }

    var isComplete: Bool { points.count >= 18 }
}

struct BodyPose {
    var points: [BodyJoint: CGPoint]
    var aspect: CGFloat

    subscript(_ j: BodyJoint) -> CGPoint? { points[j] }
    func m(_ j: BodyJoint) -> CGPoint? {
        guard let p = points[j] else { return nil }
        return CGPoint(x: p.x * aspect, y: p.y)
    }
}

struct FacePose {
    /// Radians. Positive yaw = the person turned to THEIR left as seen by the camera.
    var yaw: Double
    var pitch: Double
    var roll: Double
    /// -1 … 1, pupils left/right within the eye, in image space (unmirrored).
    var gazeX: Double
    /// -1 … 1, negative = looking up.
    var gazeY: Double
    /// Eye height / eye width, roughly 0.1 (closed) … 0.4 (wide).
    var eyeOpen: Double
    var box: CGRect
    var landmarks: [CGPoint]
}

struct PoseFrame {
    var hands: [HandPose] = []
    var body: BodyPose?
    var face: FacePose?
    var aspect: CGFloat = 16.0 / 9.0
    var time: TimeInterval = 0

    static let empty = PoseFrame()
}

/// Runs the Vision requests the current screen asks for.
@Observable
final class PoseEngine {
    struct Wants: OptionSet {
        let rawValue: Int
        static let hands = Wants(rawValue: 1)
        static let body = Wants(rawValue: 2)
        static let face = Wants(rawValue: 4)
    }

    /// Latest smoothed frame, published on the main thread.
    private(set) var frame = PoseFrame.empty
    private(set) var fps: Double = 0

    @ObservationIgnored private let lock = NSLock()
    @ObservationIgnored private var _wants: Wants = [.hands, .body]
    var wants: Wants {
        get { lock.lock(); defer { lock.unlock() }; return _wants }
        set { lock.lock(); _wants = newValue; lock.unlock() }
    }

    @ObservationIgnored private let handRequest: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 2
        return r
    }()
    @ObservationIgnored private let bodyRequest = VNDetectHumanBodyPoseRequest()
    @ObservationIgnored private let faceRequest = VNDetectFaceLandmarksRequest()

    @ObservationIgnored private var smoothed = PoseFrame.empty
    @ObservationIgnored private var lastTimes: [TimeInterval] = []

    /// Call on the camera's frame queue.
    func process(_ pixelBuffer: CVPixelBuffer) {
        let wants = self.wants
        let w = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let h = CGFloat(CVPixelBufferGetHeight(pixelBuffer))
        let aspect = w / max(h, 1)

        var requests: [VNRequest] = []
        if wants.contains(.hands) { requests.append(handRequest) }
        if wants.contains(.body) { requests.append(bodyRequest) }
        if wants.contains(.face) { requests.append(faceRequest) }
        guard !requests.isEmpty else { return }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do { try handler.perform(requests) } catch { return }

        var out = PoseFrame(aspect: aspect, time: Date().timeIntervalSinceReferenceDate)

        if wants.contains(.hands) {
            out.hands = (handRequest.results ?? []).compactMap { obs in
                guard let pts = try? obs.recognizedPoints(.all) else { return nil }
                var map: [HandJoint: CGPoint] = [:]
                for (k, p) in pts where p.confidence > 0.3 {
                    map[k] = CGPoint(x: p.location.x, y: 1 - p.location.y)
                }
                guard map.count >= 12 else { return nil }
                let side: HandPose.Side
                switch obs.chirality {
                case .left: side = .left
                case .right: side = .right
                default: side = .unknown
                }
                return HandPose(side: side, points: map, aspect: aspect)
            }
        }

        if wants.contains(.body), let obs = bodyRequest.results?.first,
           let pts = try? obs.recognizedPoints(.all) {
            var map: [BodyJoint: CGPoint] = [:]
            for (k, p) in pts where p.confidence > 0.25 {
                map[k] = CGPoint(x: p.location.x, y: 1 - p.location.y)
            }
            if map.count >= 4 { out.body = BodyPose(points: map, aspect: aspect) }
        }

        if wants.contains(.face), let obs = faceRequest.results?.first {
            out.face = Self.facePose(from: obs, imageSize: CGSize(width: w, height: h))
        }

        let result = smooth(out)
        let now = out.time
        lastTimes.append(now)
        lastTimes.removeAll { now - $0 > 1 }
        let fps = Double(lastTimes.count)
        DispatchQueue.main.async {
            self.frame = result
            self.fps = fps
        }
    }

    func reset() {
        smoothed = .empty
        DispatchQueue.main.async { self.frame = .empty }
    }

    // MARK: Smoothing

    private func smooth(_ new: PoseFrame) -> PoseFrame {
        let a: CGFloat = 0.55   // weight of the new sample
        var out = new
        func blend(_ old: CGPoint?, _ n: CGPoint) -> CGPoint {
            guard let o = old else { return n }
            // Big jumps are real motion: follow them straight away.
            if hypot(o.x - n.x, o.y - n.y) > 0.08 { return n }
            return CGPoint(x: o.x + (n.x - o.x) * a, y: o.y + (n.y - o.y) * a)
        }
        out.hands = new.hands.map { hand in
            // Pair with the previous hand nearest by wrist position.
            guard let wrist = hand[.wrist],
                  let prev = smoothed.hands.min(by: {
                      dist($0[.wrist] ?? .zero, wrist) < dist($1[.wrist] ?? .zero, wrist)
                  }),
                  let pw = prev[.wrist], dist(pw, wrist) < 0.15 else { return hand }
            var h = hand
            for (k, p) in hand.points { h.points[k] = blend(prev.points[k], p) }
            return h
        }
        if let body = new.body {
            var b = body
            for (k, p) in body.points { b.points[k] = blend(smoothed.body?.points[k], p) }
            out.body = b
        }
        if var f = new.face, let old = smoothed.face {
            let k = 0.5
            f.yaw = old.yaw + (f.yaw - old.yaw) * k
            f.pitch = old.pitch + (f.pitch - old.pitch) * k
            f.roll = old.roll + (f.roll - old.roll) * k
            f.gazeX = old.gazeX + (f.gazeX - old.gazeX) * k
            f.gazeY = old.gazeY + (f.gazeY - old.gazeY) * k
            f.eyeOpen = old.eyeOpen + (f.eyeOpen - old.eyeOpen) * k
            out.face = f
        }
        smoothed = out
        return out
    }

    // MARK: Face

    private static func facePose(from obs: VNFaceObservation, imageSize: CGSize) -> FacePose? {
        guard let lm = obs.landmarks else { return nil }
        func pts(_ r: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            guard let r else { return [] }
            return r.pointsInImage(imageSize: imageSize).map {
                CGPoint(x: $0.x / imageSize.width, y: 1 - $0.y / imageSize.height)
            }
        }
        let le = pts(lm.leftEye), re = pts(lm.rightEye)
        let lp = pts(lm.leftPupil), rp = pts(lm.rightPupil)
        let nose = pts(lm.noseCrest) + pts(lm.nose)
        guard le.count > 3, re.count > 3 else { return nil }

        let aspect = imageSize.width / imageSize.height
        func bounds(_ p: [CGPoint]) -> CGRect {
            let xs = p.map { $0.x * aspect }, ys = p.map(\.y)
            return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
        }
        let lb = bounds(le), rb = bounds(re)
        let eyeOpen = Double((lb.height / max(lb.width, 0.0001) + rb.height / max(rb.width, 0.0001)) / 2)

        func gaze(_ eye: CGRect, _ pupil: [CGPoint]) -> (Double, Double) {
            guard let p = pupil.first else { return (0, 0) }
            let px = p.x * aspect
            let gx = (px - eye.midX) / max(eye.width / 2, 0.0001)
            let gy = (p.y - eye.midY) / max(eye.height / 2, 0.0001)
            return (Double(gx), Double(gy))
        }
        let gl = gaze(lb, lp), gr = gaze(rb, rp)

        // Geometry-based head angles (used when Vision doesn't supply them).
        let eyeMid = CGPoint(x: (lb.midX + rb.midX) / 2, y: (lb.midY + rb.midY) / 2)
        let interocular = max(hypot(lb.midX - rb.midX, lb.midY - rb.midY), 0.0001)
        let noseTip: CGPoint = nose.max(by: { $0.y < $1.y }).map { CGPoint(x: $0.x * aspect, y: $0.y) } ?? eyeMid
        let geoYaw = Double((noseTip.x - eyeMid.x) / interocular) * 1.3
        let geoPitch = Double((noseTip.y - eyeMid.y) / interocular - 0.55) * 1.6
        let geoRoll = Double(atan2(rb.midY - lb.midY, rb.midX - lb.midX))

        let box = CGRect(x: obs.boundingBox.minX, y: 1 - obs.boundingBox.maxY,
                         width: obs.boundingBox.width, height: obs.boundingBox.height)
        let all = pts(lm.faceContour) + le + re + nose + pts(lm.outerLips) + pts(lm.leftEyebrow) + pts(lm.rightEyebrow)

        return FacePose(
            yaw: obs.yaw?.doubleValue ?? geoYaw,
            pitch: geoPitch,
            roll: obs.roll?.doubleValue ?? geoRoll,
            gazeX: (gl.0 + gr.0) / 2,
            gazeY: (gl.1 + gr.1) / 2,
            eyeOpen: eyeOpen,
            box: box,
            landmarks: all)
    }
}

// MARK: - Geometry helpers

@inline(__always) func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }

/// Angle at `b` in degrees, between b→a and b→c.
func angle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat {
    let v1 = CGVector(dx: a.x - b.x, dy: a.y - b.y)
    let v2 = CGVector(dx: c.x - b.x, dy: c.y - b.y)
    let dot = v1.dx * v2.dx + v1.dy * v2.dy
    let m = max(hypot(v1.dx, v1.dy) * hypot(v2.dx, v2.dy), 0.000001)
    return acos(max(-1, min(1, dot / m))) * 180 / .pi
}
