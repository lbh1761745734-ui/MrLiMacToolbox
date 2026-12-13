import Foundation

// This test suite operates on in-memory state. No privileges, pmset writes or screen changes.
@main struct Checks {
    static func main() throws {
        for choice in ShiftClock.options {
            var clock = ShiftClock(minutes: choice)
            precondition(!clock.over(at: 999999))
            clock.start(at: 126)
            let end = 126.0 + Double(choice * 60)
            if choice > 0 {
                precondition(!clock.over(at: end - 0.01))
                precondition(clock.readout(at: end - 1) == "00:00:01")
                precondition(clock.over(at: end))
                precondition(clock.readout(at: end + 10) == "00:00:00")
            } else {
                precondition(!clock.over(at: 999999))
                precondition(clock.readout(at: 126+3662) == "01:01:02")
            }
            clock.reset()
            precondition(!clock.over(at: end + 10))
        }
        let policy = PowerGuard()
        for line in PowerGuard.levels {
            for ac in [true,false] {
                for level in [line-1,line,line+1] {
                    let blocked = policy.check(battery:!ac,percent:level,threshold:line)
                    precondition((blocked != nil) == (!ac && level <= line))
                    precondition(policy.check(battery:!ac,percent:level,threshold:nil)==nil)
                }
            }
        }
        // Unplugging above the threshold must never start a timer.
        for _ in 0...40 {precondition(policy.check(battery:true,percent:61,threshold:10)==nil)}
        var extended = ShiftClock(minutes:30)
        extended.start(at:500)
        extended.minutes += 30
        precondition(extended.readout(at:2299) == "00:30:01")
        precondition(!extended.over(at:2300) && extended.over(at:4100))
        print("OK: five thresholds, guard off, no unplug action, extension")
        var display = Dimmer()
        var brightness: Float = 0.75
        var stored: Float?
        var changes = [Float]()
        func simulate(_ closed: Bool) {
            display.update(closed: closed, get: { brightness }, set: { changes.append($0); brightness = $0; return true }, save: { stored = $0 })
        }
        simulate(false)
        brightness = 0.55
        simulate(false)
        simulate(true)
        precondition(stored == 0.55 && brightness == 0)
        simulate(true)
        simulate(false)
        precondition(stored == nil && changes == [0,0.55])
        var recovery = Dimmer(saved: 0.8)
        recovery.update(closed:false,get:{nil},set:{_ in false},save:{_ in})
        precondition(recovery.pending == 0.8)
        recovery.update(closed:false,get:{nil},set:{$0 == 0.8},save:{_ in})
        precondition(recovery.pending == nil)
        precondition(SleepAccess.rule == "#\(getuid()) ALL = (root) NOPASSWD: NOSETENV: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1")
        let cmd = SleepAccess.localCommand(Session().command)
        precondition(cmd.components(separatedBy: "/usr/bin/sudo -n -k -- /usr/bin/pmset -a disablesleep ").count == 3)
        let internalScreen = NSRect(x:0,y:0,width:1800,height:1169)
        let cutout = StripLayout(screen:internalScreen,visible:NSRect(x:0,y:0,width:1800,height:1130),safeTop:38,gap:220,center:900)
        precondition(cutout.frame(expanded:false) == NSRect(x:790,y:1097,width:220,height:34))
        precondition(cutout.frame(expanded:true).maxY == 1131)
        let flat = StripLayout(screen:NSRect(x:-1920,y:0,width:1920,height:1080),visible:NSRect(x:-1920,y:0,width:1920,height:1056),safeTop:0,gap:0,center:-960)
        precondition(!flat.attached && flat.frame(expanded:true).maxY == 1049 && flat.frame(expanded:false).midX == -960)
        print("OK: notched and flat display geometry")
        print("OK: 5 timer modes, dim & restore, recovery, permission scope")
    }
}
