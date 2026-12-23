import SwiftUI

// MARK: - 8 Hastas Library

struct HastaLibraryView: View {
    @Environment(AppModel.self) private var app
    @State private var filter = "All"
    private let filters = ["All", "Got It", "Practising", "New"]

    private func status(_ h: Hasta) -> StatusTag.Kind {
        if app.store.isMastered("hasta:\(h.id)") { return .gotIt }
        if app.store.wasTried("hasta:\(h.id)") { return .adjust }
        return .new
    }

    private var shown: [Hasta] {
        HastaLibrary.all.filter { h in
            switch filter {
            case "Got It": return status(h) == .gotIt
            case "Practising": return status(h) == .adjust
            case "New": return status(h) == .new
            default: return true
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    BackLink(label: "Home")
                    Text("Hastas").font(NFont.display(34)).foregroundStyle(Color.jasmine)
                    Text("The \(countWord) hand gestures a beginner needs most. \(Self.word(HastaLibrary.single.count).capitalized) use one hand, \(Self.word(HastaLibrary.double.count)) use both.")
                        .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Text("\(app.store.masteredHastaCount) of \(HastaLibrary.all.count) Got It").font(NFont.semibold(14)).foregroundStyle(Color.jasmine)
                    ProgressBar(value: Double(app.store.masteredHastaCount) / Double(HastaLibrary.all.count)).frame(width: 200)
                }
            }
            HStack(spacing: 8) {
                ForEach(filters, id: \.self) { f in
                    Button { filter = f } label: { Chip(text: f, selected: filter == f) }.buttonStyle(RowButtonStyle())
                }
                Spacer()
                HStack(spacing: 6) {
                    Circle().fill(Color.mangoLeaf).frame(width: 7, height: 7)
                    Text("Live check").font(NFont.body(12)).foregroundStyle(Color.jasmine82)
                    Circle().fill(Color.turmeric).frame(width: 7, height: 7).padding(.leading, 8)
                    Text("Gentle check").font(NFont.body(12)).foregroundStyle(Color.jasmine82)
                    Circle().fill(Color.jasmine60).frame(width: 7, height: 7).padding(.leading, 8)
                    Text("Guided").font(NFont.body(12)).foregroundStyle(Color.jasmine82)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    section("Single Hand", "Asamyuta", shown.filter { !$0.isDouble })
                    section("Double Hand", "Samyuta", shown.filter(\.isDouble))
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
        .glass(radius: 22, padding: 24)
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear { app.counterText = "\(HastaLibrary.all.count) Hastas" }
    }

    @ViewBuilder private func section(_ title: String, _ sanskrit: String, _ items: [Hasta]) -> some View {
        if !items.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title.uppercased()).font(NFont.semibold(13)).tracking(1.8).foregroundStyle(Color.jasmine)
                Text(sanskrit).font(NFont.body(13)).foregroundStyle(Color.jasmine60)
            }
            .padding(.top, 4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 12) {
                ForEach(items) { h in
                    Button { app.go(.hastaIntro(h.id)) } label: { HastaTile(hasta: h, status: status(h)) }
                        .buttonStyle(RowButtonStyle())
                }
            }
        }
    }

    private var countWord: String { Self.word(HastaLibrary.all.count) }

    static func word(_ n: Int) -> String {
        ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"].indices.contains(n)
            ? ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][n] : "\(n)"
    }
}

