import SwiftUI

// MARK: - Drawings

enum NamaskaramArt {
    /// Loaded once; the practice screen redraws on every camera frame.
    static let pictures: [String: NSImage] = Dictionary(
        Namaskaram.steps.compactMap { s in Res.image("namaskaram-\(s.image)").map { (s.image, $0) } },
        uniquingKeysWith: { a, _ in a })
}

/// One pose drawing on its own paper colour, turned to match the mirror.
struct NamaskaramDrawing: View {
    let step: NamaskaramStep
    let mirrored: Bool

    var body: some View {
        ZStack {
            Color(hex: 0xFEF6E9)
            if let img = NamaskaramArt.pictures[step.image] {
                Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    .scaleEffect(x: step.flipped(mirrored: mirrored) ? -1 : 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - 17A The Cards

struct NamaskaramCardsView: View {
    @Environment(AppModel.self) private var app

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 20), count: 5)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(Namaskaram.steps) { s in
                        NamaskaramCard(step: s, mirrored: app.store.settings.mirrored)
                    }
                }
                .padding(.leading, 32).padding(.trailing, 24)
                .padding(.top, 6).padding(.bottom, 20)
                .background(AlwaysVisibleScroller())
            }
            .padding(.trailing, 20)
            // Its own strip, so the button never covers a card.
            HStack {
                Spacer()
                Button("Start Now") { start() }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.trailing, 58).padding(.vertical, 14)
        }
        .padding(.top, 64)   // clear of the top bar
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: 0x3A2A22))
        .onAppear { app.thumbsUpEnabled = false }
        .onChange(of: app.command) { _, e in if e?.command == .next { start() } }
    }

    private func start() { app.go(.namaskaram) }
}

private struct NamaskaramCard: View {
    let step: NamaskaramStep
    let mirrored: Bool

    var body: some View {
        VStack(spacing: 10) {
            NamaskaramDrawing(step: step, mirrored: mirrored)
                .aspectRatio(230.0 / 286.0, contentMode: .fit)
            Text(step.title).font(NFont.display(20)).foregroundStyle(Color(hex: 0x8A0A1F))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.cardCreamLight))
        .overlay(alignment: .topLeading) {
            Text("\(step.id)").font(NFont.bold(16)).foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.sindoor))
                .padding(20)
        }
    }
}

/// macOS hides scroll bars until you scroll. This keeps a slim one in view, so it's
/// clear there are more cards below.
private struct AlwaysVisibleScroller: NSViewRepresentable {
    final class Bar: NSScroller {
        override class var isCompatibleWithOverlayScrollers: Bool { true }
        override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {
            fill(slotRect, NSColor(red: 0.97, green: 0.92, blue: 0.83, alpha: 0.12))
        }
        override func drawKnob() {
            fill(rect(for: .knob), NSColor(red: 0.97, green: 0.92, blue: 0.83, alpha: 0.6))
        }
        override func draw(_ dirtyRect: NSRect) {
            drawKnobSlot(in: rect(for: .knobSlot), highlight: false)
            drawKnob()
        }
        private func fill(_ r: NSRect, _ color: NSColor) {
            let bar = NSRect(x: r.midX - 4, y: r.minY, width: 8, height: r.height)
            color.setFill()
            NSBezierPath(roundedRect: bar, xRadius: 4, yRadius: 4).fill()
        }
    }

    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.apply() }
        }
        func apply() {
            guard let scroll = enclosingScrollView else { return }
            if !(scroll.verticalScroller is Bar) { scroll.verticalScroller = Bar() }
            scroll.scrollerStyle = .legacy
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = false
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ v: Probe, context: Context) { DispatchQueue.main.async { v.apply() } }
}

// MARK: - 17B to 17D Guided Practice

/// Start, a countdown, then one card at a time. Each card waits until the pose is right,
/// then lights up green with a ting.
struct NamaskaramView: View {
    enum Phase { case ready, countdown, steps, done }

    static let countFrom = 5.0
    /// How long a pose is held before it counts.
    static let hold = 0.7

