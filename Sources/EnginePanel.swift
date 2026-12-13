import SwiftUI

private struct EngineDial:View {
    @Environment(\.accessibilityReduceMotion) var reduce
    let title:String
    let reading:Double?
    let scale:Double
    let unit:String
    var legend:String {guard let n=reading else {return "—"};return String(Int(n.rounded()))+unit}
    var body:some View {
        VStack(spacing:5) {
            ZStack {
                Circle().fill(AngularGradient(colors:[.brass,.ecru,Color(rgb:0x916128),.brass,.ecru,Color(rgb:0x86501c),.brass],center:.center))
                Circle().fill(Color.petrol).padding(3)
                Circle().fill(LinearGradient(colors:[Color(rgb:0xd9a662),.ecru,.ecru,Color(rgb:0xdab579)],startPoint:.top,endPoint:.bottom)).padding(5)
                ForEach(0..<25,id:\.self) { i in
                    Rectangle().fill(i>=20 && unit=="°" ? Color.redTin:Color.petrol)
                        .frame(width:i%4==0 ? 2:0.7,height:i%4==0 ? 7:4)
                        .offset(y:-35).rotationEffect(.degrees(Double(i-12)*10))
                }
                if let value=reading {
                    Capsule().fill(Color.redTin).frame(width:2.4,height:34).offset(y:-13)
                        .rotationEffect(.degrees(min(1,max(0,value/scale))*240-120))
                        .animation(reduce ? nil:.easeInOut(duration:0.45),value:value)
                }
                Circle().fill(Color.petrol).frame(width:7,height:7)
                Text(tr(legend)).font(.system(size:14,weight:.heavy,design:.monospaced)).foregroundStyle(Color.petrol).offset(y:20)
            }.frame(width:100,height:100).shadow(color:.black.opacity(0.3),radius:3,y:3)
            Text(tr(title)).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth:.infinity)
            .accessibilityElement(children:.ignore).accessibilityLabel(tr(title+" "+legend))
    }
}

// Both surfaces read actual tachometer RPM from the same sensor snapshot.
// A stopped rotor reads zero. A missing sensor has no measured RPM.
struct FanSpeedReading:View {
    let id:Int
    let fans:[EngineFan]
    var compact=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var speed:Int? {fans.first{$0.id==id}?.rpm}
    var reading:String {speed.map(String.init) ?? "—"}
    var body:some View {
        let moving=(speed ?? 0)>0 && !reduceMotion
        HStack(spacing:compact ? 4:7) {
            TimelineView(.animation(minimumInterval:1.0/24,paused:!moving)) { time in
                let turn=time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:1.2)
                Image(systemName:"fanblades.fill").font(.system(size:compact ? 16:21))
                    .rotationEffect(.degrees(moving ? turn*300:0))
            }.foregroundStyle(Color.brass).frame(width:compact ? 18:26,height:compact ? 18:26)
            Text(tr("风扇 \(id+1)")).font(.system(size:compact ? 12:13,weight:.medium))
            Text(tr(reading)).font(.system(size:compact ? 15:19,weight:.bold,design:.monospaced))
                .lineLimit(1).minimumScaleFactor(0.82)
                .contentTransition(.numericText()).frame(minWidth:compact ? 36:48,alignment:.trailing)
            Text(tr("转/分")).font(.system(size:compact ? 11:12)).foregroundStyle(Color.patina)
        }
        .lineLimit(1).frame(width:compact ? 136:182,height:compact ? 22:36,alignment:compact ? .center:.leading)
        .accessibilityElement(children:.ignore).accessibilityLabel(tr("风扇 \(id+1)"))
        .accessibilityValue(tr(speed.map{"每分钟 \($0) 转"} ?? "暂时读不到转速"))
    }
}

