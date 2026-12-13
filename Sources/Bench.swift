import SwiftUI
final class Bench:ObservableObject {
    let lid:Controller
    let engine=EngineModel(),daily=DailyModel(),dev=DevModel()
    let disk=DiskRoom(),files=FileDesk(),vitals=Vitals(),clips=ClipShelf()
    @Published var destination=""
    @Published var route=UUID()
    @Published var page:Station = .home
    private var ticks=0
    private var timer:Timer?
    private var clipTimer:Timer?
    private var closed=false
    private var oldState:Mode = .off
    private var lastID=UUID()
    var syncStrip:(()->Void)?
    init(_ lid:Controller) {
        self.lid=lid
        let notify:(String,String)->Void={ [weak self] title,msg in self?.push(title,msg) }
        disk.onNotice=notify; dev.onNotice=notify;vitals.onNotice=notify
    }
    func stateChanged(){
        if oldState == .on && lid.mode != .on {
            engine.stopCooling()
        }
        oldState=lid.mode
    }
    func start(){
        vitals.start()
        pulse()
        let t=Timer(timeInterval:2,repeats:true){[weak self] _ in self?.pulse()}
        t.tolerance=0.18;RunLoop.main.add(t,forMode:.common);timer=t
        let ct=Timer(timeInterval:0.55,repeats:true){[weak self] _ in self?.clips.sample()}
        ct.tolerance=0.08;RunLoop.main.add(ct,forMode:.common);clipTimer=ct
    }
    func pulse(){
        ticks+=1
        if ticks%3==1 || lid.live {disk.sample()}
        dev.tick();engine.tick();daily.tick();vitals.tick(showTop:page == .net)
    }
    func push(_ title:String,_ detail:String){
        guard !closed else {return}
        let token=UUID()
        lastID=token
        lid.noticeLine=title + (["Codex","Claude Code"].contains(title) ? " · "+detail : "")
        syncStrip?()
        if !lid.closed && !lid.busy {
            if ["Claude Code","Codex"].contains(title) { lid.movement.wind(powered:lid.mode == .on,sample:true) }
            lid.play(.bell)
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+8) { [weak self] in
            guard let self,self.lastID==token else {return}
            self.lid.noticeLine="";self.syncStrip?()
        }
    }
    func shutdown(){
        closed=true
        timer?.invalidate();clipTimer?.invalidate()
        files.search?.cancel()
        daily.shutdown();dev.shutdown();engine.shutdown();vitals.shutdown();disk.shutdown()
    }
}
