import CoreGraphics
import Foundation

/// Measured state of one hand, independent of any target.
struct HandReading {
    /// 0 (folded into the palm) … 1 (fully straight).
    var straightness: [Finger: CGFloat] = [:]
    var tips: [Finger: CGPoint] = [:]
    var palm: CGFloat = 0.1
    var thumbAway: CGFloat = 0          // thumb tip distance from index base, in palms
    var thumbToRingBase: CGFloat = 0    // in palms
    var thumbSpreadAngle: CGFloat = 0   // degrees between thumb and index directions

    init?(_ hand: HandPose) {
        guard let wrist = hand.m(.wrist), let midMCP = hand.m(.middleMCP) else { return nil }
        palm = max(dist(wrist, midMCP), 0.01)

        let chains: [(Finger, [HandJoint])] = [
            (.thumb, [.thumbCMC, .thumbMP, .thumbIP, .thumbTip]),
            (.index, [.indexMCP, .indexPIP, .indexDIP, .indexTip]),
            (.middle, [.middleMCP, .middlePIP, .middleDIP, .middleTip]),
            (.ring, [.ringMCP, .ringPIP, .ringDIP, .ringTip]),
            (.little, [.littleMCP, .littlePIP, .littleDIP, .littleTip]),
        ]
        for (finger, joints) in chains {
            let pts = joints.compactMap { hand.m($0) }
            guard pts.count == 4 else { continue }
            let length = dist(pts[0], pts[1]) + dist(pts[1], pts[2]) + dist(pts[2], pts[3])
            var s = dist(pts[0], pts[3]) / max(length, 0.0001)
            // A finger curled into the palm brings its tip back towards the wrist.
            if finger != .thumb, dist(wrist, pts[3]) < dist(wrist, pts[1]) { s = min(s, 0.45) }
            straightness[finger] = s
            tips[finger] = pts[3]
        }
        if let tt = hand.m(.thumbTip), let im = hand.m(.indexMCP) {
            thumbAway = dist(tt, im) / palm
        }
        if let tt = hand.m(.thumbTip), let rm = hand.m(.ringMCP) {
            thumbToRingBase = dist(tt, rm) / palm
        }
        if let tc = hand.m(.thumbCMC), let tt = hand.m(.thumbTip),
           let im = hand.m(.indexMCP), let it = hand.m(.indexTip) {
            let a = atan2(tt.y - tc.y, tt.x - tc.x), b = atan2(it.y - im.y, it.x - im.x)
            var d = abs(a - b) * 180 / .pi
            if d > 180 { d = 360 - d }
            thumbSpreadAngle = d
        }
    }

    func s(_ f: Finger) -> CGFloat { straightness[f] ?? 0.5 }

    func gap(_ a: Finger, _ b: Finger) -> CGFloat {
        guard let p = tips[a], let q = tips[b] else { return 1 }
        return dist(p, q) / palm
    }
}

struct HastaCheck: Identifiable {
    let id: String
    let passed: Bool
    let weight: Double
    /// Encouraging instruction to show when this check fails.
    let nudge: String
    /// What the check looks at, shown in the checklist.
    let label: String
    /// Which finger this is about, for highlighting the overlay.
    let finger: Finger?
}

struct HastaResult {
    let score: Double
    let checks: [HastaCheck]
    let hand: HandPose

    var isMatch: Bool { score >= 0.999 }
    var firstNudge: HastaCheck? {
        checks.filter { !$0.passed }.max(by: { $0.weight < $1.weight })
    }
}

enum HastaClassifier {
    // Thresholds on straightness (tip-to-base distance / finger length).
    static let straightMin: CGFloat = 0.86
    static let curvedRange: ClosedRange<CGFloat> = 0.55...0.93
    static let foldedMax: CGFloat = 0.8
    static let curledMax: CGFloat = 0.62
    static let touchMax: CGFloat = 0.36     // in palms
    static let togetherMax: CGFloat = 0.42
    static let apartMin: CGFloat = 0.38
    static let fannedMin: CGFloat = 0.32    // average gap, in palms

