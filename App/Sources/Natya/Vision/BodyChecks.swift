import CoreGraphics
import Foundation

typealias PoseCheck = HastaCheck

struct PoseEvaluation {
    var checks: [PoseCheck]
    /// Set when the body isn't visible enough to judge.
    var blocker: String?

    var score: Double {
        guard blocker == nil else { return 0 }
        let total = checks.reduce(0) { $0 + $1.weight }
        return total > 0 ? checks.filter(\.passed).reduce(0) { $0 + $1.weight } / total : 0
    }
    var isMatch: Bool { blocker == nil && score >= 0.999 }
    var nudge: String? {
        blocker ?? checks.filter { !$0.passed }.max(by: { $0.weight < $1.weight })?.nudge
    }
}

enum BodyChecks {
    // MARK: Calibration

    struct Fit {
        var visible: [String: Bool]
        var message: String
        var ok: Bool
        var heightFraction: CGFloat
    }

    static func fit(_ body: BodyPose?) -> Fit {
        let parts: [(String, [BodyJoint])] = [
            ("Head", [.nose]),
            ("Shoulders", [.leftShoulder, .rightShoulder]),
            ("Hands", [.leftWrist, .rightWrist]),
            ("Hips", [.leftHip, .rightHip]),
            ("Knees", [.leftKnee, .rightKnee]),
            ("Feet", [.leftAnkle, .rightAnkle]),
        ]
        guard let body else {
            return Fit(visible: Dictionary(uniqueKeysWithValues: parts.map { ($0.0, false) }),
                       message: "Step into the frame so I can see you.", ok: false, heightFraction: 0)
        }
        var visible: [String: Bool] = [:]
        for (name, joints) in parts { visible[name] = joints.allSatisfy { body[$0] != nil } }

        let top = body[.nose]?.y ?? body[.neck]?.y ?? 0
        let ankles = [body[.leftAnkle], body[.rightAnkle]].compactMap { $0 }
        let bottom = ankles.map(\.y).max() ?? 1
        let height = bottom - top
        let centreX = body[.root]?.x ?? body[.neck]?.x ?? 0.5

        let msg: String
        var ok = false
        if visible["Feet"] != true {
            msg = "Step back a little so I can see your feet."
        } else if visible["Head"] != true {
            msg = "Tilt your camera up a little so your head is in view."
        } else if height > 0.9 {
            msg = "Just a small step back, please."
        } else if height < 0.42 {
            msg = "Come a little closer to the camera."
        } else if centreX < 0.3 {
            // Unmirrored image: person on the image's left = their right side.
            msg = "Take a small step to your left."
        } else if centreX > 0.7 {
            msg = "Take a small step to your right."
        } else if visible.values.contains(false) {
            let missing = visible.filter { !$0.value }.map(\.key).sorted().joined(separator: " and ").lowercased()
            msg = "Almost there. I can't quite see your \(missing)."
        } else {
            msg = "Perfect. I can see all of you."
            ok = true
        }
        return Fit(visible: visible, message: msg, ok: ok, heightFraction: height)
    }

    // MARK: Stances

    enum Stance: String, CaseIterable, Identifiable {
        case samapadam, aramandi, muzhumandi
        var id: String { rawValue }
        var name: String {
            switch self {
            case .samapadam: return "Samapadam"
            case .aramandi: return "Aramandi"
            case .muzhumandi: return "Muzhumandi"
            }
        }
        var meaning: String {
            switch self {
            case .samapadam: return "Standing Straight"
            case .aramandi: return "Half Sitting"
            case .muzhumandi: return "Full Sitting"
            }
        }
        var summary: String {
            switch self {
            case .samapadam: return "Stand tall with your feet together and your weight even. Every adavu begins and ends here."
            case .aramandi: return "Heels together, toes turned out, knees bent and opened to the sides. The home of Bharatanatyam."
            case .muzhumandi: return "Sit all the way down on your toes, knees wide and close to the floor. Much deeper than Aramandi. Build up to it slowly."
            }
        }
        var steps: [String] {
            switch self {
            case .samapadam: return ["Hands on your waist, elbows out.", "Feet together, toes pointing forward.", "Knees straight but not locked.", "Lift your chest; relax your shoulders."]
            case .aramandi: return ["Hands on your waist, elbows out.", "Heels together, toes turned out.", "Bend your knees out to the sides.", "Sink about halfway down.", "Keep your back tall."]
            case .muzhumandi: return ["Hands on your waist, elbows out.", "Start in Aramandi.", "Rise onto your toes, heels together.", "Sit all the way down, your seat almost resting on your heels.", "Open your knees wide, close to the floor.", "Keep your back tall."]
            }
        }
        var sprite: Sprite {
            switch self {
            case .samapadam: return .figPataka
            case .aramandi, .muzhumandi: return .figAramandi
            }
        }
        /// Seconds to hold for a "Got It".
        var holdTarget: Double {
            switch self {
            case .samapadam: return 15
            case .aramandi: return 10
            case .muzhumandi: return 15
            }
        }
    }

