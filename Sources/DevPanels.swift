import SwiftUI
import AppKit

struct TaskPanel:View {
    @ObservedObject var model:DevModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        BoxCard("AI 任务提醒","bell.badge") {
            HStack {
                BoxNote("仅支持命令行版。任务完成或需要确认时，灵动岛会提醒你。")
                Spacer()
                if !model.linked.isEmpty {
                    Toggle(tr("接收提醒"),isOn:$model.aiAlerts).toggleStyle(.switch).controlSize(.small)
                }
            }
            ForEach(DevAI.allCases,id:\.rawValue) { tool in
                let active=model.linked.contains(tool.rawValue)
                HStack(spacing:10) {
                    Image(systemName:active ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(active ? Color.mint:Color.patina)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                    Text(tool.rawValue).font(.headline)
                    Text(tr(active ? (model.aiAlerts ? "已设置":"已暂停") : "未接入"))
                        .foregroundStyle(active ? Color.mint:Color.patina)
                    Spacer()
                    BoxButton(active ? "取消接入":"接入提醒",active ? "link.badge.minus":"link"){
                        model.updateHooks(tool,install:!active)
                    }
                }
            }
            if !model.hookMessage.isEmpty {BoxNote(model.hookMessage)}
            else {BoxNote("接入后重启对应的工具，按提示确认。")}
            if !model.latestAI.isEmpty {
                Label(tr(model.latestAI),systemImage:"bell.fill").foregroundStyle(Color.brass)
                    .transition(.opacity)
            }
        }
        .onAppear{model.checkLinks()}
        .animation(reduceMotion ? nil : .easeOut(duration:0.22),value:model.linked)
        .animation(reduceMotion ? nil : .easeOut(duration:0.22),value:model.latestAI)
    }
}

struct DevPanel:View {
    @ObservedObject var model:DevModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        BoxCard("项目启动器","folder.badge.gearshape"){
            HStack {
                BoxNote("打开项目时，可同时启动编辑器、终端和本地网页。")
                Spacer()
                BoxButton("添加项目","plus"){model.editProject()}
            }
            ForEach(model.projects){ item in
                HStack {
                    VStack(alignment:.leading,spacing:4){
                        Text(item.name).font(.headline).lineLimit(1).truncationMode(.middle)
                        Text(item.folder).foregroundStyle(Color.patina).font(.caption).lineLimit(1).truncationMode(.middle).help(item.folder)
                    }
                    Spacer()
                    if let port=item.port {Text(":"+String(port)).foregroundStyle(Color.brass)}
                    BoxButton("打开","play.fill"){model.launch(item)}
                    BoxButton("编辑"){model.editProject(item)}
                    BoxButton("移除"){model.projects.removeAll{$0.id==item.id}}.help(tr("项目文件会保留"))
                }
            }
            if !model.projectMessage.isEmpty {BoxNote(model.projectMessage)}
        }
        .animation(reduceMotion ? nil : .easeOut(duration:0.2),value:model.projects)
    }
}
