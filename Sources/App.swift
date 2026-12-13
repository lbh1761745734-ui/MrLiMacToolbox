import SwiftUI
import AppKit

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = Controller()
    lazy var box=Bench(model)
    var window: NSWindow!
    var aboutWindow: NSWindow?
    let feedback = ContactFeedback()
    var status: NSStatusItem!
    let entrance=OwlEntrance()
    let pocket=NSPopover()
    var startupCheck:Bool {CommandLine.arguments.contains("--verify-startup")}
    var strip: TopStrip?
    func applicationDidFinishLaunching(_ notification:Notification) {
        #if ARTBOARD
        inspect()
        return
        #else
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status.button?.target=self
        status.button?.action = #selector(togglePocket)
        let view=NSHostingController(rootView:Finished { [weak self,box,model] in
            Pocket(box:box,lid:model,open:{[weak self] page in self?.openPage(page)},
                fans:{[weak self] in self?.openPage(.engine,"风扇调速")},
                contact:{[weak self] in self?.about()},
                change:{[weak self] in self?.change()})
        })
        view.safeAreaRegions=[]
        pocket.behavior = .transient
        pocket.contentViewController=view
        pocket.contentSize=view.view.fittingSize
        pocket.appearance=NSAppearance(named:.darkAqua)
        model.previewStrip = { [weak self] in
            self?.pocket.performClose(nil)
            self?.strip?.preview()
        }
        strip = TopStrip(model:model) { [weak self] in
            guard let self else {return}
            let cue=self.model.noticeLine
            if cue.contains("Claude") || cue.contains("Codex") {self.box.go(.dev,"AI 任务提醒")}
            else if cue.contains("磁盘") || cue.contains("硬盘") {self.box.go(.disks)}
            else if !cue.isEmpty {self.box.go(.net)}
            else {self.box.go(.home)}
            self.show()
        }
        model.showAbout = { [weak self] in self?.about() }
        if let mainMenu = makeMenu() { NSApp.mainMenu = mainMenu }
        NotificationCenter.default.addObserver(self,selector:#selector(visibility),name:NSWindow.didChangeOcclusionStateNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(motionSettings),name:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil)
        model.changed = { [weak self] in self?.box.stateChanged();self?.refresh() }
        model.finishQuit = { ok in NSApp.reply(toApplicationShouldTerminate:ok) }
        InterfaceLanguage.shared.onChange = { [weak self] in
            guard let self else {return}
            self.window?.title = tr("李先生Mac工具箱")
            self.aboutWindow?.title = tr("关于李先生Mac工具箱")
            NSApp.mainMenu = self.makeMenu()
            self.refresh()
        }
        box.syncStrip = { [weak self] in self?.strip?.sync() }
        if !startupCheck {model.setup();box.start();Updates.shared.start()}
        else {box.vitals.tick(showTop:false);box.disk.sample()}
        refresh()
        let available=NSScreen.main?.visibleFrame.size ?? NSSize(width:1024,height:720)
        let scale=max(0.5,min(1,(available.width-12)/1012,(available.height-8)/694))
        let host = NSHostingController(rootView:Finished { [box] in Console(box:box) }.frame(width:1012,height:694).clipped().scaleEffect(scale).frame(width:1012*scale,height:694*scale))
        host.sizingOptions = []
        host.safeAreaRegions = []
        window = NSWindow(contentViewController:host)
        window.title = tr("李先生Mac工具箱")
        window.animationBehavior = .none
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled,.closable,.miniaturizable,.fullSizeContentView]
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(srgbRed:0.04,green:0.15,blue:0.18,alpha:1)
        window.appearance = NSAppearance(named:.darkAqua)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(NSSize(width:1012*scale,height:694*scale))
        window.center()
        if CommandLine.arguments.contains("--verify-startup") {
            DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {
                precondition(self.window.contentView != nil && self.status.button?.target != nil && self.pocket.contentSize.width>300 && self.strip != nil)
                precondition(!self.window.isVisible)
                precondition(!self.box.clips.active && !self.box.daily.mic.showIcon && !self.box.daily.input.scroll.surface)
                print("Panel",self.pocket.contentSize,"engine",self.box.engine.fanStatus,"helper",EngineLease.sealed)
                precondition(EngineLease.sealed)
                guard let opening=OwlStage(window:self.window) else {fatalError("Missing launch film")}
                precondition(opening.film.image(30).width==640 && opening.home.width>480)
                print("Opening ready",opening.home.width,opening.home.height,"fan grant",self.box.engine.fanInstalled)
                print("Startup OK • main window built offscreen • menu, sensors and services initialized")
                NSApp.terminate(nil)
            }
        } else if !CommandLine.arguments.contains("--background") { show() }
        #endif
    }
    @objc func togglePocket(){
        guard let anchor=status.button else {return}
        if pocket.isShown {pocket.performClose(nil);return}
        box.engine.tick()
        pocket.show(relativeTo:anchor.bounds,of:anchor,preferredEdge:.minY)
    }
    func openPage(_ page:Station,_ destination:String=""){
        pocket.performClose(nil);box.go(page,destination);show()
    }
    @MainActor @objc func checkUpdates(){Updates.shared.check()}
    @objc func openGuide(){Guide.open()}
    @objc func navigate(_ sender:NSMenuItem) {
        guard Station.allCases.indices.contains(sender.tag) else {return}
        box.go(Station.allCases[sender.tag]);show()
    }
    func makeMenu() -> NSMenu? {
        let root = NSMenu()
        let item = root.addItem(withTitle:tr("李先生Mac工具箱"), action:nil, keyEquivalent:"")
        let menu = NSMenu()
        item.submenu = menu
        menu.addItem(withTitle:tr("关于李先生Mac工具箱"),action:#selector(about),keyEquivalent:"").target = self
        let update=menu.addItem(withTitle:tr("检查更新")+"…",action:#selector(checkUpdates),keyEquivalent:"")
        update.target=self
        menu.addItem(withTitle:tr("使用说明"),action:#selector(openGuide),keyEquivalent:"").target=self
        menu.addItem(.separator())
        menu.addItem(withTitle:tr("关闭窗口"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"")
        menu.addItem(withTitle:tr("退出李先生Mac工具箱"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"")
        let edit=NSMenu(title:tr("编辑"))
        root.addItem(withTitle:tr("编辑"),action:nil,keyEquivalent:"").submenu=edit
        for (name,key,action) in [("撤销","z","undo:"),("剪切","x","cut:"),("复制","c","copy:"),("粘贴","v","paste:"),("全选","a","selectAll:")] {
            edit.addItem(withTitle:tr(name),action:NSSelectorFromString(action),keyEquivalent:key)
        }
        let pages=NSMenu(title:tr("工具"))
        root.addItem(withTitle:tr("工具"),action:nil,keyEquivalent:"").submenu=pages
        for (index,station) in Station.allCases.enumerated(){
            let button=pages.addItem(withTitle:tr(station.rawValue),action:#selector(navigate(_:)),keyEquivalent:"")
            button.target=self;button.tag=index
        }
        return root
    }
    @objc func visibility(_ n:Notification) {
        guard let w=window, n.object as? NSWindow === w else { return }
        model.movement.visible = w.occlusionState.contains(.visible)
    }
    @objc func motionSettings() {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {entrance.end()}
        model.movement.schedule()
    }
    static let awake = owlIcon(true), asleep = owlIcon(false)
    static func owlIcon(_ awake: Bool) -> NSImage {
        let image = NSImage(size:.init(width:21,height:18),flipped:true) { _ in
            NSColor.black.set()
            let body = NSBezierPath()
            body.move(to:.init(x:1.5,y:1))
            for (x,y) in [(7.0,3.3),(14,3.3),(19.5,1),(19,10)] { body.line(to:.init(x:x,y:y)) }
            body.curve(to:.init(x:2,y:10),controlPoint1:.init(x:18,y:19.5),controlPoint2:.init(x:3,y:19.5))
            body.close()
            body.windingRule = .evenOdd
            for x in [6.5,14.5] { body.appendOval(in:.init(x:x-3.55,y:5.1,width:7.1,height:7.1)) }
            body.fill()
            for x in [6.5,14.5] {
                if awake { NSBezierPath(ovalIn:.init(x:x-1.95,y:6.7,width:3.9,height:3.9)).fill() }
                else {
                    let lid = NSBezierPath()
                    lid.move(to:.init(x:x-2.2,y:8.5))
                    lid.curve(to:.init(x:x+2.2,y:8.5),controlPoint1:.init(x:x-1.5,y:10.5),controlPoint2:.init(x:x+1.5,y:10.5))
                    lid.lineWidth = 1.45
                    lid.stroke()
                }
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = tr(awake ? "合盖工作已开启" : "李先生Mac工具箱")
        return image
    }
    func refresh() {
        strip?.sync()
        status.button?.image = model.mode == .on ? Self.awake : Self.asleep
        status.button?.setAccessibilityLabel(tr(model.label))
        status.button?.toolTip = tr("李先生Mac工具箱")+" · "+tr(model.label)
    }
    @objc func about() {
        entrance.end()
        pocket.performClose(nil)
        feedback.channel = nil
        if aboutWindow == nil {
            let host = NSHostingController(rootView:Finished { [feedback] in AboutPanel(feedback:feedback) })
            let panel = NSWindow(contentViewController:host)
            panel.title = tr("关于李先生Mac工具箱")
            panel.animationBehavior = .none
            panel.styleMask = [.titled,.closable]
            panel.isReleasedWhenClosed = false
            panel.titlebarAppearsTransparent = true
            panel.backgroundColor = NSColor(srgbRed:1,green:0.922,blue:0.761,alpha:1)
            panel.appearance = NSAppearance(named:.aqua)
            panel.setContentSize(host.view.fittingSize)
            panel.center()
            aboutWindow = panel
        }
        NSApp.activate(ignoringOtherApps:true)
        aboutWindow?.makeKeyAndOrderFront(nil)
    }
    @objc func show() {
        guard let window else {return}
        NSApp.setActivationPolicy(.regular)
        if window.isMiniaturized {window.deminiaturize(nil)}
        if entrance.playing {
            if box.page != .home {entrance.end()}
            return
        }
        NSApp.activate(ignoringOtherApps:true)
        if !window.isVisible && box.page == .home {
            entrance.begin(window:window) { [weak self] in
                guard let main=self?.window else {return}
                main.animationBehavior = .none
                main.makeKeyAndOrderFront(nil)
            }
        } else {window.makeKeyAndOrderFront(nil)}
    }
    @objc func change() { openPage(.home); model.toggle() }
    func windowWillClose(_ notification: Notification) {
        box.daily.input.endClean()
        NSApp.setActivationPolicy(.accessory)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool) -> Bool { show(); return true }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        pocket.performClose(nil)
        entrance.end(reveal:false)
        box.daily.input.endClean()
        return model.quit()
    }
    func applicationWillTerminate(_ notification:Notification) {entrance.end(reveal:false);box.shutdown()}
}
@main struct Main {
    static func main() {
        let app = NSApplication.shared
        InterfaceLanguage.migratePreferences()
        let delegate = Delegate()
        #if ARTBOARD
        app.setActivationPolicy(.prohibited)
        #else
        app.setActivationPolicy((CommandLine.arguments.contains("--background") || CommandLine.arguments.contains("--verify-startup")) ? .accessory:.regular)
        #endif
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
