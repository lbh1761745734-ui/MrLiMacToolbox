import SwiftUI
import AppKit

final class DailyModel:ObservableObject {
    let input=DailyInput()
    let language=DailyLanguage()
    let desktop=DailyDesktop()
    let shelf=DailyShelf()
    let mic=DailyMicrophone()
    let mix=DailyMix()
    private var shown=false
    func appear() {
        shown=true
        language.refresh()
        tick()
    }
    func disappear() {
        shown=false
        input.endClean()
    }
    func tick(){
        input.checkAccess()
        if shown { desktop.refresh() }
        if shown || mic.showIcon {mic.refresh()}
        if mix.watching && (shown || !mix.levels.isEmpty) {mix.refresh()}
    }
    func shutdown() {
        input.shutdown()
        language.shutdown()
        mic.shutdown()
        mix.shutdown()
        shelf.shutdown()
    }
}

struct DailyPanel:View {
    @ObservedObject var model:DailyModel
    var body:some View {
        VStack(spacing:14) {
            DailyScrollPanel(input:model.input)
            DailyMicPanel(mic:model.mic)
            DailyMixPanel(mix:model.mix)
            DailyDeskPanel(desktop:model.desktop,shelf:model.shelf)
            DailyLanguagePanel(language:model.language)
        }
        .toggleStyle(.switch)
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
    }
}

private struct DailyChange<Value:Equatable>:ViewModifier {
    let value:Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content:Content)->some View {
        content.animation(reduceMotion ? nil : .easeOut(duration:0.2),value:value)
    }
}

private struct DailyScrollPanel:View {
    @ObservedObject var input:DailyInput
    var body:some View {
        BoxCard("鼠标与触控板","computermouse") {
            HStack(spacing:26) {
                Toggle(tr("反转鼠标滚轮"),isOn:Binding(get:{input.scroll.wheel},set:{input.setScroll(wheel:$0)}))
                Toggle(tr("反转触控板"),isOn:Binding(get:{input.scroll.surface},set:{input.setScroll(surface:$0)}))
                Spacer()
            }
            BoxNote("妙控鼠标和部分平滑滚轮跟随触控板。")
            Divider()
            HStack {
                VStack(alignment:.leading,spacing:4){
                    Text(tr(input.remaining > 0 ? "清洁中 · "+String(input.remaining)+" 秒后恢复" : "擦拭键盘")).font(.headline).contentTransition(.numericText(countsDown:true))
                    BoxNote("普通按键暂停 30 秒，鼠标照常用。请避开电源键。")
                }
                Spacer()
                if input.remaining>0 {
                    ProgressView(value:Double(input.remaining),total:30)
                        .frame(width:100).accessibilityLabel(tr("剩余清洁时间"))
                    BoxButton("恢复","checkmark"){input.endClean()}
                } else { BoxButton("开始清洁","keyboard"){input.clean()} }
            }
            if input.needsPermission {
                HStack {
                    BoxNote(input.permissionHelp)
                    Spacer()
                    BoxButton("查看权限","lock") { input.openSettings() }
                }
            } else if !input.message.isEmpty { BoxNote(input.message) }
            else if !input.scroll.wheel && !input.scroll.surface && input.remaining == 0 {
                BoxNote(input.introduction)
            }
        }
        .modifier(DailyChange(value:input.remaining))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            input.refreshPermission()
        }
    }
}

private struct DailyMicPanel:View {
    @ObservedObject var mic:DailyMicrophone
    var body:some View {
        BoxCard("麦克风静音",mic.current.muted ? "mic.slash.fill" : "mic.fill") {
            HStack {
                Text(mic.current.name).lineLimit(1).truncationMode(.middle).help(mic.current.name)
                Text(tr(mic.current.label)).foregroundStyle(Color.brass).fontWeight(.semibold)
                Spacer()
                Toggle(tr("显示在菜单栏"),isOn:Binding(get:{mic.showIcon},set:{mic.setIcon($0)}))
                if mic.current.available && !mic.needsManualRestore {
                    BoxButton(mic.current.muted ? "恢复输入" : (mic.current.supportsMute ? "静音" : "音量归零"),mic.current.muted ? "mic" : "mic.slash") {mic.toggle()}
                        .disabled(!mic.canToggle)
                }
            }
            BoxNote("只控制系统默认麦克风。会议软件单独选的设备不受影响。")
            if mic.needsManualRestore {
                BoxNote("没有原来的音量记录。请到系统设置的「声音 → 输入」里调高音量。")
            } else if !mic.current.available {
                BoxNote("请换用支持调节的麦克风，或在会议软件里静音。")
            } else if !mic.current.supportsMute {
                BoxNote("这台设备只能调整音量。归零不保证静音，请在退出前恢复。")
            }
            if !mic.message.isEmpty {BoxNote(mic.message)}
        }
        .modifier(DailyChange(value:mic.current.muted))
    }
}

