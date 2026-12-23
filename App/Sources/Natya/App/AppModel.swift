import SwiftUI
import Observation

enum Route: Hashable {
    case welcome, cameraPrivacy, calibration, choosePath
    case home
    case hastaLibrary
    case hastaIntro(String)
    case hastaPractice(String)
    case namaskaram
    case namaskaramCards
    case stances
    case stanceLibrary
    case stancePractice(String)
    case bhedas
    case bhedaPractice(String)
    case adavu
    case hastaRush
    case warmUp
    case glossary
    case sessionComplete
    case firstClass
    case practiceLog
    case settings

    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .cameraPrivacy: return "Camera"
        case .calibration: return "Calibration"
        case .choosePath: return "About You"
        case .home: return "Home"
        case .hastaLibrary: return "Hastas"
        case .hastaIntro(let id), .hastaPractice(let id): return HastaLibrary.byID(id)?.name ?? "Hasta"
        case .namaskaram, .namaskaramCards: return "Namaskaram"
        case .stances, .stanceLibrary: return "Stances"
        case .stancePractice(let id): return BodyChecks.Stance(rawValue: id)?.name ?? "Stances"
        case .bhedas: return "Bhedas"
        case .bhedaPractice(let id): return Bheda.byID(id)?.name ?? "Bheda"
        case .adavu: return "Adavus"
        case .hastaRush: return "Hasta Rush"
        case .warmUp: return "Warm-Up"
        case .glossary: return "Glossary"
        case .sessionComplete: return "Session Complete"
        case .firstClass: return "First Class Ready"
        case .practiceLog: return "Practice Log"
        case .settings: return "Settings"
        }
    }

    /// Which Vision requests the screen needs.
    var wants: PoseEngine.Wants {
        switch self {
        case .hastaPractice, .hastaIntro: return [.hands]
        case .stances, .stancePractice, .calibration: return [.body, .hands]
        case .adavu, .namaskaram: return [.body]   // body only, so strikes are caught sooner
        case .bhedaPractice: return [.face, .hands]   // hands for thumbs up
        case .warmUp: return [.body]
        default: return [.hands]   // for gestures on the home screens
        }
    }

    /// A practice screen: time here counts towards a session.
    var module: String? {
        switch self {
        case .hastaPractice: return "Hastas"
        case .namaskaram: return "Namaskaram"
        case .stances, .stancePractice: return "Stances"
        case .bhedaPractice: return "Bhedas"
        case .adavu: return "Adavus"
        case .hastaRush: return "Hasta Rush"
        case .warmUp: return "Warm-Up"
        default: return nil
        }
    }

    init?(debugName: String) {
        let map: [String: Route] = [
            "welcome": .welcome, "camera": .cameraPrivacy, "calibration": .calibration, "path": .choosePath,
            "home": .home, "hastas": .hastaLibrary, "intro": .hastaIntro("tripataka"), "practice": .hastaPractice("pataka"),
            "namaskaram": .namaskaram, "namaskaramcards": .namaskaramCards, "stances": .stances, "stancelib": .stanceLibrary, "bhedas": .bhedas, "bheda": .bhedaPractice("sundari"), "adavu": .adavu, "rush": .hastaRush,
            "warmup": .warmUp, "glossary": .glossary, "complete": .sessionComplete, "ready": .firstClass,
            "log": .practiceLog, "settings": .settings,
        ]
        guard let r = map[debugName] else { return nil }
        self = r
    }

    var isOnboarding: Bool {
        switch self {
        case .welcome, .cameraPrivacy, .calibration, .choosePath: return true
        default: return false
        }
    }
}

struct CommandEvent: Equatable {
    let id = UUID()
    let command: PracticeCommand
}

/// The session in progress, collected across practice screens.
struct LiveSession {
    var start = Date()
    var modules: [String] = []
    var items: [String] = []
    var gotIt: [String] = []
    var bestHold: Double = 0
    var activeSeconds: Double = 0
}

@Observable
final class AppModel {
    let camera = CameraService()
    let pose = PoseEngine()
    let store = ProgressStore()
    let tala = TalaPlayer()
    @ObservationIgnored let coach = CoachVoice()
    let updater = AppUpdater()

    private(set) var route: Route = .welcome
    private(set) var history: [Route] = []
    var paused = false
    var command: CommandEvent?
    /// Whether the current screen accepts thumbs up as "next".
    var thumbsUpEnabled = true
    /// Optional counter shown in the top bar, like "1 of 28".
    var counterText: String?
    /// Skeleton colouring set by practice screens.
    var highlight: [Finger: Color] = [:]
    var skeletonTint: Color = .jasmine
    /// Body joints to draw in turmeric, for the part that needs a small fix.
    var skeletonWarn: Set<BodyJoint> = []
    /// Bheda practice: where the head should go, drawn over the camera.
    var faceGuide: FaceGuide?

