import SwiftUI

// MARK: - 13A Bhedas Library

struct BhedaLibraryView: View {
    @Environment(AppModel.self) private var app
    @State private var filter = "All"
    private let filters = ["All", "Got It", "Practising", "New"]
    private static let columns = 5

    private func status(_ b: Bheda) -> StatusTag.Kind {
        if app.store.isMastered("bheda:\(b.id)") { return .gotIt }
        if app.store.wasTried("bheda:\(b.id)") { return .adjust }
        return .new
    }

    private func shown(_ kind: BhedaKind) -> [Bheda] {
        Bheda.all.filter { b in
            guard b.kind == kind else { return false }
            switch filter {
            case "Got It": return status(b) == .gotIt
            case "Practising": return status(b) == .adjust
            case "New": return status(b) == .new
            default: return true
            }
        }
    }

    private var mastered: Int { Bheda.all.filter { app.store.isMastered("bheda:\($0.id)") }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    BackLink(label: "Home")
                    Text("Bhedas").font(NFont.display(34)).foregroundStyle(Color.jasmine)
                    Text("The nine head, neck and eye movements a beginner needs most.")
                        .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Text("\(mastered) of \(Bheda.all.count) Got It").font(NFont.semibold(14)).foregroundStyle(Color.jasmine)
                    ProgressBar(value: Double(mastered) / Double(Bheda.all.count)).frame(width: 200)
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
                }
            }
            ScrollView {
                // Two rows on one five-column grid, so every tile is the same size:
                // head and neck first, then the eyes.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: Self.columns),
                          alignment: .leading, spacing: 12) {
                    row([("Head", "Shiro Bheda", shown(.head)), ("Neck", "Griva Bheda", shown(.neck))])
                    row([("Eyes", "Drishti Bheda", shown(.eyes))])
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
        .glass(radius: 22, padding: 24)
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear { app.counterText = "\(Bheda.all.count) Bhedas" }
    }

    /// One grid row: a label above the first tile of each group, then the tiles,
    /// padded with empty cells to the full width.
    @ViewBuilder private func row(_ groups: [(String, String, [Bheda])]) -> some View {
        let groups = groups.filter { !$0.2.isEmpty }
        if !groups.isEmpty {
            let tiles = groups.flatMap(\.2)
            let pad = max(0, Self.columns - tiles.count)
            ForEach(Array(groups.enumerated()), id: \.offset) { _, g in
                label(g.0, g.1)
                ForEach(0..<(g.2.count - 1), id: \.self) { _ in Color.clear.frame(height: 1) }
            }
            ForEach(0..<pad, id: \.self) { _ in Color.clear.frame(height: 1) }
            ForEach(tiles) { b in
                Button { app.go(.bhedaPractice(b.id)) } label: { BhedaTile(bheda: b, status: status(b)) }
                    .buttonStyle(RowButtonStyle())
            }
            ForEach(0..<pad, id: \.self) { _ in Color.clear.frame(height: 1) }
        }
    }

    private func label(_ title: String, _ sanskrit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title.uppercased()).font(NFont.semibold(13)).tracking(1.8).foregroundStyle(Color.jasmine)
            Text(sanskrit).font(NFont.body(13)).foregroundStyle(Color.jasmine60)
        }
        .fixedSize()
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

/// The bheda drawing: a transparent bust, so the paisley sits behind it.
struct BhedaArt: View {
    let image: String
    var body: some View {
        if let img = Res.image(image) {
            Image(nsImage: img).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
        }
    }
}

/// Same size and build as the hasta tile.
struct BhedaTile: View {
    let bheda: Bheda
    let status: StatusTag.Kind
    @State private var hover = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topLeading) {
                ArchIllustration(paisley: .jasmine, inset: 8, border: .brass) { BhedaArt(image: bheda.image) }
                    .aspectRatio(1.3, contentMode: .fit)
                Text(String(format: "%02d", bheda.number))
                    .font(NFont.bold(10)).foregroundStyle(Color.ink.opacity(0.5))
                    .padding(6)
            }
            Text(bheda.name).font(NFont.heading(15)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8)
            Text(bheda.meaning).font(NFont.body(11)).foregroundStyle(Color.ink.opacity(0.6)).lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 5) {
                Circle().fill(Color.mangoLeaf).frame(width: 6, height: 6)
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
}

