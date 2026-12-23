import SwiftUI

// MARK: - Root

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CameraLayer()
                if app.store.settings.showSkeleton {
                    SkeletonOverlay(highlight: app.highlight, tint: app.skeletonTint)
                        .allowsHitTesting(false)
                }
                screen
                    .id(routeKey)
                    .transition(.opacity)
                if !app.route.isOnboarding && app.route != .sessionComplete {
                    VStack {
                        TopBar()
                        Spacer()
                    }
                    .padding(.top, 14)
                }
                if app.paused {
                    PauseOverlay()
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .background(Color.ink)
        .onAppear { app.boot() }
        .onChange(of: app.pose.frame.time) { _, _ in app.checkGestures(app.pose.frame) }
        .background(KeyHandler { key in handleKey(key) })
    }

    private var routeKey: String { "\(app.route)" }

    @ViewBuilder private var screen: some View {
        switch app.route {
        case .welcome: WelcomeView()
        case .cameraPrivacy: CameraPrivacyView()
        case .calibration: CalibrationView()
        case .choosePath: ChoosePathView()
        case .home: HomeView()
        case .hastaLibrary: HastaLibraryView()
        case .hastaIntro(let id): HastaIntroView(hasta: HastaLibrary.byID(id) ?? HastaLibrary.pataka)
        case .hastaPractice(let id): HastaPracticeView(hasta: HastaLibrary.byID(id) ?? HastaLibrary.pataka)
        case .namaskaram: NamaskaramView()
        case .namaskaramCards: NamaskaramCardsView()
        case .stances: StancesView()
        case .stanceLibrary: StanceLibraryView()
        case .stancePractice(let id): StancesView(start: BodyChecks.Stance(rawValue: id))
        case .bhedas: BhedaLibraryView()
        case .bhedaPractice(let id): BhedaPracticeView(bheda: Bheda.byID(id) ?? Bheda.all[0])
        case .adavu: AdavuView()
        case .hastaRush: HastaRushView()
        case .warmUp: WarmUpView()
        case .glossary: GlossaryView()
        case .sessionComplete: SessionCompleteView()
        case .firstClass: FirstClassReadyView()
        case .practiceLog: PracticeLogView()
        case .settings: SettingsView()
        }
    }

    private func handleKey(_ key: KeyHandler.Key) -> Bool {
        switch key {
        case .escape:
            if app.route.module != nil { app.send(app.paused ? .resume : .pause) }
            else if app.paused { app.send(.resume) }
            else { app.back() }
        case .right: app.send(.next)
        case .left: app.send(.back)
        case .space: app.send(.again)
        case .char("m"): app.updateSettings { $0.mirrored.toggle() }
        case .char("s"): app.updateSettings { $0.showSkeleton.toggle() }
        case .char("h"): app.send(.showMe)
        default: return false
        }
        return true
    }
}

/// Camera feed, or the warm room backdrop when there's no camera.
struct CameraLayer: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        ZStack {
            CameraRoomBackdrop()
            if app.camera.status == .running {
                CameraPreview(session: app.camera.session, mirrored: app.store.settings.mirrored)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Keyboard

/// Captures key presses for the whole window, unless a text field has focus.
struct KeyHandler: NSViewRepresentable {
    enum Key: Equatable { case escape, left, right, space, char(Character) }
    let onKey: (Key) -> Bool

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if let responder = event.window?.firstResponder, responder is NSTextView { return event }
            if event.modifierFlags.intersection([.command, .control, .option]).isEmpty == false { return event }
            let key: Key?
            switch event.keyCode {
            case 53: key = .escape
            case 123: key = .left
            case 124: key = .right
            case 49: key = .space
            default: key = event.charactersIgnoringModifiers?.lowercased().first.map { .char($0) }
            }
            if let key, context.coordinator.onKey(key) { return nil }
            return event
        }
        return v
    }

    func updateNSView(_ nsView: NSView, context: Context) { context.coordinator.onKey = onKey }

    func makeCoordinator() -> Coordinator { Coordinator(onKey: onKey) }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        if let m = coordinator.monitor { NSEvent.removeMonitor(m) }
    }

    final class Coordinator {
        var onKey: (Key) -> Bool
        var monitor: Any?
        init(onKey: @escaping (Key) -> Bool) { self.onKey = onKey }
    }
}

// MARK: - Top bar

struct TopBar: View {
    @Environment(AppModel.self) private var app
    var trailing: String? = nil