    var session = LiveSession()
    private(set) var lastSession: PracticeSession?
    @ObservationIgnored private var routeEnteredAt = Date()
    @ObservationIgnored private var thumbsSince: Date?
    @ObservationIgnored private var lastGestureAt = Date.distantPast

    init() {
        camera.onFrame = { [pose] pb in pose.process(pb) }
        route = store.profile.onboarded ? .home : .welcome
        // Development: `Natya -route hastas` opens a screen directly.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-route"), i + 1 < args.count, let r = Route(debugName: args[i + 1]) {
            route = r
        }
        pose.wants = route.wants
        coach.enabled = store.settings.coachVoice
        tala.volume = store.settings.talaVolume
        updater.start()
    }

    func boot() {
        if store.profile.onboarded || camera.authorization == .authorized {
            camera.requestAndStart(preferredID: store.settings.cameraID)
        }
    }

    // MARK: Navigation

    func go(_ r: Route) {
        guard r != route else { return }
        leave(route)
        history.append(route)
        if history.count > 30 { history.removeFirst() }
        enter(r)
    }

    /// Replace the current screen without growing history (onboarding flow, next hasta).
    func replace(_ r: Route) {
        leave(route)
        enter(r)
    }

    func back() {
        guard let prev = history.popLast() else { return }
        leave(route)
        enter(prev)
    }

    func home() {
        leave(route)
        history.removeAll()
        enter(.home)
    }

    /// The last onboarding step: mark it done and go home.
    func finishOnboarding() {
        var prof = store.profile
        prof.onboarded = true
        store.profile = prof
        home()
    }

    private func enter(_ r: Route) {
        withAnimation(.easeInOut(duration: 0.28)) { route = r }
        pose.wants = r.wants
        thumbsUpEnabled = true
        counterText = nil
        highlight = [:]
        skeletonTint = .jasmine
        skeletonWarn = []
        faceGuide = nil
        routeEnteredAt = Date()
        if let m = r.module {
            if session.modules.isEmpty { session.start = Date() }
            if !session.modules.contains(m) { session.modules.append(m) }
        }
    }

    private func leave(_ r: Route) {
        if r.module != nil { session.activeSeconds += Date().timeIntervalSince(routeEnteredAt) }
        if r == .adavu { tala.stop() }
        coach.stop()
    }

    // MARK: Session

    func noteItem(_ name: String) {
        if !session.items.contains(name) { session.items.append(name) }
    }

    func noteGotIt(_ name: String) {
        noteItem(name)
        if !session.gotIt.contains(name) { session.gotIt.append(name) }
    }

    func noteHold(_ seconds: Double) { session.bestHold = max(session.bestHold, seconds) }

    var hasLiveSession: Bool { !session.modules.isEmpty }

    /// Saves the running session and shows the summary.
    func finishSession() {
        leave(route)
        routeEnteredAt = Date()
        if hasLiveSession {
            let s = PracticeSession(start: session.start,
                                    seconds: max(session.activeSeconds, 1),
                                    module: session.modules.joined(separator: ", "),
                                    items: session.items, gotIt: session.gotIt,
                                    bestHold: session.bestHold)
            store.add(s)
            lastSession = s
        }
        session = LiveSession()
        paused = false
        history.removeAll()
        history.append(.home)
        enter(.sessionComplete)
    }

    // MARK: Commands

    func send(_ c: PracticeCommand) {
        switch c {
        case .pause:
            withAnimation(.easeOut(duration: 0.2)) { paused = true }
        case .resume:
            withAnimation(.easeOut(duration: 0.2)) { paused = false }
        default:
            if paused { return }
            command = CommandEvent(command: c)
        }
    }

    /// Called on every pose frame from the root view.
    func checkGestures(_ frame: PoseFrame) {
        guard store.settings.gestures, thumbsUpEnabled, !paused,
              Date().timeIntervalSince(lastGestureAt) > 2 else { thumbsSince = nil; return }
        if HastaClassifier.isThumbsUp(frame) {
            if thumbsSince == nil { thumbsSince = Date() }
            if Date().timeIntervalSince(thumbsSince!) > 0.7 {
                thumbsSince = nil
                lastGestureAt = Date()
                send(.next)
            }
        } else {
            thumbsSince = nil
        }
    }

    // MARK: Settings

    func updateSettings(_ change: (inout Settings) -> Void) {
        var s = store.settings
        change(&s)
        let old = store.settings
        store.settings = s
        coach.enabled = s.coachVoice
        tala.volume = s.talaVolume
        if s.cameraID != old.cameraID, let id = s.cameraID { camera.select(deviceID: id) }
    }

    var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return "Good Morning"
        case 12..<17: return "Good Afternoon"
        default: return "Good Evening"
        }
    }
}
