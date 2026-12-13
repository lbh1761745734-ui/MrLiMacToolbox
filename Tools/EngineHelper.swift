// A fixed root-owned binary. No service, shell, plugins or subprocesses.
import Foundation

private var ending:sig_atomic_t=0
private func finishing(_ signal:Int32) { ending=1 }
extension EngineSMC:EngineFanBus {}

@main enum EngineHelper {
    static func main(){
        guard geteuid()==0,getuid()==0,CommandLine.arguments.count==1,
              let account=getenv("SUDO_UID"),let uid=UInt32(String(cString:account)),uid>0,
              EngineLocation.protectedPath(uid),CommandLine.arguments[0]==EngineLocation.tool(uid) else {exit(10)}
        var input=pollfd(fd:STDIN_FILENO,events:Int16(POLLIN),revents:0)
        guard poll(&input,1,2500)==1 else {exit(10)}
        var bytes=[UInt8](repeating:0,count:121)
        let length=read(STDIN_FILENO,&bytes,bytes.count)
        guard (1...120).contains(length),let request=EngineRequest.parse(String(decoding:bytes.prefix(length),as:UTF8.self)) else {exit(10)}
        let fd=open(EngineLocation.root,O_RDONLY|O_NOFOLLOW|O_DIRECTORY|O_CLOEXEC)
        guard fd>=0,flock(fd,LOCK_EX|LOCK_NB)==0 else {exit(13)}
        guard let smc=EngineSMC() else {exit(11)}
        let began=ContinuousClock.now
        func slot(_ id:Int)->String {EngineLocation.root+"/.fan-\(uid)-\(request.token.uuidString)-\(id)"}
        for s in [SIGTERM,SIGINT,SIGHUP] {signal(s,finishing)}
        let pilot=EnginePilot(bus:smc,chip:EngineSMC.chip,live:{ending==0 && request.live(uid)},temperature:{
            let pressure=ProcessInfo.processInfo.thermalState
            guard pressure != .critical,pressure != .serious,let cpu=smc.hottest(smc.cpuKeys),let gpu=smc.hottest(smc.gpuKeys) else {return nil}
            return max(cpu,gpu)
        },elapsed:{
            let elapsed=began.duration(to:.now).components
            return Double(elapsed.seconds)+Double(elapsed.attoseconds)/1e18
        },pause:{usleep($0)},claim:{mkdir(slot($0),0o700)==0},claimed:{
            EngineLocation.trusted(slot($0),directory:true)
        },drop:{_ = rmdir(slot($0))})
        let outcome=pilot.run(request)
        // After a successful hand-back and while holding the shared lock, retire
        // only empty claims left by an earlier crash under this same account.
        if outcome==0,request.action != .recover,EngineCoolingRecipe.compatible(EngineSMC.chip,smc.fans),
           let entries=try? FileManager.default.contentsOfDirectory(atPath:EngineLocation.root) {
            let prefix=".fan-\(uid)-"
            for entry in entries where entry.hasPrefix(prefix) && (entry.hasSuffix("-0") || entry.hasSuffix("-1")) {
                let token=String(entry.dropFirst(prefix.utf8.count).dropLast(2))
                let path=EngineLocation.root+"/"+entry
                guard UUID(uuidString:token)?.uuidString==token,EngineLocation.trusted(path,directory:true) else {continue}
                _=rmdir(path)
            }
        }
        close(fd)
        exit(outcome)
    }
}