// MARK: - 13D, 13E Bheda Practice

struct BhedaPracticeView: View {
    @Environment(AppModel.self) private var app
    let bheda: Bheda

    static let holdTarget: Double = 2

    @State private var tracker = BhedaTracker()
    @State private var progress: Double = 0
    @State private var hold: Double = 0
    @State private var lastTime: TimeInterval = 0
    @State private var gotIt = false
    @State private var coachLine = SteadyText()
    @State private var titleLine = SteadyText()
    @State private var showBigReference = false
    // Moving bhedas: which stage, rounds done, and the side the user chose first.
    @State private var stageIndex = 0
    @State private var round = 0
    @State private var stageHold: Double = 0
    @State private var firstSide = 0

    /// Pralokita always starts with the user's own right, which is the left of
    /// the unmirrored frame. Sundari may start on either side.
    private var openingSide: Int { bheda.id == "pralokita" ? -1 : 0 }

    private var isStaged: Bool { !bheda.stages.isEmpty }
    private var isMatching: Bool { isStaged ? stageHold > 0 : progress >= 0.85 }

    private var hint: String {
        if gotIt { return "Thumbs up to move on" }
        return isStaged ? "\(["Two", "Three", "Four", "Five"][max(0, min(3, bheda.rounds - 2))]) rounds to move on" : "Hold to move on"
    }

