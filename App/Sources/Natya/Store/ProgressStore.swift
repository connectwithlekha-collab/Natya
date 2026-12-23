import Foundation
import Observation

struct PracticeSession: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var seconds: Double
    var module: String          // "Hastas", "Stances", ...
    var items: [String]         // what was practised, e.g. "Pataka"
    var gotIt: [String]         // what reached "Got It" in this session
    var bestHold: Double = 0
}

struct Settings: Codable, Equatable {
    var mirrored = true
    var showSkeleton = true
    var coachVoice = false
    var gestures = true
    var talaVolume: Double = 0.7
    var cameraID: String?
}

struct Profile: Codable {
    var onboarded = false
    var experience: Experience = .new
    var path = "kalakshetra"
    var createdAt = Date()
}

/// Everything persisted, in one small JSON file.
struct SavedState: Codable {
    var profile = Profile()
    var settings = Settings()
    var sessions: [PracticeSession] = []
    /// Item keys that reached "Got It", e.g. "hasta:pataka", with the date.
    var mastered: [String: Date] = [:]
    /// Item keys tried at least once.
    var tried: [String: Date] = [:]
    var bestHolds: [String: Double] = [:]
    /// Optional, so progress saved before Hasta Rush existed still loads.
    var rush: RushRecord?
}

@Observable
final class ProgressStore {
    private(set) var state = SavedState()
    @ObservationIgnored private let url: URL
    @ObservationIgnored private var saveWork: DispatchWorkItem?

    init() {
        // Development snapshots use their own store so they never touch real progress.
        let dev = ProcessInfo.processInfo.arguments.contains("-snapshot")
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(dev ? "Natya-Dev" : "Natya", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("progress.json")
        if let data = try? Data(contentsOf: url) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let s = try? decoder.decode(SavedState.self, from: data) { state = s }
        }
    }

    // MARK: Mutations

    var settings: Settings {
        get { state.settings }
        set { state.settings = newValue; scheduleSave() }
    }

    var profile: Profile {
        get { state.profile }
        set { state.profile = newValue; scheduleSave() }
    }

    func markTried(_ key: String) {
        if state.tried[key] == nil { state.tried[key] = Date(); scheduleSave() }
    }

    func markMastered(_ key: String) {
        markTried(key)
        if state.mastered[key] == nil { state.mastered[key] = Date(); scheduleSave() }
    }

    func recordHold(_ key: String, seconds: Double) {
        if seconds > (state.bestHolds[key] ?? 0) { state.bestHolds[key] = seconds; scheduleSave() }
    }

    var rush: RushRecord { state.rush ?? RushRecord() }

    func noteRushDeal(_ deck: [RushCard]) {
        var r = rush
        r.lastFirst = deck.first?.hastaID
        // The repeat asks the other way round, so go by each hasta's first card.
        var seen = Set<String>()
        r.lastByName = deck.filter { seen.insert($0.hastaID).inserted && !$0.byMeaning }.map(\.hastaID)
        state.rush = r
        scheduleSave()
    }

    func recordRush(_ score: Int) {
        var r = rush
        r.best = max(score, r.best ?? 0)
        state.rush = r
        scheduleSave()
    }

    func add(_ session: PracticeSession) {
        guard session.seconds >= 5 else { return }
        state.sessions.append(session)
        scheduleSave()
    }

    func resetAll() {
        let keepSettings = state.settings
        state = SavedState()
        state.settings = keepSettings
        saveNow()
    }

    // MARK: Queries

    func isMastered(_ key: String) -> Bool { state.mastered[key] != nil }
    func wasTried(_ key: String) -> Bool { state.tried[key] != nil }

    var masteredHastaCount: Int { state.mastered.keys.filter { $0.hasPrefix("hasta:") && HastaLibrary.isInSet(String($0.dropFirst(6))) }.count }

    /// Consecutive days with practice, counting today or yesterday as live.
    var streak: Int {
        let cal = Calendar.current
        let days = Set(state.sessions.map { cal.startOfDay(for: $0.start) })
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while days.contains(day) {
            n += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }

    var totalMinutes: Int { Int(state.sessions.reduce(0) { $0 + $1.seconds } / 60) }

    func minutes(on day: Date) -> Double {
        let cal = Calendar.current
        return state.sessions.filter { cal.isDate($0.start, inSameDayAs: day) }.reduce(0) { $0 + $1.seconds } / 60
    }

    /// Day number since the profile started, for "Day 6" greetings.
    var dayNumber: Int {
        let cal = Calendar.current
        let first = state.sessions.map(\.start).min() ?? state.profile.createdAt
        return (cal.dateComponents([.day], from: cal.startOfDay(for: first), to: cal.startOfDay(for: Date())).day ?? 0) + 1
    }

    // MARK: First Class Ready

    struct Milestone: Identifiable {
        let id: String
        let title: String
        let detail: String
        let progress: Double
    }

    var milestones: [Milestone] {
        let bhedas = Bheda.all.filter { wasTried("bheda:\($0.id)") }.count
        let aramandi = state.bestHolds["stance:aramandi"] ?? 0
        return [
            Milestone(id: "namaskaram", title: "Namaskaram", detail: "Complete the salute once",
                      progress: isMastered("namaskaram") ? 1 : (wasTried("namaskaram") ? 0.5 : 0)),
            Milestone(id: "aramandi", title: "Hold Aramandi for 20 Seconds", detail: "Best hold \(Int(aramandi))s",
                      progress: min(1, aramandi / 20)),
            Milestone(id: "hastas", title: "The Nine Hastas", detail: "\(masteredHastaCount) of \(HastaLibrary.all.count) got",
                      progress: min(1, Double(masteredHastaCount) / Double(HastaLibrary.all.count))),
            Milestone(id: "tattadavu", title: "Tattadavu on the Beat", detail: "One full cycle of 8",
                      progress: isMastered("adavu:tattadavu-1") ? 1 : (wasTried("adavu:tattadavu-1") ? 0.4 : 0)),
            Milestone(id: "bhedas", title: "Head and Eye Movements", detail: "\(bhedas) of \(Bheda.all.count) tried",
                      progress: Double(bhedas) / Double(Bheda.all.count)),
        ]
    }

    var readiness: Double {
        let m = milestones
        return m.reduce(0) { $0 + $1.progress } / Double(m.count)
    }

    // MARK: Persistence

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func saveNow() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state) { try? data.write(to: url, options: .atomic) }
    }
}
