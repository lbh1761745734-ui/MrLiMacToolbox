import Foundation
import Darwin

// Darwin notify is fire-and-forget. Events are informational, never authorization or proof of work.
@_silgen_name("notify_register_check") private func devRegister(_ name:UnsafePointer<CChar>, _ token:UnsafeMutablePointer<Int32>) -> UInt32
@_silgen_name("notify_check") private func devCheck(_ token:Int32, _ present:UnsafeMutablePointer<Int32>) -> UInt32
@_silgen_name("notify_cancel") private func devCancel(_ token:Int32) -> UInt32

enum DevAI:String,CaseIterable {
    case codex="Codex", claude="Claude Code"
    var key:String { self == .codex ? "codex" : "claude" }
    var config:URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if self == .codex {
            let path=ProcessInfo.processInfo.environment["CODEX_HOME"]
            let base=path.flatMap { $0.hasPrefix("/") ? URL(fileURLWithPath:$0) : nil } ?? home.appendingPathComponent(".codex")
            return base.appendingPathComponent("hooks.json")
        }
        return home.appendingPathComponent(".claude/settings.json")
    }
    var events:[DevHookEvent] {
        self == .claude ? [.started,.permission,.question,.failed,.finished] : [.started,.permission,.finished]
    }
}

enum DevHookEvent:String {
    case started="UserPromptSubmit", permission="PermissionRequest", question="Notification", finished="Stop", failed="StopFailure"
    var text:String {
        switch self {
        case .started:return "任务已开始"
        case .permission:return "等待你授权"
        case .question:return "等待你回复"
        case .finished:return "本轮已结束"
        case .failed:return "任务遇到错误"
        }
    }
    func name(_ tool:DevAI, prefix:String="com.lixiansheng.toolbox") -> String {
        "\(prefix).\(getuid()).\(tool.key).\(rawValue)"
    }
    func command(_ tool:DevAI) -> String {
        "/bin/cat >/dev/null; /usr/bin/notifyutil -p "+name(tool)
    }
}