    var body: some View {
        HStack {
            Button { app.home() } label: {
                GlassPill {
                    NatyaMark(size: 24)
                    Text("Natya").font(NFont.heading(15)).foregroundStyle(Color.jasmine)
                    Rectangle().fill(Color.hairline).frame(width: 1, height: 14)
                    Text(app.route.title).font(NFont.medium(13)).foregroundStyle(Color.jasmine82)
                }
            }
            .buttonStyle(RowButtonStyle())
            .help("Home")
            Spacer()
            if let counter = app.counterText {
                GlassPill { Text(counter.uppercased()).font(NFont.eyebrow(11)).tracking(1.2).foregroundStyle(Color.jasmine) }
            } else if app.store.streak > 0 {
                GlassPill { Text("Day \(app.store.streak) Streak".uppercased()).font(NFont.eyebrow(11)).tracking(1.2).foregroundStyle(Color.jasmine) }
            }
            Button { app.updateSettings { $0.mirrored.toggle() } } label: {
                GlassPill {
                    Circle().fill(app.store.settings.mirrored ? Color.sindoor : Color.jasmine60).frame(width: 7, height: 7)
                    Text(app.store.settings.mirrored ? "MIRROR ON" : "MIRROR OFF")
                        .font(NFont.eyebrow(11)).tracking(1.2).foregroundStyle(Color.jasmine)
                }
            }
            .buttonStyle(RowButtonStyle())
            .help("Mirror the camera (M)")
            Button { app.go(.settings) } label: {
                GlassPill {
                    Image(systemName: "gearshape").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.jasmine)
                }
            }
            .buttonStyle(RowButtonStyle())
            .help("Settings")
        }
        .padding(.leading, 84)   // clear of the window's traffic lights
        .padding(.trailing, 24)
    }
}

// MARK: - Command bar

struct CommandHint {
    var gesture: String?
}

struct CommandBar: View {
    let hint: CommandHint

    var body: some View {
        HStack(spacing: 14) {
            if let g = hint.gesture {
                Text(g).font(NFont.body(13)).foregroundStyle(Color.jasmine82)
                Rectangle().fill(Color.hairline).frame(width: 1, height: 16)
            }
            HStack(spacing: 5) {
                KeyCap(label: "←")
                KeyCap(label: "→")
                KeyCap(label: "esc")
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .padding(.vertical, 10)
        .background(Capsule().fill(Color.ink.opacity(0.66)))
        .background(Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .dark))
        .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
    }
}

// MARK: - Coach

struct CoachBubble: View {
    var face: Sprite = .faceHappy
    let title: String
    let message: String
    var accent: Color = .jasmine
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            CoachAvatar(face: face, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                DisplayText(title, size: 21, color: accent)
                Text(message).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing { trailing }
        }
        .animation(.easeInOut(duration: 0.25), value: title + message)
        .glass(radius: 18, padding: 14)
    }
}

/// Circular hold timer: fills as the pose is held.
struct HoldRing: View {
    var progress: Double
    var label: String
    var color: Color = .sindoor
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().stroke(Color.jasmine.opacity(0.16), lineWidth: 3.5)
            Circle().trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.15), value: progress)
            Text(label).font(NFont.semibold(12)).foregroundStyle(Color.jasmine)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Reference card ("Match This")

struct ReferenceCard<Art: View>: View {
    var eyebrow = "Match This"
    var title: String? = nil
    let caption: String
    var width: CGFloat = 156
    @ViewBuilder var art: Art

    var body: some View {
        VStack(spacing: 8) {
            Text(eyebrow.uppercased()).font(NFont.eyebrow(10)).tracking(1.4).foregroundStyle(Color.sindoor)
            art.frame(height: width * 0.86)
            if let title {
                Text(title).font(NFont.heading(15)).foregroundStyle(Color.ink)
            }
            Text(caption).font(NFont.body(12)).foregroundStyle(Color.ink.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(width: width)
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

// MARK: - Pause

struct PauseOverlay: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 18) {
            CoachAvatar(face: .faceSerene, size: 72)
            Text("Paused").font(NFont.display(34)).foregroundStyle(Color.jasmine)
            Text("Take a breath. Your camera stays on, nothing is recorded.")
                .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
            HStack(spacing: 10) {
                Button("Resume") { app.send(.resume) }.buttonStyle(PrimaryButtonStyle())
                Button("Settings") { app.paused = false; app.go(.settings) }.buttonStyle(GhostButtonStyle())
                if app.route.module != nil {
                    Button("End Session") { app.finishSession() }.buttonStyle(GhostButtonStyle())
                }
            }
            HStack(spacing: 6) {
                Text("Press").font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                KeyCap(label: "esc")
                Text("to resume").font(NFont.body(12)).foregroundStyle(Color.jasmine60)
            }
        }
        .frame(width: 440)
        .glass(radius: 24, padding: 32)
    }
}

// MARK: - Screen scaffolding

/// Standard layout for a camera screen: content over the feed with the
/// command bar along the bottom.
struct CameraScreen<Content: View>: View {
    let hint: CommandHint
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .bottom) {
            content
                .padding(.top, 70)
                .padding(.horizontal, 24)
                .padding(.bottom, 76)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            CommandBar(hint: hint).padding(.bottom, 20)
        }
    }
}

/// Back link used at the top of floating panels.
struct BackLink: View {
    @Environment(AppModel.self) private var app
    var label = "Back"
    var body: some View {
        Button { app.back() } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 11, weight: .bold))
                Text(label).font(NFont.medium(13))
            }
            .foregroundStyle(Color.jasmine82)
        }
        .buttonStyle(RowButtonStyle())
    }
}