    static func evaluate(_ hasta: Hasta, hand: HandPose) -> HastaResult? {
        ([hasta.shape] + hasta.altShapes)
            .compactMap { evaluate(hasta, shape: $0, hand: hand) }
            .max(by: { $0.score < $1.score })
    }

    private static func evaluate(_ hasta: Hasta, shape: HastaShape, hand: HandPose) -> HastaResult? {
        guard let r = HandReading(hand) else { return nil }
        var checks: [HastaCheck] = []

        for f in [Finger.index, .middle, .ring, .little] {
            let st = shape.state(f)
            let v = r.s(f)
            let name = f.name
            let cap = name.prefix(1).uppercased() + name.dropFirst()
            switch st {
            case .straight:
                // Fingers that touch the thumb can't also be perfectly straight.
                checks.append(HastaCheck(id: "\(f)-straight", passed: v >= straightMin, weight: 3,
                                         nudge: "Stretch your \(name) a little taller.", label: "\(cap) straight", finger: f))
            case .curved:
                checks.append(HastaCheck(id: "\(f)-curved", passed: curvedRange.contains(v), weight: 2,
                                         nudge: v > curvedRange.upperBound ? "Soften your \(name) into a gentle curve." : "Open your \(name) a little; just a soft curve.",
                                         label: "\(cap) curved", finger: f))
            case .folded:
                checks.append(HastaCheck(id: "\(f)-folded", passed: v <= foldedMax, weight: 3,
                                         nudge: "Bend your \(name) down a little more.", label: "\(cap) bent", finger: f))
            case .curled:
                checks.append(HastaCheck(id: "\(f)-curled", passed: v <= curledMax, weight: 3,
                                         nudge: "Fold your \(name) into your palm.", label: "\(cap) folded in", finger: f))
            case .bent:
                checks.append(HastaCheck(id: "\(f)-bent", passed: v <= 0.9, weight: 2,
                                         nudge: "Bend your \(name) in a little.", label: "\(cap) bent", finger: f))
            case .open:
                checks.append(HastaCheck(id: "\(f)-open", passed: v >= curvedRange.lowerBound, weight: 2,
                                         nudge: "Let your \(name) open out.", label: "\(cap) open", finger: f))
            case .any:
                break
            }
        }

        switch shape.thumb {
        case .alongside:
            checks.append(HastaCheck(id: "thumb-alongside", passed: r.thumbAway <= 0.75, weight: 2,
                                     nudge: "Bend your thumb in to rest against your palm.", label: "Thumb tucked to the side", finger: .thumb))
        case .out:
            checks.append(HastaCheck(id: "thumb-out", passed: r.thumbAway >= 0.75 && r.thumbSpreadAngle >= 28, weight: 2,
                                     nudge: "Stretch your thumb out, away from your fingers.", label: "Thumb stretched out", finger: .thumb))
        case .across:
            if !shape.touches(.thumb) {
                checks.append(HastaCheck(id: "thumb-across", passed: r.thumbToRingBase <= 0.95 || r.thumbAway <= 0.6, weight: 1.5,
                                         nudge: "Fold your thumb across, over your fingers.", label: "Thumb folded across", finger: .thumb))
            }
        case .up:
            checks.append(HastaCheck(id: "thumb-up", passed: r.s(.thumb) >= 0.85 && r.thumbAway >= 0.6, weight: 3,
                                     nudge: "Raise your thumb up, nice and straight.", label: "Thumb raised", finger: .thumb))
        case .any:
            break
        }

        for (a, b) in shape.touches {
            let g = r.gap(a, b)
            let other = a == .thumb ? b : a
            checks.append(HastaCheck(id: "touch-\(a)-\(b)", passed: g <= touchMax, weight: 3,
                                     nudge: "Bring your \(other.name) to meet your thumb.",
                                     label: "\(other.name.prefix(1).uppercased() + other.name.dropFirst()) touches thumb", finger: other))
        }
        for (a, b) in shape.apart {
            checks.append(HastaCheck(id: "apart-\(a)-\(b)", passed: r.gap(a, b) >= apartMin, weight: 1.5,
                                     nudge: "Open a little space between your \(a.name) and \(b.name).",
                                     label: "Space between \(shortName(a)) and \(shortName(b))", finger: b))
        }
        if shape.together {
            let pairs: [(Finger, Finger)] = [(.index, .middle), (.middle, .ring), (.ring, .little)]
                .filter { shape.state($0.0) != .folded && shape.state($0.1) != .folded }
            let worst = pairs.max(by: { r.gap($0.0, $0.1) < r.gap($1.0, $1.1) })
            let ok = pairs.allSatisfy { r.gap($0.0, $0.1) <= togetherMax }
            checks.append(HastaCheck(id: "together", passed: ok, weight: 1.5,
                                     nudge: worst.map { "Keep your \($0.1.name) close to the others." } ?? "Keep your fingers together.",
                                     label: "Fingers together", finger: worst?.1))
        }

        if shape.gathered || shape.spread {
            // A closed bud hides fingertips, and the tracker drops points it is
            // unsure of, so use the furthest joint still seen on each finger.
            let ends: [[HandJoint]] = [[.indexTip, .indexDIP, .indexPIP], [.middleTip, .middleDIP, .middlePIP],
                                       [.ringTip, .ringDIP, .ringPIP], [.littleTip, .littleDIP, .littlePIP]]
            let thumb = hand.m(.thumbTip) ?? hand.m(.thumbIP)
            let gaps: [CGFloat] = thumb.map { t in ends.compactMap { js in js.lazy.compactMap { hand.m($0) }.first }.map { dist(t, $0) / r.palm } } ?? []
            let mean: CGFloat? = gaps.count >= 2 ? gaps.reduce(0, +) / CGFloat(gaps.count) : nil
            if shape.gathered {
                checks.append(HastaCheck(id: "gathered", passed: (mean ?? 1) <= 0.6, weight: 3,
                                         nudge: "Bring your fingertips together onto your thumb.",
                                         label: "Fingertips together", finger: nil))
            }
            if shape.spread {
                checks.append(HastaCheck(id: "spread", passed: (mean ?? 0) >= 0.8, weight: 3,
                                         nudge: "Open your fingers away from your thumb.",
                                         label: "Fingers open", finger: nil))
            }
        }

        if shape.fanned {
            // Petals tilt and bend, so one finger may be hidden or curled, and the
            // gaps are averaged. Fingers held together average about 0.23.
            let four: [Finger] = [.index, .middle, .ring, .little]
            let open = four.filter { r.tips[$0] != nil && r.s($0) >= curvedRange.lowerBound }.count
            let pairs = zip(four, four.dropFirst()).filter { r.tips[$0.0] != nil && r.tips[$0.1] != nil }
            let mean = pairs.isEmpty ? 0 : pairs.map { r.gap($0.0, $0.1) }.reduce(0, +) / CGFloat(pairs.count)
            let tightest = pairs.min(by: { r.gap($0.0, $0.1) < r.gap($1.0, $1.1) }) ?? (.index, .middle)
            checks.append(HastaCheck(id: "fanned", passed: open >= 3 && pairs.count >= 2 && mean >= fannedMin, weight: 3,
                                     nudge: "Open a little space between your \(tightest.0.name) and \(tightest.1.name).",
                                     label: "Fingers spread", finger: nil))
        }

        let total = checks.reduce(0) { $0 + $1.weight }
        let got = checks.filter(\.passed).reduce(0) { $0 + $1.weight }
        return HastaResult(score: total > 0 ? got / total : 0, checks: checks, hand: hand)
    }

