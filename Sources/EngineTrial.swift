import Foundation

/// A trial is a normal manual lease. Only that lease is cancelled at the deadline.
/// The closing readings are independent of the helper's exit status.
struct EngineTrial {
    static let target=2800
    static let recipe=EngineCoolingRecipe(.manual,rpm:target,point:62)!
    static let duration:TimeInterval=12
    private(set) var samples=0
    private(set) var measured=[EngineFan]()
    private(set) var final=[EngineFan]()
    private(set) var automatic=false
    private(set) var timedOut=false
    private(set) var status:Int32=8
    private(set) var reason=""

    static func obstacle(_ fans:[EngineFan],chip:String,hot:Double)->String? {
        guard EngineCoolingRecipe.compatible(chip,fans) else {return "请先恢复自动调速，再试转。"}
        guard fans.allSatisfy({$0.rpm<=2500 && recipe.target($0,baseline:$0.rpm,hot:hot)==target}) else {
            return "风扇正在散热，等电脑凉一些再试。"
        }
        return nil
    }
    static func speeds(_ fans:[EngineFan])->String {
        let readings=[0,1].map { id in fans.first(where:{$0.id==id}).map{String($0.rpm)} ?? "—" }
        return "两台风扇实测为 \(readings[0]) 和 \(readings[1]) 转/分"
    }
    mutating func record(_ fans:[EngineFan],targets:[Double?]) {
        measured=fans
        let matched=fans.map(\.id)==[0,1] && fans.allSatisfy{$0.mode==1 && abs($0.rpm-Self.target)<=220}
            && targets.count==2 && targets.allSatisfy{EngineCoolingSafety.verifiedTarget($0,previous:Self.target)}
        samples=matched ? samples+1:0
    }
    static func passed(status:Int32,finished:Bool,automatic:Bool,samples:Int)->Bool {
        status==0 && finished && automatic && samples>=3
    }
    func message(failure:String,interrupted:Bool)->String {
        let readings=Self.speeds(measured.isEmpty ? final:measured)+"。"
        if !automatic {return "没能确认两台都恢复自动，请检查风扇挡位。"+readings}
        if status != 0 && status != 8 {return failure+readings+"两台都已恢复自动。"}
        if !reason.isEmpty {return reason+readings+"两台都由系统控制。"}
        let prefix:String
        if interrupted || !timedOut || status==8 {prefix="试转已停止。"}
        else if Self.passed(status:status,finished:timedOut,automatic:automatic,samples:samples) {prefix="试转通过。"}
        else {prefix="风扇未稳定达到目标转速。"}
        return prefix+readings+"两台都已恢复自动。"
    }

    private final class Run {
        var code:Int32=8
    }
    static func run(_ session:EngineLease,progress:@escaping ([EngineFan],Int)->Void)->EngineTrial {
        var trial=EngineTrial()
        guard let bus=EngineSMC() else {session.cancel();return trial}
        let chip=EngineSMC.chip
        let first=bus.fans
        let hot=max(bus.hottest(bus.cpuKeys) ?? 100,bus.hottest(bus.gpuKeys) ?? 100)
        if let issue=obstacle(first,chip:chip,hot:hot) {
            trial.reason=issue
            trial.final=first
            trial.automatic=EngineCoolingRecipe.compatible(chip,first)
            session.cancel()
            return trial
        }
        let task=Run(),group=DispatchGroup()
        let deadline=DispatchTime.now()+duration
        // Independent stop if a read or the main thread stalls. Never cancel a future lease.
        DispatchQueue.global(qos:.userInitiated).asyncAfter(deadline:deadline+0.5) { [weak session] in session?.cancel() }
        DispatchQueue.global(qos:.userInitiated).async(group:group) {task.code=session.start()}
        while group.wait(timeout:min(deadline,.now()+0.5)) == .timedOut {
            guard session.request.live(getuid()) else {break}
            if EngineLease.competing {trial.reason="检测到其他调速软件，已停止试转。";break}
            if DispatchTime.now()>=deadline {trial.timedOut=true;break}
            session.heartbeat()
            trial.record(bus.fans,targets:[bus.number("F0Tg"),bus.number("F1Tg")])
            let remaining=max(0,Double(deadline.uptimeNanoseconds)-Double(DispatchTime.now().uptimeNanoseconds))
            progress(trial.measured,Int(ceil(remaining/1e9)))
        }
        session.cancel()
        group.wait()
        trial.status=task.code
        var stable=0
        for _ in 0..<6 {
            usleep(250000)
            trial.final=bus.fans
            stable=EngineCoolingRecipe.compatible(chip,trial.final) ? stable+1:0
            if stable>=3 {trial.automatic=true;break}
        }
        return trial
    }
}
