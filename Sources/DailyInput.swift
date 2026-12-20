import AppKit
import ApplicationServices

struct DailyScroll {
    var wheel = false
    var surface = false
    func flip(continuous: Bool) -> Bool { continuous ? surface : wheel }
    static func reverse(_ x:Int64) -> Int64 { x == .min ? .max : -x }
    func apply(_ event: CGEvent) {
        guard flip(continuous:event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0) else { return }
        // Writing a line delta recalculates the point and fixed deltas in Quartz.
        // Take all original values first, then restore the exact inverted distances.
        let y = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let x = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        let pointY = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let pointX = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
        let fixedY = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let fixedX = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1,value:Self.reverse(y))
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2,value:Self.reverse(x))
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1,value:Self.reverse(pointY))
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2,value:Self.reverse(pointX))
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1,value:-fixedY)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2,value:-fixedX)
    }
}

// A filtering event tap needs PostEvent. Starting with 27.3, AX trust alone
// can also mean the user has picked just one destination application.
struct InputAccess {
    var system: () -> SystemPermissions = { SystemPermissions() }
    var canFilter: () -> Bool = { CGPreflightPostEventAccess() }
    var requestFilter: () -> Bool = { CGRequestPostEventAccess() }
    var requestLegacy: () -> Bool = {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary)
    }
    func request() -> Bool {
        let os = system()
        if canFilter() { return true }
        if os.scopedAccess {
            _ = requestFilter()
        } else {
            _ = requestLegacy()
        }
        return canFilter()
    }
}

