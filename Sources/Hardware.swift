import Foundation
import CoreGraphics
import IOKit
import IOKit.ps

final class Hardware {
    private let domain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    private let api = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private typealias Read = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Write = @convention(c) (UInt32, Float) -> Int32
    private lazy var read = api.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: Read.self) }
    private lazy var write = api.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: Write.self) }
    private var panel: CGDirectDisplayID = 0
    private func flag(_ key: String) -> Bool? {
        guard domain != 0 else { return nil }
        return IORegistryEntryCreateCFProperty(domain,key as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? Bool
    }
    var closed: Bool? { flag("AppleClamshellState") }
    var disabled: Bool? { flag("SleepDisabled") }
    func findPanel() {
        var ids = [CGDirectDisplayID](repeating:0,count:32)
        var n: UInt32 = 0
        if CGGetOnlineDisplayList(32,&ids,&n) == .success,
           let builtIn = ids.prefix(Int(n)).first(where:{ CGDisplayIsBuiltin($0) != 0 }) {
            panel = builtIn
        }
    }
    func brightness() -> Float? {
        var value: Float = 0
        guard panel != 0, write != nil, read?(panel, &value) == 0, (0...1).contains(value) else { return nil }
        return value
    }
    func set(_ value: Float) -> Bool {
        guard panel != 0, (0...1).contains(value) else { return false }
        return write?(panel,value) == 0
    }
    var battery: (percent:Int, onBattery:Bool)? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for p in list {
            guard let dict = IOPSGetPowerSourceDescription(snapshot,p)?.takeUnretainedValue() as? [String:Any],
                  dict["Type"] as? String == "InternalBattery",
                  let now = dict["Current Capacity"] as? Int, let full = dict["Max Capacity"] as? Int, full > 0 else { continue }
            return (now * 100 / full, dict["Power Source State"] as? String == "Battery Power")
        }
        return nil
    }
}

// Separate the lid transitions from the real display so they can be replayed in tests.
struct Dimmer {
    private(set) var previous: Float?
    private(set) var dimmed = false
    private(set) var pending: Float?
    private var retry = 0
    init(saved: Float? = nil) { pending = saved }
    mutating func update(closed: Bool, get: () -> Float?, set: (Float) -> Bool,
                         save: (Float?) -> Void) {
        if !closed {
            dimmed = false
            if let p = pending {
                if set(p) {
                    pending = nil
                    previous = p
                    save(nil)
                }
            } else if let b = get() { previous = b }
            return
        }
        if !dimmed {
            guard let b = pending ?? previous ?? get() else { return }
            pending = b
            save(b)
            dimmed = true
            retry = 0
        }
        if retry == 0 || retry == 2 || retry % 10 == 0 {
            if (get() ?? 1) > 0.001 { _ = set(0) }
        }
        retry += 1
    }
}

// Only trusted system programs run with privileges. No installed service or password changes.
// A transient directory acts as an on/off signal. Its contents are never read or executed.
struct Session {
    let marker = "/private/tmp/com.lixiansheng.LidWork." + UUID().uuidString
    let owner = getpid()
    var command: String {
        """
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin
        alive() { test -d '\(marker)' && kill -0 \(owner) 2>/dev/null; }
        alive || exit 1
        /usr/bin/pmset -g | /usr/bin/grep -Eq '^[[:space:]]*SleepDisabled[[:space:]]+0[[:space:]]*$' || exit 2
        trap '/usr/bin/pmset -a disablesleep 0' EXIT
        trap 'exit 0' HUP TERM INT
        /usr/bin/pmset -a disablesleep 1 || exit 3
        while alive; do /bin/sleep 1; done
        """
    }
    func begin() throws {
        try FileManager.default.createDirectory(atPath:marker,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
    }
    func end() { _ = rmdir(marker) }
    static func script(_ command: String, recovery: Bool) -> String {
        let prompt = recovery ? "李先生Mac工具箱需要恢复 Mac 的正常睡眠设置。" : "李先生Mac工具箱需要临时阻止 Mac 睡眠。关闭开关或退出时会恢复原设置。"
        return authorize(command,prompt:prompt)
    }
    static func authorize(_ command:String,prompt:String) -> String {
        let prompt = applePrompt(prompt)
        let escaped = command.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
        return "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges"
    }
}
