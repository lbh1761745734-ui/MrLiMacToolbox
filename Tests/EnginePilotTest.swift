import Foundation

private final class Fixture:EngineFanBus {
    var fans=[EngineFan(id:0,rpm:0,min:1200,max:5779,mode:1),EngineFan(id:1,rpm:0,min:1200,max:6241,mode:0)]
    var targets=[0,0]
    var claims=Set<Int>()
    var writes=[String]()
    var now=0.0
    var temperature:Double?=64
    var until=4.0
    var blockStart=false
    var failSpeed=false
    var failRestore=false
    var stalled=false
    var afterTick:(()->Void)?
    func number(_ key:String)->Double? {
        let id=key.hasPrefix("F1") ? 1:0
        switch key.suffix(2) {
        case "Md":return fans[id].mode
        case "Ac":return Double(fans[id].rpm)
        case "Tg":return Double(targets[id])
        default:return nil
        }
    }
    func mode(_ id:Int,manual:Bool)->Bool {
        writes.append("\(id) \(manual ? "manual":"auto")")
        if !manual && failRestore && id==0 {return false}
        if manual && blockStart && id==1 {return false}
        fans[id].mode=manual ? 1:0
        return true
    }
    func speed(_ fan:EngineFan,_ rpm:Int)->Bool {
        guard !failSpeed else {return false}
        precondition((fan.min...fan.max).contains(rpm))
        targets[fan.id]=rpm
        if !stalled {fans[fan.id].rpm=rpm}
        return true
    }
    func run(_ action:EngineRequest.Action)->Int32 {
        let pilot=EnginePilot(bus:self,chip:"Apple M1 Pro",live:{self.now<self.until},
            temperature:{self.temperature},elapsed:{self.now},
            pause:{self.now+=Double($0)/1e6;self.afterTick?()},
            claim:{self.claims.insert($0).inserted},claimed:{self.claims.contains($0)},drop:{self.claims.remove($0)})
        let recipe=EngineCoolingRecipe(.manual,rpm:2800,point:62)
        return pilot.run(EngineRequest(pid:getpid(),token:UUID(),action:action,recipe:action == .restore || action == .recover ? nil:recipe))
    }
    var restored:Bool {fans.allSatisfy{$0.mode==0} && claims.isEmpty}
}
@main enum PilotTest {
    static func main(){
        let f=Fixture()
        precondition(EngineCoolingRecipe.supported("Apple M1 Pro",f.fans))
        precondition(!EngineCoolingRecipe.compatible("Apple M1 Pro",f.fans))
        precondition(f.run(.boost)==11 && f.writes.isEmpty)
        precondition(f.run(.restoreBoost)==0 && f.restored)
        precondition(f.writes==["0 auto","0 manual","1 manual","0 auto","1 auto"])
        precondition(f.targets==[2800,2800])
        let single=Fixture()
        precondition(single.run(.restore)==0 && single.writes==["0 auto"])
        let unknown=Fixture();unknown.fans[1].mode=3
        precondition(unknown.run(.restoreBoost)==11 && unknown.writes.isEmpty)
        let fail=Fixture();fail.blockStart=true
        precondition(fail.run(.restoreBoost)==16 && fail.restored)
        let late=Fixture()
        late.blockStart=true
        var delayed=true
        late.afterTick={
            if delayed && late.writes.contains("1 manual") {late.fans[1].mode=1;delayed=false}
        }
        precondition(late.run(.restoreBoost)==16 && late.restored && !delayed)
        let jam=Fixture();jam.failSpeed=true
        precondition(jam.run(.restoreBoost)==18 && jam.restored)
        let hot=Fixture();hot.afterTick={if hot.now>=1.0 {hot.temperature=94}}
        precondition(hot.run(.restoreBoost)==15 && hot.restored)
        let missing=Fixture();missing.afterTick={if missing.now>=1.0 {missing.temperature=nil}}
        precondition(missing.run(.restoreBoost)==15 && missing.restored)
        let zero=Fixture();zero.until=0
        precondition(zero.run(.restoreBoost)==12 && zero.writes.isEmpty)
        let stall=Fixture();stall.until=20;stall.stalled=true
        precondition(stall.run(.restoreBoost)==17 && stall.restored)
        let dead=Fixture();dead.afterTick={if dead.now>1 {dead.failRestore=true}}
        precondition(dead.run(.restoreBoost)==20 && dead.claims==[0] && dead.fans[1].mode==0)
        dead.failRestore=false
        precondition(dead.run(.recover)==0 && dead.restored)
        let other=Fixture();other.afterTick={if other.now>1 {other.targets[0]=3500}}
        precondition(other.run(.restoreBoost)==19 && other.fans[0].mode==1 && other.fans[1].mode==0)
        let timeout=Fixture();timeout.until=3600
        precondition(timeout.run(.restoreBoost)==0 && timeout.now>=1800 && timeout.now<1801 && timeout.restored)
        print("Simulated fan recovery, mixed modes, verified targets, blocked writes, sensor loss, conflict, timeout and crash fallback OK")
    }
}
