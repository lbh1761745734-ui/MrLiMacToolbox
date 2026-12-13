import Foundation

struct EngineCoolingRecipe:Equatable {
    enum Mode:Int,CaseIterable {
        case creator=1, render, manual
        var title:String {
            switch self {
            case .creator:return "创作"
            case .render:return "渲染"
            case .manual:return "手动"
            }
        }
    }
    let mode:Mode
    let rpm:Int
    let point:Int
    init?(_ choice:Mode,rpm:Int,point:Int) {
        guard (1500...8000).contains(rpm),(45...75).contains(point) else {return nil}
        self.mode=choice;self.rpm=rpm;self.point=point
    }
    static func fanOK(_ fan:EngineFan)->Bool {
        (500...3500).contains(fan.min) && (3000...8000).contains(fan.max) && fan.max>fan.min &&
            (0...fan.max+350).contains(fan.rpm) && (0...1).contains(fan.id)
    }
    static func supported(_ chip:String,_ fans:[EngineFan]) -> Bool {
        guard ["Apple M1 Pro","Apple M1 Max"].contains(chip),fans.map({$0.id}) == [0,1] else {return false}
        return fans.allSatisfy {fanOK($0) && ($0.mode==0 || $0.mode==1)}
    }
    static func compatible(_ chip:String,_ fans:[EngineFan]) -> Bool {
        supported(chip,fans) && fans.allSatisfy{$0.mode==0}
    }
    func target(_ fan:EngineFan, baseline:Int, hot:Double) -> Int? {
        guard Self.fanOK(fan), (8..<90).contains(hot) else {return nil}
        let start=Double(point)
        let fraction=min(1,max(0,(hot-start)/(86-start)))
        let floor=mode == .render ? 0.72:0.36
        let ramp=Int((floor+(1-floor)*fraction)*Double(fan.max))
        let desired:Int
        switch mode {
        case .creator,.render:desired=ramp
        case .manual:desired=max(rpm,Int(max(0,(hot-65)/21)*Double(fan.max)))
        }
        return min(fan.max,max(desired,fan.min,baseline))
    }
    static func conflict(_ names:[String])->Bool {
        let apps=Set(["ifan","ifan offline","ifanoffline","com.better365.ifanoffline","com.better365.ifan","macs fan control","macsfancontrol","tg pro","istats menus","istat menus","stats","smcfancontrol","macfancontrol","fancontrol","fan control","macfan","tuner pro","fan control helper","istatsmenus","macsfancontrol.app"])
        return names.contains {apps.contains($0.lowercased())}
    }
}

enum EngineCoolingSafety {
    // SMC writes may complete several refresh cycles after a successful return.
    // Confirm two consecutive readings, with a finite deadline for missing sensors.
    static func settled(pause:(useconds_t)->Void = {usleep($0)}, matches:()->Bool) -> Bool {
        var consecutive=0
        for tick in 0...40 {
            if tick>0 {pause(50000)}
            consecutive=matches() ? consecutive+1:0
            if consecutive==2 {return true}
        }
        return false
    }
    static func verifiedTarget(_ value:Double?, previous:Int?) -> Bool {
        guard let value, (0...8000).contains(value) else {return false}
        guard let previous else {return true}
        return abs(value-Double(previous))<=5
    }
    static func rotation(_ fan:EngineFan,_ rpm:Double?,starting:Bool)->Bool {
        guard let rpm,(0...Double(fan.max+350)).contains(rpm) else {return false}
        return starting || rpm>=Double(fan.min)*0.72
    }
    // Try all claimed fans even if a previous operation failed.
    static func relinquish(_ claimed:[Int],_ restore:(Int)->Bool) -> Bool {
        var ok=true
        for id in claimed where !restore(id) {ok=false}
        return ok
    }
}

// Fixed location and a single bounded request on stdin. No arguments, file paths,
// shell commands, arbitrary SMC keys, target users or runtimes are accepted.
enum EngineLocation {
    static let root="/Library/PrivilegedHelperTools/com.lixiansheng.MacToolbox.Fan"
    static func tool(_ uid:uid_t)->String { root+"/Fan-"+String(uid) }
    static func trusted(_ path:String, directory:Bool)->Bool {
        var entry=stat()
        guard lstat(path,&entry)==0,entry.st_uid==0,(entry.st_mode & 0o022)==0 else {return false}
        if directory {return (entry.st_mode & S_IFMT)==S_IFDIR}
        return (entry.st_mode & S_IFMT)==S_IFREG && entry.st_nlink==1
    }
    static func protectedPath(_ uid:uid_t)->Bool {
        uid>0 && ["/Library","/Library/PrivilegedHelperTools",root].allSatisfy{trusted($0,directory:true)}
        && trusted(tool(uid),directory:false)
    }
}
struct EngineRequest {
    enum Action:String { case restore, boost, restoreBoost, recover }
    let pid:Int32
    let token:UUID
    let action:Action
    let recipe:EngineCoolingRecipe?
    var marker:String {"/private/tmp/Li-Engine-"+token.uuidString}
    var wire:String {
        let body="\(pid) \(token.uuidString) \(action.rawValue)"
        if let r=recipe {return body+" \(r.mode.rawValue) \(r.rpm) \(r.point)\n"}
        return body+"\n"
    }
    static func parse(_ message:String)->EngineRequest? {
        guard message.utf8.count<=120,message.hasSuffix("\n") else {return nil}
        let words=message.dropLast().split(separator:" ")
        guard [3,6].contains(words.count),let pid=Int32(words[0]),pid>1,
              let token=UUID(uuidString:String(words[1])),let action=Action(rawValue:String(words[2])) else {return nil}
        var recipe:EngineCoolingRecipe?
        if action == .boost || action == .restoreBoost {
            guard words.count==6,let choice=Int(words[3]),let mode=EngineCoolingRecipe.Mode(rawValue:choice),
                  let rpm=Int(words[4]),let point=Int(words[5]),let r=EngineCoolingRecipe(mode,rpm:rpm,point:point) else {return nil}
            recipe=r
        }
        let request=EngineRequest(pid:pid,token:token,action:action,recipe:recipe)
        return request.wire==message ? request:nil
    }
    func live(_ uid:uid_t)->Bool {
        var kp=kinfo_proc(),size=MemoryLayout<kinfo_proc>.stride
        var mib:[Int32]=[CTL_KERN,KERN_PROC,KERN_PROC_PID,pid]
        var md=stat()
        return sysctl(&mib,4,&kp,&size,nil,0)==0 && size==MemoryLayout<kinfo_proc>.stride &&
            kp.kp_eproc.e_ucred.cr_uid==uid && lstat(marker,&md)==0 &&
            (md.st_mode & S_IFMT)==S_IFDIR && md.st_uid==uid &&
            abs(Double(md.st_mtimespec.tv_sec)-Date().timeIntervalSince1970)<12
    }
}