struct HastaTile: View {
    let hasta: Hasta
    let status: StatusTag.Kind
    @State private var hover = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topLeading) {
                ArchIllustration(paisley: .jasmine, inset: 8, border: .brass) { HastaArt(hasta: hasta, drawing: true) }
                    .aspectRatio(1.3, contentMode: .fit)
                Text(String(format: "%02d", hasta.number))
                    .font(NFont.bold(10)).foregroundStyle(Color.ink.opacity(0.5))
                    .padding(6)
            }
            Text(hasta.name).font(NFont.heading(15)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8)
            Text(hasta.meaning).font(NFont.body(11)).foregroundStyle(Color.ink.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 5) {
                Circle().fill(trackingColor).frame(width: 6, height: 6)
                StatusTag(kind: status)
            }
        }
        .padding(10)
        .background(Color.cardCreamLight)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(hover ? Color.sindoor : Color.clear, lineWidth: 1.5))
        .scaleEffect(hover ? 1.03 : 1)
        .animation(.easeOut(duration: 0.15), value: hover)
        .onHover { hover = $0 }
    }

    private var trackingColor: Color {
        switch hasta.tracking {
        case .live: return .mangoLeaf
        case .experimental: return .turmeric
        case .guided: return .ink.opacity(0.3)
        }
    }
}

// MARK: - 9 Hasta Intro

struct HastaIntroView: View {
    @Environment(AppModel.self) private var app
    let hasta: Hasta

    var body: some View {
        CameraScreen(hint: CommandHint(gesture: "Thumbs up to start")) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    BackLink(label: "All Hastas")
                    Eyebrow(text: "Hasta \(String(format: "%02d", hasta.number)), \(hasta.isDouble ? "Samyuta" : "Asamyuta")")
                    Text(hasta.name).font(NFont.display(52)).foregroundStyle(Color.jasmine).tightDisplay(52)
                    Text(hasta.meaning).font(NFont.heading(20)).foregroundStyle(Color.jasmine82)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(hasta.steps.enumerated()), id: \.offset) { i, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(i + 1)").font(NFont.bold(12)).foregroundStyle(Color.jasmine)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(Color.sindoor))
                                Text(step).font(NFont.body(15)).foregroundStyle(Color.jasmine)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 4)
                    Eyebrow(text: "Used to Show", color: .jasmine60).padding(.top, 4)
                    FlowChips(items: hasta.uses)
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "sparkles").foregroundStyle(Color.turmeric)
                        Text(hasta.tip).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.turmeric.opacity(0.1)))
                    HStack(spacing: 10) {
                        Button("Practise With Camera") { app.replace(.hastaPractice(hasta.id)) }
                            .buttonStyle(PrimaryButtonStyle())
                            .keyboardShortcut(.defaultAction)
                        if hasta.tracking == .guided {
                            Text("Guided: no automatic check").font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                        }
                    }
                    .padding(.top, 4)
                }
                .frame(width: 420, alignment: .leading)
                .glass(radius: 22, padding: 26)

                Spacer()

                ArchIllustration(paisley: .jasmine, inset: 26) { HastaArt(hasta: hasta, drawing: true) }
                    .frame(width: 300, height: 400)
                    .shadow(color: .black.opacity(0.35), radius: 26, y: 12)
                    .padding(.top, 40)
                    .padding(.trailing, 30)
            }
        }
        .onAppear { app.counterText = "\(hasta.number) of \(HastaLibrary.all.count)" }
        .onChange(of: app.command) { _, e in
            guard let e else { return }
            switch e.command {
            case .next, .resume: app.replace(.hastaPractice(hasta.id))
            case .back: app.back()
            default: break
            }
        }
    }
}

/// Wrapping row of chips.
struct FlowChips: View {
    let items: [String]
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { Chip(text: $0) }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    /// Gap between rows; may be negative to tighten display type.
    var rowSpacing: CGFloat? = nil
    private var rowGap: CGFloat { rowSpacing ?? spacing }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 400
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > width, x > 0 { x = 0; y += rowH + rowGap; rowH = 0 }
            x += sz.width + spacing
            maxX = max(maxX, x - spacing)
            rowH = max(rowH, sz.height)
        }
        return CGSize(width: proposal.width == nil ? maxX : width, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + rowGap; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}

// MARK: - 1 Practice (live hasta check)

/// Holds a coaching line steady so it doesn't flicker between frames.
struct SteadyText {
    private(set) var shown: String = ""
    private var candidate: String = ""
    private var since = Date()