private struct DailyMixPanel:View {
    @ObservedObject var mix:DailyMix
    var body:some View {
        BoxCard("单独调节应用音量","slider.horizontal.3") {
            HStack {
                BoxNote("先播放声音，再查找应用。退出后恢复原音量。")
                Spacer()
                if mix.watching { BoxButton("全部恢复","arrow.uturn.backward"){mix.shutdown()} }
                BoxButton(mix.watching ? "刷新" : "查找应用","speaker.wave.2"){mix.refresh()}
            }
            if mix.watching && mix.list.isEmpty {BoxNote("没有应用在默认设备上播放。")}
            ForEach(mix.list) { item in
                HStack(spacing:10) {
                    Text(item.name).fontWeight(.semibold).lineLimit(1)
                    if mix.list.contains(where:{$0.name==item.name && $0.id != item.id}) {
                        Text("PID "+String(item.pid)).font(.caption.monospacedDigit()).foregroundStyle(Color.patina)
                    }
                    Spacer()
                    if let value=mix.levels[item.id] {
                        Slider(value:Binding(get:{mix.levels[item.id] ?? 1},set:{mix.set(item.id,$0)}),in:0...1)
                            .frame(width:160).accessibilityLabel(tr(item.name+" 音量"))
                        Text(String(Int((value*100).rounded()))+"%").monospacedDigit().frame(width:45)
                        BoxButton("恢复"){mix.release(item.id)}
                    } else {
                        BoxButton("调节音量"){mix.attach(item)}
                    }
                }
            }
            if !mix.message.isEmpty {BoxNote(mix.message)}
            BoxNote("支持 macOS 14.2 及以上的兼容双声道设备。调节时需要系统音频权限，不保存声音。")
        }
        .modifier(DailyChange(value:mix.list))
        .modifier(DailyChange(value:mix.levels.count))
    }
}

private struct DailyDeskPanel:View {
    @ObservedObject var desktop:DailyDesktop
    @ObservedObject var shelf:DailyShelf
    var body:some View {
        BoxCard("桌面与菜单栏","menubar.rectangle") {
            HStack {
                Toggle(tr("隐藏桌面图标"),isOn:Binding(get:{desktop.hidden},set:{desktop.setHidden($0)}))
                Spacer()
                BoxNote(desktop.stage ? "只影响台前调度" : "文件留在原位")
            }
            if !desktop.message.isEmpty {BoxNote(desktop.message)}
            Divider()
            HStack {
                Toggle(tr("菜单栏图标收纳"),isOn:Binding(get:{shelf.installed},set:{shelf.setEnabled($0)}))
                Spacer()
                if shelf.installed {
                    BoxButton(shelf.closed ? "展开全部" : "收起左侧",shelf.closed ? "chevron.left" : "chevron.right"){shelf.fold()}
                }
            }
            if shelf.installed {BoxNote("按住 ⌘ 拖动分隔线，把要收起的图标留在线左边，箭头和猫头鹰留在右边。")}
        }
        .modifier(DailyChange(value:shelf.installed))
        .modifier(DailyChange(value:shelf.closed))
    }
}

private struct DailyLanguagePanel:View {
    @ObservedObject var language:DailyLanguage
    var body:some View {
        BoxCard("自动切换输入法","globe") {
            HStack {
                if language.rules.isEmpty { BoxNote("先选一个应用和输入法。") }
                else { Toggle(tr("自动切换"),isOn:Binding(get:{language.enabled},set:{language.switchAuto($0)})) }
                Spacer()
                BoxButton("刷新","arrow.clockwise"){language.refresh()}
            }
            HStack {
                Picker(tr("应用"),selection:$language.selectedApp) {
                    if language.apps.isEmpty {Text(tr("请先打开应用")).tag("")}
                    ForEach(language.apps,id:\.id) {Text($0.name).tag($0.id)}
                }
                Picker(tr("输入法"),selection:$language.selectedSource) {
                    if language.sources.isEmpty {Text(tr("暂无输入法")).tag("")}
                    ForEach(language.sources,id:\.id) {Text($0.name).tag($0.id)}
                }
                BoxButton("保存并启用","plus"){language.save()}
                    .disabled(language.selectedApp.isEmpty || language.selectedSource.isEmpty)
            }
            ForEach(language.rules.keys.sorted(),id:\.self) { id in
                HStack {
                    Text(language.apps.first{$0.id==id}?.name ?? id).lineLimit(1)
                    Image(systemName:"arrow.right").foregroundStyle(Color.brass)
                    Text(tr(language.sources.first{$0.id==language.rules[id]}?.name ?? "输入法不可用")).lineLimit(1)
                    Spacer()
                    BoxButton("移除"){language.remove(id)}
                }
            }
            if !language.message.isEmpty {BoxNote(language.message)}
            if !language.rules.isEmpty {BoxNote("切到指定应用时自动换输入法。重启工具箱后，请重新打开「自动切换」。")}
        }
        .modifier(DailyChange(value:language.rules))
    }
}