struct EnginePanel:View {
    @ObservedObject var model:EngineModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var metrics:EngineReadout {model.data}
    private func stat(_ caption:String,_ value:String)->some View {
        VStack(alignment:.leading,spacing:5) {
            Text(tr(caption)).font(.system(size:12)).foregroundStyle(Color.patina)
            Text(tr(value)).font(.system(size:16,weight:.bold,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.75)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private var gauges:some View {
        BoxCard("温度与转速","thermometer.medium") {
            HStack(spacing:8) {
                EngineDial(title:"CPU",reading:metrics.cpu,scale:105,unit:"°")
                EngineDial(title:"GPU",reading:metrics.gpu,scale:105,unit:"°")
                EngineDial(title:"电池",reading:metrics.battery,scale:65,unit:"°")
                EngineDial(title:"内置 SSD",reading:metrics.ssd,scale:90,unit:"°")
            }
            BoxNote("温度取最高读数，横线表示暂时读不到。")
        }
    }
    private func segment(_ title:String,width:CGFloat,selected:Bool,action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(tr(title)).font(.system(size:13,weight:.bold))
                .foregroundStyle(selected ? Color.petrol:Color.ecru)
                .frame(width:width,height:27)
                .background(selected ? Color.brass:Color.clear,in:RoundedRectangle(cornerRadius:6))
                .contentShape(Rectangle())
        }.buttonStyle(PressStyle()).accessibilityAddTraits(selected ? .isSelected:[])
    }
    @ViewBuilder private var fanAction:some View {
        if model.lease != nil {
            BoxButton(model.testing ? "停止试转":"恢复自动","arrow.uturn.backward") {model.stopCooling()}
                .disabled(model.restoring)
        } else if model.mustRestore {
            BoxButton("恢复自动","arrow.uturn.backward") {model.restoreCooling()}
                .disabled(model.fanProblem != nil || model.authorizing)
        } else {
            BoxButton("试转","play.fill") {model.testCooling()}
                .disabled(model.trialObstacle != nil || model.authorizing)
                .help(tr(model.trialObstacle ?? "两台风扇试转 12 秒，结束后恢复自动"))
        }
    }
    private var fanChoices:some View {
        HStack {
            HStack(spacing:3) {
                ForEach(EngineFanMode.allCases,id:\.self) { choice in
                    segment(choice.rawValue,width:95,selected:model.fanMode==choice) {
                        if choice == .system && (model.lease != nil || model.mustRestore) {model.restoreCooling()}
                        else {model.selectFanMode(choice)}
                    }.disabled(model.authorizing || model.restoring || (choice != .system && model.lease != nil) ||
                               (choice == .system && model.mustRestore && model.lease==nil && model.fanProblem != nil))
                }
            }.padding(3).background(Color.black.opacity(0.23),in:RoundedRectangle(cornerRadius:8))
                .animation(reduceMotion ? nil:.easeInOut(duration:0.16),value:model.fanMode)
            Spacer()
            if model.fanMode != .system && model.lease==nil && !model.mustRestore {
                BoxButton(model.fanMode == .maximum ? "开始全速":"开始调速","bolt.fill") {model.startCooling()}
                    .disabled(model.boostBlocked)
            }
        }
    }
    @ViewBuilder private var settings:some View {
        switch model.fanMode {
        case .system:EmptyView()
        case .maximum:
            if metrics.fans.count==2 {
                HStack(spacing:14){
                    ForEach(metrics.fans) {fan in
                        Text(tr("风扇 \(fan.id+1) 上限 \(fan.max) 转/分"))
                            .monospacedDigit().frame(width:182,alignment:.leading)
                    }
                }
            }
        case .manual:
            if model.minSpeed<model.maxSpeed {
                HStack(spacing:13) {
                    Text(tr("两台风扇"))
                    Slider(value:$model.rpm,in:model.minSpeed...model.maxSpeed,step:100)
                        .accessibilityLabel(tr("两台风扇的目标转速"))
                    Text(tr("\(Int(model.rpm)) 转/分")).monospacedDigit().frame(width:98,alignment:.trailing)
                }
            }
        case .custom:
            HStack(spacing:13){
                HStack(spacing:3){
                    ForEach([EngineCoolingRecipe.Mode.creator,.render],id:\.self){ option in
                        segment(option.title,width:69,selected:model.preset==option){model.preset=option}
                    }
                }.padding(3).background(Color.black.opacity(0.23),in:RoundedRectangle(cornerRadius:8))
                Text(tr("开始提速"))
                Slider(value:$model.point,in:45...75,step:1).accessibilityLabel(tr("开始提速的温度"))
                Text("\(Int(model.point)) °C").monospacedDigit().frame(width:58,alignment:.trailing)
            }
        }
    }
    private var drives:some View {
        BoxCard("风扇调速","fanblades.fill"){
            HStack(spacing:14) {
                FanSpeedReading(id:0,fans:metrics.fans)
                FanSpeedReading(id:1,fans:metrics.fans)
                Spacer()
                Text(tr(model.fanStatus)).font(.system(size:13,weight:.semibold))
                    .foregroundStyle(model.fanProblem == nil && (!model.mustRestore || model.activeBoost) ? Color.mint:Color.brass)
                fanAction
            }
            if model.testing {
                BoxNote(model.coolingNote)
            } else {
                fanChoices
                settings.font(.system(size:13,weight:.semibold)).tint(Color.brass)
                    .disabled(model.controlsLocked)
            }
            HStack {
                BoxNote(model.fanExplanation)
                Spacer()
                if model.fanPresent && model.lease == nil && !model.mustRestore {
                    Button(tr("撤销调速授权")){model.revokeCooling()}.buttonStyle(.plain).foregroundStyle(Color.brass)
                        .disabled(model.authorizing).fixedSize()
                }
            }
            if !model.testing && !model.coolingNote.isEmpty {BoxNote(model.coolingNote)}
            if !model.fanInstalled && model.fanProblem==nil && !model.authorizing {
                BoxNote(model.fanPresent ? "组件已更新，请重新授权。" : "首次使用需要管理员授权，以后直接调速。")
            }
        }
    }
    private var batteryPanel:some View {
        BoxCard("电池与充电","battery.100.bolt") {
            let p=metrics.power
            HStack {
                stat("健康度",p.health ?? "—")
                stat("循环次数",p.cycles.map(String.init) ?? "—")
                stat("满充容量",p.capacity.map{"\($0) mAh"} ?? "—")
                stat("设计容量",p.design.map{"\($0) mAh"} ?? "—")
                stat(p.standby ? "适配器额定":"预计续航",p.standby ? p.adapterRating.map{"\($0) W"} ?? "—":p.estimate ?? "估算中")
            }
            HStack {
                stat("整机负载",p.systemWatts.map{String(format:"%.1f W",$0)} ?? "—")
                stat("电池功率",p.batteryWatts.map{String(format:"%+.1f W",$0)} ?? "—")
                HStack(alignment:.bottom,spacing:2) {
                    let values=metrics.watts
                    let top=max(35,values.max() ?? 0)
                    ForEach(0..<60,id:\.self) {i in
                        let ix=i-60+values.count
                        let value=ix>=0 ? values[ix]:0
                        Capsule().fill(ix<0 ? Color.patina.opacity(0.2):Color.brass)
                            .frame(width:5,height:max(2,40*value/top))
                    }
                }.frame(height:40,alignment:.bottom)
            }
            BoxNote("柱形图显示近两分钟的功耗。电池功率为正代表充电，为负代表放电。")
            Divider()
            HStack {
                Text(tr("充电上限")).font(.headline)
                ForEach(metrics.options,id:\.self) {n in
                    Button {model.changeLimit(n)} label:{
                        HStack(spacing:3){
                            if metrics.limit==n {Image(systemName:"checkmark")}
                            Text("\(n)%")
                        }.padding(.horizontal,9).frame(height:28)
                            .foregroundStyle(metrics.limit==n ? Color.petrol:Color.ecru)
                            .background(metrics.limit==n ? Color.brass:Color.black.opacity(0.2),in:RoundedRectangle(cornerRadius:6))
                    }.buttonStyle(PressStyle()).disabled(model.chargeBusy || metrics.limit==nil)
                }
                Spacer()
                BoxButton("系统电池设置","arrow.up.right") {model.openSettings()}
            }
            BoxNote(metrics.options.isEmpty || metrics.limit==nil ? "暂时无法调整充电上限，请打开系统电池设置。":"仅提供系统支持的充电上限。macOS 偶尔会充至 100% 以校准电量。")
            if !model.chargeNote.isEmpty {BoxNote(model.chargeNote)}
            Divider()
            HStack {
                Text(tr("性能模式")).font(.headline)
                Text(tr(metrics.low.map{$0 ? "低电量":"标准"} ?? (metrics.stamp == .distantPast ? "读取中":"暂不可用"))).foregroundStyle(Color.brass)
                Spacer()
                BoxButton("标准") {model.performance(false)}.disabled(model.powerBusy || metrics.low != true)
                BoxButton("低电量") {model.performance(true)}.disabled(model.powerBusy || metrics.low != false)
            }
            if !model.powerNote.isEmpty {BoxNote(model.powerNote)}
        }
    }
    private func control(_ s:EngineDisplay, _ feature:EngineDDC.Feature,_ amount:Int)->some View {
        HStack(spacing:6){
            Text(tr(feature == .light ? "亮度":"音量"))
            BoxButton("−"){model.display(s.id,feature,max(0,amount-5))}.disabled(amount<=0)
            Text("\(amount)%").monospacedDigit().frame(minWidth:42)
            BoxButton("＋"){model.display(s.id,feature,min(100,amount+5))}.disabled(amount>=100)
        }
    }
    private var displays:some View {
        BoxCard("外接显示器","display.2") {
            HStack {
                BoxNote(model.screenNote)
                Spacer()
                BoxButton(model.busBusy ? "连接中…":"查找显示器","arrow.clockwise"){model.scanDisplays()}.disabled(model.busBusy)
            }
            ForEach(model.screens) {screen in
                HStack(spacing:18) {
                    Text(screen.title).font(.system(size:13,weight:.semibold))
                    Spacer()
                    if let amount=screen.light {control(screen,.light,amount)}
                    if let amount=screen.volume {control(screen,.volume,amount)}
                    if let source=screen.input {
                        Menu(tr("信号 · "+(EngineDDC.inputs[source] ?? String(source)))) {
                            ForEach(EngineDDC.inputs.keys.sorted(),id:\.self){ code in
                                Button(tr(EngineDDC.inputs[code] ?? String(code))){model.display(screen.id,.input,code)}.disabled(source==code)
                            }
                        }.frame(width:136)
                    }
                    if !screen.available {BoxNote("未收到有效 DDC 响应")}
                }.disabled(model.busBusy)
            }
        }
    }
    var body:some View {
        VStack(spacing:14){gauges;drives;batteryPanel;displays}
    }
}
