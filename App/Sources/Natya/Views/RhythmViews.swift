import SwiftUI

// MARK: - 15 Adavus, One Card At A Time

/// Start, a countdown, then one step card at a time. The cards follow the dancer's
/// body, never a beat, and the ting plays only when a step lands correctly.
struct AdavuView: View {
    enum Phase { case ready, countdown, steps, rhythm, done }

    /// First speed follows the dancer. Second and third play steady tings to dance along to.
    enum Speed: Int, CaseIterable {
        case first = 1, second = 2, third = 4
        var name: String {
            switch self {
            case .first: return "First"
            case .second: return "Second"
            case .third: return "Third"
            }
        }
        /// Strikes in one group, as shown on the card.
        var tings: Int { rawValue }
        /// Measured from the user's own claps on 2026-12-16: second 2.05, third 3.6.
        var perSecond: Double {
            switch self {
            case .first: return 1
            case .second: return 2
            case .third: return 3.6
            }
        }
    }

    static let target = 8
    static let countFrom = 5.0
    /// Second and third speed: four rounds of eight counts.
    static let strikes = 32
    /// Softer tings that count the dancer in.
    static let leadIn = 4

    @Environment(AppModel.self) private var app
    @State private var adavuIndex = 0
    @State private var phase: Phase = .ready
    @State private var speed: Speed = .first
    @State private var roundLeft = 0.0
    @State private var remaining = AdavuView.countFrom
    /// The card being asked for: 0 right out, 1 right down, 2 left out, 3 left down.
    @State private var stage = 0
    @State private var done = 0
    /// A finished card stays on screen, lit green, for a moment.
    @State private var litStage: Int? = nil
    @State private var litUntil: TimeInterval = 0
    /// Where the foot landed, while the "Ting" label shows.
    @State private var tingAt: CGPoint? = nil
    @State private var stamps = StampDetector()
    @State private var stretches = StretchDetector()
    @State private var wasMoving: Bool? = nil
    /// What to fix in the posture, once it has lasted long enough to mention.
    @State private var fix: PostureFix? = nil
    @State private var fixSince: TimeInterval? = nil
    @State private var postureOKAt: TimeInterval = 0
    @State private var postureOffAt: TimeInterval = 0
    @State private var spokeAt: TimeInterval = 0
    @State private var wasCountingIn = false
    /// A strike that landed while the posture was off, waiting a moment for it to settle.
    /// Natadavu: when to call the leg back in.
    @State private var comeBackAt: TimeInterval?
    @State private var landedAt: TimeInterval? = nil
    @State private var seen = false
    @State private var seenChangedAt: TimeInterval = 0
    @State private var inPosition = false
    @State private var lastTime: TimeInterval = 0
    @State private var coachTitle = ""
    @State private var coachLine = ""

