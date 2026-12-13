// Minimal isolated test host. It never starts Toolbox or controls this Mac.
import AppKit

@main
@MainActor
struct UpdateProbe {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let updater = Updates.shared
        let flags = CommandLine.arguments
        DispatchQueue.main.async {
            updater.start()
            updater.start()  // Must not check twice.
            if flags.contains("preferences") {
                precondition(updater.automatic)
                updater.automatic = false
                precondition(!updater.automatic)
            } else if flags.contains("restore") {
                precondition(!updater.automatic)
                updater.automatic = true
                precondition(updater.automatic)
            } else {
                precondition(updater.automatic)
            }
            let waiting: Double = flags.contains("prepare") ? 13 : 0.4
            DispatchQueue.main.asyncAfter(deadline: .now() + waiting) {
                NSApp.terminate(nil)
            }
        }
        app.run()
    }
}
