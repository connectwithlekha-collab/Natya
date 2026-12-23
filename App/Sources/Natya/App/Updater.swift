import Foundation
import Observation
import Sparkle

/// Keeps Natya up to date with Sparkle. New versions are published as GitHub releases;
/// the feed is the appcast.xml attached to the latest release.
/// Sparkle does the checking, downloading, verifying and installing. This class is
/// Sparkle's "user driver": instead of Sparkle's own windows, it publishes a phase that
/// the coach bubble on Home and the Updates section in Settings show.
@Observable
final class AppUpdater: NSObject, SPUUserDriver {
    enum Phase: Equatable {
        case idle, checking, upToDate, failed
        case downloading(Double)   // 0...1
        case ready
    }

    private(set) var phase: Phase = .idle
    /// The version waiting to be installed, e.g. "1.5".
    private(set) var newVersion: String?
    /// One line about what's new, from the release.
    private(set) var newNotes: String?
    /// The learner tapped Later on the coach bubble. Settings still offers the restart.
    var bubbleDismissed = false

    /// False when running from `swift run`, where there is no app bundle to update.
    private(set) var isAvailable = false

    @ObservationIgnored private var updater: SPUUpdater?
    @ObservationIgnored private var installReply: ((SPUUserUpdateChoice) -> Void)?
    @ObservationIgnored private var expectedBytes: UInt64 = 0
    @ObservationIgnored private var receivedBytes: UInt64 = 0
    private var lastCheckedStorage: Date?
    private var autoStorage = true

    let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"

    var showsBubble: Bool { phase == .ready && !bubbleDismissed }

    var lastChecked: Date? { lastCheckedStorage }

    /// Get updates automatically: checks in the background and downloads what it finds.
    var automatic: Bool {
        get { autoStorage }
        set {
            autoStorage = newValue
            updater?.automaticallyChecksForUpdates = newValue
        }
    }

    func start() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let u = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        do {
            try u.start()
            updater = u
            isAvailable = true
            autoStorage = u.automaticallyChecksForUpdates
            lastCheckedStorage = u.lastUpdateCheckDate
        } catch {
            NSLog("Natya updater did not start: \(error.localizedDescription)")
        }
    }

    /// Check Now in Settings. Downloads straight away if something is found.
    func checkNow() {
        guard let updater, updater.canCheckForUpdates else { return }
        updater.checkForUpdates()
    }

    /// Restart in the coach bubble or Restart To Update in Settings.
    func restart() {
        guard let reply = installReply else { return }
        installReply = nil
        reply(.install)
    }

    // MARK: - SPUUserDriver

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        phase = .checking
    }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        newVersion = appcastItem.displayVersionString
        newNotes = Self.plainText(appcastItem.itemDescription)
        // Background checks only run with automatic updates on, so always fetch it.
        reply(.install)
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        phase = .upToDate
        lastCheckedStorage = Date()
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        NSLog("Natya update error: \(error.localizedDescription)")
        if phase != .ready { phase = .failed }
        lastCheckedStorage = Date()
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        expectedBytes = 0
        receivedBytes = 0
        phase = .downloading(0)
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expectedBytes = expectedContentLength
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedBytes += length
        guard expectedBytes > 0 else { return }
        phase = .downloading(min(Double(receivedBytes) / Double(expectedBytes), 1))
    }

    func showDownloadDidStartExtractingUpdate() {
        phase = .downloading(1)
    }

    func showExtractionReceivedProgress(_ progress: Double) {}

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        installReply = reply
        lastCheckedStorage = Date()
        bubbleDismissed = false
        phase = .ready
    }

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }

    func showUpdateInFocus() {}

    func dismissUpdateInstallation() {
        switch phase {
        case .checking, .downloading: phase = .idle
        default: break
        }
    }

    // MARK: -

    /// Release notes arrive as a short line, sometimes wrapped in HTML.
    private static func plainText(_ s: String?) -> String? {
        guard let s else { return nil }
        let text = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