    /// `handsOnWaist` adds the hands-on-waist check. Only the Stances screen asks for it;
    /// Namaskaram and the adavus reuse these checks without it.
    static func evaluate(_ stance: Stance, _ body: BodyPose?, handsOnWaist: Bool = false) -> PoseEvaluation {
        let base = evaluateStance(stance, body)
        guard handsOnWaist, base.blocker == nil, let b = body else { return base }
        return PoseEvaluation(checks: [handsOnWaistCheck(b)] + base.checks, blocker: nil)
    }

    /// Aramandi and Muzhumandi on the Stances screen. Forgiving, and a little more so
    /// once the dancer is `holding`, so small movements don't break the hold.
    /// The adavus keep using `evaluate`.
    static func evaluateSitting(_ stance: Stance, _ body: BodyPose?, holding: Bool) -> PoseEvaluation {
        let blocked = PoseEvaluation(checks: [], blocker: "Step back so I can see you from head to feet.")
        guard let b = body,
              let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
              let lh = b.m(.leftHip), let rh = b.m(.rightHip),
              let lk = b.m(.leftKnee), let rk = b.m(.rightKnee) else { return blocked }
        let sw = max(dist(ls, rs), 0.03), hipW = max(dist(lh, rh), 0.02)
        let sm = mid(ls, rs), hm = mid(lh, rh), kneeGap = dist(lk, rk)

        let lean = abs(atan2(sm.x - hm.x, hm.y - sm.y)) * 180 / .pi
        let back = PoseCheck(id: "upright", passed: lean < (holding ? 24 : 18), weight: 1.5,
                             nudge: "Lift your chest and keep your back tall.", label: "Back tall", finger: nil)

        // Hands near the waist, elbows out. A wrist tucked behind the hip goes unseen;
        // then the elbow alone decides.
        let torso = max(hm.y - sm.y, sw * 0.6)
        func handOK(_ s: CGPoint, _ e: CGPoint?, _ w: CGPoint?, _ h: CGPoint) -> Bool {
            guard let e else { return false }
            let elbowOut = abs(e.x - sm.x) > abs(s.x - sm.x) * (holding ? 1.0 : 1.1)
            guard elbowOut, e.y > s.y else { return false }
            guard let w else { return true }
            return w.y > hm.y - torso * 0.85 && w.y < hm.y + torso * 0.25
                && abs(w.x - h.x) < sw * (holding ? 1.2 : 1.05)
                && (w.y - e.y) < max(dist(e, w), 0.01) * (holding ? 0.9 : 0.8)
        }
        let hands = PoseCheck(id: "hands-waist",
                              passed: handOK(ls, b.m(.leftElbow), b.m(.leftWrist), lh) && handOK(rs, b.m(.rightElbow), b.m(.rightWrist), rh),
                              weight: 2, nudge: "Rest your hands on your waist, elbows out.", label: "Hands on waist", finger: nil)

        let la = b.m(.leftAnkle), ra = b.m(.rightAnkle)
        if stance == .muzhumandi {
            // Measured in shoulder widths: in a deep sit the shins point at the camera
            // and look short. Standing, hip to ankle is about 2.4; Aramandi about 1.8;
            // a full sit about one. Knees can hide the feet; then the hips must be near knee height.
            let ankles = [la, ra].compactMap { $0 }
            let kneesDown = mid(lk, rk).y - hm.y
            let deep: Bool
            if ankles.isEmpty {
                deep = kneesDown < sw * (holding ? 0.65 : 0.5)
                if !deep { return blocked }
            } else {
                let drop = ankles.map(\.y).reduce(0, +) / CGFloat(ankles.count) - hm.y
                deep = drop < sw * (holding ? 1.65 : 1.5)
            }
            return PoseEvaluation(checks: [
                hands,
                PoseCheck(id: "deep", passed: deep, weight: 3,
                          nudge: "Sink lower, slowly, onto your toes.", label: "Full sit", finger: nil),
                PoseCheck(id: "knees-out", passed: kneeGap > sw * (holding ? 1.0 : 1.15), weight: 2,
                          nudge: "Open your knees wide.", label: "Knees wide", finger: nil),
                back,
            ], blocker: nil)
        }

        guard let la, let ra else { return blocked }
        let knee = (angle(lh, lk, la) + angle(rh, rk, ra)) / 2
        let ankleGap = dist(la, ra)
        let deepEnough = knee <= (holding ? 158 : 152), notTooDeep = knee >= (holding ? 70 : 78)
        return PoseEvaluation(checks: [
            hands,
            PoseCheck(id: "bend", passed: deepEnough && notTooDeep, weight: 3,
                      nudge: deepEnough ? "That's deep. Rise a little, to half way." : "Sink a little lower, bending your knees.",
                      label: "Knees bent half way", finger: nil),
            PoseCheck(id: "knees-out", passed: kneeGap > ankleGap * (holding ? 1.1 : 1.2) && kneeGap > hipW, weight: 2.5,
                      nudge: "Open your knees out to the sides.", label: "Knees open", finger: nil),
            PoseCheck(id: "heels", passed: ankleGap < hipW * (holding ? 1.6 : 1.35), weight: 2,
                      nudge: "Bring your heels a little closer together.", label: "Heels together", finger: nil),
            back,
        ], blocker: nil)
    }

