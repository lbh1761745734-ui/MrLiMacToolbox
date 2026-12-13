import Foundation
import AppKit

final class EngineLease {
    let request:EngineRequest
    init?(_ action:EngineRequest.Action,recipe:EngineCoolingRecipe?) {
        request=EngineRequest(pid:getpid(),token:UUID(),action:action,recipe:recipe)
        guard EngineRequest.parse(request.wire) != nil,mkdir(request.marker,0o700)==0 else {return nil}
    }
    deinit {cancel()}
    func cancel() {_=rmdir(request.marker)}
    func heartbeat() {
        var now=[timespec(),timespec()]
        clock_gettime(CLOCK_REALTIME,&now[1]);now[0]=now[1]
        _=utimensat(AT_FDCWD,request.marker,&now,AT_SYMLINK_NOFOLLOW)
    }
    static var competing:Bool {
        let apps=NSWorkspace.shared.runningApplications
        return EngineCoolingRecipe.conflict(apps.flatMap{[$0.localizedName ?? "",$0.executableURL?.lastPathComponent ?? "",$0.bundleIdentifier ?? ""]})
    }
    static var sealed:Bool {EngineAccess.sealed}
    private func invoke(_ command:EngineRequest)->Int32 {
        guard EngineAccess.ready,EngineRequest.parse(command.wire) != nil else {return 7}
        let process=Process(),pipe=Pipe()
        process.executableURL=URL(fileURLWithPath:"/usr/bin/sudo")
        process.arguments=["-n","-k","--",EngineLocation.tool(getuid())]
        process.environment=["PATH":"/usr/bin:/bin:/usr/sbin:/sbin","LC_ALL":"C"]
        process.currentDirectoryURL=URL(fileURLWithPath:"/")
        process.standardInput=pipe
        process.standardOutput=FileHandle.nullDevice
        process.standardError=FileHandle.nullDevice
        do {
            // Bounded below PIPE_BUF; no sensitive data and no stdin prompt.
            try pipe.fileHandleForWriting.write(contentsOf:Data(command.wire.utf8))
            try pipe.fileHandleForWriting.close()
            try process.run()
        } catch {return 7}
        process.waitUntilExit()
        return process.terminationReason == .exit ? process.terminationStatus:21
    }
    func start()->Int32 {
        guard request.live(getuid()) else {return 8}
        let result=invoke(request)
        if result != 0 && EngineAccess.ready {
            // Retries only outstanding claims for this random session, never another tool's.
            let recovery=EngineRequest(pid:request.pid,token:request.token,action:.recover,recipe:nil)
            let retry=invoke(recovery)
            if retry==20 {return 20}
            if retry==0 && result==20, let bus=EngineSMC(),
               EngineCoolingRecipe.compatible(EngineSMC.chip,bus.fans) {return 22}
        }
        return result
    }
}
