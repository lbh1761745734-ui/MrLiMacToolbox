import AppKit
import SwiftUI

private func devConfirm(_ title:String,_ message:String,_ action:String)->Bool {
    let alert=NSAlert()
    alert.messageText=tr(title)
    alert.informativeText=tr(message)
    alert.addButton(withTitle:tr("取消"))
    alert.addButton(withTitle:tr(action))
    return alert.runModal() == .alertSecondButtonReturn
}

final class DevModel:ObservableObject {
    var onNotice:((String,String)->Void)?
    @Published var aiAlerts=UserDefaults.standard.object(forKey:"dev.aiAlerts") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(aiAlerts,forKey:"dev.aiAlerts")
            if !aiAlerts { latestAI="" }
        }
    }
    @Published var projects:[DevProject]=(try? JSONDecoder().decode([DevProject].self,from:UserDefaults.standard.data(forKey:"dev.projects") ?? Data())) ?? [] {
        didSet { if let bytes=try? JSONEncoder().encode(projects){UserDefaults.standard.set(bytes,forKey:"dev.projects")} }
    }
    @Published var latestAI=""
    @Published var hookMessage=""
    @Published var linked=Set<String>()
    func checkLinks(){
        #if !ARTBOARD
        linked=Set(DevAI.allCases.filter{DevHooks.configured($0,at:$0.config)}.map{$0.rawValue})
        #endif
    }
    @Published var projectMessage=""
    var summary:String {latestAI}
    private var closed=false
    private let hooks:DevHooks
    init(hooks:DevHooks = DevHooks()) {
        self.hooks=hooks
    }
    private var aiExpiry:TimeInterval = 0
    private var now:TimeInterval {ProcessInfo.processInfo.systemUptime}

    func tick(){
        guard !closed else {return}
        if now>=aiExpiry && !latestAI.isEmpty { latestAI="" }
        for (tool,event) in hooks.poll() where aiAlerts {
            latestAI=tool.rawValue+" · "+event.text
            aiExpiry=now+(event == .permission || event == .question ? 120 : 15)
            if event != .started { onNotice?(tool.rawValue,event.text) }
        }
    }
    func shutdown(){
        closed=true
    }
    func updateHooks(_ tool:DevAI,install:Bool){
        let url=tool.config
        let action=install ? "接入" : "移除"
        let info=url.path+"\n\n"+(install ? "会先备份原配置，再添加提醒。工具箱不保存聊天内容，也不会代你确认。":"会先备份原配置，再移除工具箱加的提醒。其他设置保留。")
        guard devConfirm(action+" "+tool.rawValue+" 的提醒？",info,action) else{return}
        do {
            hookMessage=try DevHooks.update(tool,at:url,install:install)
            checkLinks()
            guard linked.contains(tool.rawValue) == install else {
                hookMessage="没有确认到配置变化，请检查文件后重试。";return
            }
            if install {aiAlerts=true}
            else if latestAI.hasPrefix(tool.rawValue+" · ") {latestAI=""}
        } catch {checkLinks();hookMessage="无法更新配置。"+error.localizedDescription}
    }
    func editProject(_ existing:DevProject?=nil) {
        do {
            if let project=try DevProject.choose(existing:existing) {
                projects=[project]+projects.filter{$0.id != project.id}
                projectMessage=""
            }
        } catch {projectMessage=error.localizedDescription}
    }
    func launch(_ project:DevProject){
        projectMessage=""
        project.launch { [weak self] reason in self?.projectMessage=reason }
    }
}