    /// Wrists resting at hip height, elbows held out wider than the wrists.
    static func handsOnWaistCheck(_ b: BodyPose) -> PoseCheck {
        var ok = false
        if let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
           let lh = b.m(.leftHip), let rh = b.m(.rightHip),
           let le = b.m(.leftElbow), let re = b.m(.rightElbow),
           let lw = b.m(.leftWrist), let rw = b.m(.rightWrist) {
            let shoulderW = max(dist(ls, rs), 0.03)
            // A forgiving band around the waist, from under the ribs to the hip points.
            // (y grows downwards.)
            let hipY = (lh.y + rh.y) / 2
            let torso = max(hipY - (ls.y + rs.y) / 2, 0.05)
            let top = hipY - torso * 0.7, bottom = hipY + torso * 0.05
            let hips = [lh, rh]
            func atWaist(_ w: CGPoint) -> Bool {
                w.y > top && w.y < bottom
                    && hips.map { abs($0.x - w.x) }.min()! < shoulderW * 0.9
            }
            // Hands on the waist hold the forearm across, not hanging down.
            // Hands on the seat leave the forearm pointing down, so they fail here.
            func forearmAcross(_ e: CGPoint, _ w: CGPoint) -> Bool {
                (w.y - e.y) < max(dist(e, w), 0.01) * 0.7
            }
            let elbowsOut = abs(le.x - re.x) > shoulderW * 1.15
                && abs(le.x - re.x) > abs(lw.x - rw.x) * 1.1
            ok = atWaist(lw) && atWaist(rw) && elbowsOut
                && forearmAcross(le, lw) && forearmAcross(re, rw)
        }
        return PoseCheck(id: "hands-waist", passed: ok, weight: 2,
                         nudge: "Rest your hands on your waist, elbows out.", label: "Hands on waist", finger: nil)
    }

    private static func evaluateStance(_ stance: Stance, _ body: BodyPose?) -> PoseEvaluation {
        guard let b = body,
              let lh = b.m(.leftHip), let rh = b.m(.rightHip),
              let lk = b.m(.leftKnee), let rk = b.m(.rightKnee),
              let la = b.m(.leftAnkle), let ra = b.m(.rightAnkle) else {
            return PoseEvaluation(checks: [], blocker: "Step back so I can see you from head to feet.")
        }
        let leftAngle = angle(lh, lk, la), rightAngle = angle(rh, rk, ra)
        let kneeAngle = (leftAngle + rightAngle) / 2
        let hipWidth = max(dist(lh, rh), 0.02)
        let kneeGap = dist(lk, rk), ankleGap = dist(la, ra)

        var upright = true
        if let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder) {
            let sm = mid(ls, rs), hm = mid(lh, rh)
            let lean = abs(atan2(sm.x - hm.x, hm.y - sm.y)) * 180 / .pi
            upright = lean < 12
        }
        let backCheck = PoseCheck(id: "upright", passed: upright, weight: 1.5,
                                  nudge: "Lift your chest and keep your back tall.", label: "Back tall", finger: nil)

