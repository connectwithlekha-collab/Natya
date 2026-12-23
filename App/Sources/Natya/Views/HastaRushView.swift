import SwiftUI

/// Hasta Rush: a card asks for a hasta by name or meaning, and the camera checks it
/// before the time runs out. Uses the same hand checks as the hasta practice.
struct HastaRushView: View {
    @Environment(AppModel.self) private var app
    @State private var game: RushGame
    @State private var lastTime: TimeInterval = 0
    @State private var bestBefore: Int?
    @State private var popAt: CGPoint?
    /// Hands on the start page that are turned over to their meaning.
    @State private var turned: Set<String> = []

    init(game: RushGame = RushGame(), bestBefore: Int? = nil) {
        _game = State(initialValue: game)
        _bestBefore = State(initialValue: bestBefore)
    }

    private var best: Int? { app.store.rush.best }
    private var hasta: Hasta { game.card.flatMap { HastaLibrary.byID($0.hastaID) } ?? HastaLibrary.pataka }
    private func name(_ id: String) -> String { HastaLibrary.all.first { $0.id == id }?.name ?? "" }
    private var hastaName: String { name(hasta.id) }
    private var isNewBest: Bool { game.score > (bestBefore ?? 0) }

    var body: some View {
        ZStack {
            CameraScreen(hint: hint) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        switch game.phase {
                        case .ready: introPanel
                        case .done: scorePanel
                        default: questionCard
                        }
                        Spacer()
                        CoachBubble(face: game.phase == .got || game.phase == .done ? .faceHappy : .faceGentle,
                                    title: coach.title, message: coach.line,
                                    accent: game.phase == .got ? Color(hex: 0x7FD3A1) : .jasmine)
                            .frame(width: 520)
                    }
                    Spacer()
                    switch game.phase {
                    case .ready: quickLook
                    case .missed: pictureCard("Like This", hasta.id)
                    case .done: if let id = game.missedIDs.first { pictureCard("One More Look", id, practise: true) }
                    default: EmptyView()
                    }
                }
            }
            if game.phase == .got, let p = popAt { pointsLabel(at: p) }
        }
        .onAppear {
            // Off throughout: a thumbs up is the same hand as Shikhara.
            app.thumbsUpEnabled = false
            updateCounter()
        }
        .onChange(of: app.pose.frame.time) { _, t in update(t) }
        .onChange(of: app.command) { _, e in handle(e) }
        .onChange(of: game.phase) { _, _ in phaseChanged() }
        .onChange(of: game.index) { _, i in if i > 0, game.phase == .asking { speakCard() } }
    }

    private var hint: CommandHint {
        switch game.phase {
        case .ready: return CommandHint(gesture: "Keep your hands in view")
        case .done: return CommandHint(gesture: "Shake out your hands")
        default: return CommandHint(gesture: "Hold it up to the camera")
        }
    }

    private var coach: (title: String, line: String) {
        switch game.phase {
        case .ready:
            return ("Ready when you are.", "Have a peek at the nine hastas first, if you like.")
        case .asking:
            if game.card?.returning == true { return ("This one\u{2019}s back.", "You\u{2019}ve seen the picture. Now it\u{2019}s yours.") }
            if game.card?.byMeaning == true { return ("Which one is it?", "Show me when it comes to you.") }
            return ("Show me \(hastaName).", "Hold it up where I can see it.")
        case .got:
            if game.card?.returning == true { return ("There it is!", "\(hastaName) came back, and you got it.") }
            return game.gained == 2 ? ("Lovely, that was quick!", "That\u{2019}s \(hastaName). Two points.")
                                    : ("Lovely!", "That\u{2019}s \(hastaName). One point.")
        case .missed:
            return ("Here\u{2019}s \(hastaName).", game.card?.returning == true
                    ? "Have a look. You can practise it whenever you like." : "Have a look. We\u{2019}ll come back to it in a bit.")
        case .done:
            let title = bestBefore == nil ? "Lovely first round!" : (isNewBest ? "Your best yet!" : "Lovely round!")
            if let id = game.lastReturned { return (title, "\(name(id)) came back, and you got it.") }
            if let id = game.missedIDs.first { return (title, "Have one more look at \(name(id)), then play again.") }
            return (title, "You got every card the first time.")
        }
    }

    // MARK: Start

    private static let rules = [
        "A card shows a name or a meaning. Show me that hasta.",
        "One point when you get it, and one more if you\u{2019}re quick.",
        "If time runs out, I\u{2019}ll show you the picture and bring that card back later.",
    ]

    private var introPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "A Quick Hand Game")
            Text("Hasta Rush").font(NFont.display(42)).foregroundStyle(Color.jasmine).tightDisplay(42)
            Text("See the name, show the hasta. Ten cards, about a minute.")
                .font(NFont.body(17)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Color.hairline)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(Self.rules.enumerated()), id: \.offset) { i, line in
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

    private var quickLook: some View {
        VStack(spacing: 12) {
            cardEyebrow("A Quick Look")
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(108), spacing: 10), count: 3), spacing: 12) {
                ForEach(HastaLibrary.all) { h in
                    VStack(spacing: 4) {
                        Button {
                            if turned.remove(h.id) == nil { turned.insert(h.id) }
                        } label: { TurningHand(hasta: h, turned: turned.contains(h.id)) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(h.name), \(h.meaning)")
                        Text(h.name).font(NFont.heading(14)).foregroundStyle(Color.kumkum)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            Text("Click a hand to see what it means.")
                .font(NFont.body(14)).foregroundStyle(Color.ink.opacity(0.75))
        }
        .padding(16)
        .frame(width: 376)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.cardCreamLight))
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }

    // MARK: Playing

    private var questionCard: some View {
        let edge: Color = game.phase == .got ? .mangoLeaf : (game.phase == .missed ? .turmeric : .clear)
        let meaning = game.card?.byMeaning == true
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(spacing: 20) {
            HStack {
                Text("CARD \((game.card?.dot ?? 0) + 1) OF \(RushDeck.size)").foregroundStyle(Color.ink.opacity(0.72))
                Spacer()
                Text(cardLabel.text.uppercased()).foregroundStyle(cardLabel.color)
            }
            .font(NFont.eyebrow(12)).tracking(1.4)
            VStack(spacing: 2) {
                Text(meaning ? "Show me the hasta that means" : "Show me")
                    .font(NFont.body(18)).foregroundStyle(Color.ink.opacity(0.75))
                Text(meaning ? hasta.meaning : hastaName)
                    .font(NFont.display(meaning && hasta.meaning.count > 12 ? 42 : 76)).foregroundStyle(Color.kumkum)
                    .multilineTextAlignment(.center)
                    .lineLimit(meaning && hasta.meaning.count > 12 ? 2 : 1).minimumScaleFactor(0.5)
                    .frame(height: 112)
            }
            HStack(spacing: 14) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.kumkum.opacity(0.14))
                        Capsule().fill(game.phase == .got ? Color.mangoLeaf : Color.sindoor)
                            .frame(width: g.size.width * game.remaining / RushGame.secondsPerCard)
                    }
                }
                .frame(height: 10)
                Text(game.phase == .missed ? "Time\u{2019}s up" : "\(Int(ceil(game.remaining)))s left")
                    .font(NFont.semibold(15)).monospacedDigit().foregroundStyle(Color.ink.opacity(0.75))
                    .frame(width: 64, alignment: .trailing)
            }
            HStack {
                ForEach(Array(game.dots.enumerated()), id: \.offset) { i, d in
                    if i > 0 { Spacer(minLength: 0) }
                    dotView(d, current: i == game.card?.dot)
                }
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(shape.fill(Color.cardCreamLight))
        .overlay(shape.strokeBorder(edge, lineWidth: 5))
        .compositingGroup()
        .shadow(color: game.phase == .got ? Color.mangoLeaf.opacity(0.8) : .black.opacity(0.28),
                radius: game.phase == .got ? 22 : 18, y: game.phase == .got ? 0 : 8)
        .animation(.easeOut(duration: 0.12), value: game.phase)
    }

    private var cardLabel: (text: String, color: Color) {
        switch game.phase {
        case .got: return ("Got It", Color(hex: 0x1F7344))
        case .missed where game.card?.returning != true: return ("Coming Back", Color(hex: 0x7A5A00))
        case .missed: return ("One To Practise", Color(hex: 0x7A5A00))
        default:
            if game.card?.returning == true { return ("Back Again", Color(hex: 0x7A5A00)) }
            return (game.card?.byMeaning == true ? "Meaning" : "Name", .sindoor)
        }
    }

    private func dotView(_ d: RushGame.Dot, current: Bool) -> some View {
        let fill: Color = d == .got ? .mangoLeaf : (d == .comingBack ? .turmeric : .clear)
        let line: Color = current && game.phase == .asking ? .kumkum : (d == .waiting ? Color.kumkum.opacity(0.28) : fill)
        return Circle().fill(fill).overlay(Circle().strokeBorder(line, lineWidth: 2)).frame(width: 22, height: 22)
    }

    private func pointsLabel(at p: CGPoint) -> some View {
        GeometryReader { geo in
            let aspect = app.camera.frameSize.width / max(app.camera.frameSize.height, 1)
            let q = FrameMapper(viewSize: geo.size, imageAspect: aspect, mirrored: app.store.settings.mirrored).map(p)
            HStack(spacing: 8) {
                Text("+\(game.gained)").font(NFont.display(32))
                if game.gained == 2 { Text("Quick!").font(NFont.semibold(17)) }
            }
            .foregroundStyle(Color.jasmine)
            .padding(.horizontal, 18).padding(.vertical, 4)
            .background(Capsule().fill(Color(hex: 0x1F7344)))
            .position(x: min(max(q.x + 120, 90), geo.size.width - 90),
                      y: min(max(q.y - 30, 100), geo.size.height - 120))
        }
        .allowsHitTesting(false)
    }

    // MARK: Final score

    private var scorePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(text: "Round Complete")
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(game.score)").font(NFont.display(96)).tightDisplay(96)
                    Text(game.score == 1 ? "Point" : "Points").font(NFont.heading(27))
                }
                .foregroundStyle(Color.jasmine)
                Text(bestLine).font(NFont.body(17)).foregroundStyle(Color.jasmine82)
            }
            Divider().overlay(Color.hairline)
            VStack(spacing: 8) {
                row("Right First Time", game.firstTime)
                row("Quick Ones", game.quick)
                row("Came Back And Got It", game.cameBack)
            }
            HStack(spacing: 10) {
                Button("Play Again") { start() }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                Button("Done") { app.home() }.buttonStyle(GhostButtonStyle())
            }
            .padding(.top, 4)
        }
        .frame(width: 320, alignment: .leading)
        .glass(radius: 20, padding: 22)
    }

    private var bestLine: String {
        guard let before = bestBefore else { return "That\u{2019}s your first score to beat." }
        if game.score > before { return "That\u{2019}s \(game.score - before) more than your last best." }
        return game.score == before ? "That matches your best." : "Your best is \(before)."
    }

    private func row(_ label: String, _ n: Int) -> some View {
        HStack {
            Text(label).font(NFont.body(16)).foregroundStyle(Color.jasmine)
            Spacer()
            Text("\(n)").font(NFont.bold(16)).foregroundStyle(Color.turmeric)
        }
    }

    private func pictureCard(_ eyebrow: String, _ id: String, practise: Bool = false) -> some View {
        VStack(spacing: 12) {
            cardEyebrow(eyebrow)
            if let h = HastaLibrary.byID(id) {
                HastaArt(hasta: h, drawing: true)
                    .frame(width: 244, height: 220)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.cardCream))
            }
            Text(name(id)).font(NFont.display(25)).foregroundStyle(Color.kumkum)
            if practise {
                Button { app.go(.hastaPractice(id)) } label: {
                    Text("Practise It").font(NFont.semibold(15)).foregroundStyle(Color.kumkum)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.kumkum.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(RowButtonStyle())
            }
        }
        .padding(16)
        .frame(width: 280)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.cardCreamLight))
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }

    private func cardEyebrow(_ t: String) -> some View {
        Text(t.uppercased()).font(NFont.eyebrow(12)).tracking(1.6).foregroundStyle(Color.sindoor)
    }

    // MARK: Logic

    private func start() {
        bestBefore = best
        var rng = SystemRandomNumberGenerator()
        let deck = RushDeck.deal(HastaLibrary.all.map(\.id), last: app.store.rush, using: &rng)
        app.store.noteRushDeal(deck)
        app.tala.prepare()
        popAt = nil
        game.start(deck)
        updateCounter()
        speakCard()
    }

    private func update(_ t: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(0.2, max(0, t - lastTime))
        lastTime = t
        guard !app.paused else { return }
        let frame = app.pose.frame
        var matching = false
        if game.phase == .asking {
            let h = hasta
            let needed = h.tracking == .experimental ? 0.84 : 0.999   // as in the hasta practice
            matching = (HastaClassifier.best(h, in: frame)?.score ?? 0) >= needed
            app.skeletonTint = matching ? .mangoLeaf : .jasmine
            if let hand = frame.hands.first { popAt = hand[.middleTip] ?? hand[.wrist] ?? popAt }
        }
        game.tick(dt, matching: matching, hands: frame.hands.count)
    }

    private func phaseChanged() {
        switch game.phase {
        case .got:
            app.tala.ting()
            app.skeletonTint = .mangoLeaf
            app.noteItem(hastaName)
        case .missed:
            app.skeletonTint = .jasmine
            app.coach.say("This is \(hastaName).", force: true)
        case .done:
            app.skeletonTint = .jasmine
            app.store.recordRush(game.score)
            app.coach.say("\(coach.title) \(game.score) \(game.score == 1 ? "point" : "points").", force: true)
        default:
            app.skeletonTint = .jasmine
        }
        updateCounter()
    }

    private func speakCard() {
        let byMeaning = game.card?.byMeaning == true
        app.coach.say(byMeaning ? "Show me \(hasta.meaning)." : "Show me \(hastaName).", force: true)
    }

    private func updateCounter() {
        switch game.phase {
        case .ready, .done: app.counterText = best.map { "Your Best \($0)" }
        default: app.counterText = "Score \(game.score)"
        }
    }

    private func handle(_ e: CommandEvent?) {
        guard let e else { return }
        switch e.command {
        case .next:
            if game.phase == .ready { start() } else { game.skip() }
        case .again:
            if game.phase == .ready || game.phase == .done { start() }
        default: break
        }
    }
}

