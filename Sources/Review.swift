#if ARTBOARD
import SwiftUI
import AppKit

extension Delegate {
    func inspect(){
        model.lastStop=""
        model.passwordless=true
        model.power="已接电源  ·  86%"
        model.plugged=true;model.percent=86
        box.disk.sample()
        box.vitals.tick(showTop:false)
        let folder=URL(fileURLWithPath:CommandLine.arguments[1])
        try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let host=NSHostingController(rootView:Finished{Console(box:self.box)})
        host.safeAreaRegions=[];host.sizingOptions=[]
        window=NSWindow(contentViewController:host)
        window.styleMask=[.borderless]
        window.setContentSize(NSSize(width:1012,height:694))
        window.appearance=NSAppearance(named:.darkAqua)
        window.isReleasedWhenClosed=false
        func grab(_ v:NSView,_ name:String) {
            v.layoutSubtreeIfNeeded()
            let pic=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
            v.cacheDisplay(in:v.bounds,to:pic)
            try! pic.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name+".png"))
            print(name,pic.pixelsWide,pic.pixelsHigh)
        }
        let targets=ToolLink.all
        var i=0, q=0
        func audit(){
            guard q<targets.count else {
                box.shutdown()
                NSApp.terminate(nil)
                return
            }
            let link=targets[q]
            LinkAudit.positions.removeAll()
            box.open(link)
            q+=1
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) {
                host.view.layoutSubtreeIfNeeded()
                let pos=LinkAudit.positions[link.title] ?? .zero
                print(pos.minY>=94 && pos.minY<=620 && pos.maxY>125 ? "PASS": "CHECK",link.label,Int(pos.minY),Int(pos.maxY))
                grab(host.view,link.label)
                audit()
            }
        }
        func render<V:View>(_ v:V,_ name:String){
            let view=NSHostingView(rootView:v)
            view.frame.size=view.fittingSize
            grab(view,name)
        }
        // Attach to an offscreen window so text and numerals are rasterized
        // at the same backing scale as the actual menu bar panel.
        let menu=NSHostingController(rootView:Finished {
            Pocket(box:self.box,lid:self.model,open:{_ in},fans:{},contact:{},change:{})
        })
        menu.safeAreaRegions=[]
        let menuWindow=NSWindow(contentViewController:menu)
        menuWindow.styleMask=[.borderless]
        menuWindow.setContentSize(menu.view.fittingSize)
        menuWindow.isReleasedWhenClosed=false
        menuWindow.appearance=NSAppearance(named:.darkAqua)
        func menuShot(_ title:String) {
            withExtendedLifetime(menuWindow) {
                let speeds=self.box.engine.data.fans.map{$0.rpm}
                print("Panel RPM",title,speeds)
                grab(menu.view,"菜单-"+title)
            }
        }
        func step() {
            box.engine.tick()
            let extra=i-Station.allCases.count
            if extra==Finish.allCases.count {
                render(AboutPanel(feedback:feedback),"about")
                let island=StripState()
                island.preview=true
                island.expanded=true
                render(StripView(model:model,state:island).frame(width:334,height:111),"Island")
                PaintStore.shared.select(.classic)
                DispatchQueue.main.asyncAfter(deadline:.now()+0.35){audit()}
                return
            }
            if extra>=0 {
                box.go(.home)
                PaintStore.shared.select(Finish.allCases[extra])
            } else {box.go(Station.allCases[i])}
            DispatchQueue.main.asyncAfter(deadline:.now()+0.44) {
                let title=extra<0 ? Station.allCases[i].line : Finish.allCases[extra].rawValue
                grab(host.view,title)
                if extra>=0 {
                    menuShot(title)
                }
                i+=1
                step()
            }
        }
        _ = Timer.scheduledTimer(withTimeInterval:0.9,repeats:false) { _ in
            if CommandLine.arguments.contains("--panel") {
                PaintStore.shared.select(.orange)
                for sample in 1...4 {
                    self.box.engine.tick()
                    RunLoop.current.run(until:Date().addingTimeInterval(0.6))
                    menuShot(String(sample))
                    print("Hardware RPM",EngineSMC()?.fans.map{$0.rpm} ?? [])
                    if sample<4 {RunLoop.current.run(until:Date().addingTimeInterval(1.4))}
                }
                self.box.shutdown()
                exit(0)
            }
            if CommandLine.arguments.contains("--flight"){self.previewFlight(folder);return}
            if CommandLine.arguments.contains("--controls"){self.exercise(folder:folder);return}
            if CommandLine.arguments.contains("--languages") {
                render(LanguageChoices(dismiss:{}),"Picker")
                for lang in InterfaceLanguage.choices where lang.id != "system" {
                    InterfaceLanguage.shared.choose(lang.id)
                    RunLoop.current.run(until:Date().addingTimeInterval(0.10))
                    grab(host.view, "Home-"+lang.id)
                    menuShot(lang.id)
                    render(AboutPanel(feedback:self.feedback),"About-"+lang.id)
                }
                self.box.shutdown()
                exit(0)
            }
            step()
        }
    }
}
#endif