        switch stance {
        case .samapadam:
            return PoseEvaluation(checks: [
                PoseCheck(id: "straight", passed: kneeAngle > 160, weight: 3,
                          nudge: "Straighten your knees, gently.", label: "Knees straight", finger: nil),
                PoseCheck(id: "feet", passed: ankleGap < hipWidth * 0.9, weight: 2,
                          nudge: "Bring your feet together.", label: "Feet together", finger: nil),
                backCheck,
            ])
        case .aramandi:
            let deepEnough = kneeAngle <= 145
            let notTooDeep = kneeAngle >= 90
            return PoseEvaluation(checks: [
                PoseCheck(id: "bend", passed: deepEnough && notTooDeep, weight: 3,
                          nudge: deepEnough ? "That's deep. Rise a little, to half way." : "Sink a little lower, bending your knees.",
                          label: "Knees bent half way", finger: nil),
                PoseCheck(id: "knees-out", passed: kneeGap > ankleGap * 1.35 && kneeGap > hipWidth * 1.15, weight: 2.5,
                          nudge: "Open your knees out to the sides.", label: "Knees open", finger: nil),
                PoseCheck(id: "heels", passed: ankleGap < hipWidth * 1.0, weight: 2,
                          nudge: "Bring your heels a little closer together.", label: "Heels together", finger: nil),
                backCheck,
            ])
        case .muzhumandi:
            // Full sit: the hips come most of the way down to the ankles. Standing,
            // hip to ankle is about two shin lengths; Aramandi about one and a half;
            // a full sit on the toes well under one.
            let shin = max((dist(lk, la) + dist(rk, ra)) / 2, 0.02)
            let hipToAnkle = mid(la, ra).y - mid(lh, rh).y
            let fullSit = hipToAnkle < shin * 1.0
            // Knees wide: each thigh opens at least 45 degrees out from straight down.
            func thighOut(_ h: CGPoint, _ k: CGPoint) -> CGFloat {
                atan2(abs(k.x - h.x), k.y - h.y) * 180 / .pi
            }
            let kneesWide = thighOut(lh, lk) >= 45 && thighOut(rh, rk) >= 45
            return PoseEvaluation(checks: [
                PoseCheck(id: "deep", passed: fullSit, weight: 3,
                          nudge: "Sink lower, slowly, onto your toes.", label: "Full sit", finger: nil),
                PoseCheck(id: "knees-out", passed: kneesWide, weight: 2,
                          nudge: "Open your knees wide.", label: "Knees wide", finger: nil),
                backCheck,
            ])
        }
    }

    /// Knee angle, for live readouts.
    static func kneeAngle(_ body: BodyPose?) -> CGFloat? {
        guard let b = body,
              let lh = b.m(.leftHip), let rh = b.m(.rightHip),
              let lk = b.m(.leftKnee), let rk = b.m(.rightKnee),
              let la = b.m(.leftAnkle), let ra = b.m(.rightAnkle) else { return nil }
        return (angle(lh, lk, la) + angle(rh, rk, ra)) / 2
    }
}

// MARK: - Foot stamps (Tattadavu)

/// Detects a foot lifting and striking down, by comparing the two ankles.
/// Comparing them means a foot can stay up as long as the dancer likes, and moving
/// nearer or further from the camera doesn't look like a lift.
final class StampDetector {
    /// How much higher one ankle sits than the other with both feet down.
    private var level: CGFloat?
    private var liftedAt: TimeInterval = 0
    private(set) var lastStamp: TimeInterval = 0
    /// The foot of the last stamp: true for the dancer's left.
    private(set) var lastLeft = false
    /// The foot held up right now, if any: true for the dancer's left.
    private(set) var liftedLeft: Bool? = nil

    /// Returns true on the frame a stamp lands.
    func update(_ body: BodyPose?, time: TimeInterval) -> Bool {
        guard let b = body,
              let la = b.m(.leftAnkle), let ra = b.m(.rightAnkle),
              let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
              let lh = b.m(.leftHip), let rh = b.m(.rightHip) else { return false }
        let torso = dist(mid(ls, rs), mid(lh, rh))
        let lift = max(torso * 0.08, 0.016)
        // Above zero: the left foot is higher. (y grows downwards.)
        let gap = ra.y - la.y
        let rest = level ?? gap
        let d = gap - rest

        if let left = liftedLeft {
            if (left ? d : -d) < lift * 0.4 {
                liftedLeft = nil
                lastLeft = left
                lastStamp = time
                return true
            }
            // Up for very long: the dancer has shifted, so learn the level again.
            if time - liftedAt > 10 { liftedLeft = nil; level = gap }
            return false
        }
        if abs(d) > lift {
            liftedLeft = d > 0
            liftedAt = time
            level = rest
        } else {
            level = rest * 0.98 + gap * 0.02
        }
        return false
    }
}

// MARK: - Leg stretches (Natadavu)

