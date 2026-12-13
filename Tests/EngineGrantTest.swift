import Foundation
@main enum EngineGrantTest {
    static func main()throws{
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false)
        defer { try? FileManager.default.removeItem(at:dir) }
        let token=UUID(),data=Data("sample".utf8)
        let sha=EngineAccess.hash(data)
        precondition(EngineAccess.matches(data,sha) && !EngineAccess.matches(Data("other".utf8),sha))
        precondition(EngineAccess.installer(token:token,remove:false,expected:sha+"\n")==nil)
        precondition(EngineAccess.installer(token:token,remove:false,expected:"'"+String(sha.dropFirst()))==nil)
        if getuid() != 0 {
            let rule=EngineAccess.rule(sha)
            precondition(rule.hasSuffix(" \"\"") && !rule.contains("*") && !rule.contains("/bin/") && rule.contains("sha256:"+sha))
            let f=dir.appendingPathComponent("sample")
            try (rule+"\n").write(to:f,atomically:true,encoding:.utf8)
            precondition(!EngineLocation.trusted(f.path,directory:false))
            let parsed=EnginePower.run("/usr/sbin/visudo",["-cf",f.path])
            precondition(parsed.0==0 && parsed.1.contains("parsed OK"))
            for remove in [true,false] {
                let code=EngineAccess.installer(token:token,remove:remove,expected:sha)!
                let result=EnginePower.run("/bin/sh",["-n","-c",code])
                precondition(result.0==0)
                if !remove {
                    precondition(code.contains(rule))
                    precondition(code.contains("rollback=1") && code.contains("/usr/bin/codesign --verify --strict"))
                }
            }
        }
        let lease=EngineLease(.restoreBoost,recipe:EngineCoolingRecipe(.creator,rpm:2900,point:60))!
        let wire=lease.request.wire
        precondition(EngineRequest.parse(wire)?.wire==wire)
        for bad in [wire+"\n",wire+"extra",wire.replacingOccurrences(of:"2900",with:"99"),wire.replacingOccurrences(of:"60\n",with:"99\n"),wire.replacingOccurrences(of:"restoreBoost",with:"restore"),wire.replacingOccurrences(of:"restoreBoost",with:"command")] {
            precondition(EngineRequest.parse(bad)==nil)
        }
        precondition(lease.request.live(getuid()) && !lease.request.live(getuid()+1))
        lease.heartbeat()
        lease.cancel()
        precondition(!lease.request.live(getuid()))
        print("Fan grant digest, no-argument sudoers policy, install/remove syntax, strict request parser, owner and heartbeat OK")
    }
}