    private var adavu: Adavu { Adavus.all[adavuIndex] }
    private var roundSeconds: Double { Double(Self.strikes) / speed.perSecond }
    private var leadSeconds: Double { Double(Self.leadIn) / speed.perSecond }
    private var countingIn: Bool { phase == .rhythm && roundLeft > roundSeconds }
    private var isNata: Bool { adavu.kind == .natadavu }
    private var limb: String { isNata ? "leg" : "foot" }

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
                    stepCard
                }
            }
            if phase == .countdown { countdownDisc.offset(x: 262, y: 40) }
            if litStage != nil, let p = tingAt { tingLabel(at: p) }
        }
        .onAppear {
            app.thumbsUpEnabled = false
            begin()
        }
        .onChange(of: adavuIndex) { _, _ in
            // A new adavu always starts with its slow, guided steps.
            speed = .first
            begin()
        }
        .onChange(of: speed) { _, _ in begin() }
        .onChange(of: app.paused) { _, p in app.tala.holdRun(p) }
        .onDisappear { app.tala.endRun() }
        .onChange(of: app.pose.frame.time) { _, t in update(t) }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var hint: CommandHint {
        switch phase {
        case .ready: return CommandHint(gesture: "Clear a little space around you")
        case .countdown: return CommandHint(gesture: "The countdown waits if you step out of view")
        case .steps: return CommandHint(gesture: "Take your time, the card waits for you")
        case .rhythm: return CommandHint(gesture: "Stay low and enjoy the rhythm")
        case .done: return CommandHint(gesture: "Stand up and shake out your legs")
        }
    }

    // MARK: Name panel

    private var namePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Adavu \(String(format: "%02d", adavuIndex + 1))")
            Text(adavu.name).font(NFont.display(44)).foregroundStyle(Color.jasmine).tightDisplay(44)
            Text(adavu.meaning).font(NFont.heading(18)).foregroundStyle(Color.jasmine82)
            HStack(spacing: 6) {
                ForEach(Array(Adavus.all.enumerated()), id: \.offset) { i, a in
                    Button { adavuIndex = i } label: { Chip(text: a.name, selected: i == adavuIndex) }
                        .buttonStyle(RowButtonStyle())
                }
            }
            Divider().overlay(Color.hairline)
            HStack(spacing: 6) {
                Text("Speed").font(NFont.body(15)).foregroundStyle(Color.jasmine).frame(width: 50, alignment: .leading)
                ForEach(Speed.allCases, id: \.self) { s in
                    Button { speed = s } label: { Chip(text: s.name, selected: s == speed) }
                        .buttonStyle(RowButtonStyle())
                }
            }
            // The instructions stay up the whole time, so they can be read mid-practice.
            VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(startLines.enumerated()), id: \.offset) { i, line in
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
                    Button { hearTing() } label: {
                        Label("Hear the Ting", systemImage: "speaker.wave.2")
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            } else if phase == .done {
                HStack(spacing: 10) {
                    Button("Try \(other.name)") { tryOther() }.buttonStyle(PrimaryButtonStyle())
                    Button("Again") { start() }.buttonStyle(GhostButtonStyle())
                }
            }
        }
        .frame(width: 320, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    /// First speed plays one ting. The others play four seconds at their own speed.
    private func hearTing() {
        if speed == .first { app.tala.ting() } else { app.tala.run(perSecond: speed.perSecond, count: speed.tings * 4) }
    }

    /// What to do on the tings, at second and third speed.
    private var strikeLine: String {
        switch (isNata, speed) {
        case (false, .third): return "Strike right, left, right, left, one strike on each ting."
        case (false, _): return "Strike right, then left, one strike on each ting."
        case (true, .third): return "Strike your leg and hand out together, palm up: right, left, right, left. One strike on each ting."
        case (true, _): return "Strike your right leg and right hand out together, palm up, then your left. One strike on each ting."
        }
    }

    private var startLines: [String] {
        if speed != .first {
            return ["Press Start and step back. You get 5 seconds to settle into Aramandi, \(isNata ? "arms out, palms down" : "hands on your waist").",
                    strikeLine + (speed == .second ? " That\u{2019}s two tings every second." : " It\u{2019}s nearly twice as fast as second speed."),
                    isNata ? "Come back to Aramandi between strikes, and match every ting." : "Hold your pose and match every ting."]
        }
        return ["Press Start, then step back until I can see you from head to toe.",
         "A 5 second countdown gives you time to settle into Aramandi, \(isNata ? "arms out in Tripataka, palms down" : "hands on your waist").",
         "Follow the card, \(isNata ? "right leg and right hand" : "right foot") first. Each time you get it right, you\u{2019}ll hear a ting."]
    }

    private var other: Adavu { Adavus.all[(adavuIndex + 1) % Adavus.all.count] }
    private func tryOther() { adavuIndex = (adavuIndex + 1) % Adavus.all.count }

    private var countRing: AnyView? {
        if phase == .rhythm {
            if countingIn {
                return AnyView(HoldRing(progress: 0, label: "\(max(1, Int(ceil((roundLeft - roundSeconds) * speed.perSecond))))",
                                        color: .sindoor, size: 54))
            }
            return AnyView(HoldRing(progress: 1 - roundLeft / roundSeconds, label: "\(min(Self.strikes, Int((roundSeconds - roundLeft) * speed.perSecond) + 1))",
                                    color: .sindoor, size: 54))
        }
        guard speed == .first, phase == .steps || phase == .done else { return nil }
        return AnyView(HoldRing(progress: Double(done) / Double(Self.target), label: "\(done) of \(Self.target)",
                                color: phase == .done ? .mangoLeaf : .sindoor, size: 54))
    }

    // MARK: Step card

    private struct Card {
        var label: String
        let image: String
        let title: String
        let note: String
    }

    private var card: Card {
        let rest = isNata ? "natadavu-rest" : "tatadavu-stamp"
        switch phase {
        case .ready, .countdown:
            return Card(label: "Starting Position", image: rest, title: "Aramandi",
                        note: isNata ? "Arms out in Tripataka, palms down." : "Hands on your waist, elbows out.")
        case .rhythm:
            return Card(label: "\(speed.name) Speed", image: rest, title: "Match Every Ting",
                        note: speed == .second ? "Two tings every second." : "Nearly twice as fast as second speed.")
        case .done:
            return Card(label: speed == .first ? "Got It" : "\(speed.name) Speed", image: rest, title: adavu.name,
                        note: speed == .first ? "Eight steps, right and left." : "Right and left, with every ting.")
        case .steps:
            let s = litStage ?? stage
            let left = s >= 2, landing = s % 2 == 1
            let side = left ? "Left" : "Right"
            let label = litStage != nil ? "Nicely Done" : (fix != nil ? "Almost There" : "Your Turn")
            // After one round each side, the notes get shorter.
            let ask = done < 2 ? "I can\u{2019}t see your toes, so you check: " : "You check: "
            // The dancer in the drawings faces us, but the camera works like a mirror.
            // Swap the sides so the card moves on the same side as the reflection.
            let drawn = left != app.store.settings.mirrored ? "left" : "right"
            if isNata {
                return landing
                    ? Card(label: label, image: rest, title: "Back to Rest", note: "Aramandi, both palms down.")
                    : Card(label: label, image: "natadavu-stretch-\(drawn)", title: "Stretch \(side) Leg",
                           note: "\(side) palm turns up. \(ask)heel down, toes up.")
            }
            return landing
                ? Card(label: label, image: rest, title: "Strike Down", note: "\(ask)whole foot flat.")
                : Card(label: label, image: "tatadavu-lift-\(drawn)", title: "Lift \(side) Foot", note: "Just a little off the floor.")
        }
    }

    /// Loaded once; the screen redraws on every camera frame.
    private static let pictures: [String: NSImage] = Dictionary(uniqueKeysWithValues:
        ["tatadavu-stamp", "tatadavu-lift-right", "tatadavu-lift-left",
         "natadavu-rest", "natadavu-stretch-right", "natadavu-stretch-left"]
            .compactMap { n in Res.image("adavu-\(n)").map { (n, $0) } })

    private var stepCard: some View {
        let c = card
        let lit = phase == .done || (phase == .steps && litStage != nil) || (phase == .rhythm && seen && fix == nil)
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(spacing: 9) {
            Text(c.label.uppercased()).font(NFont.eyebrow(12)).tracking(1.6)
                .foregroundStyle(lit ? Color(hex: 0x1F7344) : Color.sindoor)
            if phase == .rhythm {
                sideTiles
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFDF6E5))
                    if let img = Self.pictures[c.image] {
                        Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                    }
                }
                .frame(width: 244, height: isNata ? 250 : 360)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Text(c.title).font(NFont.display(25)).foregroundStyle(Color(hex: 0x8A0A1F))
            Text(c.note).font(NFont.body(15)).foregroundStyle(Color.ink.opacity(0.8))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: phase == .rhythm ? 410 : 280)
        .background(shape.fill(Color.cardCreamLight))
        .overlay(shape.strokeBorder(lit ? Color.mangoLeaf : Color.clear, lineWidth: 5))
        .shadow(color: lit ? Color.mangoLeaf.opacity(0.8) : .black.opacity(0.28), radius: lit ? 22 : 18, y: lit ? 0 : 8)
        .animation(.easeOut(duration: 0.12), value: lit)
    }

    /// Left and right side by side. Each lights up on its ting and goes dark before the
    /// next one, which is the moment to settle. They sit on the same side as the reflection.
    private var sideTiles: some View {
        let mirrored = app.store.settings.mirrored
        return TimelineView(.animation(minimumInterval: 1.0 / 60)) { _ in
            let litLeft = app.tala.runTing.map { $0 % 2 == 1 }
            HStack(spacing: 10) {
                ForEach(mirrored ? [true, false] : [false, true], id: \.self) { left in
                    sideTile(left: left, drawn: left != mirrored ? "left" : "right", on: litLeft == left)
                }
            }
        }
    }

    private func sideTile(left: Bool, drawn: String, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let quiet = Color(hex: 0xEBDCC3)
        return VStack(spacing: 8) {
            ZStack {
                shape.fill(Color(hex: 0xFDF6E5))
                if let img = Self.pictures[isNata ? "natadavu-stretch-\(drawn)" : "tatadavu-lift-\(drawn)"] {
                    Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit).padding(4)
                }
            }
            .frame(width: 180, height: isNata ? 190 : 276)
            .clipShape(shape)
            .overlay(shape.strokeBorder(on ? Color.sindoor : quiet, lineWidth: 4))
            Text(left ? "Left" : "Right").font(NFont.bold(17))
                .foregroundStyle(on ? Color.white : Color.ink.opacity(0.8))
                .padding(.horizontal, 22).padding(.vertical, 6)
                .background(Capsule().fill(on ? Color.sindoor : quiet))
        }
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
                .position(x: min(max(q.x + 90, 60), geo.size.width - 60),
                          y: min(max(q.y - 30, 60), geo.size.height - 110))
        }
        .allowsHitTesting(false)
    }

    // MARK: Flow

    /// Shows the starting screen for the chosen adavu.
    private func begin() {
        app.coach.stop()
        app.store.markTried("adavu:\(adavu.id)")
        app.noteItem(adavu.name)
        app.counterText = nil
        reset()
        phase = .ready
        if speed == .first {
            say("Ready when you are.", "There\u{2019}s no rush. Each card waits for you.")
        } else {
            say("Listen first.", "Tap Hear the Ting to feel the speed, then press Start.")
        }
    }

    private func start() {
        app.coach.stop()
        reset()
        app.tala.prepare()
        phase = .countdown
        say("Step back a little.", "I need to see you from head to toe. Then the countdown begins.")
        app.coach.say("Step back until I can see you from head to toe.", force: true)
    }

    private func reset() {
        app.tala.endRun()
        roundLeft = roundSeconds
        remaining = Self.countFrom
        stage = 0; done = 0
        litStage = nil; tingAt = nil
        seen = false; seenChangedAt = 0
        inPosition = false
        resetDetectors()
        app.skeletonTint = .jasmine
    }

    private func resetDetectors() {
        stamps = StampDetector()
        stretches = StretchDetector()
        wasMoving = nil
        landedAt = nil
        comeBackAt = nil
        postureOKAt = 0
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
        let dt = min(max(t - lastTime, 0), 0.2)
        lastTime = t
        guard !app.paused, phase == .countdown || phase == .steps || phase == .rhythm else { return }
        let body = app.pose.frame.body
        trackVisibility(body, t)
        switch phase {
        case .countdown: countdown(body, dt)
        case .rhythm: rhythm(body, t, dt)
        default: step(body, t)
        }
    }

    /// Head to ankles in view, ignoring a flicker of a few frames.
    private func trackVisibility(_ body: BodyPose?, _ t: TimeInterval) {
        let parts: [BodyJoint] = [.leftShoulder, .rightShoulder, .leftHip, .rightHip, .leftAnkle, .rightAnkle]
        let now = body.map { b in parts.allSatisfy { b[$0] != nil } } ?? false
        if now == seen { seenChangedAt = t; return }
        if seenChangedAt == 0 { seenChangedAt = t }
        guard t - seenChangedAt > (now ? 0.4 : 0.8) else { return }
        seen = now
        seenChangedAt = t
        switch (phase, now) {
        case (.rhythm, true):
            say("There you are!", "Hold your pose and match every ting.")
        case (.rhythm, false):
            clearFix()
            say("Keep going!", "Step back a little so I can see all of you.")
        case (.countdown, true) where speed != .first:
            say("I can see all of you.", "Settle into Aramandi. The tings begin after the countdown.")
        case (.countdown, true):
            say("I can see all of you.", "Settle into Aramandi. We\u{2019}ll begin with your right \(limb).")
        case (.countdown, false):
            say("Step back a little.", "I can\u{2019}t see your feet. The countdown will wait.")
        case (.steps, true):
            say("There you are.", ask)
        default:
            // Lost mid-step: ask for the whole step again, and keep the count.
            resetDetectors()
            if stage % 2 == 1 { stage -= 1 }
            say("I can\u{2019}t see all of you.", "Come back into view and we\u{2019}ll carry on.")
        }
    }

    private func countdown(_ body: BodyPose?, _ dt: TimeInterval) {
        readPosition(body)
        app.skeletonTint = seen && inPosition ? .mangoLeaf : .jasmine
        guard seen else { return }
        // Learn the resting height of both feet before the first step.
        _ = stamps.update(body, time: lastTime)
        stretches.update(body, time: lastTime)
        remaining -= dt
        guard remaining <= 0 else { return }
        if stamps.liftedLeft != nil { stamps = StampDetector() }
        if stretches.stretchedLeft != nil { stretches = StretchDetector() }
        if speed != .first { startRhythm(); return }
        phase = .steps
        app.skeletonTint = .jasmine
        say("Here we go.", ask)
        app.coach.say(isNata ? ask : call, force: true)
    }

    private func readPosition(_ body: BodyPose?) {
        guard let b = body else { inPosition = false; return }
        let upper = isNata ? BodyChecks.armsOutCheck(b) : BodyChecks.handsOnWaistCheck(b)
        inPosition = upper.passed && BodyChecks.lowFix(b, movingLeft: nil) == nil
    }

    /// What the current card asks for, as a sentence.
    private var ask: String {
        let side = stage >= 2 ? "left" : "right"
        if stage % 2 == 0 { return isNata ? "Stretch your \(side) leg, and turn your \(side) palm up." : "Lift your \(side) foot." }
        return isNata ? "Come back to Aramandi." : "Strike your \(side) foot down flat."
    }

    /// The same, said aloud in a word or two, so it ends before the next step.
    private var call: String {
        let side = stage >= 2 ? "left" : "right"
        if stage % 2 == 0 { return isNata ? "Stretch \(side)." : "Lift \(side)." }
        return isNata ? "Come back." : "Strike."
    }

    private func step(_ body: BodyPose?, _ t: TimeInterval) {
        if litStage != nil, t > litUntil {
            litStage = nil
            tingAt = nil
            app.skeletonTint = .jasmine
            if done >= Self.target { finish(); return }
        }
        guard seen, done < Self.target else { return }
        if let at = comeBackAt, t >= at {
            comeBackAt = nil
            app.coach.say(call, force: true)
        }

        let landed = isNata ? stretches.update(body, time: t) : stamps.update(body, time: t)
        let moving = isNata ? stretches.stretchedLeft : stamps.liftedLeft
        if isNata, moving != wasMoving { postureOKAt = 0 }
        defer { wasMoving = moving }

        let wrong = isNata ? BodyChecks.natadavuFix(body, stretchedLeft: moving) : BodyChecks.tatadavuFix(body, liftedLeft: moving)
        if wrong == nil { postureOKAt = t }
        // Forgive a flicker of a few frames, nothing longer.
        let good = t - postureOKAt < 0.2
        let wantLeft = stage >= 2

        if stage % 2 == 0 {
            // Out: the right limb is up or stretched, and the whole posture is right.
            // Checked on every frame, so fixing the posture mid-step still counts.
            if moving == wantLeft {
                if good { complete(body, t, left: wantLeft) } else { hint(wrong, t) }
            } else {
                if moving == nil {
                    fixSince = nil
                    if wrong == nil, fix != nil {
                        clearFix()
                        say("That\u{2019}s better.", ask)
                    }
                }
                if let side = moving, side != wasMoving {
                    clearFix()
                    say("That was your \(side ? "left" : "right") \(limb).", "Try the \(side ? "right" : "left").")
                }
            }
        } else if isNata {
            if moving == nil {
                if good { complete(body, t, left: wantLeft) } else { hint(wrong, t) }
            } else if moving == !wantLeft {
                guard good else { hint(wrong, t); return }
                // Straight to the other side: count the return, and ting for this strike.
                // After the last return there is no next strike, so the return is enough.
                if done + 1 < Self.target {
                    done += 1
                    stage = (stage + 1) % 4
                }
                complete(body, t, left: !wantLeft)
            }
        } else {
            if landed, stamps.lastLeft == wantLeft { landedAt = t }
            guard let at = landedAt else { return }
            if good {
                complete(body, t, left: wantLeft)
            } else if t - at > 0.4 {
                // The strike came with the posture off, so ask for the whole step again.
                landedAt = nil
                stage -= 1
                show(wrong, title: "So close!")
            }
        }
    }

    /// Mentions a posture fix once it has lasted a moment.
    private func hint(_ wrong: PostureFix?, _ t: TimeInterval) {
        guard let wrong else { return }
        let since = fixSince ?? t
        fixSince = since
        if t - since > 0.4, fix != wrong { show(wrong, title: "So close!") }
    }

    private func show(_ wrong: PostureFix?, title: String, aloud: Bool = true) {
        guard let wrong else { return }
        fix = wrong
        app.skeletonWarn = wrong.joints
        say(title, wrong.message)
        if aloud, !wrong.spoken.isEmpty { app.coach.say(wrong.spoken, force: phase == .rhythm) }
    }

    // MARK: Second and third speed

    private func startRhythm() {
        phase = .rhythm
        clearFix()
        stretches = StretchDetector()
        postureOffAt = 0
        spokeAt = 0
        roundLeft = roundSeconds + leadSeconds
        wasCountingIn = true
        say("Here we go!", "Listen to four soft tings, then strike right.")
        app.tala.run(perSecond: speed.perSecond, count: Self.strikes, lead: Self.leadIn)
    }

    /// The tings never wait. A posture that slips for about a second gets a short correction.
    private func rhythm(_ body: BodyPose?, _ t: TimeInterval, _ dt: TimeInterval) {
        let total = roundSeconds + leadSeconds
        if let e = app.tala.runElapsed { roundLeft = max(0, total - e) } else { roundLeft = max(0, roundLeft - dt) }
        if roundLeft <= 0 { finishRhythm(); return }
        app.tala.soften(app.coach.isSpeaking)
        app.skeletonTint = seen ? .mangoLeaf : .jasmine
        if wasCountingIn, !countingIn {
            wasCountingIn = false
            say("You\u{2019}ve got this!", "Hold your pose and match every ting.")
        }
        if isNata { stretches.update(body, time: t) }
        guard seen, !countingIn else { return }

        let wrong = BodyChecks.stayingLowFix(body)
            ?? (isNata ? BodyChecks.armsFix(body, stretchedLeft: stretches.stretchedLeft) : BodyChecks.handsOnWaistFix(body))
        if let wrong {
            postureOffAt = t
            let since = fixSince ?? t
            fixSince = since
            guard t - since > 1, fix?.joints != wrong.joints else { return }
            // At most one spoken correction in every eight strikes.
            let quiet = t - spokeAt < 8 / speed.perSecond
            show(wrong, title: "Lovely energy!", aloud: !quiet)
            if !quiet { spokeAt = t }
        } else if t - postureOffAt > 0.4 {
            fixSince = nil
            if fix != nil {
                clearFix()
                say("That\u{2019}s it!", "Hold your pose and match every ting.")
            }
        }
    }

    private func finishRhythm() {
        app.tala.endRun()
        clearFix()
        phase = .done
        app.skeletonTint = .mangoLeaf
        say("Lovely rhythm!", speed == .second ? "Rest a moment. Go again, or try third speed." : "Rest a moment. Go again, or try \(other.name) next.")
    }

    /// The card's step was seen: light it up, then move to the next one.
    private func complete(_ body: BodyPose?, _ t: TimeInterval, left: Bool) {
        let landing = stage % 2 == 1
        clearFix()
        landedAt = nil
        litStage = stage
        litUntil = t + 0.6
        app.skeletonTint = .mangoLeaf
        // The ting marks a foot meeting the floor: every strike, and the heel both ways.
        if landing || isNata {
            app.tala.ting()
            tingAt = body?[left ? .leftAnkle : .rightAnkle]
        } else {
            tingAt = nil
        }
        if landing { done += 1 }
        stage = (stage + 1) % 4
        if landing {
            readPosition(body)
            if done < Self.target {
                say(inPosition ? "That\u{2019}s it!" : "Lovely. Stay low in Aramandi.", ask)
            }
        } else {
            say(isNata ? "Lovely stretch." : "Lovely lift.", ask)
        }
        // The coach calls every step, not just the first.
        // In Natadavu, "Come back" waits, so there's time to hold the stretch.
        comeBackAt = isNata && !landing ? t + 1.5 : nil
        if comeBackAt == nil, done < Self.target { app.coach.say(call, force: true) }
    }

    private func finish() {
        phase = .done
        app.skeletonTint = .mangoLeaf
        app.store.markMastered("adavu:\(adavu.id)")
        app.noteGotIt(adavu.name)
        say("Eight steps done. Lovely.", "Rest a moment. Go again, or try \(other.name) next.")
        app.coach.say("Eight steps done. Lovely.", force: true)
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next:
            if phase == .ready { start() } else if phase == .done { tryOther() }
        case .again: start()
        case .showMe: app.coach.say(adavu.steps.joined(separator: " "), force: true)
        default: break
        }
    }
}

