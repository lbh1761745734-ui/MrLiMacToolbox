import Foundation

@main struct DevNoticeTest {
    static func main() throws {
        let prefix="DevNotice."+UUID().uuidString
        let inbox=DevHooks(prefix:prefix)
        let model=DevModel(hooks:inbox)
        precondition(model.summary.isEmpty)
        var notices=[String]()
        model.onNotice={ notices.append($0+" · "+$1) }
        func post(_ app:DevAI,_ action:DevHookEvent) throws {
            let result=try DevCommand.run("/usr/bin/notifyutil",["-p",action.name(app,prefix:prefix)])
            precondition(result.status==0)
            model.tick()
        }
        try post(.codex,.started)
        precondition(model.summary=="Codex · 任务已开始" && notices.isEmpty)
        try post(.codex,.permission)
        precondition(notices == ["Codex · 等待你授权"])
        try post(.claude,.question)
        precondition(model.summary=="Claude Code · 等待你回复")
        try post(.claude,.finished)
        precondition(notices.count==3 && model.summary=="Claude Code · 本轮已结束")
        model.tick()
        precondition(notices.count==3)
        model.shutdown()
        try post(.codex,.finished)
        precondition(notices.count==3)
        print("PASS AI status, confirmation, completion, no repeats and shutdown")
    }
}