    mutating func feed(_ text: String, delay: TimeInterval = 0.6) {
        if text == shown { candidate = text; return }
        if text != candidate { candidate = text; since = Date(); return }
        if Date().timeIntervalSince(since) >= delay || shown.isEmpty { shown = text }
    }

    mutating func force(_ text: String) { shown = text; candidate = text }
}

struct HastaPracticeView: View {
    @Environment(AppModel.self) private var app
    let hasta: Hasta

    static let holdTarget: Double = 3

    @State private var result: HastaResult?
    @State private var hold: Double = 0
    @State private var lastTime: TimeInterval = 0
    @State private var gotIt = false
    @State private var coachLine = SteadyText()
    @State private var titleLine = SteadyText()
    @State private var showBigReference = false
    @State private var startedAt = Date()
    // Moving hastas (Sandamsha): which stage we're on, and rounds done.
    @State private var stageIndex = 0
    @State private var round = 0
    @State private var stageHold: Double = 0
    /// Shikhara and the last hasta: when it was done, while thumbs up waits for the coach to finish.
    @State private var waitingSince: Date?

    private var isStaged: Bool { !hasta.stages.isEmpty }
    /// The hasta whose shape the camera checks right now.
    private var target: Hasta {
        guard isStaged, var h = HastaLibrary.byID(hasta.stages[stageIndex].hastaID) else { return hasta }
        if let s = hasta.stages[stageIndex].shape { h.shape = s }
        return h
    }

    private var matchThreshold: Double { (isStaged || hasta.tracking == .experimental) ? 0.84 : 0.999 }
    private var isMatching: Bool { (result?.score ?? 0) >= matchThreshold }