    /// Best result across the visible hands.
    static func best(_ hasta: Hasta, in frame: PoseFrame) -> HastaResult? {
        if let rel = hasta.pair { return evaluatePair(rel, in: frame) }
        return frame.hands.compactMap { evaluate(hasta, hand: $0) }.max(by: { $0.score < $1.score })
    }

    // MARK: Double-hand hastas

    /// Loose checks for two hands. Always returns a result, so the checklist
    /// can show what is missing even before both hands appear.
    static func evaluatePair(_ rel: PairRelation, in frame: PoseFrame) -> HastaResult {
        let hands = frame.hands.filter { HandReading($0) != nil }
        // The frame is unmirrored, so the user's right hand shows on the image's left.
        func isRight(_ h: HandPose) -> Bool {
            switch h.side {
            case .right: return true
            case .left: return false
            case .unknown: return (h[.wrist]?.x ?? 0.5) < 0.5
            }
        }
        var right: HandPose?, left: HandPose?
        if hands.count >= 2 {
            let two = hands.sorted { ($0[.wrist]?.x ?? 0) < ($1[.wrist]?.x ?? 0) }.prefix(2)
            right = two.first; left = two.last
        } else if let h = hands.first {
            if isRight(h) { right = h } else { left = h }
        }

        var checks: [HastaCheck] = [
            HastaCheck(id: "left-seen", passed: left != nil, weight: 2,
                       nudge: "Bring your left hand into view.", label: "Left Hand Seen", finger: nil),
            HastaCheck(id: "right-seen", passed: right != nil, weight: 2,
                       nudge: "Bring your right hand into view.", label: "Right Hand Seen", finger: nil),
        ]
        let both: (HandPose, HandPose, HandReading, HandReading)? = {
            guard let a = right, let b = left, let ra = HandReading(a), let rb = HandReading(b) else { return nil }
            return (a, b, ra, rb)
        }()
        func add(_ id: String, _ label: String, _ weight: Double, _ nudge: String, _ test: (HandPose, HandPose, HandReading, HandReading, CGFloat) -> Bool) {
            let ok = both.map { test($0.0, $0.1, $0.2, $0.3, ($0.2.palm + $0.3.palm) / 2) } ?? false
            checks.append(HastaCheck(id: id, passed: ok, weight: weight, nudge: nudge, label: label, finger: nil))
        }
        /// Furthest joint seen on the middle finger (tips hide when hands press together).
        func middleEnd(_ h: HandPose) -> CGPoint? { h.m(.middleTip) ?? h.m(.middleDIP) ?? h.m(.middlePIP) }
        func meanStraight(_ r: HandReading, _ fs: [Finger]) -> CGFloat { fs.map { r.s($0) }.reduce(0, +) / CGFloat(fs.count) }
        let four: [Finger] = [.index, .middle, .ring, .little]

        switch rel {
        case .palmsTogether:
            add("tips-together", "Fingertips Together", 2, "Bring your fingertips together, pointing up.") { a, b, _, _, palm in
                guard let ta = middleEnd(a), let tb = middleEnd(b), let wa = a.m(.wrist) else { return false }
                return dist(ta, tb) / palm <= 0.6 && ta.y < wa.y
            }
            add("palms-together", "Palms Together", 3, "Press your palms flat, so no gap shows between them.") { a, b, _, _, palm in
                guard let ma = a.m(.middleMCP), let mb = b.m(.middleMCP) else { return false }
                return dist(ma, mb) / palm <= 0.7
            }
        case .handsDown:
            add("hands-down", "Hands Hanging Down", 3, "Let both hands hang down, fingers to the floor.") { a, b, _, _, palm in
                [a, b].allSatisfy { h in
                    guard let t = middleEnd(h), let w = h.m(.wrist) else { return false }
                    return (t.y - w.y) / palm >= 0.5
                }
            }
            add("fingers-long", "Fingers Long", 1.5, "Keep your fingers long, like Pataka.") { _, _, ra, rb, _ in
                meanStraight(ra, four) >= 0.75 && meanStraight(rb, four) >= 0.75
            }
        case .wristsCrossed:
            add("wrists-crossed", "Wrists Crossed", 2, "Cross your wrists, hands opening up and out.") { a, b, _, _, palm in
                guard let wa = a.m(.wrist), let wb = b.m(.wrist), let ta = middleEnd(a), let tb = middleEnd(b) else { return false }
                let wristGap = dist(wa, wb) / palm, tipGap = dist(ta, tb) / palm
                return tipGap > wristGap + 0.3   // any crossing: hands fan out wider than the wrists, wrists may be far apart
            }
            add("mrigashirsha", "Middle Three Fingers Bent", 3, "Bend the middle three fingers on both hands.") { _, _, ra, rb, _ in
                meanStraight(ra, [.index, .middle, .ring]) <= 0.8 && meanStraight(rb, [.index, .middle, .ring]) <= 0.8
            }
        case .fistOnPalm:
            // Whichever hand looks more like Shikhara is the fist.
            let shikhara = HastaLibrary.byID("shikhara")
            func fistScore(_ h: HandPose) -> Double { shikhara.flatMap { evaluate($0, hand: h)?.score } ?? 0 }
            func split(_ a: HandPose, _ b: HandPose, _ ra: HandReading, _ rb: HandReading) -> (fist: HandPose, flat: HandPose, rFlat: HandReading) {
                fistScore(a) >= fistScore(b) ? (a, b, rb) : (b, a, ra)
            }
            add("thumb-up", "Thumb Up On Top", 2, "Make a fist with your thumb standing up.") { a, b, ra, rb, _ in
                fistScore(split(a, b, ra, rb).fist) >= 0.8
            }
            add("palm-open", "Other Palm Flat", 1.5, "Open your other hand flat, palm up.") { a, b, ra, rb, _ in
                meanStraight(split(a, b, ra, rb).rFlat, four) >= 0.75
            }
            add("fist-on-palm", "Fist On Open Palm", 3, "Rest your fist on your open palm.") { a, b, ra, rb, palm in
                let s = split(a, b, ra, rb)
                guard let fw = s.fist.m(.wrist), let fm = s.fist.m(.middleMCP),
                      let pw = s.flat.m(.wrist), let pm = s.flat.m(.middleMCP) else { return false }
                let fist = CGPoint(x: (fw.x + fm.x) / 2, y: (fw.y + fm.y) / 2)
                let flat = CGPoint(x: (pw.x + pm.x) / 2, y: (pw.y + pm.y) / 2)
                return fist.y < flat.y && dist(fist, flat) / palm <= 1.6
            }
        }

        let total = checks.reduce(0) { $0 + $1.weight }
        let got = checks.filter(\.passed).reduce(0) { $0 + $1.weight }
        let hand = right ?? left ?? HandPose(side: .unknown, points: [:], aspect: frame.aspect)
        return HastaResult(score: total > 0 ? got / total : 0, checks: checks, hand: hand)
    }

    /// Thumbs up = Shikhara shape. Used as the "move on" gesture.
    static func isThumbsUp(_ frame: PoseFrame) -> Bool {
        guard let shikhara = HastaLibrary.byID("shikhara") else { return false }
        return frame.hands.contains { hand in
            guard let r = evaluate(shikhara, hand: hand), r.isMatch,
                  let tip = hand[.thumbTip], let base = hand[.thumbMP] else { return false }
            return tip.y < base.y - 0.02   // pointing up in the image
        }
    }

    /// Open palm held up = "pause".
    static func isOpenPalm(_ frame: PoseFrame) -> Bool {
        guard let alapadma = HastaLibrary.byID("alapadma") else { return false }
        return frame.hands.contains { (evaluate(alapadma, hand: $0)?.score ?? 0) >= 0.999 }
    }

    private static func shortName(_ f: Finger) -> String {
        f == .thumb ? "thumb" : f.name.replacingOccurrences(of: " finger", with: "")
    }
}