    var body: some View {
        CameraScreen(hint: CommandHint(gesture: hint)) {
            ZStack(alignment: .topLeading) {
                HStack(alignment: .top) {
                    infoPanel
                    Spacer()
                    if isStaged {
                        BhedaStagesCard(bheda: bheda, current: gotIt ? bheda.stages.count : stageIndex)
                    } else {
                        ReferenceCard(eyebrow: "Hold For a Moment", caption: bheda.caption,
                                      width: showBigReference ? 300 : 240) {
                            ArchIllustration(paisley: .jasmine, inset: 10, border: .brass) { BhedaArt(image: bheda.image) }
                        }
                        .animation(.spring(duration: 0.35), value: showBigReference)
                        .onTapGesture { showBigReference.toggle() }
                    }
                }
                VStack {
                    Spacer()
                    HStack {
                        CoachBubble(face: gotIt ? .faceHappy : bheda.sprite, title: titleLine.shown, message: coachLine.shown,
                                    accent: gotIt ? Color(hex: 0x7FD3A1) : .jasmine,
                                    trailing: AnyView(trailing))
                            .frame(width: 520)
                        Spacer()
                    }
                }
            }
        }
        .onAppear(perform: start)
        .onDisappear { app.faceGuide = nil }
        .onChange(of: app.pose.frame.time) { _, t in update(time: t) }
        .onChange(of: app.command) { _, e in handle(e) }
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Bheda \(bheda.number), \(bheda.kindName)")
            Text(bheda.name).font(NFont.display(50)).foregroundStyle(Color.jasmine).tightDisplay(50)
            Text(bheda.subtitle ?? bheda.meaning).font(NFont.heading(18)).foregroundStyle(Color.jasmine82)
            Text(bheda.how).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            FlowChips(items: bheda.uses)
            HStack(spacing: 8) {
                Button { go(-1) } label: { Image(systemName: "chevron.left") }.buttonStyle(GhostButtonStyle())
                    .disabled(bheda.number == 1)
                Button("All Bhedas") { app.back() }.buttonStyle(GhostButtonStyle())
                Button { go(1) } label: { Image(systemName: "chevron.right") }.buttonStyle(GhostButtonStyle())
                    .disabled(bheda.number == Bheda.all.count)
            }
            .padding(.top, 8)
        }
        .frame(width: 320, alignment: .leading)
        .glass(radius: 20, padding: 22)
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
            HoldRing(progress: Double(round) / Double(bheda.rounds), label: "\(round)/\(bheda.rounds)",
                     color: isMatching ? .mangoLeaf : .sindoor)
        } else {
            let p = hold / Self.holdTarget
            HoldRing(progress: p, label: "\(Int(p * 100))%", color: isMatching ? .mangoLeaf : .sindoor)
        }
    }

    // MARK: Logic

    private static let calm = "Look straight at me for a moment, nice and calm."

    private func start() {
        app.counterText = "\(bheda.number) of \(Bheda.all.count)"
        app.thumbsUpEnabled = false
        app.store.markTried("bheda:\(bheda.id)")
        app.noteItem(bheda.name)
        tracker.resetBaseline()
        firstSide = openingSide
        titleLine.force("Show me \(bheda.name).")
        coachLine.force(Self.calm)
        if app.store.isMastered("bheda:\(bheda.id)") {
            coachLine.force("You've already got this one. A little polish never hurts.")
        }
        app.coach.say("Show me \(bheda.name). \(Self.calm)", force: true)
    }

    private func update(time: TimeInterval) {
        guard !gotIt, !app.paused else { return }
        let face = app.pose.frame.face
        let dt = lastTime == 0 ? 0 : min(0.2, time - lastTime)
        lastTime = time
        let r = tracker.update(face, bheda: bheda, time: time)
        guard tracker.hasBaseline, face != nil else {
            hold = max(0, hold - dt * 2)
            stageHold = 0
            app.faceGuide = nil
            app.skeletonTint = .jasmine
            coachLine.feed(r.nudge)
            return
        }
        if isStaged { updateStaged(face: face!, dt: dt); return }

        progress = progress * 0.7 + r.progress * 0.3
        if progress >= 0.85 {
            hold += dt
            app.noteHold(hold)
            app.skeletonTint = .mangoLeaf
            titleLine.feed("Hold it there.", delay: 0.2)
            coachLine.feed("That's \(bheda.name). Stay still, breathe.", delay: 0.2)
            if hold >= Self.holdTarget { complete() }
        } else {
            hold = max(0, hold - dt * 1.5)
            app.skeletonTint = .jasmine
            titleLine.feed(progress >= 0.6 ? "Nearly there." : (progress >= 0.3 ? "Good start." : "Show me \(bheda.name)."))
            let before = coachLine.shown
            coachLine.feed(r.nudge)
            if coachLine.shown != before { app.coach.say(coachLine.shown) }
        }
    }

    /// Moving bhedas: reach one side, then the other; that's a round.
    /// Sundari may start on either side, Pralokita starts right. A small movement counts.
    private func updateStaged(face: FacePose, dt: TimeInterval) {
        let b = tracker.baseline!
        let turned = abs(face.yaw - b.yaw) > (bheda.id == "sundari" ? 0.35 : 0.25)
        let side = turned ? 0 : tracker.side(face, bheda: bheda)
        let want = stageIndex == 0 ? firstSide : -firstSide
        updateGuide(face: face, baseline: b, want: want)

        guard side != 0, want == 0 || side == want else {
            stageHold = 0
            app.skeletonTint = .jasmine
            coachLine.feed(turned
                           ? (bheda.id == "sundari" ? "Keep your face forward; only the neck glides." : "Keep your head still; only the eyes move.")
                           : (bheda.id == "pralokita" && side != 0
                              ? (want < 0 ? "Look to your right." : "Look to your left.")
                              : bheda.stages[stageIndex].cue))
            return
        }
        app.skeletonTint = .mangoLeaf
        stageHold += dt
        guard stageHold >= 0.3 else { return }
        stageHold = 0
        if firstSide == 0 { firstSide = side }
        if stageIndex == 0 {
            stageIndex = 1
            titleLine.force("Lovely, that's one side.")
        } else {
            round += 1
            stageIndex = 0
            if round >= bheda.rounds { complete(); return }
            titleLine.force(round == bheda.rounds - 1 ? "One more round." : "Good. Again.")
        }
        coachLine.force(bheda.stages[stageIndex].cue)
        app.coach.say(coachLine.shown)
    }

    /// Sundari: a dashed head where the glide should land, an arrow to it,
    /// and the shoulder line that should not move.
    private func updateGuide(face: FacePose, baseline b: FacePose, want: Int) {
        guard bheda.id == "sundari" else { return }
        // Before a side is chosen, point to the side the card shows (screen right).
        let dir: CGFloat = want != 0 ? CGFloat(want) : (app.store.settings.mirrored ? -1 : 1)
        let target = b.box.offsetBy(dx: dir * b.box.width * 0.14, dy: 0)
        app.faceGuide = FaceGuide(target: target,
                                  from: CGPoint(x: face.box.midX, y: face.box.midY),
                                  shoulderY: b.box.maxY + b.box.height * 0.55,
                                  shoulderLabel: "Shoulders stay on this line")
    }

    private func complete() {
        guard !gotIt else { return }
        withAnimation(.spring(duration: 0.4)) { gotIt = true }
        app.store.markMastered("bheda:\(bheda.id)")
        if !isStaged { app.store.recordHold("bheda:\(bheda.id)", seconds: hold) }
        app.noteGotIt(bheda.name)
        app.faceGuide = nil
        app.skeletonTint = .mangoLeaf
        let praise = ["Beautiful.", "Lovely work.", "There it is."].randomElement()!
        titleLine.force(praise)
        coachLine.force("That's \(bheda.name). Thumbs up to meet the next one.")
        app.coach.say("\(praise) That's \(bheda.name).", force: true)
        app.thumbsUpEnabled = true
    }

    private func reset() {
        gotIt = false
        hold = 0
        progress = 0
        stageIndex = 0
        round = 0
        stageHold = 0
        firstSide = openingSide
        tracker.resetBaseline()
        app.thumbsUpEnabled = false
        titleLine.force("Once more.")
        coachLine.force(Self.calm)
    }

    private func go(_ delta: Int) {
        let i = bheda.number - 1 + delta
        guard Bheda.all.indices.contains(i) else {
            if delta > 0 { app.finishSession() }
            return
        }
        app.replace(.bhedaPractice(Bheda.all[i].id))
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next: go(1)
        case .back: go(-1)
        case .again: reset()
        case .showMe:
            if isStaged { app.coach.say(bheda.stages[stageIndex].cue, force: true) } else { showBigReference.toggle() }
        default: break
        }
    }
}