    var body: some View {
        CameraScreen(hint: CommandHint(gesture: gotIt ? "Thumbs up to move on" : (isStaged ? "\(["Two", "Three", "Four", "Five"][max(0, min(3, hasta.rounds - 2))]) rounds to move on" : "Hold for \(Int(Self.holdTarget)) seconds"))) {
            ZStack(alignment: .topLeading) {
                HStack(alignment: .top) {
                    infoPanel
                    Spacer()
                    if isStaged {
                        StagesCard(hasta: hasta, current: gotIt ? hasta.stages.count : stageIndex)
                    } else {
                        VStack(alignment: .trailing, spacing: 16) {
                            ReferenceCard(caption: hasta.isDouble ? (hasta.steps.last ?? "") : (hasta.steps.first ?? ""),
                                          width: showBigReference ? 260 : (hasta.isDouble ? 204 : 156)) {
                                HastaArt(hasta: hasta, drawing: true)
                            }
                            .animation(.spring(duration: 0.35), value: showBigReference)
                            .onTapGesture { showBigReference.toggle() }
                            if hasta.isDouble { BothHandsPanel(checks: checks) }
                        }
                    }
                }
                VStack {
                    Spacer()
                    HStack {
                        CoachBubble(face: coachFace, title: titleLine.shown, message: coachLine.shown,
                                    accent: gotIt ? Color(hex: 0x7FD3A1) : .jasmine,
                                    trailing: AnyView(trailing))
                            .frame(width: 520)
                        Spacer()
                    }
                }
            }
        }
        .onAppear(perform: start)
        .onChange(of: app.pose.frame.time) { _, t in update(time: t) }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Hasta \(String(format: "%02d", hasta.number)), \(hasta.isDouble ? "Samyuta" : "Asamyuta")")
            Text(hasta.name).font(NFont.display(50)).foregroundStyle(Color.jasmine).tightDisplay(50)
            Text(hasta.meaning).font(NFont.heading(18)).foregroundStyle(Color.jasmine82)
            if hasta.tracking == .guided {
                Text(hasta.steps.joined(separator: " ")).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                    .fixedSize(horizontal: false, vertical: true)
                Button("I Did It") { complete() }.buttonStyle(PrimaryButtonStyle()).padding(.top, 6)
            } else if hasta.isDouble {
                // The checks live in the Both Hands panel; here, what to do.
                Text(hasta.steps.joined(separator: " ")).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                    .fixedSize(horizontal: false, vertical: true)
                FlowChips(items: hasta.uses)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(checks) { c in
                        HStack(spacing: 10) {
                            Image(systemName: c.passed ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(c.passed ? Color.mangoLeaf : Color.turmeric)
                                .font(.system(size: 14, weight: .semibold))
                            Text(c.label).font(NFont.medium(14)).foregroundStyle(c.passed ? Color.jasmine : Color.jasmine82)
                        }
                        .animation(.easeOut(duration: 0.2), value: c.passed)
                    }
                }
                .padding(.top, 4)
                if hasta.tracking == .experimental {
                    Text("The camera finds this one tricky, so I'll be gentle.")
                        .font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                }
            }
            HStack(spacing: 8) {
                Button { go(-1) } label: { Image(systemName: "chevron.left") }.buttonStyle(GhostButtonStyle())
                    .disabled(hasta.number == 1)
                Button("Learn") { app.replace(.hastaIntro(hasta.id)) }.buttonStyle(GhostButtonStyle())
                Button { go(1) } label: { Image(systemName: "chevron.right") }.buttonStyle(GhostButtonStyle())
                    .disabled(hasta.number == HastaLibrary.all.count)
            }
            .padding(.top, 8)
        }
        .frame(width: 350, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    private var checks: [HastaCheck] {
        if let r = result { return r.checks }
        if let rel = hasta.pair { return HastaClassifier.evaluatePair(rel, in: .empty).checks }
        // Before a hand appears, list what we'll look for.
        guard let dummy = HastaClassifier.evaluate(target, hand: HandPose(side: .unknown, points: [.wrist: .zero, .middleMCP: CGPoint(x: 0, y: 0.1)], aspect: 1)) else { return [] }
        return dummy.checks.map { HastaCheck(id: $0.id, passed: false, weight: $0.weight, nudge: $0.nudge, label: $0.label, finger: $0.finger) }
    }

    @ViewBuilder private var trailing: some View {
        if gotIt {
            ZStack {
                Circle().fill(Color.mangoLeaf)
                Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.jasmine)
            }
            .frame(width: 40, height: 40)
            .transition(.scale.combined(with: .opacity))
        } else if isStaged {
            HoldRing(progress: Double(round) / Double(hasta.rounds), label: "\(round)/\(hasta.rounds)",
                     color: isMatching ? .mangoLeaf : .sindoor)
        } else if hasta.tracking != .guided {
            HoldRing(progress: hold / Self.holdTarget,
                     label: isMatching ? "\(max(1, Int(ceil(Self.holdTarget - hold))))s" : "\(Int(Self.holdTarget))s",
                     color: isMatching ? .mangoLeaf : .sindoor)
        }
    }

    private var coachFace: Sprite {
        if gotIt { return .faceHappy }
        guard let r = result else { return .faceGentle }
        return r.score > 0.7 ? .faceHappy : .faceGentle
    }

    // MARK: Logic

    private func start() {
        app.counterText = "\(hasta.number) of \(HastaLibrary.all.count)"
        app.thumbsUpEnabled = false
        app.store.markTried("hasta:\(hasta.id)")
        app.noteItem(hasta.name)
        startedAt = Date()
        let opening = hasta.tracking == .guided
            ? ("Follow along.", "This hasta moves. Copy the card, then tap I Did It.")
            : ("Show me \(hasta.name).", hasta.pair?.cue ?? "Raise your hand at shoulder height, palm facing the camera.")
        titleLine.force(opening.0)
        coachLine.force(isStaged ? hasta.stages[0].cue : opening.1)
        if app.store.isMastered("hasta:\(hasta.id)") {
            coachLine.force("You've already got this one. A little polish never hurts.")
        }
        app.coach.say("Show me \(hasta.name).", force: true)
    }

