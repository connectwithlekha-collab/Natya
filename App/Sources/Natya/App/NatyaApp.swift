import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // When run with `swift run` there is no bundle, so make sure we get a
        // Dock icon and a real foreground window.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let icon = Res.url("AppIcon", "icns", in: "Images").flatMap(NSImage.init(contentsOf:)) {
            NSApp.applicationIconImage = icon
        }
        // Development: `-snapshot /path.png` saves the window after a few seconds and quits.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-snapshot"), i + 1 < args.count {
            let path = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                Self.snapshot(to: path)
                NSApp.terminate(nil)
            }
        }
    }

    static func snapshot(to path: String) {
        guard let window = NSApp.windows.first(where: { $0.isVisible }),
              let view = window.contentView?.superview ?? window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct NatyaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app: AppModel

    init() {
        Res.registerFonts()
        _app = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup("Natya") {
            RootView()
                .environment(app)
                .frame(minWidth: 1100, minHeight: 700)
                .preferredColorScheme(.dark)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    app.store.saveNow()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Practice") {
                Button("Home") { app.home() }.keyboardShortcut("0", modifiers: .command)
                Button("Hastas") { app.go(.hastaLibrary) }.keyboardShortcut("1", modifiers: .command)
                Button("Stances") { app.go(.stanceLibrary) }.keyboardShortcut("3", modifiers: .command)
                Button("Bhedas") { app.go(.bhedas) }.keyboardShortcut("4", modifiers: .command)
                Button("Adavus") { app.go(.adavu) }.keyboardShortcut("5", modifiers: .command)
                Button("Namaskaram") { app.go(.namaskaramCards) }.keyboardShortcut("6", modifiers: .command)
                Button("Hasta Rush") { app.go(.hastaRush) }.keyboardShortcut("8", modifiers: .command)
                Button("Warm-Up") { app.go(.warmUp) }.keyboardShortcut("7", modifiers: .command)
                Divider()
                Button("Practice Log") { app.go(.practiceLog) }.keyboardShortcut("l", modifiers: .command)
                Button("First Class Ready") { app.go(.firstClass) }
                Button("Glossary") { app.go(.glossary) }.keyboardShortcut("g", modifiers: .command)
                Divider()
                Button("End Session") { app.finishSession() }
                    .keyboardShortcut("e", modifiers: .command)
                    .disabled(!app.hasLiveSession)
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { app.go(.settings) }.keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
