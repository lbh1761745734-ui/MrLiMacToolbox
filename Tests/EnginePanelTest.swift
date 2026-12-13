import AppKit
import SwiftUI
@main struct EnginePanelTest {
    static func modeFixtures() {
        let fans=[EngineFan(id:0,rpm:0,min:1200,max:5779,mode:0),EngineFan(id:1,rpm:0,min:1200,max:6241,mode:0)]
        precondition(EngineFanMode.allCases.map(\.rawValue)==["系统","最大","手动","自定义"])
        precondition(EngineFanMode.system.recipe(rpm:2400,point:53,curve:.creator)==nil)
        let top=EngineFanMode.maximum.recipe(rpm:2400,point:53,curve:.creator)!
        let speed=EngineFanMode.manual.recipe(rpm:3200,point:53,curve:.creator)!
        let create=EngineFanMode.custom.recipe(rpm:2400,point:53,curve:.creator)!
        let render=EngineFanMode.custom.recipe(rpm:2400,point:53,curve:.render)!
        precondition(EngineFanMode.custom.recipe(rpm:2400,point:53,curve:.manual)==nil)
        precondition(EngineFanMode.manual.recipe(rpm:900,point:53,curve:.creator)==nil)
        precondition(EngineFanMode.custom.recipe(rpm:2400,point:81,curve:.creator)==nil)
        precondition(top.mode == .manual && speed.mode == .manual && create.mode == .creator && render.mode == .render)
        precondition(create.point==53 && render.point==53)
        for fan in fans {
            precondition(top.target(fan,baseline:2300,hot:55)==fan.max)
            precondition(speed.target(fan,baseline:2300,hot:55)==3200)
            precondition(speed.target(fan,baseline:3800,hot:55)==3800)
            precondition(speed.target(fan,baseline:2300,hot:86)==fan.max)
            let low=create.target(fan,baseline:0,hot:53)!
            precondition(low<create.target(fan,baseline:0,hot:66)!)
            precondition(low<render.target(fan,baseline:0,hot:53)!)
            for recipe in [top,speed,create,render] {
                precondition(recipe.target(fan,baseline:0,hot:90)==nil)
            }
        }
        print("Fan modes, asymmetric maximum, linked RPM, presets and thermal protection passed")
    }
    static func trialFixtures() {
        var fans=[EngineFan(id:0,rpm:0,min:1200,max:5779,mode:0),EngineFan(id:1,rpm:0,min:1200,max:6241,mode:0)]
        let chip="Apple M1 Pro"
        precondition(EngineTrial.obstacle(fans,chip:chip,hot:58)==nil)
        precondition(EngineTrial.obstacle(fans,chip:chip,hot:84) != nil)
        fans[0].rpm=2740
        precondition(EngineTrial.obstacle(fans,chip:chip,hot:58) != nil)
        fans[0].rpm=0
        fans[1].mode=1
        precondition(EngineTrial.obstacle(fans,chip:chip,hot:58) != nil)
        var trial=EngineTrial()
        fans[0].mode=1
        let targets:[Double?]=[2800,2800]
        fans[1].rpm=2808
        for _ in 0..<3 {trial.record(fans,targets:targets)}
        precondition(trial.samples==0)
        fans[0].rpm=2772
        for _ in 0..<2 {trial.record(fans,targets:targets)}
        precondition(!EngineTrial.passed(status:0,finished:true,automatic:true,samples:trial.samples))
        trial.record(fans,targets:[2800,3100])
        precondition(trial.samples==0)
        for _ in 0..<3 {trial.record(fans,targets:targets)}
        precondition(EngineTrial.passed(status:0,finished:true,automatic:true,samples:trial.samples))
        precondition(!EngineTrial.passed(status:19,finished:true,automatic:true,samples:trial.samples))
        precondition(!EngineTrial.passed(status:0,finished:false,automatic:true,samples:trial.samples))
        precondition(!EngineTrial.passed(status:0,finished:true,automatic:false,samples:trial.samples))
        trial.record([],targets:[])
        precondition(trial.samples==0)
        print("Fan trial checks passed")
    }
    static func main(){
        modeFixtures()
        trialFixtures()
        if CommandLine.arguments.contains("--trial-fixtures") {return}
        let app=NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let model=EngineModel()
        RunLoop.current.run(until:Date().addingTimeInterval(1.2))
        if model.competing {precondition(model.coolingObstacle != nil)}
        let panel=EnginePanel(model:model).frame(width:788).environment(\.colorScheme,.dark)
        let hosting=NSHostingView(rootView:panel)
        hosting.frame=CGRect(origin:.zero,size:hosting.fittingSize)
        hosting.layoutSubtreeIfNeeded()
        precondition(hosting.fittingSize.width==788 && hosting.fittingSize.height>200)
        print("Hardware controls",hosting.fittingSize,"fan write lock",model.coolingObstacle != nil)
        model.shutdown()
    }
}
