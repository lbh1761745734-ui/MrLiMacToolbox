import Foundation
@main struct DevHooksTest {
    static func main() throws {
        let fm=FileManager.default
        let tmp=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:tmp,withIntermediateDirectories:false)
        defer {try? fm.removeItem(at:tmp)}
        let inbox=DevHooks(prefix:"devtest."+UUID().uuidString)
        precondition(inbox.poll().isEmpty)
        for tool in DevAI.allCases {
            let file=tmp.appendingPathComponent(tool.key+".json")
            let orig:[String:Any]=["x":true,"hooks":["Stop":[["hooks":[["type":"command","command":"other"]]]]]]
            try JSONSerialization.data(withJSONObject:orig).write(to:file)
            let before=try Data(contentsOf:file)
            _=try DevHooks.update(tool,at:file,install:true)
            let copies=try fm.contentsOfDirectory(at:tmp,includingPropertiesForKeys:nil).filter{
                $0.lastPathComponent.hasPrefix(file.lastPathComponent+".mrli-") && $0.pathExtension=="bak"
            }
            precondition(copies.count==1)
            let backup=try Data(contentsOf:copies[0])
            let attrs=try fm.attributesOfItem(atPath:copies[0].path)
            precondition(backup==before && (attrs[.posixPermissions] as? NSNumber)?.intValue==0o600)
            precondition(DevHooks.configured(tool,at:file))
            let again=try DevHooks.update(tool,at:file,install:true)
            precondition(again.contains("已存在"))
            let prefix="DevTest."+UUID().uuidString
            let check=DevHooks(prefix:prefix)
            for event in tool.events {
                let script=event.command(tool).replacingOccurrences(of:"com.lixiansheng.toolbox",with:prefix)
                let result=try DevCommand.run("/bin/sh",["-c",script])
                precondition(result.status==0 && result.output.isEmpty)
                let events=check.poll()
                precondition(events.count == 1 && events.first?.0 == tool && events.first?.1 == event)
            }
            _=try DevHooks.update(tool,at:file,install:false)
            precondition(!DevHooks.configured(tool,at:file))
            let restored=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as! NSDictionary
            precondition(restored.isEqual(to:orig))
            let link=tmp.appendingPathComponent(tool.key+"link")
            try fm.createSymbolicLink(at:link,withDestinationURL:file)
            do {
                _=try DevHooks.update(tool,at:link,install:true)
                fatalError("accepted a symlink")
            } catch {}
            let unmodified=try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as! NSDictionary
            precondition(unmodified.isEqual(to:orig))
            for invalid in ["{","[]","{\"hooks\":1}","{\"hooks\":{\"Stop\":42}}"] {
                let bytes=Data(invalid.utf8)
                try bytes.write(to:file)
                do {
                    _=try DevHooks.update(tool,at:file,install:true)
                    fatalError("accepted invalid configuration")
                } catch {}
                let readback=try Data(contentsOf:file)
                precondition(readback==bytes)
            }
            print("PASS",tool.rawValue,"hook install, event delivery, idempotence, removal, private backup, reject symlink + invalid settings")
        }
    }
}