/// Detects one leg stretching out to the side and coming back, from the ankles.
/// The camera can't see the heel or toes, so only the reach and the return count.
/// It learns how far apart this dancer rests their feet, and it can go straight
/// from one leg to the other, so a quick change of sides is never missed.
final class StretchDetector {
    /// The leg stretched out right now, if any: true for the dancer's left.
    private(set) var stretchedLeft: Bool? = nil
    private(set) var lastReturn: TimeInterval = 0
    /// The leg of the last finished stretch: true for the dancer's left.
    private(set) var lastLeft = false
    /// The resting gap between the ankles, in hip widths.
    private var rest: CGFloat = 0.8

    /// Returns true on the frame the foot comes back after a stretch.
    @discardableResult
    func update(_ body: BodyPose?, time: TimeInterval) -> Bool {
        guard let b = body,
              let lh = b.m(.leftHip), let rh = b.m(.rightHip),
              let la = b.m(.leftAnkle), let ra = b.m(.rightAnkle) else { return false }
        let hipW = max(dist(lh, rh), 0.02)
        let gap = abs(la.x - ra.x) / hipW
        let centre = (lh.x + rh.x) / 2
        let leftReach = abs(la.x - centre), rightReach = abs(ra.x - centre)
        let leftOut = leftReach > rightReach
        let outAt = max(2.1, rest + 0.9)
        let backAt = min(max(1.4, rest + 0.4), outAt * 0.8)
        // Out wide, with the stretching knee close to straight. A costume can hide
        // the knee; then the feet alone decide.
        let hip = leftOut ? lh : rh, ankle = leftOut ? la : ra
        let straight = b.m(leftOut ? .leftKnee : .rightKnee).map { angle(hip, $0, ankle) > 148 } ?? true
        let out = gap > outAt && straight

        guard let side = stretchedLeft else {
            if out {
                stretchedLeft = leftOut
            } else if gap < 1.7 {
                rest = rest * 0.95 + gap * 0.05
            }
            return false
        }
        if gap < backAt {
            lastLeft = side
            stretchedLeft = nil
            lastReturn = time
            return true
        }
        // Straight over to the other leg, too quickly to see the feet meet.
        if out, leftOut != side, max(leftReach, rightReach) > min(leftReach, rightReach) * 1.5 {
            lastLeft = side
            stretchedLeft = leftOut
        }
        return false
    }
}

// MARK: - Adavu posture

/// One thing to fix in an adavu's posture, with the part of the body it's about.
struct PostureFix: Equatable {
    let message: String
    let joints: Set<BodyJoint>
    /// Two or three words for the coach to say aloud. Empty when it's better left on screen.
    var spoken = ""

    static let legs: Set<BodyJoint> = [.leftHip, .leftKnee, .leftAnkle, .rightHip, .rightKnee, .rightAnkle]
    static func arm(left: Bool) -> Set<BodyJoint> {
        left ? [.leftShoulder, .leftElbow, .leftWrist] : [.rightShoulder, .rightElbow, .rightWrist]
    }
}

extension BodyChecks {
    /// Tatadavu: Aramandi, with both hands on the waist. Nil when it's right.
    /// With a foot up, only the standing leg shows how low the dancer is.
    static func tatadavuFix(_ body: BodyPose?, liftedLeft: Bool? = nil) -> PostureFix? {
        if let f = lowFix(body, movingLeft: liftedLeft) { return f }
        return handsOnWaistFix(body)
    }

    static func handsOnWaistFix(_ body: BodyPose?) -> PostureFix? {
        guard let b = body, !handsOnWaistCheck(b).passed else { return nil }
        return PostureFix(message: "Rest both hands on your waist, elbows out.",
                          joints: PostureFix.arm(left: true).union(PostureFix.arm(left: false)), spoken: "Hands on waist.")
    }

    /// Natadavu: both arms stay out. At rest, Aramandi; in a stretch, the standing knee stays bent.
    static func natadavuFix(_ body: BodyPose?, stretchedLeft: Bool?) -> PostureFix? {
        if let f = lowFix(body, movingLeft: stretchedLeft) { return f }
        return armsFix(body, stretchedLeft: stretchedLeft)
    }

    static func armsFix(_ body: BodyPose?, stretchedLeft: Bool?) -> PostureFix? {
        guard let b = body else { return nil }
        // The resting arm is the one people forget, so it is asked for first.
        let order = stretchedLeft == true ? [false, true] : [true, false]
        for left in order where !armOut(b, left: left) {
            let palm = stretchedLeft == left ? "palm up" : "palm down"
            return PostureFix(message: "Bring your \(left ? "left" : "right") arm back out, \(palm).",
                              joints: PostureFix.arm(left: left), spoken: left ? "Left arm out." : "Right arm out.")
        }
        return nil
    }