final class DevHooks {
    private var tokens:[(DevAI,DevHookEvent,Int32)]=[]
    init(prefix:String="com.lixiansheng.toolbox") {
        for tool in DevAI.allCases {
            for e in tool.events {
                var token:Int32=0, reset:Int32=0
                if devRegister(e.name(tool,prefix:prefix),&token)==0 {
                    _=devCheck(token,&reset)
                    tokens.append((tool,e,token))
                }
            }
        }
    }
    deinit { for (_,_,token) in tokens { _=devCancel(token) } }
    func poll() -> [(DevAI,DevHookEvent)] {
        var messages:[(DevAI,DevHookEvent)]=[]
        for (tool,event,token) in tokens {
            var has:Int32=0
            if devCheck(token,&has)==0 && has != 0 { messages.append((tool,event)) }
        }
        return messages
    }
    private static func group(_ event:DevHookEvent,_ tool:DevAI)->[String:Any] {
        var value:[String:Any]=["hooks":[["type":"command","command":event.command(tool)]]]
        if event == .question { value["matcher"]="idle_prompt|elicitation_dialog" }
        if event == .permission { value["matcher"]=".*" }
        return value
    }
    static func configured(_ tool:DevAI, at url:URL)->Bool {
        guard let attrs=try? FileManager.default.attributesOfItem(atPath:url.path),
              attrs[.type] as? FileAttributeType == .typeRegular,
              (attrs[.ownerAccountID] as? NSNumber)?.uint32Value==getuid(),
              ((attrs[.size] as? NSNumber)?.intValue ?? Int.max)<2_000_000,
              let bytes=try? Data(contentsOf:url),
              let obj=try? JSONSerialization.jsonObject(with:bytes) as? [String:Any],
              let hooks=obj["hooks"] as? [String:Any] else {return false}
        return tool.events.allSatisfy { event in
            let groups=hooks[event.rawValue] as? [[String:Any]] ?? []
            let managed=group(event,tool)
            return groups.contains{NSDictionary(dictionary:$0).isEqual(to:managed)}
        }
    }
    // Merge only our exact hooks. Keep unrelated settings and reject files we cannot safely round-trip.
    static func update(_ tool:DevAI, at url:URL, install:Bool) throws -> String {
        let fm=FileManager.default, base=url.deletingLastPathComponent()
        guard fm.fileExists(atPath:base.path) else { throw DevError("请先运行一次 "+tool.rawValue+"，并核对配置目录") }
        guard let parent=try? fm.attributesOfItem(atPath:base.path), parent[.type] as? FileAttributeType == .typeDirectory,
              (parent[.ownerAccountID] as? NSNumber)?.uint32Value==getuid() else {throw DevError("目录不属于当前用户，未写入")}
        typealias Object=[String:Any]
        var root=Object(), bytes:Data?
        if let attrs=try? fm.attributesOfItem(atPath:url.path) {
            guard attrs[.type] as? FileAttributeType == .typeRegular,
                  (attrs[.ownerAccountID] as? NSNumber)?.uint32Value==getuid(),
                  (attrs[.size] as? NSNumber)?.intValue ?? Int.max < 2_000_000 else { throw DevError("文件类型、归属或大小不符合要求，未写入") }
            let data=try Data(contentsOf:url)
            guard let obj=try JSONSerialization.jsonObject(with:data) as? Object else { throw DevError("配置不是有效的 JSON 对象") }
            root=obj
            bytes=data
        }
        guard root["hooks"]==nil || root["hooks"] is Object else {throw DevError("现有 hooks 格式无法合并")}
        var hooks=root["hooks"] as? Object ?? [:]
        var changes=0
        for event in tool.events {
            guard hooks[event.rawValue]==nil || hooks[event.rawValue] is [Object] else {throw DevError("现有事件格式无法合并")}
            var groups=hooks[event.rawValue] as? [Object] ?? []
            let managed=group(event,tool)
            let count=groups.count
            groups.removeAll { NSDictionary(dictionary:$0).isEqual(to:managed) }
            if install { groups.append(managed) }
            if groups.count == count {continue}
            changes+=1
            if groups.isEmpty {hooks.removeValue(forKey:event.rawValue)}
            else {hooks[event.rawValue]=groups}
        }
        if changes==0 {return install ? "提醒配置已存在" : "未找到本工具的提醒"}
        if hooks.isEmpty { root.removeValue(forKey:"hooks") } else {root["hooks"]=hooks}
        let data=try JSONSerialization.data(withJSONObject:root,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
        guard data.count<2_000_000 else {throw DevError("合并后的配置过大，已保留原文件。")}
        let temp=base.appendingPathComponent(".mrli-"+UUID().uuidString)
        defer {try? fm.removeItem(at:temp)}
        guard fm.createFile(atPath:temp.path,contents:data,attributes:[.posixPermissions:0o600]) else {throw DevError("临时文件创建失败")}
        if let original=bytes {
            let backup=base.appendingPathComponent(url.lastPathComponent+".mrli-"+UUID().uuidString+".bak")
            guard (try? Data(contentsOf:url)) == original, fm.createFile(atPath:backup.path,contents:original,attributes:[.posixPermissions:0o600]) else {throw DevError("配置有变化或备份失败")}
            guard (try? Data(contentsOf:backup))==original, (try? Data(contentsOf:url))==original else {
                throw DevError("配置已变化，请重新打开开发工具。")
            }
            guard rename(temp.path,url.path)==0 else {throw DevError("替换配置失败")}
        } else {try fm.moveItem(at:temp,to:url)}
        if !install {return tool.rawValue+" 的提醒已移除，请重启对应工具"}
        return tool.rawValue+" 已设置。重启后，在 /hooks 里确认新增的提醒。"
    }
}
