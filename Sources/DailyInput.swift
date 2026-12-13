import AppKit
import ApplicationServices

struct DailyScroll {
    var wheel = false
    var surface = false
    func flip(continuous: Bool) -> Bool { continuous ? surface : wheel }
    static func reverse(_ x:Int64) -> Int64 { x == .min ? .max : -x }
    func apply(_ event: CGEvent) {
        guard flip(continuous:event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0) else { return }
        for field:CGEventField in [.scrollWheelEventDeltaAxis1,.scrollWheelEventDeltaAxis2,
                                    .scrollWheelEventPointDeltaAxis1,.scrollWheelEventPointDeltaAxis2] {
            let delta = event.getIntegerValueField(field)
            if delta != 0 { event.setIntegerValueField(field,value:Self.reverse(delta)) }
        }
        for field:CGEventField in [.scrollWheelEventFixedPtDeltaAxis1,.scrollWheelEventFixedPtDeltaAxis2] {
            let delta = event.getDoubleValueField(field)
            if delta != 0 { event.setDoubleValueField(field,value:-delta) }
        }
    }
}

final class DailyInput: ObservableObject {
    @Published private(set) var scroll = DailyScroll()
    @Published private(set) var message = ""
    private let requestPermission:()->Bool
    init(requestPermission:@escaping ()->Bool = {
        if AXIsProcessTrusted() {return true}
        return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary)
    }) {
        self.requestPermission=requestPermission
    }
    private var scrollTap: CFMachPort?
    private var scrollSource: CFRunLoopSource?
    func setScroll(wheel:Bool? = nil,surface:Bool? = nil) {
        var next = scroll
        if let wheel { next.wheel = wheel }
        if let surface { next.surface = surface }
        if !next.wheel && !next.surface { stopScroll(); message = ""; return }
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
                 },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { unavailable(); return }
            scrollTap = port
            scrollSource = CFMachPortCreateRunLoopSource(nil,port,0)
            guard let scrollSource else {stopScroll();unavailable();return}
            CFRunLoopAddSource(CFRunLoopGetMain(),scrollSource,.commonModes)
            CGEvent.tapEnable(tap:port,enable:true)
            guard CGEvent.tapIsEnabled(tap:port) else {stopScroll();unavailable();return}
        }
        message = ""
        scroll = next
    }
    private func authorized() -> Bool {
        if requestPermission() {return true}
        unavailable()
        return false
    }
    private func unavailable() {
        message = "请在系统设置的「隐私与安全性 → 辅助功能」里允许工具箱，然后重试。"
    }
    func checkAccess() {
        // A revoked grant or disabled tap must not leave a switch showing as active.
        guard cleanTap != nil || scrollTap != nil else {return}
        let granted=AXIsProcessTrusted()
        if let tap=cleanTap, !granted || !CGEvent.tapIsEnabled(tap:tap) {
            endClean()
            message="键盘已恢复。请检查「辅助功能」权限。"
        }
        if let tap=scrollTap, !granted || !CGEvent.tapIsEnabled(tap:tap) {
            stopScroll()
            message="滚动方向已恢复。请检查「辅助功能」权限。"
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
             },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { unavailable(); return }
        message = ""
        remaining = 30
        deadline = Date().addingTimeInterval(30)
        uptimeLimit = ProcessInfo.processInfo.systemUptime + 30
        cleanTap = port
        cleanSource = CFMachPortCreateRunLoopSource(nil,port,0)
        guard let cleanSource else {endClean();unavailable();return}
        CFRunLoopAddSource(CFRunLoopGetMain(),cleanSource,.commonModes)
        CGEvent.tapEnable(tap:port,enable:true)
        guard CGEvent.tapIsEnabled(tap:port) else {endClean();unavailable();return}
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