final class DailyInput: ObservableObject {
    @Published private(set) var scroll = DailyScroll()
    @Published private(set) var message = ""
    @Published private(set) var needsPermission = false
    private let access: InputAccess
    init(access: InputAccess = InputAccess()) { self.access = access }
    var introduction: String {
        access.system().inputPane == "辅助功能" ? "首次使用需允许「辅助功能」。不记录按键，退出后恢复原设置。"
            : "更改滚动方向和暂停键盘需要控制整台 Mac。工具箱不会记录按键。"
    }
    var permissionHelp: String { access.system().inputHelp }
    func openSettings() {
        if let url = access.system().settings(.input) { NSWorkspace.shared.open(url) }
    }
    private var scrollTap: CFMachPort?
    private var scrollSource: CFRunLoopSource?
    func setScroll(wheel:Bool? = nil,surface:Bool? = nil) {
        var next = scroll
        if let wheel { next.wheel = wheel }
        if let surface { next.surface = surface }
        if !next.wheel && !next.surface { stopScroll(); message = ""; needsPermission = false; return }
        if scrollTap != nil { checkAccess(); guard scrollTap != nil else { return } }
        if scrollTap == nil {
            guard authorized() else { return }
            let bit = CGEventMask(1) << CGEventType.scrollWheel.rawValue
            guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,
                 options:.defaultTap,eventsOfInterest:bit,callback:{ _,type,event,ptr in
                    let owner = Unmanaged<DailyInput>.fromOpaque(ptr!).takeUnretainedValue()
                    if type == .scrollWheel {
                        owner.scroll.apply(event)
                    } else if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                        let current=owner.scrollTap
                        DispatchQueue.main.async {
                            guard owner.scrollTap === current else {return}
                            owner.stopScroll()
                            owner.message = "系统已恢复原滚动方向，可重新开启。"
                        }
                    }
                    return Unmanaged.passUnretained(event)
                 },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { unavailable(cleaning:false); return }
            scrollTap = port
            scrollSource = CFMachPortCreateRunLoopSource(nil,port,0)
            guard let scrollSource else {stopScroll();unavailable(cleaning:false);return}
            CFRunLoopAddSource(CFRunLoopGetMain(),scrollSource,.commonModes)
            CGEvent.tapEnable(tap:port,enable:true)
            guard CGEvent.tapIsEnabled(tap:port) else {stopScroll();unavailable(cleaning:false);return}
        }
        message = ""
        scroll = next
    }
    private func authorized() -> Bool {
        needsPermission = !access.request()
        if needsPermission { message = permissionHelp }
        return !needsPermission
    }
    private func unavailable(cleaning: Bool) {
        needsPermission = !access.canFilter()
        message = needsPermission ? permissionHelp : (cleaning ? "无法暂停键盘，请重试。" : "无法更改滚动方向，请重试。")
    }
    func refreshPermission() {
        if needsPermission && access.canFilter() { needsPermission = false; message = "" }
    }
    func checkAccess() {
        // A revoked grant or disabled tap must not leave a switch showing as active.
        guard cleanTap != nil || scrollTap != nil else {return}
        let granted = access.canFilter()
        if needsPermission && granted { needsPermission = false; message = "" }
        if let tap=cleanTap, !granted || !CGEvent.tapIsEnabled(tap:tap) {
            endClean()
            needsPermission = !granted
            message="键盘已恢复。"
        }
        if let tap=scrollTap, !granted || !CGEvent.tapIsEnabled(tap:tap) {
            stopScroll()
            needsPermission = !granted
            message="滚动方向已恢复。"
        }
    }
    private func stopScroll() {
        if let scrollSource { CFRunLoopRemoveSource(CFRunLoopGetMain(),scrollSource,.commonModes) }
        if let scrollTap { CFMachPortInvalidate(scrollTap) }
        scrollSource = nil
        scrollTap = nil
        scroll = DailyScroll()
    }
    @Published private(set) var remaining = 0
    private var cleanTimer:Timer?
    private var cleanTap: CFMachPort?
    private var cleanSource: CFRunLoopSource?
    private var deadline: Date?
    private var uptimeLimit: TimeInterval?
    static func remaining(wall:Double, monotonic:Double) -> Int {
        Int(max(0,min(30,min(wall,monotonic))).rounded(.up))
    }
    private var left:Int {
        guard let deadline, let uptimeLimit else { return 0 }
        return Self.remaining(wall:deadline.timeIntervalSinceNow,monotonic:uptimeLimit-ProcessInfo.processInfo.systemUptime)
    }
    func clean() {
        guard cleanTap == nil, authorized() else { return }
        let bits = (CGEventMask(1)<<CGEventType.keyDown.rawValue) | (CGEventMask(1)<<CGEventType.keyUp.rawValue)
        // No event fields are read. Never re-enable input suppression after an OS timeout.
        guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,
             options:.defaultTap,eventsOfInterest:bits,callback:{ _,type,event,ptr in
                let owner = Unmanaged<DailyInput>.fromOpaque(ptr!).takeUnretainedValue()
                if (type == .keyDown || type == .keyUp) && owner.left > 0 { return nil }
                let current=owner.cleanTap
                DispatchQueue.main.async {
                    guard owner.cleanTap === current else {return}
                    if owner.left>0 {owner.message="系统中断了清洁，键盘已恢复。"}
                    owner.endClean()
                }
                return Unmanaged.passUnretained(event)
             },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { unavailable(cleaning:true); return }
        message = ""
        remaining = 30
        deadline = Date().addingTimeInterval(30)
        uptimeLimit = ProcessInfo.processInfo.systemUptime + 30
        cleanTap = port
        cleanSource = CFMachPortCreateRunLoopSource(nil,port,0)
        guard let cleanSource else {endClean();unavailable(cleaning:true);return}
        CFRunLoopAddSource(CFRunLoopGetMain(),cleanSource,.commonModes)
        CGEvent.tapEnable(tap:port,enable:true)
        guard CGEvent.tapIsEnabled(tap:port) else {endClean();unavailable(cleaning:true);return}
        let timer = Timer(timeInterval:0.2,repeats:true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            let n = self.left
            if n == 0 { self.endClean() } else if n != self.remaining { self.remaining = n }
        }
        cleanTimer = timer
        RunLoop.main.add(timer,forMode:.common)
    }
    func endClean() {
        if let cleanSource { CFRunLoopRemoveSource(CFRunLoopGetMain(),cleanSource,.commonModes) }
        if let cleanTap { CFMachPortInvalidate(cleanTap) }
        cleanTimer?.invalidate()
        cleanTimer=nil; cleanSource=nil; cleanTap=nil; deadline=nil; uptimeLimit=nil
        if remaining != 0 {remaining = 0}
    }
    func shutdown() { endClean(); stopScroll() }
}
