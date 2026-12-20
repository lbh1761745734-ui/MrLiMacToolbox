import Foundation

/// Snapshot for one action. Never cache either the OS or the user's grants in preferences.
struct SystemPermissions {
    private let version: OperatingSystemVersion
    init(_ version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        self.version = version
    }
    private func atLeast(_ major: Int, _ minor: Int = 0) -> Bool {
        (version.majorVersion, version.minorVersion) >= (major, minor)
    }

    var scopedAccess: Bool { atLeast(27, 3) }
    var inputPane: String {
        if scopedAccess { return "系统与App保护覆盖" }
        return atLeast(27) ? "设备控制和数据访问" : "辅助功能"
    }
    var inputHelp: String {
        "请在「隐私与安全 → \(inputPane)」中允许工具箱，再试一次。"
    }
    func skippedLocations(_ count: Int) -> String {
        scopedAccess ? "已跳过 \(count) 处没有权限的位置。可以只允许访问需要的文件夹。"
                     : "有 \(count) 处没有访问权限，已跳过。需要时可允许完全磁盘访问。"
    }
    enum Pane: String {
        case input = "Privacy_Accessibility"
        case files = "Privacy_AllFiles"
    }
    func settings(_ pane: Pane) -> URL? {
        // The same Accessibility anchor routes this app to the override pane on 27.3.
        let section = scopedAccess ? "com.apple.settings.PrivacySecurity.extension" : "com.apple.preference.security"
        return URL(string: "x-apple.systempreferences:\(section)?\(pane.rawValue)")
    }
    var supportsAppAudio: Bool { atLeast(14, 2) }

    // Sleep, fan and power changes use the system administrator dialog on all
    // supported releases. Never substitute an input or file access grant here.
    func administratorScript(_ command: String, prompt: String) -> String {
        guard atLeast(14) else { return "error number -1708" }
        let prompt = applePrompt(prompt)
        let escaped = command.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
        return "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges"
    }
}
