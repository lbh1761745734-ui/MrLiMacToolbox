import AppKit
import Combine
#if TOOLBOX_SPARKLE
import Sparkle
#endif

/// Sparkle owns scheduling, preferences, signature checks and installation.
/// Do not start it for offscreen renders, startup probes or development builds.
@MainActor
final class Updates: NSObject, ObservableObject {
    static let shared = Updates()
    private override init() { super.init() }

    #if TOOLBOX_SPARKLE
    @Published private(set) var canCheck = false
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil
    )
    private var started = false
    private var observers: [NSKeyValueObservation] = []

    func start() {
        guard !started, !CommandLine.arguments.contains("--verify-startup") else { return }
        started = true
        controller.startUpdater()
        // Check a newly installed older copy on first launch. Thereafter let
        // Sparkle schedule checks and respect both preferences and skipped items.
        let updater = controller.updater
        if updater.automaticallyChecksForUpdates && updater.lastUpdateCheckDate == nil {
            updater.checkForUpdatesInBackground()
        }
        observers.append(updater.observe(\.canCheckForUpdates, options: [.initial,.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            DispatchQueue.main.async { self?.canCheck = value }
        })
        for path in [\SPUUpdater.automaticallyChecksForUpdates,
                     \SPUUpdater.automaticallyDownloadsUpdates] {
            observers.append(controller.updater.observe(path, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async { self?.objectWillChange.send() }
            })
        }
        objectWillChange.send()
    }

    @objc func check() {
        start()
        guard started else { return }
        controller.checkForUpdates(nil)
    }

    var automatic: Bool {
        get {
            guard started else { return true }
            let updater = controller.updater
            return updater.automaticallyChecksForUpdates && updater.automaticallyDownloadsUpdates
        }
        set {
            guard started else { return }
            let updater = controller.updater
            // Switch in the right order: Sparkle only allows background
            // downloads when its automatic check preference is also enabled.
            if newValue {
                updater.automaticallyChecksForUpdates = true
                updater.automaticallyDownloadsUpdates = true
            } else {
                updater.automaticallyDownloadsUpdates = false
                updater.automaticallyChecksForUpdates = false
            }
            objectWillChange.send()
        }
    }
    #else
    // Preview builds are deliberately isolated from the release update channel.
    @Published var automatic = true
    var canCheck: Bool { false }
    func start() {}
    @objc func check() {}
    #endif
}
