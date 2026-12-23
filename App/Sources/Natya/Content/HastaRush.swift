import Foundation
import Observation

/// One question in Hasta Rush: a hasta, asked for by its name or by its meaning.
struct RushCard: Equatable {
    let hastaID: String
    let byMeaning: Bool
    /// A card that ran out of time earlier and came back at the end.
    var returning = false
    /// Which of the ten dots this card fills.
    var dot = 0
}

/// What the app remembers between games.
struct RushRecord: Codable, Equatable {
    var best: Int?
    /// The last deal, so the following game is always a different one.
    var lastFirst: String?
    var lastByName: [String] = []
}

enum RushDeck {
    static let size = 10

    /// Every hasta once plus one repeat, shuffled. Hastas asked by name in the last game
    /// are asked by meaning in this one, and the reverse.
    static func deal<R: RandomNumberGenerator>(_ ids: [String], last: RushRecord?, using rng: inout R) -> [RushCard] {
        var order = ids.shuffled(using: &rng)
        if order.count > 1, order[0] == last?.lastFirst { order.swapAt(0, Int.random(in: 1..<order.count, using: &rng)) }

        let byName: Set<String>
        if let last, last.lastFirst != nil {
            byName = Set(ids).subtracting(last.lastByName)
        } else {
            byName = Set(ids.shuffled(using: &rng).prefix((ids.count + 1) / 2))
        }
        var cards = order.map { RushCard(hastaID: $0, byMeaning: !byName.contains($0)) }

        // The repeat asks the other way round, and sits well away from the first time.
        let i = Int.random(in: 0..<cards.count, using: &rng)
        let again = RushCard(hastaID: cards[i].hastaID, byMeaning: !cards[i].byMeaning)
        let spots = (1...cards.count).filter { ($0 > i ? $0 - i : i + 1 - $0) >= 3 }
        cards.insert(again, at: spots.randomElement(using: &rng) ?? cards.count)
        for n in cards.indices { cards[n].dot = n }
        return cards
    }
}

/// The rules of a round, kept apart from the camera and the screen.
@Observable
final class RushGame {
    enum Phase { case ready, asking, got, missed, done }
    enum Dot { case waiting, got, comingBack }

    static let secondsPerCard = 6.0
    /// Answering with at least this much time left earns the extra point.
    static let quickLeft = 3.0
    /// How long a hasta is held before it counts.
    static let hold = 0.4
    static let gotPause = 1.3
    static let missedPause = 3.2

    private(set) var phase: Phase = .ready
    private(set) var cards: [RushCard] = []
    private(set) var index = 0
    private(set) var dots: [Dot] = []
    private(set) var remaining = RushGame.secondsPerCard
    private(set) var score = 0
    private(set) var gained = 0
    private(set) var firstTime = 0
    private(set) var quick = 0
    private(set) var cameBack = 0
    /// Hastas that ran out of time, in order.
    private(set) var missedIDs: [String] = []
    private(set) var lastReturned: String?

    @ObservationIgnored private var grace = 0.0
    @ObservationIgnored private var held = 0.0
    @ObservationIgnored private var sinceMatch = 0.0
    @ObservationIgnored private var pause = 0.0
    /// The last answer can look like this one too (a flat hand from Anjali is also a
    /// Pataka), so a match left over from before waits until the hands change.
    @ObservationIgnored private var leftover: Int?
    @ObservationIgnored private var fresh = true

    var card: RushCard? { cards.indices.contains(index) ? cards[index] : nil }

    func start(_ deck: [RushCard]) {
        cards = deck
        dots = Array(repeating: .waiting, count: deck.count)
        index = 0
        score = 0; gained = 0; firstTime = 0; quick = 0; cameBack = 0
        missedIDs = []; lastReturned = nil
        ask()
        grace = 1.2   // time to lift the hands off the keyboard
    }

    func reset() { phase = .ready }

    private func ask() {
        phase = .asking
        remaining = Self.secondsPerCard
        gained = 0
        grace = 0; held = 0; sinceMatch = 0
        leftover = nil; fresh = true
    }

    func tick(_ dt: Double, matching: Bool, hands: Int) {
        switch phase {
        case .ready, .done: return
        case .got, .missed:
            pause -= dt
            if pause <= 0 { advance() }
        case .asking:
            if grace > 0 { grace -= dt } else { remaining = max(0, remaining - dt) }
            if fresh { fresh = false; if matching { leftover = hands } }
            if let l = leftover, !matching || hands != l { leftover = nil }
            if matching, leftover == nil {
                held += dt
                sinceMatch = 0
                if held >= Self.hold { got(); return }
            } else {
                sinceMatch += dt
                if sinceMatch > 0.25 { held = 0 }   // forgive a flicker of a few frames
            }
            if remaining <= 0, held == 0 { miss() }
        }
    }

    /// Moves past a card: an unanswered one counts as time running out.
    func skip() {
        switch phase {
        case .asking: miss()
        case .got, .missed: advance()
        case .ready, .done: break
        }
    }

    private func got() {
        guard let c = card else { return }
        if c.returning {
            gained = 1
            cameBack += 1
            lastReturned = c.hastaID
        } else {
            let fast = remaining >= Self.quickLeft
            gained = fast ? 2 : 1
            firstTime += 1
            if fast { quick += 1 }
        }
        score += gained
        dots[c.dot] = .got
        pause = Self.gotPause
        phase = .got
    }

    private func miss() {
        guard let c = card else { return }
        remaining = 0
        dots[c.dot] = .comingBack
        if !c.returning {
            if !missedIDs.contains(c.hastaID) { missedIDs.append(c.hastaID) }
            cards.append(RushCard(hastaID: c.hastaID, byMeaning: c.byMeaning, returning: true, dot: c.dot))
        }
        pause = Self.missedPause
        phase = .missed
    }

    private func advance() {
        if index + 1 < cards.count { index += 1; ask() } else { phase = .done }
    }
}