/// A hand on the start page. Turned over, it shows what the name means and two of
/// the things it is used for. The game itself only ever asks for the name's meaning.
private struct TurningHand: View {
    let hasta: Hasta
    let turned: Bool

    private static let uses: [String: String] = [
        "pataka": "Clouds, A River", "tripataka": "A Crown, A Tree", "shikhara": "A Bow, A Pillar",
        "katakamukha": "Picking Flowers, Speaking", "alapadma": "The Full Moon, Beauty",
        "anjali": "Prayer, Greeting", "dola": "Rest, Sorrow", "utsanga": "Shyness, Armlets",
        "shivalinga": "Lord Shiva, Prayer",
    ]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        ZStack {
            HastaArt(hasta: hasta, drawing: true)
                .frame(width: 108, height: 108)
                .background(shape.fill(Color.cardCream))
                .opacity(turned ? 0 : 1)
            VStack(spacing: 4) {
                Text(hasta.meaning).font(NFont.heading(15)).foregroundStyle(Color.jasmine)
                    .lineLimit(3).minimumScaleFactor(0.8)
                Text(Self.uses[hasta.id] ?? "").font(NFont.medium(12)).foregroundStyle(Color.jasmine.opacity(0.9))
                    .lineLimit(2).minimumScaleFactor(0.9)
            }
            .multilineTextAlignment(.center)
            .padding(6)
            .frame(width: 108, height: 108)
            .background(shape.fill(Color.kumkum))
            .rotation3DEffect(.degrees(180), axis: (0, 1, 0))
            .opacity(turned ? 1 : 0)
        }
        // The sides swap halfway through the turn, when the card is edge on.
        .animation(.linear(duration: 0.01).delay(0.17), value: turned)
        .rotation3DEffect(.degrees(turned ? 180 : 0), axis: (0, 1, 0), perspective: 0.4)
        .animation(.easeInOut(duration: 0.35), value: turned)
        .contentShape(shape)
    }
}