// MARK: - 15 Warm-Up

struct WarmUpView: View {
    enum Phase { case ready, countdown, moving }
    static let countFrom = 5.0

    @Environment(AppModel.self) private var app
    @State private var phase: Phase = .ready
    @State private var countdown = WarmUpView.countFrom
    @State private var index = 0
    @State private var elapsed: Double = 0
    @State private var running = true
    @State private var finished = false
    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    private var ex: WarmUpExercise { WarmUp.routine[index] }
    private var remainingTotal: Double {
        WarmUp.routine[index...].reduce(0) { $0 + $1.seconds } - elapsed
    }

    var body: some View {
        ZStack {
            CameraScreen(hint: hint) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        if phase == .ready { introPanel } else { exercisePanel }
                        Spacer()
                        CoachBubble(face: finished ? .faceHappy : .faceGentle, title: coach.title, message: coach.line)
                            .frame(width: 470)
                    }
                    Spacer()
                    routinePanel
                }
            }
            if phase == .countdown { countdownDisc.offset(y: 40) }
        }
        .onAppear {
            app.thumbsUpEnabled = false
            app.noteItem("Warm-Up")
            app.counterText = "\(WarmUp.routine.count) Exercises"
        }
        .onReceive(ticker) { _ in tick() }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var hint: CommandHint {
        switch phase {
        case .ready: return CommandHint(gesture: "Clear a little space around you")
        case .countdown: return CommandHint(gesture: "Take a breath and settle")
        case .moving: return CommandHint(gesture: "Move gently")
        }
    }

    private var onLeftFoot: Bool { ex.sides && elapsed >= ex.seconds / 2 }

    private var coach: (title: String, line: String) {
        if finished { return ("All warmed up.", "Your body's ready. Shall we practise?") }
        switch phase {
        case .ready: return ("Ready when you are.", "Go at your own pace. There\u{2019}s no rush.")
        case .countdown: return ("Let\u{2019}s begin with \(ex.name.lowercased()).", "Stand easy, and let your shoulders drop.")
        case .moving: return (onLeftFoot ? "Now the left foot." : "Nice and loose.", ex.coach)
        }
    }

    private static let startLines = [
        "Press Start, then give yourself a little room.",
        "A 5 second countdown gives you time to settle.",
        "I\u{2019}ll tell you each exercise as it begins. Skip any you like.",
    ]

    private var introPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Before You Dance")
            Text("Warm-Up").font(NFont.display(42)).foregroundStyle(Color.jasmine).tightDisplay(42)
            Text("Six gentle exercises, about five minutes.").font(NFont.body(17)).foregroundStyle(Color.jasmine82)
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
            Button("Start") { start() }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .padding(.top, 4)
        }
        .frame(width: 320, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    private var countdownDisc: some View {
        ZStack {
            Circle().fill(Color.ink.opacity(0.78))
            Circle().strokeBorder(Color.jasmine.opacity(0.16), lineWidth: 7)
            Circle().inset(by: 3.5).trim(from: 0, to: max(0, countdown) / Self.countFrom)
                .stroke(Color.sindoor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(max(1, Int(ceil(countdown))))").font(NFont.display(120)).foregroundStyle(Color.jasmine)
        }
        .frame(width: 210, height: 210)
        .allowsHitTesting(false)
    }

    private var exercisePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: finished ? "Complete" : "Exercise \(index + 1) of \(WarmUp.routine.count)")
            Text(finished ? "Well Done" : ex.name).font(NFont.display(34)).foregroundStyle(Color.jasmine)
            Text(finished ? "Five gentle minutes. Your joints will thank you." : ex.instruction)
                .font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                ZStack {
                    Circle().stroke(Color.jasmine.opacity(0.14), lineWidth: 10)
                    Circle().trim(from: 0, to: finished ? 1 : elapsed / ex.seconds)
                        .stroke(Color.sindoor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(finished ? "Done" : (ex.seconds - elapsed).clock).font(NFont.display(42)).foregroundStyle(Color.jasmine)
                        if phase == .countdown {
                            Text("Starting Soon").font(NFont.medium(12)).foregroundStyle(Color.jasmine82)
                        } else if ex.sides && !finished {
                            Text(elapsed < ex.seconds / 2 ? "Right Foot" : "Left Foot").font(NFont.medium(12)).foregroundStyle(Color.jasmine82)
                        }
                    }
                }
                .frame(width: 170, height: 170)
                Spacer()
            }
            .padding(.vertical, 6)
            if ex.sides && !finished {
                HStack(spacing: 8) {
                    Chip(text: elapsed >= ex.seconds / 2 ? "Right Foot Done" : "Right Foot Now", selected: elapsed < ex.seconds / 2)
                    Chip(text: "Left Foot", selected: elapsed >= ex.seconds / 2)
                }
            }
            HStack(spacing: 10) {
                if finished {
                    Button("Start Practising") { app.go(.hastaLibrary) }.buttonStyle(PrimaryButtonStyle())
                    Button("Home") { app.home() }.buttonStyle(GhostButtonStyle())
                } else if phase == .moving {
                    Button { running.toggle() } label: {
                        Label(running ? "Pause" : "Resume", systemImage: running ? "pause.fill" : "play.fill")
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button { advance() } label: { Label("Skip", systemImage: "forward.end.fill") }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .frame(width: 376, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    private var routinePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your 5-Minute Routine").font(NFont.heading(17)).foregroundStyle(Color.jasmine)
                Spacer()
                Text("\(max(0, remainingTotal).clock) Left").font(NFont.medium(12)).foregroundStyle(Color.jasmine82)
            }
            ProgressBar(value: finished ? 1 : 1 - remainingTotal / WarmUp.totalSeconds, color: .mangoLeaf)
            VStack(spacing: 2) {
                ForEach(Array(WarmUp.routine.enumerated()), id: \.offset) { i, e in
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().fill(i < index || finished ? Color.mangoLeaf : (i == index && phase != .ready ? Color.sindoor : Color.clear))
                            Circle().strokeBorder(Color.hairline, lineWidth: i > index || phase == .ready ? 1 : 0)
                            if i < index || finished {
                                Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Color.jasmine)
                            } else {
                                Text("\(i + 1)").font(NFont.bold(10)).foregroundStyle(Color.jasmine)
                            }
                        }
                        .frame(width: 20, height: 20)
                        Text(e.name).font(NFont.medium(13.5)).foregroundStyle(i < index ? Color.jasmine82 : Color.jasmine)
                        Spacer()
                        Text(e.seconds.clock).font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(i == index && !finished && phase != .ready ? Color.sindoor.opacity(0.4) : Color.clear))
                }
            }
        }
        .frame(width: 320)
        .glass(radius: 20, padding: 18)
    }

    private func tick() {
        guard phase != .ready, running, !finished, !app.paused else { return }
        if phase == .countdown {
            countdown -= 0.1
            if countdown <= 0 { phase = .moving; announce() }
            return
        }
        let wasLeft = onLeftFoot
        elapsed += 0.1
        if elapsed >= ex.seconds { advance(); return }
        if onLeftFoot, !wasLeft { app.coach.say("Now the left foot.", force: true) }
    }

    private func start() {
        index = 0; elapsed = 0
        countdown = Self.countFrom
        running = true
        phase = .countdown
        app.counterText = "1 of \(WarmUp.routine.count)"
        app.coach.say(coach.title, force: true)
    }

    /// Says the exercise as it begins.
    private func announce() {
        app.coach.say(ex.name + ". " + ex.instruction + (ex.sides ? " Start with the right foot." : ""), force: true)
    }

    private func advance() {
        if index + 1 < WarmUp.routine.count {
            index += 1
            elapsed = 0
            app.counterText = "\(index + 1) of \(WarmUp.routine.count)"
            announce()
        } else {
            finished = true
            app.store.markMastered("warmup")
            app.noteGotIt("Warm-Up")
            app.coach.say("All warmed up. Lovely.", force: true)
            app.thumbsUpEnabled = true
        }
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next where phase == .ready: start()
        case _ where phase != .moving: break
        case .next: finished ? app.go(.hastaLibrary) : advance()
        case .back where !finished:
            if index > 0 { index -= 1; elapsed = 0; app.counterText = "\(index + 1) of \(WarmUp.routine.count)"; announce() }
        case .again where !finished: elapsed = 0; announce()
        default: break
        }
    }
}