    private func update(time: TimeInterval) {
        // Shikhara and Shivalinga are thumbs up themselves, so moving on would cut the coach off.
        if gotIt, let done = waitingSince, Date().timeIntervalSince(done) > 2.5, !app.coach.isSpeaking {
            waitingSince = nil
            app.thumbsUpEnabled = true
        }
        guard !gotIt, hasta.tracking != .guided, !app.paused else { return }
        let frame = app.pose.frame
        let dt = lastTime == 0 ? 0 : min(0.2, time - lastTime)
        lastTime = time
        if isStaged { updateStaged(frame: frame, dt: dt); return }

        guard let r = HastaClassifier.best(hasta, in: frame) else {
            result = nil
            hold = max(0, hold - dt * 2)
            app.highlight = [:]
            app.skeletonTint = .jasmine
            titleLine.feed("Show me \(hasta.name).")
            coachLine.feed(frame.hands.isEmpty
                           ? "Raise your hand at shoulder height, palm facing the camera."
                           : "Turn your palm a little more towards the camera.")
            return
        }
        result = r
        if r.score >= matchThreshold {
            hold += dt
            app.noteHold(hold)
            app.highlight = [:]
            app.skeletonTint = .mangoLeaf
            titleLine.feed("Hold it there.", delay: 0.2)
            coachLine.feed("That's \(hasta.name). Stay still, breathe.", delay: 0.2)
            if hold >= Self.holdTarget { complete() }
        } else {
            hold = max(0, hold - dt * 1.5)
            app.skeletonTint = .jasmine
            if let n = r.firstNudge {
                app.highlight = n.finger.map { [$0: Color.turmeric] } ?? [:]
                titleLine.feed(r.score >= 0.75 ? "Nearly there." : (r.score >= 0.45 ? "Good start." : "Let's shape it together."))
                let before = coachLine.shown
                coachLine.feed(hasta.pair != nil && frame.hands.isEmpty ? (hasta.pair?.cue ?? n.nudge) : n.nudge)
                if coachLine.shown != before { app.coach.say(coachLine.shown) }
            }
        }
    }

    private func complete() {
        guard !gotIt else { return }
        withAnimation(.spring(duration: 0.4)) { gotIt = true }
        app.store.markMastered("hasta:\(hasta.id)")
        if !isStaged { app.store.recordHold("hasta:\(hasta.id)", seconds: hold) }
        app.noteGotIt(hasta.name)
        app.highlight = [:]
        app.skeletonTint = .mangoLeaf
        let praise = ["Beautiful.", "Lovely work.", "There it is."].randomElement()!
        titleLine.force(praise)
        coachLine.force("That's \(hasta.name). Thumbs up to meet the next one.")
        app.coach.say("\(praise) That's \(hasta.name).", force: true)
        if hasta.id == "shikhara" || hasta.number == HastaLibrary.all.count { waitingSince = Date() } else { app.thumbsUpEnabled = true }
    }

    /// Moving hastas: hold each stage briefly, then move to the next; after
    /// the last stage a round is done.
    private func updateStaged(frame: PoseFrame, dt: TimeInterval) {
        guard let r = HastaClassifier.best(target, in: frame) else {
            result = nil
            stageHold = 0
            app.highlight = [:]
            app.skeletonTint = .jasmine
            coachLine.feed(frame.hands.isEmpty
                           ? "Raise your hand at shoulder height, palm facing the camera."
                           : "Turn your palm a little more towards the camera.")
            return
        }
        result = r
        guard r.score >= matchThreshold else {
            stageHold = 0
            app.skeletonTint = .jasmine
            if let n = r.firstNudge {
                app.highlight = n.finger.map { [$0: Color.turmeric] } ?? [:]
                coachLine.feed(n.nudge)
            }
            return
        }
        app.highlight = [:]
        app.skeletonTint = .mangoLeaf
        stageHold += dt
        guard stageHold >= 0.5 else { return }
        stageHold = 0
        let done = hasta.stages[stageIndex]
        if stageIndex + 1 < hasta.stages.count {
            stageIndex += 1
            titleLine.force("Lovely, that's \(done.label.lowercased()).")
        } else {
            round += 1
            stageIndex = 0
            if round >= hasta.rounds { complete(); return }
            titleLine.force(round == hasta.rounds - 1 ? "One more round." : "Good. Again.")
        }
        coachLine.force(hasta.stages[stageIndex].cue)
        app.coach.say(coachLine.shown)
    }

