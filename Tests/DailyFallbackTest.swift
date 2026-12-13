import CoreAudio
import Foundation

final class TestRoute:DailyRoute {
    let info:DailyProcess
    let output:UInt32=99
    let gain=DailyGain()
    private(set) var stops=0
    init(_ item:DailyProcess) { info=item }
    func close(){stops+=1}
}

@main struct DailyFallbackTest {
    static func verifyMicrophone(){
        var snapshot=DailyMicStatus(device:10,name:"Demo",uid:"A",control:kAudioDevicePropertyMute,value:0)
        var changes=0,accept=true
        let mic=DailyMicrophone(read:{snapshot},write:{d,key,v in
            precondition(d==snapshot.device && key==snapshot.control)
            changes+=1
            if accept {snapshot.value=v}
            return accept
        })
        func waitForReadback(){
            RunLoop.main.run(until:Date().addingTimeInterval(0.32))
            precondition(!mic.applying)
        }
        mic.refresh()
        precondition(!mic.current.muted && changes==0)
        snapshot.value=1
        mic.toggle()
        precondition(changes==0 && mic.current.muted)
        mic.toggle()
        mic.toggle()
        precondition(changes==1)
        waitForReadback()
        precondition(!mic.current.muted)
        snapshot.control=kAudioDevicePropertyVolumeScalar
        snapshot.value=Float(0).bitPattern
        mic.refresh()
        precondition(!mic.canToggle && mic.needsManualRestore)
        mic.toggle()
        precondition(changes==1)
        snapshot.value=Float(0.3).bitPattern
        mic.refresh()
        accept=false
        mic.toggle()
        precondition(changes==2 && !mic.message.isEmpty && mic.current.value==snapshot.value)
        accept=true
        mic.toggle()
        waitForReadback()
        precondition(mic.current.muted && mic.canToggle)
        snapshot.uid="B"
        mic.toggle()
        precondition(changes==3 && !mic.canToggle)
        snapshot.uid="A"
        mic.refresh()
        mic.toggle()
        waitForReadback()
        precondition(mic.current.value==Float(0.3).bitPattern && changes==4)
        mic.shutdown()
        print("OK simulated microphone stale state, double click, denied write, device swap and gain restore")
    }
    static func verifyOutput() {
        guard #available(macOS 14.2,*) else {return}
        let item=DailyProcess(id:3,pid:7,name:"Demo")
        let denied=DailyMix(connect:{ _ in throw DailyMixIssue("拒绝") })
        denied.reconcile(playing:[item],output:99)
        denied.attach(item)
        precondition(denied.levels.isEmpty && denied.message=="拒绝")
        var made=[TestRoute]()
        let mix=DailyMix(connect:{let route=TestRoute($0);made.append(route);return route})
        mix.reconcile(playing:[item],output:99)
        mix.attach(item)
        mix.verify(made[0])
        precondition(made[0].stops==1 && mix.levels.isEmpty)
        mix.attach(item)
        mix.verify(made[0])
        precondition(made[1].stops==0 && mix.levels[item.id]==1)
        mix.set(item.id,-1)
        precondition(mix.levels[item.id]==0)
        mix.reconcile(playing:[item],output:100)
        precondition(made[1].stops==1 && mix.levels.isEmpty)
        mix.reconcile(playing:[item],output:99)
        mix.attach(item)
        mix.reconcile(playing:[],output:99)
        precondition(made[2].stops==1 && mix.levels.isEmpty)
        mix.reconcile(playing:[item],output:99)
        mix.attach(item)
        mix.shutdown()
        precondition(!mix.watching && mix.list.isEmpty && mix.levels.isEmpty && made[3].stops==1)
        print("OK simulated playback rejection, no samples, stale callback, device change, playback end and cleanup")
    }
    static func main(){
        verifyMicrophone()
        verifyOutput()
    }
}
