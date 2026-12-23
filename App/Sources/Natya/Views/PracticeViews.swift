import SwiftUI

/// Checklist rows shared by the body screens.
struct CheckList: View {
    let checks: [PoseCheck]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(checks) { c in
                HStack(spacing: 10) {
                    Image(systemName: c.passed ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(c.passed ? Color.mangoLeaf : Color.turmeric)
                        .font(.system(size: 14, weight: .semibold))
                    Text(c.label).font(NFont.medium(14)).foregroundStyle(c.passed ? Color.jasmine : Color.jasmine82)
                }
            }
        }
    }
}

// MARK: - 12 Stances

struct StancesView: View {
    @Environment(AppModel.self) private var app
    /// The stance to open on, when chosen from the library.
    var start: BodyChecks.Stance? = nil
    @State private var stance: BodyChecks.Stance = .aramandi
    @State private var evaluation = PoseEvaluation(checks: [], blocker: nil)
    @State private var held: Double = 0
    @State private var last: TimeInterval = 0
    @State private var best: Double = 0
    @State private var coach = SteadyText()
    @State private var gotIt = false
    /// In the stance, forgiving a wobble of half a second when sitting.
    @State private var steady = false
    @State private var lastMatch: TimeInterval = 0

    var body: some View {
        CameraScreen(hint: CommandHint(gesture: "Rise any time to rest")) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    panel
                    Spacer()
                    CoachBubble(face: gotIt || steady ? .faceHappy : .faceDetermined,
                                title: coachTitle,
                                message: coach.shown)
                        .frame(width: 500)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 16) {
                    timerCard
                }
            }
        }
        .onAppear {
            app.thumbsUpEnabled = false
            stance = start ?? (app.store.isMastered("stance:samapadam") ? .aramandi : .samapadam)
            begin()
        }
        .onChange(of: stance) { _, _ in begin() }
        .onChange(of: app.pose.frame.time) { _, t in update(t) }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var coachTitle: String {
        if gotIt { return "Strong and steady." }
        return steady ? "Beautiful, hold it." : "Let's settle in."
    }

    private var bestEver: Double {
        max(best, app.store.state.bestHolds["stance:\(stance.rawValue)"] ?? 0)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            BackLink(label: "All Stances")
            HStack(spacing: 6) {
                ForEach(BodyChecks.Stance.allCases) { s in stanceTab(s) }
            }
            Text(stance.name).font(NFont.display(40)).foregroundStyle(Color.jasmine).tightDisplay(40)
            Text(stance.meaning).font(NFont.heading(17)).foregroundStyle(Color.jasmine82)
            Text(stance.summary).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            stanceDrawing
            Divider().overlay(Color.hairline)
            // The directions always stay; when the camera can't see you they show
            // unticked, with the coach's line under them.
            CheckList(checks: evaluation.checks.isEmpty ? Self.placeholderChecks(stance) : evaluation.checks)
            if let blocker = evaluation.blocker {
                Label(blocker, systemImage: "figure.walk").font(NFont.medium(13)).foregroundStyle(Color.turmeric)
            }
            if let angle = BodyChecks.kneeAngle(app.pose.frame.body) {
                HStack {
                    Text("Knee bend").font(NFont.body(13)).foregroundStyle(Color.jasmine60)
                    Spacer()
                    Text("\(Int(180 - angle))°").font(NFont.semibold(13)).foregroundStyle(Color.jasmine)
                }
            }
        }
        .frame(width: 340, alignment: .leading)
        .frame(minHeight: Self.panelHeight, alignment: .top)
        .glass(radius: 20, padding: 22)
    }

    /// The stance's checks, all unticked, for when no body is in view.
    private static func placeholderChecks(_ s: BodyChecks.Stance) -> [PoseCheck] {
        let pts: [BodyJoint: CGPoint] = [
            .leftShoulder: CGPoint(x: 0.4, y: 0.3), .rightShoulder: CGPoint(x: 0.6, y: 0.3),
            .leftElbow: CGPoint(x: 0.35, y: 0.4), .rightElbow: CGPoint(x: 0.65, y: 0.4),
            .leftWrist: CGPoint(x: 0.35, y: 0.5), .rightWrist: CGPoint(x: 0.65, y: 0.5),
            .leftHip: CGPoint(x: 0.45, y: 0.55), .rightHip: CGPoint(x: 0.55, y: 0.55),
            .leftKnee: CGPoint(x: 0.45, y: 0.72), .rightKnee: CGPoint(x: 0.55, y: 0.72),
            .leftAnkle: CGPoint(x: 0.45, y: 0.9), .rightAnkle: CGPoint(x: 0.55, y: 0.9),
        ]
        return BodyChecks.evaluate(s, BodyPose(points: pts, aspect: 1), handsOnWaist: true).checks
            .map { PoseCheck(id: $0.id, passed: false, weight: $0.weight, nudge: $0.nudge, label: $0.label, finger: $0.finger) }
    }

    /// Loaded once; the panel redraws on every camera frame.
    static let drawings: [BodyChecks.Stance: NSImage] = Dictionary(uniqueKeysWithValues:
        BodyChecks.Stance.allCases.compactMap { s in Res.image("stance-\(s.rawValue)").map { (s, $0) } })

    /// One height for all three stances, so the panel and drawing don't jump between tabs.
    private static let panelHeight: CGFloat = 600

    /// The stance drawing, on a cream ground, inside the panel.
    private var stanceDrawing: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xFDF6E5))
            if let img = Self.drawings[stance] {
                Image(nsImage: img).resizable().interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .padding(.vertical, 8)
            } else {
                SpriteImage(sprite: stance.sprite).padding(8)
            }
        }
        .frame(width: 340, height: 140)
    }

    private func stanceTab(_ s: BodyChecks.Stance) -> some View {
        Button { stance = s } label: {
            HStack(spacing: 5) {
                if app.store.isMastered("stance:\(s.rawValue)") {
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
                }
                Text(s.name)
            }
            .font(NFont.medium(13))
            .foregroundStyle(Color.jasmine)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(stance == s ? Color.sindoor : Color.jasmine.opacity(0.07)))
        }
        .buttonStyle(RowButtonStyle())
    }

    private var timerCard: some View {
        VStack(spacing: 8) {
            Eyebrow(text: "Hold")
            if gotIt {
                ZStack {
                    Circle().fill(Color.mangoLeaf)
                    Image(systemName: "checkmark").font(.system(size: 34, weight: .bold)).foregroundStyle(Color.jasmine)
                }
                .frame(width: 96, height: 96)
                .transition(.scale.combined(with: .opacity))
            } else {
                HoldRing(progress: held / stance.holdTarget,
                         label: steady || held > 0 ? "\(max(1, Int(ceil(stance.holdTarget - held))))s" : "\(Int(stance.holdTarget))s",
                         color: steady ? .mangoLeaf : .sindoor, size: 96)
            }
            Text("Goal \(Int(stance.holdTarget))s, best \(Int(bestEver))s")
                .font(NFont.body(12)).foregroundStyle(Color.jasmine82)
        }
        .frame(width: 156)
        .glass(radius: 18, padding: 16)
    }

    private func begin() {
        held = 0; best = 0; last = 0; gotIt = false; steady = false; lastMatch = 0
        app.store.markTried("stance:\(stance.rawValue)")
        app.noteItem(stance.name)
        app.counterText = stance.name
        coach.force(stance.steps.first ?? "")
        app.coach.say(stance.steps.first ?? "")
    }

    private func update(_ t: TimeInterval) {
        guard !app.paused, !gotIt else { return }
        let sitting = stance != .samapadam
        evaluation = sitting
            ? BodyChecks.evaluateSitting(stance, app.pose.frame.body, holding: held > 0)
            : BodyChecks.evaluate(stance, app.pose.frame.body, handsOnWaist: true)
        if evaluation.isMatch { lastMatch = t }
        steady = evaluation.isMatch || (sitting && held > 0 && t - lastMatch < 0.5)
        let dt = last == 0 ? 0 : min(0.2, t - last)
        last = t
        app.skeletonTint = steady ? .mangoLeaf : .jasmine
        if steady {
            held += dt
            best = max(best, held)
            app.noteHold(held)
            coach.feed(held > stance.holdTarget * 0.6 ? "Nearly there. Breathe, and stay tall." : "Hold it there. You're doing it.", delay: 0.3)
            if held >= stance.holdTarget && !gotIt {
                withAnimation(.spring(duration: 0.4)) { gotIt = true }
                app.skeletonTint = .mangoLeaf
                app.store.markMastered("stance:\(stance.rawValue)")
                app.store.recordHold("stance:\(stance.rawValue)", seconds: held)
                app.noteGotIt(stance.name)
                app.coach.say("\(stance.name), held for \(Int(stance.holdTarget)) seconds. Wonderful.", force: true)
                coach.force(stance == .aramandi
                            ? "Ten seconds, well held. Next time, try 20, then 30."
                            : "\(Int(stance.holdTarget)) seconds. Rise and shake out your legs; you've earned it.")
            }
        } else {
            if held > 0.5 { app.store.recordHold("stance:\(stance.rawValue)", seconds: best) }
            // Sitting: the timer waits two seconds, then runs back gently instead of restarting.
            if !sitting { held = 0 } else if t - lastMatch > 2 { held = max(0, held - dt) }
            if let n = evaluation.nudge, !gotIt {
                let before = coach.shown
                coach.feed(n)
                if coach.shown != before { app.coach.say(coach.shown) }
            }
        }
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        let all = BodyChecks.Stance.allCases
        let i = all.firstIndex(of: stance) ?? 0
        switch e.command {
        case .next: if i + 1 < all.count { stance = all[i + 1] } else { app.finishSession() }
        case .back: if i > 0 { stance = all[i - 1] }
        case .again: begin()
        case .showMe: app.coach.say(stance.steps.joined(separator: " "), force: true)
        default: break
        }
    }
}