    private func reset() {
        gotIt = false
        waitingSince = nil
        hold = 0
        stageIndex = 0
        round = 0
        stageHold = 0
        result = nil
        app.thumbsUpEnabled = false
        titleLine.force("Once more.")
        coachLine.force("Show me \(hasta.name) again, nice and steady.")
    }

    private func go(_ delta: Int) {
        let i = hasta.number - 1 + delta
        guard HastaLibrary.all.indices.contains(i) else {
            if delta > 0 { app.finishSession() }
            return
        }
        app.replace(.hastaPractice(HastaLibrary.all[i].id))
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next: go(1)
        case .back: go(-1)
        case .again: reset()
        case .showMe: showBigReference.toggle()
        default: break
        }
    }
}

/// Double-hand hastas: what the camera has found so far, under the
/// reference card. Ticked in mango leaf, still to do in turmeric.
struct BothHandsPanel: View {
    let checks: [HastaCheck]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BOTH HANDS").font(NFont.semibold(12)).tracking(1.7).foregroundStyle(Color.jasmine60)
            ForEach(checks) { c in
                HStack(spacing: 10) {
                    Image(systemName: c.passed ? "checkmark.circle.fill" : "smallcircle.filled.circle")
                        .foregroundStyle(c.passed ? Color.mangoLeaf : Color.turmeric)
                        .font(.system(size: 15, weight: .semibold))
                    Text(c.label).font(c.passed ? NFont.body(15) : NFont.semibold(15))
                        .foregroundStyle(c.passed ? Color.jasmine : Color.turmeric)
                }
                .animation(.easeOut(duration: 0.2), value: c.passed)
            }
        }
        .frame(width: 204 - 32, alignment: .leading)
        .glass(radius: 16, padding: 16)
    }
}

/// Reference card for a moving hasta: its stages side by side, the current
/// one outlined in sindoor and finished ones in mango leaf.
struct StagesCard: View {
    let hasta: Hasta
    let current: Int

    var body: some View {
        VStack(spacing: 10) {
            Text(hasta.stages.map(\.label).joined(separator: ", Then ").uppercased())
                .font(NFont.eyebrow(10)).tracking(1.4).foregroundStyle(Color.sindoor)
            HStack(spacing: 6) {
                ForEach(Array(hasta.stages.enumerated()), id: \.offset) { i, stage in
                    if i > 0 {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.kumkum)
                            .padding(.bottom, 22)
                    }
                    let color: Color = i < current ? .mangoLeaf : (i == current ? .sindoor : .clear)
                    VStack(spacing: 6) {
                        Group {
                            if let h = HastaLibrary.byID(stage.hastaID) { HastaArt(hasta: h, drawing: true).padding(6) }
                        }
                        .frame(width: 124, height: 124)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.cardCreamLight))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color, lineWidth: 2))
                        Text("\(i + 1)  \(stage.label)").font(NFont.semibold(13))
                            .foregroundStyle(color == .clear ? Color.ink.opacity(0.75) : color)
                    }
                }
            }
            Text(hasta.tip).font(NFont.body(12)).foregroundStyle(Color.ink.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(
            ZStack {
                Color.cardCreamLight
                PaisleyFill(style: .jasmine, tile: 200).opacity(0.85)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }
}
