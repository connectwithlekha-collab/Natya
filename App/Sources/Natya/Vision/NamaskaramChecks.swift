import CoreGraphics
import Foundation

/// The eleven poses of the Namaskaram, in order.
enum NamaskaramMove: CaseIterable {
    case start, stampRight, stampLeft, shoulders, armsSides, armsForward
    case touchEarth, touchEyes, aboveHead, forehead, chest

    var isStamp: Bool { self == .stampRight || self == .stampLeft }
    /// Done sitting low, where the hips and feet are often hidden from the camera.
    var isLow: Bool { self == .touchEarth || self == .touchEyes }
}

extension BodyChecks {
    /// What to fix in a Namaskaram pose, or nil when it's right. The checks are forgiving:
    /// the hasta, the palms and the toes are too small to read with the whole body in view,
    /// so the card and the coach carry those.
    /// For the stamps this checks the hands only; StampDetector watches the feet.
    static func namaskaramFix(_ move: NamaskaramMove, _ body: BodyPose?) -> PostureFix? {
        let arms = PostureFix.arm(left: true).union(PostureFix.arm(left: false))
        guard let b = body,
              let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
              let lw = b.m(.leftWrist), let rw = b.m(.rightWrist) else {
            return PostureFix(message: "I need to see both your arms.", joints: [])
        }
        let sw = max(dist(ls, rs), 0.03)
        let sm = mid(ls, rs), wm = mid(lw, rw)
        let hips = [b.m(.leftHip), b.m(.rightHip)].compactMap { $0 }
        let ankles = [b.m(.leftAnkle), b.m(.rightAnkle)].compactMap { $0 }
        let hipY = hips.isEmpty ? nil : hips.map(\.y).reduce(0, +) / CGFloat(hips.count)
        let ankleY = ankles.map(\.y).max()
        let torso = max((hipY ?? sm.y + sw * 1.5) - sm.y, sw * 0.8)
        let elbowSpread: CGFloat = {
            guard let le = b.m(.leftElbow), let re = b.m(.rightElbow) else { return 0 }
            return abs(le.x - re.x)
        }()
        let wristGap = dist(lw, rw)
        // Standing, hip to ankle is well over two shoulder widths; a full sit is about one.
        let legs: CGFloat? = hipY.flatMap { h in ankleY.map { ($0 - h) / sw } }

        if !move.isLow, !move.isStamp, let legs, legs < 1.7 {
            return PostureFix(message: "Stand up tall, feet together.", joints: PostureFix.legs, spoken: "Stand up tall.")
        }
        if move.isLow {
            // Any real sit counts, so nobody has to force a deep one.
            let low: Bool
            if let legs { low = legs < 1.75 } else if let ankleY { low = (ankleY - sm.y) / sw < 3 } else { low = true }
            if !low {
                return PostureFix(message: "Sit down slowly, knees wide. Go as low as is comfortable.",
                                  joints: PostureFix.legs, spoken: "Sit down slowly.")
            }
        }

        switch move {
        case .start, .stampRight, .stampLeft:
            func atChest(_ w: CGPoint) -> Bool {
                w.y > sm.y - torso * 0.1 && w.y < sm.y + torso * 0.65 && abs(w.x - sm.x) < sw * 1.1
            }
            guard atChest(lw), atChest(rw) else {
                return PostureFix(message: "Hold both hands in front of your chest.", joints: arms, spoken: "Hands at your chest.")
            }
            guard elbowSpread > sw * 1.45 else {
                return PostureFix(message: "Lift your elbows out to the sides.", joints: arms, spoken: "Elbows out.")
            }
            if move == .start, ankles.count == 2, let lh = b.m(.leftHip), let rh = b.m(.rightHip),
               abs(ankles[0].x - ankles[1].x) > max(dist(lh, rh), sw * 0.4) * 1.2 {
                return PostureFix(message: "Bring your feet together.", joints: PostureFix.legs, spoken: "Feet together.")
            }
        case .shoulders:
            // Thumbs down on the shoulders puts the wrists above the shoulder line.
            // Hands held high at the chest stay on or below it.
            func onShoulder(_ w: CGPoint, _ s: CGPoint) -> Bool {
                abs(w.x - s.x) < sw * 0.65 && w.y < s.y - sw * 0.1 && w.y > s.y - sw * 0.9
            }
            guard onShoulder(lw, ls), onShoulder(rw, rs) else {
                return PostureFix(message: "Rest your thumbs on your shoulders.", joints: arms, spoken: "Thumbs on your shoulders.")
            }
            guard elbowSpread > sw * 1.6 else {
                return PostureFix(message: "Lift your elbows out to the sides.", joints: arms, spoken: "Elbows out.")
            }
        case .armsSides:
            guard armsOutCheck(b).passed else {
                return PostureFix(message: "Stretch both arms out at shoulder height.", joints: arms, spoken: "Arms out wide.")
            }
            guard headTurnedRight(b) else {
                return PostureFix(message: "Now turn your head to the right.", joints: [.nose, .neck], spoken: "Turn your head right.")
            }
        case .armsForward:
            // Arms pointing at the camera look short, so this reads where the hands are.
            guard wristGap < sw * 0.85, elbowSpread < sw * 1.6,
                  wm.y > sm.y - sw * 0.5, wm.y < sm.y + sw * 0.5 else {
                return PostureFix(message: "Stretch both arms forward at shoulder height, hands side by side.",
                                  joints: arms, spoken: "Arms forward, hands together.")
            }
        case .touchEarth:
            let floor = ankleY.map { $0 - sw * 0.9 }
                ?? [b.m(.leftKnee)?.y, b.m(.rightKnee)?.y].compactMap { $0 }.max()
                ?? sm.y + sw * 1.2
            guard min(lw.y, rw.y) > floor else {
                return PostureFix(message: "Reach both hands down to touch the floor.", joints: arms, spoken: "Touch the floor.")
            }
        case .touchEyes:
            // Hands over the eyes can hide the nose, so fall back to where it should be.
            let eyes = b.m(.nose) ?? CGPoint(x: sm.x, y: sm.y - sw * 0.35)
            guard dist(lw, eyes) < sw * 1.05, dist(rw, eyes) < sw * 1.05 else {
                return PostureFix(message: "Bring your fingers up to your closed eyes.", joints: arms, spoken: "Fingers to your eyes.")
            }
        case .aboveHead, .forehead, .chest:
            guard wristGap < sw * (move == .forehead ? 1 : 0.9) else {
                return PostureFix(message: "Bring your palms together.", joints: arms, spoken: "Palms together.")
            }
            let nose = b.m(.nose)?.y ?? sm.y - sw * 0.6
            switch move {
            case .aboveHead where wm.y > nose - sw * 0.5:
                return PostureFix(message: "Lift your joined palms above your head.", joints: arms, spoken: "Lift your palms higher.")
            case .forehead where wm.y < nose - sw * 0.75 || wm.y > nose + sw * 0.2:
                return PostureFix(message: "Hold your joined palms at your forehead.", joints: arms, spoken: "Palms at your forehead.")
            case .chest where wm.y < sm.y || wm.y > sm.y + torso * 0.9:
                return PostureFix(message: "Hold your joined palms at your chest.", joints: arms, spoken: "Palms at your chest.")
            default: break
            }
        }
        return nil
    }

    /// Where the wrists are, measured from the shoulders in shoulder widths, so stepping
    /// nearer or further away doesn't look like the hands moving.
    static func wristPlaces(_ body: BodyPose?) -> [CGPoint]? {
        guard let b = body, let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
              let lw = b.m(.leftWrist), let rw = b.m(.rightWrist) else { return nil }
        let sw = max(dist(ls, rs), 0.03), sm = mid(ls, rs)
        return [lw, rw].map { CGPoint(x: ($0.x - sm.x) / sw, y: ($0.y - sm.y) / sw) }
    }

    /// The nose moves towards the right shoulder, or the right ear goes out of sight.
    static func headTurnedRight(_ b: BodyPose) -> Bool {
        guard let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder), let nose = b.m(.nose) else { return false }
        let sw = max(dist(ls, rs), 0.03)
        let toRight: CGFloat = rs.x > ls.x ? 1 : -1
        if let le = b.m(.leftEar), let re = b.m(.rightEar) {
            return (nose.x - (le.x + re.x) / 2) * toRight > max(abs(le.x - re.x), sw * 0.15) * 0.2
        }
        if b.m(.leftEar) != nil { return true }
        return (nose.x - mid(ls, rs).x) * toRight > sw * 0.14
    }
}