/// Reference card for a moving bheda: its two stages in arches, the current
/// one outlined in sindoor and finished ones in mango leaf. No numbers.
struct BhedaStagesCard: View {
    @Environment(AppModel.self) private var app
    let bheda: Bheda
    let current: Int

    /// Pralokita's drawings face us, so in the mirror they trade places:
    /// Look Right then points the way the user's own reflection looks.
    private func art(_ i: Int) -> String {
        let swap = bheda.id == "pralokita" && app.store.settings.mirrored
        return bheda.stages[swap ? bheda.stages.count - 1 - i : i].image
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("One Side, Then the Other".uppercased())
                .font(NFont.eyebrow(10)).tracking(1.4).foregroundStyle(Color.sindoor)
            HStack(spacing: 6) {
                ForEach(Array(bheda.stages.enumerated()), id: \.offset) { i, stage in
                    if i > 0 {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.kumkum)
                            .padding(.bottom, 22)
                    }
                    let color: Color = i < current ? .mangoLeaf : (i == current ? .sindoor : .clear)
                    VStack(spacing: 6) {
                        ArchIllustration(paisley: .jasmine, inset: 8, border: .brass) { BhedaArt(image: art(i)) }
                            .frame(width: 148, height: 148)
                            .overlay(ArchShape().stroke(color, lineWidth: 2.5))
                        Text(stage.label).font(NFont.semibold(13))
                            .foregroundStyle(color == .clear ? Color.ink.opacity(0.75) : color)
                    }
                }
            }
            Text(bheda.caption).font(NFont.body(12)).foregroundStyle(Color.ink.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(width: 372)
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
