import AppKit
import SwiftUI

final class StripState: ObservableObject {
    @Published var expanded = false
    @Published var preview = false
    @Published var attached = false
    var expand: (() -> Void)?
    var dismiss: (() -> Void)?
    var show: (() -> Void)?
}

struct StripView: View {
    @ObservedObject var model: Controller
    @ObservedObject var state: StripState
    @ObservedObject private var palette=PaintStore.shared
    private var accent:Color { Color.brass }
    private var text:String { state.preview ? "预览" : model.clock.minutes > 0 ? "剩余" : "已运行" }
    private var event:String {
        if state.preview {return ""}
        return model.noticeLine
    }
    var body: some View {
        let radius:CGFloat = state.attached ? 0 : 18
        VStack(spacing:0) {
            Button { state.expand?() } label: {
                HStack(spacing:7) {
                    Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:25,height:25)
                    Circle().fill(state.preview ? accent : Color.mint).frame(width:6,height:6)
                    Text(tr(event.isEmpty ? text : event)).lineLimit(1).minimumScaleFactor(0.84).font(.system(size:12,weight:.medium))
                    Spacer(minLength:2)
                    if event.isEmpty { Text(model.readout).font(.system(size:14, weight:.bold, design:.monospaced)).foregroundStyle(accent) }
                    Image(systemName:state.expanded ? "chevron.up" : "chevron.down").font(.system(size:10,weight:.bold)).foregroundStyle(.secondary)
                }.padding(.horizontal,13).frame(height:34).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(tr((event.isEmpty ? text + model.readout : event) + (state.expanded ? " 收起" : " 展开")))
            if state.expanded {
                HStack {
                    Text(tr(model.heat)).lineLimit(1).foregroundStyle(model.hot ? Color.orange : Color.mint)
                    Spacer()
                    Text(tr(model.power))
                }.font(.system(size:12,weight:.medium)).padding(.horizontal,18).frame(height:25)
                HStack {
                    Button(tr("打开工具箱")) { state.show?() }
                    Spacer()
                    if state.preview {
                        Button(tr("结束预览")) { state.dismiss?() }.foregroundStyle(accent)
                    } else if model.mode == .on {
                        if model.canExtend {
                            Button(tr("+30 分钟")) { model.extend() }.foregroundStyle(Color.mint)
                            Spacer()
                        }
                        Button(tr("结束合盖工作")) { model.stop() }.foregroundStyle(accent)
                    } else {
                        Button(tr("收起")){state.dismiss?()}.foregroundStyle(accent)
                    }
                }.font(.system(size:13,weight:.semibold)).buttonStyle(.plain).padding(.horizontal,18).frame(height:39)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
          .id(palette.choice).animation(.easeOut(duration:0.2),value:state.expanded)
          .background(Color.black,in:UnevenRoundedRectangle(topLeadingRadius:radius,bottomLeadingRadius:18,bottomTrailingRadius:18,topTrailingRadius:radius))
          .foregroundStyle(Color.white).environment(\.colorScheme,.dark)
    }
}

final class TopStrip {
    private let state = StripState()
    private let model: Controller
    private let panel: NSPanel
    private var timeout: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    init(model:Controller,show:@escaping () -> Void) {
        self.model = model
        panel = NSPanel(contentRect:.zero, styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title = tr("李先生Mac工具箱 · 灵动岛")
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
        let v = NSHostingView(rootView: Finished { [model,state] in StripView(model:model,state:state) })
        v.sizingOptions = []
        v.safeAreaRegions = []
        panel.contentView = v
        state.expand = { [weak self] in
            guard let self else { return }
            self.state.expanded.toggle()
            self.layout()
            self.autoCollapse()
        }
        state.dismiss = { [weak self] in self?.hide() }
        state.show = { [weak self] in self?.collapse(); show() }
        observers.append(NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { [weak self] _ in self?.sync() })
    }
    deinit { for observer in observers { NotificationCenter.default.removeObserver(observer) } }
    func preview() {
        guard model.mode == .off else { return }
        state.preview = true
        state.expanded = false
        layout()
        autoCollapse()
    }
    func sync() {
        if state.preview && model.mode == .off && model.noticeLine.isEmpty {return}
        if model.stripEnabled && (model.mode == .on || !model.noticeLine.isEmpty) {
            state.preview = false
            layout()
        } else { hide() }
    }
    func hide() {
        timeout?.cancel()
        state.expanded = false
        state.preview = false
        panel.orderOut(nil)
    }
    private func collapse() {
        if state.preview { hide(); return }
        state.expanded = false
        sync()
    }
    private func autoCollapse() {
        timeout?.cancel()
        guard state.expanded || state.preview else { return }
        let job = DispatchWorkItem { [weak self] in self?.collapse() }
        timeout = job
        DispatchQueue.main.asyncAfter(deadline:.now()+9,execute:job)
    }
    private func layout() {
        guard let screen = NSScreen.screens.first else { hide(); return }
        let frame = screen.frame
        let left = screen.auxiliaryTopLeftArea
        let right = screen.auxiliaryTopRightArea
        let l = left?.maxX ?? frame.midX
        let r = right?.minX ?? frame.midX
        let geometry = StripLayout(screen:frame,visible:screen.visibleFrame,safeTop:screen.safeAreaInsets.top,gap:r-l,center:(l+r)/2)
        state.attached = geometry.attached
        panel.setFrame(geometry.frame(expanded:state.expanded),display:true)
        panel.orderFrontRegardless()
    }
}