    @Environment(AppModel.self) private var app
    @State private var phase: Phase = .ready
    @State private var remaining = NamaskaramView.countFrom
    @State private var index = 0
    /// A finished card stays on screen, lit green, for a moment.
    @State private var litUntil: TimeInterval? = nil
    @State private var tingAt: CGPoint? = nil
    @State private var stamps = StampDetector()
    @State private var wasLifted: Bool? = nil
    /// A stamp that landed while the hands were off, waiting a moment for them.
    @State private var landedAt: TimeInterval? = nil
    /// The following card's stamp came while this card was still lit.
    @State private var earlyStamp = false
    @State private var goodSince: TimeInterval? = nil
    @State private var goodAt: TimeInterval = 0
    /// Where the hands were when the last card was finished. The following pose only
    /// counts once they have moved, so holding still can never pass a card.
    @State private var handsBefore: [CGPoint]? = nil
    @State private var cardSince: TimeInterval = 0
    @State private var fix: PostureFix? = nil
    @State private var fixSince: TimeInterval? = nil
    @State private var spoke = false
    @State private var offeredSkip = false
    @State private var praised = false
    @State private var seen = false
    @State private var seenChangedAt: TimeInterval = 0
    @State private var lastTime: TimeInterval = 0
    @State private var coachTitle = ""
    @State private var coachLine = ""

    private var total: Int { Namaskaram.steps.count }
    private var step: NamaskaramStep { Namaskaram.steps[min(index, total - 1)] }
    private var lit: Bool { litUntil != nil }
    private var doneCount: Int { phase == .done ? total : index + (lit ? 1 : 0) }