    /// Low enough: Aramandi on both feet, or the standing knee bent while the other leg moves.
    static func lowFix(_ body: BodyPose?, movingLeft: Bool?) -> PostureFix? {
        guard let side = movingLeft else { return aramandiFix(body) }
        guard let b = body,
              let h = b.m(side ? .rightHip : .leftHip), let k = b.m(side ? .rightKnee : .leftKnee),
              let a = b.m(side ? .rightAnkle : .leftAnkle) else {
            return PostureFix(message: "Step back a little so I can see your knees.", joints: [])
        }
        guard angle(h, k, a) > 162 else { return nil }
        return PostureFix(message: "Stay low. Keep your \(side ? "right" : "left") knee bent.",
                          joints: side ? [.rightHip, .rightKnee, .rightAnkle] : [.leftHip, .leftKnee, .leftAnkle], spoken: "Stay low.")
    }

    /// At speed the legs never settle, so it is enough that one knee stays well bent.
    static func stayingLowFix(_ body: BodyPose?) -> PostureFix? {
        guard let b = body else { return nil }
        let legs: [(BodyJoint, BodyJoint, BodyJoint)] = [(.leftHip, .leftKnee, .leftAnkle), (.rightHip, .rightKnee, .rightAnkle)]
        let bends = legs.compactMap { h, k, a -> CGFloat? in
            guard let h = b.m(h), let k = b.m(k), let a = b.m(a) else { return nil }
            return angle(h, k, a)
        }
        guard let lowest = bends.min(), lowest > 160 else { return nil }
        return PostureFix(message: "Sit a little lower, and keep going.", joints: PostureFix.legs, spoken: "Stay low.")
    }

    private static func aramandiFix(_ body: BodyPose?) -> PostureFix? {
        if evaluate(.aramandi, body).blocker != nil { return PostureFix(message: "Step back a little so I can see your knees.", joints: []) }
        // In an adavu, a clear bend in the knees is enough, and deeper is welcome.
        // Standing straight is about 175.
        guard let k = kneeAngle(body), k > 160 else { return nil }
        return PostureFix(message: "Sink a little lower, bending your knees.", joints: PostureFix.legs, spoken: "Stay low.")
    }

    /// One arm out to its side at shoulder height, close to straight.
    static func armOut(_ b: BodyPose, left: Bool) -> Bool {
        guard let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
              let e = b.m(left ? .leftElbow : .rightElbow), let w = b.m(left ? .leftWrist : .rightWrist) else { return false }
        let s = left ? ls : rs, other = left ? rs : ls
        let sw = max(dist(ls, rs), 0.03)
        // Away from the other shoulder, whichever way the picture is turned.
        let reach = (w.x - s.x) * (s.x > other.x ? 1 : -1)
        return abs(w.y - s.y) < sw * 0.5 && reach > sw * 0.8 && angle(s, e, w) > 138
    }
}

extension BodyChecks {
    /// Natadavu arms: both arms out to the sides at shoulder height, close to straight.
    static func armsOutCheck(_ b: BodyPose) -> PoseCheck {
        var ok = false
        if let ls = b.m(.leftShoulder), let rs = b.m(.rightShoulder),
           let le = b.m(.leftElbow), let re = b.m(.rightElbow),
           let lw = b.m(.leftWrist), let rw = b.m(.rightWrist) {
            let sw = max(dist(ls, rs), 0.03)
            let level = abs(lw.y - ls.y) < sw * 0.45 && abs(rw.y - rs.y) < sw * 0.45
            let wide = abs(lw.x - rw.x) > sw * 2.6
            let straight = angle(ls, le, lw) > 140 && angle(rs, re, rw) > 140
            ok = level && wide && straight
        }
        return PoseCheck(id: "arms-out", passed: ok, weight: 2,
                         nudge: "Stretch both arms out at shoulder height.", label: "Arms level and wide", finger: nil)
    }
}

// MARK: - Bhedas

enum BhedaKind { case head, neck, eyes }

/// One step of a moving bheda, like Sundari's glide to one side.
struct BhedaStage {
    let label: String
    let image: String
    let cue: String
}

/// The beginner set of nine: four head, one neck, four eye movements.
struct Bheda: Identifiable, Hashable {
    let id: String
    let number: Int
    let kind: BhedaKind
    let name: String
    let meaning: String
    var subtitle: String? = nil
    let how: String
    /// Short line under the reference card.
    let caption: String
    let uses: [String]
    var stages: [BhedaStage] = []
    var rounds = 3
    let sprite: Sprite

    static func == (a: Bheda, b: Bheda) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var image: String { stages.first?.image ?? "bheda-\(id)" }
    var kindName: String { kind == .head ? "Head" : (kind == .neck ? "Neck" : "Eyes") }

