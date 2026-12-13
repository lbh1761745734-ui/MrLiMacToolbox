#if ARTBOARD
import SwiftUI
import AppKit
// An off-screen window receives local test events. Nothing is posted to the system.
extension Delegate {
    func exercise(folder:URL) {
        let fm=FileManager.default
        let dir=fm.temporaryDirectory.appendingPathComponent("Toolbox-Review-"+UUID().uuidString)
        try! fm.createDirectory(at:dir,withIntermediateDirectories:false)
        defer {try? fm.removeItem(at:dir)}
        setbuf(stdout,nil)
        var misses=0
        func test(_ item:String, _ ok:Bool){if !ok{misses+=1};print(ok ? "PASS":"CHECK",item)}
        func pause(_ n:Double=0.32){
            let end=Date().addingTimeInterval(n)
            while Date()<end {RunLoop.main.run(until:min(end,Date().addingTimeInterval(0.012)))}
        }
        func send(_ view:NSWindow,_ x:Double,_ y:Double) {
            guard view.alphaValue==0, view.ignoresMouseEvents, view.frame.maxX<0 else {fatalError("Visible window not allowed")}
            for type in [NSEvent.EventType.leftMouseDown,.leftMouseUp]{
                let event=NSEvent.mouseEvent(with:type,location:.init(x:x,y:view.frame.height-y),modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:view.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
                view.sendEvent(event)
            }
            pause()
        }
        func hide(_ w:NSWindow){
            w.setFrameOrigin(.init(x:-8200,y:-8200))
            w.alphaValue=0;w.ignoresMouseEvents=true;w.orderBack(nil)
        }
        let w=window!
        hide(w)
        pause()
        test("No on-screen window",!NSApp.isActive && w.frame.maxX<0)
        var previewed=false
        model.previewStrip={previewed=true}
        send(w,576,346)
        test("首页合盖开关（不写入系统）",model.testedToggle)
        send(w,939,639)
        test("预览按钮",previewed)
        send(w,346,512)
        test("30 分钟",model.clock.minutes==30)
        send(w,249,512)
        test("不限时",model.clock.minutes==0)
        let protect=model.protect
        send(w,257,561)
        test("低电量开关",model.protect != protect)
        send(w,257,561)
        test("低电量恢复",model.protect == protect)
        send(w,531,190)
        test("猫头鹰上弦",model.movement.preview)
        let before=model.stripEnabled
        send(w,716,639)
        test("灵动岛开关",model.stripEnabled != before)
        send(w,716,639)
        test("灵动岛恢复",model.stripEnabled==before)
        for i in [1,2,3,4,5,6,0] {
            send(w,706+Double(i)*41,582)
            test("主题 "+Finish.allCases[i].rawValue,PaintStore.shared.choice==Finish.allCases[i] && model.protect==protect)
        }
        for (i,item) in ToolLink.favorites.enumerated(){
            box.go(.home);pause()
            send(w,i%2==0 ? 757:904,128+Double(i/2)*44)
            test("首页 "+item.label,box.page==item.page && box.destination==item.title)
        }
        box.go(.home)
        pause()
        box.go(.engine,"风扇调速")
        pause(0.55)
        let fanY=LinkAudit.positions["风扇调速"]?.minY ?? 103
        func fanShot(_ title:String){
            guard let view=w.contentView,let rep=view.bitmapImageRepForCachingDisplay(in:view.bounds) else {return}
            view.cacheDisplay(in:view.bounds,to:rep)
            try? rep.representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent(title+".png"))
        }
        fanShot("系统")
        test("默认系统",box.engine.fanMode == .system)
        if box.engine.mustRestore && box.engine.fanProblem==nil {
            send(w,930,fanY+83)
            test("恢复自动",box.engine.testedAction == .restore)
        } else if box.engine.trialObstacle == nil {
            send(w,930,fanY+83)
            test("试转",box.engine.testedTrial && box.engine.testedRecipe?.rpm==2800)
        }
        for (idx,choice) in EngineFanMode.allCases.enumerated() where idx>0 {
            box.engine.testedAction=nil
            send(w,271+98*Double(idx),fanY+128)
            test("选挡 "+choice.rawValue,box.engine.fanMode==choice && box.engine.testedAction==nil)
            fanShot(choice.rawValue)
            if !box.engine.boostBlocked {
                let expected=choice.recipe(rpm:Int(box.engine.rpm),point:Int(box.engine.point),curve:box.engine.preset)
                send(w,923,fanY+128)
                test("确认 "+choice.rawValue,box.engine.testedAction == .boost && box.engine.testedRecipe==expected && !box.engine.testedTrial)
                if choice == .custom {
                    send(w,333,fanY+172)
                    send(w,923,fanY+128)
                    test("渲染曲线",box.engine.testedRecipe?.mode == .render)
                }
            }
        }
        send(w,271,fanY+128)
        test("返回系统",box.engine.fanMode == .system && box.engine.lease==nil)
        box.go(.home);pause()
        var page:Station?, changes=0, contacts=0,fanOpens=0
        let panel=NSHostingController(rootView:Finished{Pocket(box:self.box,lid:self.model,open:{page=$0},fans:{fanOpens+=1},contact:{contacts+=1},change:{changes+=1})})
        panel.safeAreaRegions=[]
        let pocket=NSWindow(contentViewController:panel)
        pocket.styleMask=[.borderless]
        let fitted=panel.view.fittingSize
        precondition(fitted.width==346 && fitted.height>400)
        pocket.setContentSize(fitted)
        hide(pocket);pocket.setFrameOrigin(.init(x:-3200,y:-2300));pause()
        print("menu",pocket.frame,panel.view.frame,panel.view.fittingSize)
        panel.view.layoutSubtreeIfNeeded()
        if let shot=panel.view.bitmapImageRepForCachingDisplay(in:panel.view.bounds){
            panel.view.cacheDisplay(in:panel.view.bounds,to:shot)
            try? shot.representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent("menucheck.png"))
        }
        send(pocket,272,125)
        test("菜单栏开关事件（替身）",changes==1)
        let offset=fitted.height-515
        send(pocket,101,218)
        send(pocket,248,218)
        test("点击任一转速打开调速，合盖不变",fanOpens==2 && changes==1)
        let snapshot=box.engine.data
        box.engine.tick()
        pause(0.45)
        let fresh=box.engine.data
        let current=(0...1).map{FanSpeedReading(id:$0,fans:fresh.fans,compact:true).reading}
        print("Menu speed",current,"readback",EngineSMC()?.fans.map{$0.rpm} ?? [])
        test("刷新后显示实测转速",fresh.stamp>snapshot.stamp && fresh.fans.count==2 && current==fresh.fans.map{String($0.rpm)})
        let single=EngineFan(id:1,rpm:0,min:1200,max:6200,mode:0)
        test("停转与缺失读数分别显示",FanSpeedReading(id:1,fans:[single]).reading=="0" && FanSpeedReading(id:0,fans:[single]).reading=="—")
        for (i,station) in Station.allCases.dropFirst().enumerated(){
            page=nil
            send(pocket,i%2==0 ? 87:242,227+offset+Double(i/2)*39)
            test("菜单栏 "+station.rawValue,page==station)
        }
        send(pocket,322,37)
        test("菜单栏打开主窗口",page == .home)
        send(pocket,61,491+offset)
        test("菜单栏关于",contacts==1)
        send(pocket,87,389+offset)
        test("菜单栏换色",PaintStore.shared.choice == .blue)
        test("换色后菜单大小不变",panel.view.fittingSize==fitted)
        pocket.orderOut(nil)
        PaintStore.shared.select(.classic)
        pause()
        let h=Hardware();h.findPanel()
        test("内屏、亮度及睡眠读取",h.brightness() != nil && h.disabled != nil && h.closed != nil && h.battery != nil)
        test("风扇读取与组件签名",EngineLease.sealed && box.engine.data.fans.count==2)
        test("充电上限读取",box.engine.data.limit != nil && !box.engine.data.options.isEmpty)
        test("内存和本机磁盘",box.vitals.memory.used>0 && box.disk.volumes.contains{$0.local})
        let src=dir.appendingPathComponent("卡片",isDirectory:true)
        try! fm.createDirectory(at:src,withIntermediateDirectories:false)
        for i in 0..<27 {try! Data(repeating:UInt8(i),count:i+1).write(to:src.appendingPathComponent("测试片段-\(i).mov"))}
        let files=box.files
        files.testRoots=[src]
        files.keyword="片段"
        box.go(.disks,"查找文件");pause(0.6)
        let filePos=LinkAudit.positions["查找文件"] ?? .zero
        print("File tab",filePos)
        send(w,917,filePos.minY+77)
        for _ in 0..<80 where files.search != nil {pause(0.06)}
        test("文件名不受大小限制",files.listing?.hits==27)
        box.go(.home)
        files.keyword=""
        box.go(.disks,"查找文件")
        pause(0.3)
        send(w,917,(LinkAudit.positions["查找文件"]?.minY ?? 0)+77)
        for _ in 0..<80 where files.search != nil {pause(0.06)}
        test("留空按大小查找",files.listing?.hits==0)
        test("初始键鼠状态",!box.daily.input.scroll.surface && !box.daily.input.scroll.wheel && !box.daily.mic.showIcon && !box.clips.active)
        for cue in [Cue.wind,.rest,.bell,.select,.extend] {
            let url=Bundle.main.url(forResource:cue.rawValue,withExtension:"wav",subdirectory:"Sounds")!
            test("音效解码 "+cue.rawValue,((try? AVAudioPlayer(contentsOf:url))?.duration ?? 0)>0)
        }
        guard let flight=OwlStage(window:w) else {fatalError("Missing film")}
        let spin=(0...118).map {OwlPose(Double($0)/60.0)}
        test("开场不露窗口",spin[0].reveal==0 && spin[0].opacity==0)
        test("转一整圈",Set(spin.map(\.frame)).count==60 && spin[90].frame==0 && spin[90].reveal==0)
        test("一圈后展开窗口",spin[118].reveal==1 && spin[118].opacity==0)
        test("片头素材",flight.film.image(30).width==640 && flight.film.image(59).height==640)
        var arrivals=0
        entrance.begin(window:w){arrivals+=1}
        let running=entrance.playing
        pause(2.32)
        print("Display link",entrance.ticks,"callbacks")
        test("开场显示与收尾",(!running || entrance.ticks>0) && !entrance.playing && arrivals==1)
        entrance.begin(window:w){arrivals+=1}
        entrance.end()
        entrance.end()
        test("跳过开场",!entrance.playing && arrivals==2)
        test("关闭无需等待动效", !entrance.playing)
        box.shutdown()
        w.orderOut(nil)
        print("MISSES",misses)
        exit(misses==0 ? 0:1)
    }

}
import AVFoundation
#endif