    var body: some View {
        ZStack {
            CameraScreen(hint: hint) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        namePanel
                        Spacer()
                        CoachBubble(face: phase == .done ? .faceHappy : .faceGentle,
                                    title: coachTitle, message: coachLine,
                                    accent: phase == .done ? Color(hex: 0x7FD3A1) : .jasmine,
                                    trailing: countRing)
                            .frame(width: 520)
                    }
                    Spacer()
                    VStack(spacing: 14) {
                        stepCard
                        if phase == .steps { stepButtons }
                    }
                }
            }
            if phase == .countdown { countdownDisc.offset(x: 0, y: 40) }
            if lit, let p = tingAt { tingLabel(at: p) }
        }
        .onAppear {
            // Off throughout: Shikhara with the thumbs up is one of the poses.
            app.thumbsUpEnabled = false
            app.store.markTried("namaskaram")
            app.noteItem("Namaskaram")
            reset()
            say("Ready when you are.", "There\u{2019}s no rush. Each card waits for you.")
        }
        .onChange(of: app.pose.frame.time) { _, t in update(t) }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var hint: CommandHint {
        switch phase {
        case .ready: return CommandHint(gesture: "Clear a little space around you")
        case .countdown: return CommandHint(gesture: "The countdown waits if you step out of view")
        case .steps: return CommandHint(gesture: "Take your time, the card waits for you")
        case .done: return CommandHint(gesture: "Take a breath before you begin")
        }
    }

    // MARK: Panels

    private var namePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Before And After Practice")
            Text("Namaskaram").font(NFont.display(42)).foregroundStyle(Color.jasmine).tightDisplay(42)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(Namaskaram.intro).font(NFont.body(17)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Color.hairline)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(Self.startLines.enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(i + 1)").font(NFont.bold(15)).foregroundStyle(Color.turmeric)
                        Text(line).font(NFont.body(15)).foregroundStyle(Color.jasmine)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if phase == .ready {
                HStack(spacing: 10) {
                    Button("Start") { start() }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                    Button { app.tala.ting() } label: {
                        Label("Hear the Ting", systemImage: "speaker.wave.2")
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            } else if phase == .done {
                HStack(spacing: 10) {
                    Button("Go To Hastas") { app.replace(.hastaLibrary) }.buttonStyle(PrimaryButtonStyle())
                    Button("Again") { start() }.buttonStyle(GhostButtonStyle())
                }
            }
        }
        .frame(width: 320, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    private static let startLines = [
        "Press Start, then step back until I can see you from head to toe.",
        "A 5 second countdown gives you time to stand tall with your feet together.",
        "Follow one card at a time. Each time you get it right, you\u{2019}ll hear a ting.",
    ]

    private var countRing: AnyView? {
        guard phase == .steps || phase == .done else { return nil }
        return AnyView(HoldRing(progress: Double(doneCount) / Double(total), label: "\(doneCount) of \(total)",
                                color: phase == .done ? .mangoLeaf : .sindoor, size: 56))
    }

    private var stepCard: some View {
        let green = phase == .done || lit
        let label: String
        switch phase {
        case .ready, .countdown: label = "Starting Position"
        case .done: label = "Got It"
        case .steps: label = lit ? "Nicely Done" : (fix != nil ? "Almost There" : "Your Turn")
        }
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(spacing: 9) {
            Text(label.uppercased()).font(NFont.eyebrow(12)).tracking(1.6)
                .foregroundStyle(green ? Color(hex: 0x1F7344) : Color.sindoor)
            NamaskaramDrawing(step: step, mirrored: app.store.settings.mirrored)
                .frame(width: 244, height: 340)
            Text(phase == .done ? "Namaskaram" : step.title)
                .font(NFont.display(25)).foregroundStyle(Color(hex: 0x8A0A1F))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(phase == .done ? "Do it again when you finish today." : step.note)
                .font(NFont.body(15)).foregroundStyle(Color.ink.opacity(0.8))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 280)
        .background(shape.fill(Color.cardCreamLight))
        .overlay(shape.strokeBorder(green ? Color.mangoLeaf : Color.clear, lineWidth: 5))
        .compositingGroup()
        .shadow(color: green ? Color.mangoLeaf.opacity(0.8) : .black.opacity(0.28), radius: green ? 22 : 18, y: green ? 0 : 8)
        .animation(.easeOut(duration: 0.12), value: green)
    }

    private var stepButtons: some View {
        HStack(spacing: 10) {
            Button { app.send(.back) } label: { Text("Previous").frame(maxWidth: .infinity) }
                .buttonStyle(GhostButtonStyle())
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.ink.opacity(0.66)))
                .disabled(index == 0)
                .opacity(index == 0 ? 0.45 : 1)
            Button { app.send(.next) } label: { Text("Next").frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(width: 280)
    }

    private var countdownDisc: some View {
        ZStack {
            Circle().fill(Color.ink.opacity(0.78))
            Circle().strokeBorder(Color.jasmine.opacity(0.16), lineWidth: 7)
            Circle().inset(by: 3.5).trim(from: 0, to: remaining / Self.countFrom)
                .stroke(Color.sindoor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(max(1, Int(ceil(remaining))))").font(NFont.display(120)).foregroundStyle(Color.jasmine)
        }
        .frame(width: 210, height: 210)
        .opacity(seen ? 1 : 0.45)
        .allowsHitTesting(false)
    }

    /// Shows when the sound plays, for anyone with the volume low.
    private func tingLabel(at p: CGPoint) -> some View {
        GeometryReader { geo in
            let aspect = app.camera.frameSize.width / max(app.camera.frameSize.height, 1)
            let m = FrameMapper(viewSize: geo.size, imageAspect: aspect, mirrored: app.store.settings.mirrored)
            let q = m.map(p)
            Label("Ting", systemImage: "speaker.wave.2.fill")
                .font(NFont.heading(17)).foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(Color.mangoLeaf))
                .position(x: min(max(q.x + 100, 60), geo.size.width - 60),
                          y: min(max(q.y - 20, 90), geo.size.height - 110))
        }
        .allowsHitTesting(false)
    }

    // MARK: Flow

    private func start() {
        app.coach.stop()
        reset()
        app.tala.prepare()
        phase = .countdown
        say("Step back a little.", "I need to see you from head to toe. Then the countdown begins.")
        app.coach.say("Step away until I can see you from head to toe.", force: true)
    }

    private func reset() {
        phase = .ready
        remaining = Self.countFrom
        index = 0
        litUntil = nil; tingAt = nil
        seen = false; seenChangedAt = 0
        stamps = StampDetector()
        handsBefore = nil
        praised = false
        clearCard()
        app.skeletonTint = .jasmine
    }

    /// Forgets everything about the current card's attempt.
    private func clearCard() {
        wasLifted = nil
        landedAt = nil
        earlyStamp = false
        goodSince = nil; goodAt = 0
        cardSince = lastTime
        spoke = false; offeredSkip = false
        clearFix()
    }

    private func clearFix() {
        fix = nil
        fixSince = nil
        if !app.skeletonWarn.isEmpty { app.skeletonWarn = [] }
    }

    private func say(_ title: String, _ line: String) {
        coachTitle = title
        coachLine = line
    }

    private func update(_ t: TimeInterval) {
        let gap = max(t - lastTime, 0)
        lastTime = t
        guard !app.paused, phase == .countdown || phase == .steps else { return }
        let body = app.pose.frame.body
        trackVisibility(body, t)
        if phase == .countdown { countdown(body, min(gap, 0.2)) } else { practise(body, t) }
    }

    /// Head to ankles while standing. Sitting low hides the legs, so then only the arms matter.
    private func trackVisibility(_ body: BodyPose?, _ t: TimeInterval) {
        let standing: [BodyJoint] = [.leftShoulder, .rightShoulder, .leftHip, .rightHip, .leftAnkle, .rightAnkle]
        let low: [BodyJoint] = [.leftShoulder, .rightShoulder]
        let parts = phase == .steps && step.move.isLow ? low : standing
        let now = body.map { b in parts.allSatisfy { b[$0] != nil } } ?? false
        if now == seen { seenChangedAt = t; return }
        if seenChangedAt == 0 { seenChangedAt = t }
        guard t - seenChangedAt > (now ? 0.4 : 0.8) else { return }
        // Standing up from the floor takes a moment, so don't call it lost straight away.
        if !now, phase == .steps, t - cardSince < 3 { return }
        seen = now
        seenChangedAt = t
        switch (phase, now) {
        case (.countdown, true):
            say("I can see all of you.", "Stand tall, feet together, hands at your chest.")
        case (.countdown, false):
            say("Step back a little.", "I can\u{2019}t see your feet. The countdown will wait.")
        case (_, true):
            say("There you are.", step.ask)
        default:
            stamps = StampDetector()
            clearCard()
            app.skeletonTint = .jasmine
            say("I can\u{2019}t see all of you.", "Come back into view and we\u{2019}ll carry on.")
        }
    }

    private func countdown(_ body: BodyPose?, _ dt: TimeInterval) {
        app.skeletonTint = seen && BodyChecks.namaskaramFix(.start, body) == nil ? .mangoLeaf : .jasmine
        guard seen else { return }
        remaining -= dt
        guard remaining <= 0 else { return }
        phase = .steps
        clearCard()
        app.skeletonTint = .jasmine
        say("Here we go.", step.ask)
        app.coach.say(step.ask, force: true)
    }

    private func practise(_ body: BodyPose?, _ t: TimeInterval) {
        if let until = litUntil {
            // Watch the feet while a card is lit, so a quick second stamp still counts.
            if stamps.update(body, time: t), index + 1 < total {
                let move = Namaskaram.steps[index + 1].move
                if move.isStamp, stamps.lastLeft == (move == .stampLeft) { earlyStamp = true }
            }
            if t > until {
                let early = earlyStamp
                moveOn()
                if early { landedAt = t }
            }
            return
        }
        guard seen else { return }
        let wrong = BodyChecks.namaskaramFix(step.move, body)
        if wrong == nil { goodAt = t }
        let good = t - goodAt < 0.25   // forgive a flicker of a few frames

        if step.move.isStamp {
            stamp(body, t, wrong: wrong, good: good)
        } else {
            _ = stamps.update(body, time: t)
            let moved = handsMoved(body)
            if good, moved {
                let since = goodSince ?? t
                goodSince = since
                if t - since >= Self.hold, !lastAskPlaying(t) { complete(body, t); return }
            } else {
                goodSince = nil
            }
            app.skeletonTint = good && moved ? .mangoLeaf : .jasmine
            hint(good ? nil : wrong, t)
        }

        // Nobody should ever be stuck on a card the camera can't read.
        if !offeredSkip, t - cardSince > 20 {
            offeredSkip = true
            say("Take your time.", "If I\u{2019}m not seeing it, press the right arrow key to move on.")
        }
    }

    /// The last card waits for the coach to finish asking for it, because the praise that
    /// follows would cut her off. Never waits longer than a few seconds.
    private func lastAskPlaying(_ t: TimeInterval) -> Bool {
        index + 1 == total && app.coach.isSpeaking && t - cardSince < 6
    }

    private func handsMoved(_ body: BodyPose?) -> Bool {
        guard let before = handsBefore else { return true }
        guard let now = BodyChecks.wristPlaces(body) else { return false }
        guard zip(before, now).contains(where: { dist($0, $1) > 0.25 }) else { return false }
        handsBefore = nil
        return true
    }

    private func stamp(_ body: BodyPose?, _ t: TimeInterval, wrong: PostureFix?, good: Bool) {
        let wantLeft = step.move == .stampLeft
        let landed = stamps.update(body, time: t)
        let lifted = stamps.liftedLeft
        defer { wasLifted = lifted }
        if let side = lifted, side != wasLifted, side != wantLeft {
            clearFix()
            say("That was your \(side ? "left" : "right") foot.", "Try the \(side ? "right" : "left").")
        }
        if landed, stamps.lastLeft == wantLeft { landedAt = t }
        if let at = landedAt {
            if good { complete(body, t); return }
            if t - at > 0.4 {
                landedAt = nil
                show(wrong, title: "So close!")
            }
        } else {
            hint(good ? nil : wrong, t)
        }
    }

    /// Gives people time to move into the pose before mentioning what's missing.
    private func hint(_ wrong: PostureFix?, _ t: TimeInterval) {
        guard let wrong else {
            if fix != nil { clearFix(); say("That\u{2019}s it!", "Hold it for a moment.") }
            fixSince = nil
            return
        }
        guard !offeredSkip else { return }
        let since = fixSince ?? t
        fixSince = since
        guard t - cardSince > 3, t - since > 0.6, fix != wrong else { return }
        show(wrong, title: "Almost there.")
    }

    private func show(_ wrong: PostureFix?, title: String) {
        guard let wrong else { return }
        fix = wrong
        app.skeletonWarn = wrong.joints
        say(title, wrong.message)
        // One spoken correction a card is enough.
        if !spoke, !wrong.spoken.isEmpty {
            spoke = true
            app.coach.say(wrong.spoken)
        }
    }

    private func complete(_ body: BodyPose?, _ t: TimeInterval) {
        clearFix()
        app.skeletonTint = .mangoLeaf
        app.tala.ting()
        if step.move.isStamp {
            tingAt = body?[step.move == .stampLeft ? .leftAnkle : .rightAnkle]
        } else if let l = body?[.leftWrist], let r = body?[.rightWrist] {
            tingAt = CGPoint(x: (l.x + r.x) / 2, y: min(l.y, r.y))
        } else {
            tingAt = nil
        }
        litUntil = t + 1.0
        handsBefore = BodyChecks.wristPlaces(body)
        if index + 1 < total {
            say("Lovely!", Namaskaram.steps[index + 1].ask)
        } else {
            praise()
        }
    }

    /// Goes to the following card, or finishes after the last one.
    private func moveOn() {
        litUntil = nil
        tingAt = nil
        guard index + 1 < total else { finish(); return }
        index += 1
        clearCard()
        app.skeletonTint = .jasmine
        coachLine = step.ask
        app.coach.say(step.ask, force: true)
    }

    private func finish() {
        phase = .done
        clearFix()
        app.skeletonTint = .mangoLeaf
        app.store.markMastered("namaskaram")
        app.noteGotIt("Namaskaram")
        praise()
    }

    /// Starts with the last ting, and only once, even when the last card is skipped.
    private func praise() {
        guard !praised else { return }
        praised = true
        say("Lovely work!", "That\u{2019}s your Namaskaram. You\u{2019}re ready to dance.")
        app.coach.say("Lovely work! That\u{2019}s your Namaskaram. You\u{2019}re ready to dance.", force: true)
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next:
            switch phase {
            case .ready: start()
            case .countdown: break
            case .steps:
                handsBefore = nil
                moveOn()
                if phase == .steps { say("On we go.", step.ask) }
            case .done: app.replace(.hastaLibrary)
            }
        case .back:
            guard phase == .steps, index > 0 else { return }
            litUntil = nil; tingAt = nil
            handsBefore = nil; praised = false
            index -= 1
            clearCard()
            app.skeletonTint = .jasmine
            say("Once more.", step.ask)
        case .again: start()
        case .showMe: app.coach.say(step.ask, force: true)
        default: break
        }
    }
}
