import AppKit
import SwiftUI

enum Mode { case off, waiting, on, stopping, repair, repairing, configuring }

final class Controller: ObservableObject {
    @Published var mode: Mode = .off { didSet { changed?() } }
    @Published var passwordless = SleepAccess.present
    @Published var note = ""
    @Published var power = "电源检测中"
    @Published var clock = ShiftClock()
    @Published var readout = "00:00:00"
    @Published var percent = 0
    @Published var heat = "温度正常"
    @Published var hot = false
    let movement = Escapement()
    let chimes = Chimes()
    @Published var sound = UserDefaults.standard.object(forKey:"sound") as? Bool ?? true {
        didSet {
            defaults.set(sound,forKey:"sound")
            if sound { play(.select) } else { chimes.silence() }; changed?()
        }
    }
    @Published var protect = UserDefaults.standard.object(forKey:"protect") as? Bool ?? true {
        didSet { defaults.set(protect,forKey:"protect"); policyChanged() }
    }
    @Published var threshold = PowerGuard.levels.contains(UserDefaults.standard.integer(forKey:"threshold")) ? UserDefaults.standard.integer(forKey:"threshold") : 10 {
        didSet { defaults.set(threshold,forKey:"threshold"); policyChanged() }
    }
    @Published var lastStop = UserDefaults.standard.string(forKey:"lastStop") ?? ""
    private let policy = PowerGuard()
    private var savedMinutes = 0
    func play(_ cue:Cue) { chimes.play(cue,enabled:sound) }
    func sample() {
        guard mode == .on || mode == .off else { return }
        movement.wind(powered:mode == .on,sample:true)
        play(.wind)
    }
    private func policyChanged() {
        play(.select)
        if mode == .off { note = "" }
        if live, let reason = refreshPower() { stop(reason) }
    }
    var canExtend:Bool { mode == .on && clock.minutes > 0 && clock.minutes <= 24*60-30 }
    func extend() {
        guard canExtend, !clock.over(at:now) else { return }
        clock.minutes += 30
        readout = clock.readout(at:now)
        play(.extend)
        changed?()
    }
    var endTime:String {
        guard clock.minutes > 0 else { return "不限时" }
        let end = Date().addingTimeInterval(Double(max(0,clock.minutes*60-clock.elapsed(at:now))))
        return "预计 " + end.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute(.twoDigits)) + " 结束"
    }
    @Published var noticeLine=""
    var showAbout: (() -> Void)?
    var previewStrip: (() -> Void)?
    @Published var stripEnabled = UserDefaults.standard.object(forKey:"stripEnabled") as? Bool ?? true {
        didSet { defaults.set(stripEnabled,forKey:"stripEnabled"); changed?() }
    }
    @Published var plugged = false
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    func duration(_ minutes: Int) {
        guard mode == .off, ShiftClock.options.contains(minutes) else { return }
        play(.select)
        savedMinutes = minutes
        clock.minutes = minutes
        readout = clock.readout(at:now)
    }
    @Published var closed = false
    private let hw = Hardware()
    private let defaults = UserDefaults.standard
    private var dimmer = Dimmer()
    private var session: Session?
    private var operation: Process?
    private var activity: NSObjectProtocol?
    private var timer: Timer?
    private var ticks = 0
    private var finishing = false
    private var stopMessage = ""
    private var missing = 0
    private var awaitingSince:TimeInterval?
    private var repairWithPrompt = false
    var changed: (() -> Void)?
    var finishQuit:((Bool)->Void)?
    var live: Bool { mode == .on || mode == .waiting }
    var busy: Bool { mode == .waiting || mode == .stopping || mode == .repairing || mode == .configuring }
    var label: String {
        switch mode {
        case .off: return "合盖工作已关闭"
        case .configuring: return "正在更新免密设置…"
        case .waiting: return passwordless ? "正在开启…" : "等待系统授权…"
        case .on: return closed ? "正在合盖工作" : "已开启，可以合盖"
        case .stopping: return "正在恢复睡眠…"
        case .repair: return "需要恢复睡眠设置"
        case .repairing: return "正在恢复睡眠…"
        }
    }
    func setup() {
        // Retire obsolete preferences. Do not import rules into the new colour picker.
        for name in ["travelMode","onlyAC","appHold","recipe","showCues"] {defaults.removeObject(forKey:name)}
        if lastStop.contains("装包") || lastStop.contains("断开 15") {lastStop="";defaults.removeObject(forKey:"lastStop")}
        hw.findPanel()
        if let stored = defaults.object(forKey:"panelRestore") as? NSNumber,(0...1).contains(stored.floatValue) {
            dimmer = Dimmer(saved:stored.floatValue)
        }
        if defaults.bool(forKey:"ownsSession") && hw.disabled != false {
            mode = .repair
            note = "上次退出时睡眠设置未恢复，请点按恢复。"
        } else if hw.disabled == false { defaults.removeObject(forKey:"ownsSession") }
        tick()
        let t = Timer(timeInterval:0.5,repeats:true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.08
        RunLoop.main.add(t,forMode:.common)
        timer = t
    }
    private func refreshPower() -> String? {
        let state = ProcessInfo.processInfo.thermalState
        let message: String
        switch state {
        case .nominal: message = "温度正常"
        case .fair: message = "温度略高"
        case .serious: message = "温度偏高"
        case .critical: message = "温度危急"
        @unknown default: message = "热状态未知"
        }
        if heat != message { heat = message }
        let alert = state == .critical || state == .serious
        if hot != alert { hot = alert }
        if let b = hw.battery {
            if percent != b.percent { percent = b.percent }
            if plugged == b.onBattery { plugged = !b.onBattery }
            let text = (b.onBattery ? "电池供电" : "已接电源") + "  ·  \(b.percent)%"
            if power != text { power = text }
            let reason = policy.check(battery:b.onBattery,percent:b.percent,threshold:protect ? threshold : nil)
            if let reason { return reason }
        }
        if ProcessInfo.processInfo.thermalState == .critical { return "电脑温度过高，请待机身冷却后再开启。" }
        return nil
    }
    private func adjust(_ isClosed: Bool) {
        if !isClosed && dimmer.pending != nil { hw.findPanel() }
        dimmer.update(closed:isClosed,get:hw.brightness,set:hw.set,save:{ [defaults] value in
            if let v = value { defaults.set(v,forKey:"panelRestore") }
            else { defaults.removeObject(forKey:"panelRestore") }
        })
    }
    func tick() {
        ticks += 1
        if ticks % 10 == 1 || (live && ticks % 4 == 1) {
            if let reason = refreshPower(), live { stop(reason) }
        }
        if mode == .waiting || mode == .on {
            if hw.disabled == true {
                if mode == .waiting {
                    defaults.set(true,forKey:"ownsSession")
                    clock.start(at:now)
                    mode = .on
                    movement.wind(powered:true)
                    play(.wind)
                    note = ""
                }
                missing = 0
            } else if mode == .waiting, let start = awaitingSince, now-start > 12 {
                stop("未能确认系统状态，已取消开启。")
            } else if mode == .on {
                missing += 1
                if missing >= 3 { stop("系统睡眠状态已改变，请重新开启。") }
            }
        }
        if mode == .on {
            let value = clock.readout(at: now)
            if readout != value { readout = value }
            if clock.over(at: now) { stop("时间到了，已结束合盖工作。") }
        }
        if mode == .on, let lid = hw.closed {
            if closed != lid { closed = lid }
            adjust(lid)
        } else if dimmer.pending != nil && hw.closed == false { adjust(false) }
        if mode == .repair && hw.disabled == false {
            defaults.removeObject(forKey:"ownsSession")
            mode = .off
            note = ""
        }
    }
    #if ARTBOARD
    var testedToggle=false
    #endif
    func toggle() {
        #if ARTBOARD
        testedToggle=true
        #else
        switch mode {
        case .off:
            guard hw.disabled == false else { note = "请先关闭其他防睡眠工具。"; return }
            passwordless = SleepAccess.present
            if passwordless { start(); return }
            let alert = NSAlert()
            alert.messageText = tr("以后开启时免输密码？")
            alert.informativeText = tr("授权一次，当前账户下的所有程序都可免密阻止和恢复系统睡眠。不会保存管理员密码。重启后仍有效，可在开关关闭时撤销。")
            alert.addButton(withTitle:tr("设置免密并开启"))
            alert.addButton(withTitle:tr("仅本次开启"))
            alert.addButton(withTitle:tr("取消"))
            switch alert.runModal() {
            case .alertFirstButtonReturn: configure(thenStart:true)
            case .alertSecondButtonReturn: start()
            default: break
            }
        case .on: stop()
        case .repair: run(repair:true)
        default: break
        }
        #endif
    }
    func configure(thenStart:Bool = false) {
        guard mode == .off else { return }
        let remove = passwordless
        if remove != SleepAccess.present {
            passwordless = SleepAccess.present
            note = "权限状态已刷新，请重新操作。"
            return
        }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath:"/usr/bin/osascript")
        proc.arguments = ["-e",SleepAccess.request(remove:remove)]
        proc.standardOutput = FileHandle.nullDevice
        let errors = Pipe()
        proc.standardError = errors
        mode = .configuring
        operation = proc
        note = remove ? "请在系统窗口确认撤销。" : "仅需授权一次，应用不会保存密码。"
        proc.terminationHandler = { [weak self] task in
            let error = String(decoding:errors.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.operation = nil
                self.passwordless = SleepAccess.present
                self.mode = .off
                if self.finishing {
                    self.finishing = false
                    self.finishQuit?(true)
                    return
                }
                if task.terminationStatus == 0 && self.passwordless != remove {
                    self.note = remove ? "已撤销免密权限。" : "已设置免密，重启后仍有效。"
                    if thenStart && !remove { self.start() }
                } else if error.contains("(-128)") { self.note = "已取消，权限未更改。" }
                else { self.note = remove ? "撤销失败，请检查授权。" : "设置失败，仍可选择仅本次开启。" }
            }
        }
        do { try proc.run() }
        catch { operation = nil; mode = .off; note = "无法打开系统授权窗口。" }
    }
    private func start() {
        note = ""
        if let reason = refreshPower() { note = reason; return }
        guard hw.disabled == false else {
            note = hw.disabled == true ? "系统已禁止睡眠，请先关闭其他防睡眠工具。" : "无法读取系统睡眠状态。"
            return
        }
        hw.findPanel()
        guard hw.closed == false, hw.brightness() != nil else {
            note = "请打开屏幕，确认内置显示器可用后重试。"
            return
        }
        adjust(false)
        stopMessage = ""
        closed = false
        missing = 0
        let s = Session()
        do { try s.begin() } catch { note = "无法创建临时会话，请重试。"; return }
        session = s
        run(repair:false)
    }
    private func run(repair:Bool) {
        let cmd = repair ? "/usr/bin/pmset -a disablesleep 0" : session!.command
        let proc = Process()
        if passwordless && (!repair || !repairWithPrompt) {
            proc.executableURL = URL(fileURLWithPath:"/bin/sh")
            proc.arguments = ["-c",SleepAccess.localCommand(cmd)]
        } else {
            proc.executableURL = URL(fileURLWithPath:"/usr/bin/osascript")
            proc.arguments = ["-e",Session.script(cmd,recovery:repair)]
        }
        proc.standardOutput = FileHandle.nullDevice
        let pipe = Pipe()
        proc.standardError = pipe
        awaitingSince = passwordless && !repair ? now : nil
        mode = repair ? .repairing : .waiting
        note = ""
        activity = ProcessInfo.processInfo.beginActivity(options:[.userInitiatedAllowingIdleSystemSleep,.automaticTerminationDisabled],reason:"监测 MacBook 开合盖和电量")
        operation = proc
        proc.terminationHandler = { [weak self] _ in
            let err = String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
            DispatchQueue.main.async { self?.ended(cancelled:err.contains("(-128)"),repair:repair) }
        }
        do { try proc.run() } catch { ended(cancelled:false,repair:repair) }
    }
    private func ended(cancelled:Bool,repair:Bool) {
        let wasOn = movement.running
        let elapsed = clock.elapsed(at:now)
        closed=false
        clock.reset()
        clock.minutes = savedMinutes
        readout = clock.readout(at:now)
        let active = defaults.bool(forKey:"ownsSession")
        let previous = mode
        session?.end()
        session = nil
        operation = nil
        if let token = activity { ProcessInfo.processInfo.endActivity(token); activity = nil }
        if dimmer.pending != nil { adjust(false) }
        if active && hw.disabled != false {
            mode = .repair
            repairWithPrompt = true
            note = "尚未恢复正常睡眠，请点按恢复并完成授权。"
        } else {
            defaults.removeObject(forKey:"ownsSession")
            mode = .off
            if repair { note = "睡眠设置已恢复。" }
            else if previous == .waiting && passwordless {
                passwordless = SleepAccess.present
                note = "免密开启失败，请撤销免密后重新设置。"
            }
            else if previous == .waiting { note = cancelled ? "已取消授权，开关保持关闭。" : "未能开启，请确认管理员授权后重试。" }
            else if previous == .on { note = "合盖工作已中断，请重新开启。" }
            else { note = stopMessage }
        }
        if wasOn {
            movement.wind(powered:false)
            play(stopMessage.hasPrefix("时间到了") ? .bell : .rest)
            let stamp = Date().formatted(.dateTime.month(.twoDigits).day(.twoDigits).hour(.twoDigits(amPM:.omitted)).minute(.twoDigits))
            let reason = note.isEmpty ? (finishing ? "退出应用" : "手动关闭") : note
            let duration = elapsed >= 60 ? String(elapsed/60)+" 分钟" : String(elapsed)+" 秒"
            lastStop = stamp + " · " + duration + " · " + reason
            defaults.set(lastStop,forKey:"lastStop")
            if mode == .off { note = "" }
            changed?()
        }
        if finishing {
            finishing = false
            finishQuit?(mode != .repair)
        }
    }
    func stop(_ reason:String = "") {
        guard live else { return }
        stopMessage = reason
        mode = .stopping
        session?.end()
        if dimmer.pending != nil { adjust(false) }
    }
    func quit() -> NSApplication.TerminateReply {
        if mode == .repair { return .terminateNow }
        guard operation != nil else { return .terminateNow }
        finishing = true
        if mode == .waiting {
            stop()
            if !passwordless { operation?.terminate() }
        } else if mode == .on { stop() }
        return .terminateLater
    }
}