#if ENGINE_FAN_HELPER || ENGINE_SIMULATE
protocol EngineFanBus {
    var fans:[EngineFan] {get}
    func number(_ key:String)->Double?
    func mode(_ id:Int,manual:Bool)->Bool
    func speed(_ fan:EngineFan,_ rpm:Int)->Bool
}

struct EnginePilot {
    let bus:EngineFanBus
    let chip:String
    let live:()->Bool
    let temperature:()->Double?
    let elapsed:()->Double
    let pause:(useconds_t)->Void
    let claim:(Int)->Bool
    let claimed:(Int)->Bool
    let drop:(Int)->Void

    func restore(_ id:Int)->Bool {
        if bus.number("F\(id)Md")==0 {return true}
        guard bus.number("F\(id)Md")==1 else {return false}
        for _ in 0..<3 {
            if bus.mode(id,manual:false) && bus.number("F\(id)Md")==0 {return true}
            pause(100000)
            if bus.number("F\(id)Md")==0 {return true}
            if bus.number("F\(id)Md") != 1 {return false}
        }
        return false
    }
    func recover()->Bool {
        let owned=[0,1].filter(claimed)
        if owned.isEmpty {return true}
        // Hand both back immediately, then re-check for a late mode write before
        // dropping either claim. Stop cleanup must also cover a failed start.
        _=EngineCoolingSafety.relinquish(owned,restore)
        pause(450000)
        return EngineCoolingSafety.relinquish(owned) {id in
            guard restore(id), bus.number("F\(id)Md")==0 else {return false}
            drop(id)
            return true
        }
    }
    func run(_ request:EngineRequest)->Int32 {
        guard ["Apple M1 Pro","Apple M1 Max"].contains(chip) else {return 11}
        if request.action == .recover {return recover() ? 0:20}
        guard live() else {return 12}
        let initial=bus.fans
        guard EngineCoolingRecipe.supported(chip,initial) else {return 11}
        if request.action == .restore || request.action == .restoreBoost {
            // Only an explicit user action may reset an existing manual mode.
            guard EngineCoolingSafety.relinquish(initial.filter{$0.mode==1}.map(\.id),restore) else {return 20}
            pause(400000)
            guard EngineCoolingRecipe.compatible(chip,bus.fans) else {return 20}
            if request.action == .restore {return 0}
        }
        let fans=bus.fans
        guard EngineCoolingRecipe.compatible(chip,fans),let recipe=request.recipe else {return 11}
        guard live(),let temp=temperature(),(8..<90).contains(temp),
              fans.allSatisfy({bus.number("F\($0.id)Tg") != nil}) else {return 12}
        var result:Int32=0
        var last=[Int:Int]()
        var started=[Int:Double]()
        let baseline=fans.map{$0.rpm}
        loop:while live() && elapsed()<1800 {
            guard let hot=temperature() else {result=15;break}
            for fan in fans {
                let id=fan.id
                guard let target=recipe.target(fan,baseline:baseline[id],hot:hot) else {result=15;break loop}
                guard live() else {break loop}
                if last[id]==nil {
                    guard bus.number("F\(id)Md")==0,claim(id),bus.mode(id,manual:true) else {result=16;break loop}
                }
                guard live() else {break loop}
                guard bus.number("F\(id)Md")==1,EngineCoolingSafety.rotation(fan,bus.number("F\(id)Ac"),starting:elapsed()-(started[id] ?? elapsed())<8) else {result=17;break loop}
                let prior=bus.number("F\(id)Tg")
                guard EngineCoolingSafety.verifiedTarget(prior,previous:last[id]) else {
                    if prior != nil && last[id] != nil {drop(id)}
                    result=19;break loop
                }
                if abs(target-(last[id] ?? 0))>=80 || target==fan.max && last[id] != fan.max {
                    guard bus.speed(fan,target) else {result=18;break loop}
                    if started[id]==nil {started[id]=elapsed()}
                    last[id]=target
                }
            }
            pause(800000)
        }
        return recover() ? result:20
    }
}
#endif