    static let all: [Bheda] = [
        Bheda(id: "sama", number: 1, kind: .head, name: "Sama", meaning: "Still",
              how: "Your head stays still and level, facing forward.",
              caption: "Face forward. Hold it for a breath.",
              uses: ["Start of a Dance", "Calm", "Prayer"], sprite: .faceHappy),
        Bheda(id: "udvahita", number: 2, kind: .head, name: "Udvahita", meaning: "Raised",
              how: "Your chin lifts and your face looks upward.",
              caption: "Lift your chin. Hold it for a breath.",
              uses: ["Height", "Pride", "Flags", "Mountains"], sprite: .faceSerene),
        Bheda(id: "adhomukha", number: 3, kind: .head, name: "Adhomukha", meaning: "Lowered",
              how: "Your head bows gently, face looking down.",
              caption: "Bow your head. Hold it for a breath.",
              uses: ["Shyness", "Sorrow", "Bowing"], sprite: .faceShy),
        Bheda(id: "paravritta", number: 4, kind: .head, name: "Paravritta", meaning: "Turned Aside",
              how: "Your head turns to one side, chin level.",
              caption: "Turn to one side. Hold it for a breath.",
              uses: ["Turning Away", "Anger", "Looking Back"], sprite: .faceSideGlance),
        Bheda(id: "sundari", number: 5, kind: .neck, name: "Sundari", meaning: "Side Glide", subtitle: "The Side Glide",
              how: "Your neck glides sideways while your head stays level. Most people find this one tricky at first, so a small glide is enough to start.",
              caption: "Even a small glide counts. It takes time for everyone.",
              uses: ["Attami", "Friendship", "Love", "Approval"],
              stages: [
                BhedaStage(label: "Glide Right", image: "bheda-sundari-1", cue: "Glide your neck to one side. Keep your chin level and your shoulders still."),
                BhedaStage(label: "Glide Left", image: "bheda-sundari-2", cue: "Now glide to the other side. Keep your chin level and your shoulders still."),
              ], sprite: .faceGentle),
        Bheda(id: "d-sama", number: 6, kind: .eyes, name: "Sama", meaning: "Level",
              how: "Your eyes look straight ahead, calm and level.",
              caption: "Eyes straight ahead. Hold it for a breath.",
              uses: ["Calm", "Thought", "Start of a Dance"], sprite: .faceHappy),
        Bheda(id: "sachi", number: 7, kind: .eyes, name: "Saachi", meaning: "Side Glance",
              how: "Only your eyes move to the side. Your head stays facing forward.",
              caption: "Glance to the side. Hold it for a breath.",
              uses: ["Playfulness", "Hinting", "Secrets"], sprite: .faceSideGlance),
        Bheda(id: "pralokita", number: 8, kind: .eyes, name: "Pralokita", meaning: "Side to Side",
              how: "Your eyes travel from one side to the other while your head stays still.",
              caption: "Move just your eyes. Your head stays still.",
              uses: ["Looking Around", "Wonder", "Searching"],
              stages: [
                BhedaStage(label: "Look Right", image: "bheda-pralokita-1", cue: "Move your eyes to one side. Keep your head still."),
                BhedaStage(label: "Look Left", image: "bheda-pralokita-2", cue: "Now move your eyes to the other side."),
              ], sprite: .faceSideGlance),
        Bheda(id: "avalokita", number: 9, kind: .eyes, name: "Avalokita", meaning: "Looking Down",
              how: "Your eyes lower while your head stays level.",
              caption: "Lower your eyes. Hold it for a breath.",
              uses: ["Reading", "Reflection", "Shyness"], sprite: .faceShy),
    ]

    static func byID(_ id: String) -> Bheda? { all.first { $0.id == id } }
}

/// Tracks face movement relative to a calm baseline.
final class BhedaTracker {
    private(set) var baseline: FacePose?
    private var samples: [(t: TimeInterval, f: FacePose)] = []

    var hasBaseline: Bool { baseline != nil }
    func resetBaseline() { baseline = nil; samples.removeAll() }

