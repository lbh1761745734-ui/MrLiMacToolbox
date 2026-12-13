import Foundation

struct ShiftClock {
    static let options = [0, 30, 60, 120, 240]
    var minutes = 0
    private var started: TimeInterval?
    mutating func start(at time: TimeInterval) { started = time }
    mutating func reset() { started = nil }
    func elapsed(at time: TimeInterval) -> Int {
        guard let started else { return 0 }
        return max(0, Int(time - started))
    }
    func over(at time: TimeInterval) -> Bool {
        started != nil && minutes > 0 && elapsed(at: time) >= minutes * 60
    }
    func readout(at time: TimeInterval) -> String {
        let elapsed = elapsed(at: time)
        let sec = minutes > 0 ? max(0, minutes * 60 - elapsed) : elapsed
        return String(format: "%02d:%02d:%02d", min(99, sec / 3600), sec / 60 % 60, sec % 60)
    }
}

struct PowerGuard {
    static let levels = [5,10,15,20,30]
    func check(battery:Bool, percent:Int, threshold:Int?) -> String? {
        guard battery, let level=threshold, percent<=level else {return nil}
        return "电量已降至 \(level)%，请接上电源。"
    }
}