    /// Returns 0…1 progress towards the bheda and a nudge.
    func update(_ face: FacePose?, bheda: Bheda, time: TimeInterval) -> (progress: Double, nudge: String) {
        guard let face else { return (0, "I can't see your face. Look towards the camera.") }
        if baseline == nil {
            samples.append((time, face))
            if samples.count > 12 {
                let n = Double(samples.count)
                var b = face
                b.yaw = samples.map(\.f.yaw).reduce(0, +) / n
                b.pitch = samples.map(\.f.pitch).reduce(0, +) / n
                b.roll = samples.map(\.f.roll).reduce(0, +) / n
                b.gazeX = samples.map(\.f.gazeX).reduce(0, +) / n
                b.gazeY = samples.map(\.f.gazeY).reduce(0, +) / n
                b.eyeOpen = samples.map(\.f.eyeOpen).reduce(0, +) / n
                baseline = b
                samples.removeAll()
            }
            return (0, "Look straight at me for a moment, nice and calm.")
        }
        let b = baseline!
        samples.append((time, face))
        samples.removeAll { time - $0.t > 3 }

        let dy = face.yaw - b.yaw, dp = face.pitch - b.pitch, dr = face.roll - b.roll
        let gx = face.gazeX - b.gazeX, gy = face.gazeY - b.gazeY
        let open = face.eyeOpen / max(b.eyeOpen, 0.01)

        func swings(_ values: [Double], threshold: Double) -> Int {
            var count = 0, sign = 0
            for v in values where abs(v) > threshold {
                let s = v > 0 ? 1 : -1
                if s != sign { count += 1; sign = s }
            }
            return max(0, count - 1)
        }
        func ratio(_ v: Double, _ target: Double) -> Double { min(1, max(0, v / target)) }

        switch bheda.id {
        case "sama", "d-sama":
            let still = abs(dy) < 0.1 && abs(dp) < 0.12 && abs(dr) < 0.1 && abs(gx) < 0.3
            return (still ? 1 : 0.4, still ? "Beautifully still." : "Bring your head back to centre, eyes ahead.")
        case "udvahita":
            return (ratio(-dp, 0.22), "Lift your chin a little more.")
        case "adhomukha":
            return (ratio(dp, 0.22), "Lower your head a little more.")
        case "paravritta":
            return (ratio(abs(dy), 0.45), "Turn your head further to the side.")
        case "utkshipta":
            return (min(ratio(abs(dy), 0.3), ratio(-dp, 0.15)), "Turn to the side and lift your chin.")
        case "dhuta":
            let n = swings(samples.map { $0.f.yaw - b.yaw }, threshold: 0.18)
            return (ratio(Double(n), 3), "Turn side to side, smoothly.")
        case "kampita":
            let n = swings(samples.map { $0.f.pitch - b.pitch }, threshold: 0.1)
            return (ratio(Double(n), 3), "Nod up and down.")
        case "parivahita":
            let n = swings(samples.map { $0.f.roll - b.roll }, threshold: 0.12)
            return (ratio(Double(n), 3), "Tilt your head side to side, like a gentle sway.")
        case "sachi":
            let headStill = abs(dy) < 0.2
            return (headStill ? ratio(abs(gx), 0.4) : 0.3, headStill ? "Move just your eyes to the side." : "Keep your head facing forward; only the eyes move.")
        case "pralokita":
            let n = swings(samples.map { $0.f.gazeX - b.gazeX }, threshold: 0.3)
            return (ratio(Double(n), 3), "Let your eyes travel side to side.")
        case "ullokita":
            return (ratio(-gy, 0.35), "Lift your eyes a little higher.")
        case "avalokita":
            return (max(ratio(gy, 0.35), ratio(1 - open, 0.3)), "Lower your gaze a little more.")
        case "nimilita":
            let p = open < 0.72 && open > 0.2 ? 1.0 : (open <= 0.2 ? 0.5 : ratio(1 - open, 0.28))
            return (p, open <= 0.2 ? "Open a little; half closed is the aim." : "Let your eyelids lower halfway.")
        case "anuvritta":
            let n = swings(samples.map { $0.f.gazeY - b.gazeY }, threshold: 0.25)
            return (ratio(Double(n), 3), "Glance up, then down, quickly.")
        default:
            // Circular movements are shown with guidance; reward any movement.
            let moved = abs(dy) + abs(dp) + abs(gx) * 0.5
            return (ratio(moved, 0.4), "Move slowly in a full circle.")
        }
    }
}

extension BhedaTracker {
    /// Moving bhedas: which side the user has moved to, -1, 0 or 1, in image
    /// space. Lenient on purpose: a small glide or glance counts.
    func side(_ face: FacePose?, bheda: Bheda) -> Int {
        guard let face, let b = baseline else { return 0 }
        let shift: Double
        switch bheda.id {
        case "sundari":
            // Neck glide: the face slides sideways, measured in face widths.
            shift = Double(face.box.midX - b.box.midX) / Double(max(b.box.width, 0.01)) / 0.08
        case "pralokita":
            shift = (face.gazeX - b.gazeX) / 0.22
        default:
            return 0
        }
        return shift >= 1 ? 1 : (shift <= -1 ? -1 : 0)
    }
}
