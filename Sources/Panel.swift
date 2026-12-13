import AppKit
import SwiftUI

private var rim:LinearGradient { LinearGradient(colors:[Color(rgb:0x925821),.ecru,.brass,Color(rgb:0xac6720),.ecru,.brass],startPoint:.topLeading,endPoint:.bottomTrailing) }
private func type(_ size:CGFloat) -> Font { Font.system(size:size,weight:.bold,design:.monospaced) }

private struct Screw: View {
    let angle: Double
    var body: some View {
        Circle().fill(rim).overlay(Circle().stroke(.black.opacity(0.55),lineWidth:1))
            .overlay(Capsule().fill(Color(rgb:0x754720)).frame(width:8,height:1.5).rotationEffect(.degrees(angle)))
            .frame(width:12,height:12).shadow(color:.black.opacity(0.7),radius:1,y:1)
    }
}

private struct Masthead: View {
    let on: Bool
    @ObservedObject var model:Controller
    var body: some View {
        ZStack(alignment:.topLeading) {
            LinearGradient(colors:[Color(rgb:0xffefcc),Color(rgb:0xf5d6a0)],startPoint:.top,endPoint:.bottom)
            ForEach(0..<4,id:\.self) { i in
                Circle().stroke(Color.redTin.opacity(0.5),lineWidth:i == 3 ? 1.4 : 0.65)
                    .frame(width:CGFloat(180+i*9),height:CGFloat(180+i*9))
                    .position(x:341,y:118)
            }
            Circle().fill(LinearGradient(colors:[Color(rgb:0xff873a),.redTin],startPoint:.top,endPoint:.bottom))
                .frame(width:172,height:172).position(x:341,y:118)
            ForEach(0..<3,id:\.self) { i in
                Image(systemName:"sparkle").accessibilityHidden(true).font(.system(size:[19,11,15][i])).foregroundStyle(Color.petrol)
                    .position(x:[232,246,427][i],y:[45,31,165][i])
            }
            Text(tr(PaintStore.shared.choice.title + "  ✦")).tracking(3.5).font(type(9)).foregroundStyle(Color.petrol).offset(x:27,y:52)
            ZStack {
                ForEach((0...6).reversed(),id:\.self) { i in
                    Text("TOOLBOX").font(.custom("Impact",size:52)).tracking(-1.8)
                        .foregroundStyle(i == 0 ? Color.petrol : i%2 == 0 ? Color.redTin : Color.ecru)
                        .offset(x:CGFloat(-i)*0.55,y:CGFloat(i)*2.0)
                }
            }
            .accessibilityElement(children:.ignore).accessibilityLabel("Toolbox")
            .transformEffect(CGAffineTransform(a:1,b:0,c:-0.14,d:1,tx:9,ty:0))
            .rotationEffect(.degrees(-5)).fixedSize().offset(x:23,y:70)
            Text(tr("李先生Mac工具箱")).font(.system(size:22,weight:.heavy)).tracking(1).lineLimit(1).minimumScaleFactor(0.61).frame(width:194,alignment:.leading)
                .foregroundStyle(Color.petrol).offset(x:28,y:160)
            Button { model.sample() } label: {
                WatchOwl(drive:model.movement).contentShape(Rectangle())
            }.buttonStyle(PressStyle()).offset(x:232,y:16)
                .disabled(model.busy).help(tr("预览上弦，不更改睡眠设置"))
                .accessibilityLabel(tr("预览猫头鹰上弦"))
        }.frame(height:237).clipped()
    }
}

struct Lever: View {
    let on: Bool
    var body: some View {
        ZStack {
            Capsule().fill(rim).shadow(color:.black.opacity(0.8),radius:2,y:2)
            Capsule().fill(Color(rgb:0x071c20)).padding(3)
            HStack {
                if !on { Spacer() }
                Text(tr(on ? "ON" : "OFF")).font(type(14)).tracking(1).foregroundStyle(on ? Color(rgb:0x9ef2b8) : .ecru)
                if on { Spacer() }
            }.padding(.horizontal,17)
            Circle().fill(LinearGradient(colors:[Color(rgb:0xf77e46),Color(rgb:0xc62d14),Color(rgb:0x7d1809)],startPoint:.top,endPoint:.bottom))
                .overlay(Circle().stroke(rim,lineWidth:2))
                .overlay(Circle().stroke(Color.white.opacity(0.32),lineWidth:1).padding(4))
                .overlay(HStack(spacing:3) {
                    ForEach(0..<3,id:\.self) { _ in
                        Capsule().fill(Color(rgb:0x842109)).frame(width:2,height:15).shadow(color:.white.opacity(0.7),radius:0.45,y:1)
                    }
                })
                .frame(width:43,height:43).shadow(color:.black.opacity(0.85),radius:2,x:1,y:2)
                .offset(x:on ? 26 : -26).animation(.spring(duration:0.32),value:on)
        }.frame(width:108,height:56)
    }
}

private struct Gauge: View {
    let percent:Int
    let plugged:Bool
    let danger:Int
    var body: some View {
        ZStack {
            Circle().fill(rim).shadow(color:.black.opacity(0.7),radius:2,y:2)
            Circle().fill(Color(rgb:0x1c2828)).padding(3)
            Circle().fill(LinearGradient(colors:[Color(rgb:0xd7ad70),Color.ecru,.ecru,Color(rgb:0xe6c18b)],startPoint:.top,endPoint:.bottom)).padding(5)
            ForEach(0...20,id:\.self) { i in
                Rectangle().fill(i*5 <= danger ? Color.redTin : .petrol)
                    .frame(width:i%5 == 0 ? 1.8 : 0.75,height:i%5 == 0 ? 7 : 4)
                    .offset(y:-30).rotationEffect(.degrees(Double(i-10)*10.5))
            }
            Capsule().fill(Color.redTin).frame(width:2.3,height:33).offset(y:-11)
                .rotationEffect(.degrees(Double(percent)*2.1-105)).animation(.spring(duration:0.63,bounce:0.24),value:percent)
            Circle().fill(Color.petrol).frame(width:7,height:7)
            HStack(spacing:1) {
                Image(systemName:plugged ? "bolt.fill" : "battery.50").font(.system(size:9))
                Text("\(percent)%").font(type(12))
            }.foregroundStyle(Color.petrol).offset(y:17)
        }.frame(width:88,height:88).accessibilityElement(children:.ignore)
    }
}

struct SessionControls:View {
    @ObservedObject var model:Controller
    private let titles = ["不限时","30 分钟","1 小时","2 小时","4 小时"]
    func key(_ text:String,_ chosen:Bool,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(tr(text)).lineLimit(1).minimumScaleFactor(0.62).font(.system(size:12,weight:.semibold)).frame(maxWidth:.infinity).frame(height:31)
                .foregroundStyle(chosen ? Color.petrol : .ecru)
                .background(chosen ? Color.ecru : Color(rgb:0x12363b), in: RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).stroke(Color.brass.opacity(chosen ? 1 : 0.6),lineWidth:0.7))
        }.buttonStyle(PressStyle()).accessibilityAddTraits(chosen ? .isSelected : [])
    }
    var body: some View {
        HStack(spacing:5) {
            if model.mode == .on {
                HStack(spacing:7) {
                    Image(systemName:"clock.badge.checkmark").foregroundStyle(Color.brass)
                    Text(tr(model.clock.minutes == 0 ? "不限时" : model.endTime))
                }.font(.system(size:13,weight:.semibold)).frame(maxWidth:.infinity)
                if model.canExtend {
                    key("＋ 续时 30 分钟",true) { model.extend() }
                }
            } else {
                ForEach(0..<5,id:\.self) { i in
                    key(titles[i],model.clock.minutes == ShiftClock.options[i]) { model.duration(ShiftClock.options[i]) }
                }.disabled(model.mode != .off).help(tr("开启前选择时长，到时自动结束。"))
            }
        }.frame(height:31)
    }
}

struct MiniLever:View {
    let title:String
    @Binding var on:Bool
    var body:some View {
        Button { on.toggle() } label: {
            HStack(spacing:6) {
                ZStack {
                    Capsule().fill(on ? Color(rgb:0x25705b) : Color(rgb:0x081f23))
                    RoundedRectangle(cornerRadius:8).strokeBorder(on ? Color.brass : Color.ecru.opacity(0.48),lineWidth:1)
                    Circle().fill(on ? rim : LinearGradient(colors:[Color(rgb:0xc2ccc3),Color(rgb:0x738d8d)],startPoint:.top,endPoint:.bottom))
                        .frame(width:14,height:14)
                        .overlay(Capsule().fill(.black.opacity(0.42)).frame(width:2,height:7))
                        .shadow(color:.black.opacity(0.7),radius:1,y:1).offset(x:on ? 7 : -7)
                        .animation(.easeOut(duration:0.15),value:on)
                }.frame(width:34,height:20)
                Text(tr(title)).lineLimit(1).minimumScaleFactor(0.67).font(.system(size:12,weight:.semibold))
            }.contentShape(Rectangle())
        }.buttonStyle(PressStyle()).accessibilityLabel(tr(title)).accessibilityValue(tr(on ? "开启":"关闭"))
    }
}

private struct SwitchBank:View {
    @ObservedObject var model:Controller
    var message:String {
        if !model.note.isEmpty { return model.note }
        if model.mode == .off && !model.lastStop.isEmpty { return "上次 · " + model.lastStop }
        return model.protect ? "请保持通风，装包前先关闭合盖工作" : "低电量保护已关 · 请留意电量，装包前先关闭"
    }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:5) {
                MiniLever(title:"低电量保护",on:$model.protect).help(tr("电池供电且达到设定电量时结束合盖工作"))
                Menu(String(model.threshold)+"%") {
                    ForEach(PowerGuard.levels,id:\.self) { n in
                        Button(tr((n == model.threshold ? "✓  " : "") + String(n)+"%")) { model.threshold = n }
                    }
                }.menuStyle(.borderlessButton).tint(Color.ecru).environment(\.colorScheme,.dark).fixedSize()
                    .disabled(!model.protect).help(tr("更改保护电量，立即生效"))
                Spacer()
                MiniLever(title:"音效",on:$model.sound).help(tr("播放上弦、收弦、选时、续时和到点音效"))
            }.padding(.horizontal,12).frame(height:44).background(Color.black.opacity(0.17),in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(Color.brass.opacity(0.3),lineWidth:0.8))
                .padding(.top,14)
            Text(tr(message)).font(.system(size:12)).multilineTextAlignment(.center)
                .foregroundStyle(model.note.isEmpty ? Color(rgb:0xc8dbd2) : Color(rgb:0xffcb72))
                .lineLimit(2).minimumScaleFactor(0.88).frame(height:41).help(tr(message))
        }.frame(height:99)
    }
}

struct Panel: View {
    @ObservedObject var model: Controller
    var active: Bool { model.mode == .on }
    var body: some View {
        VStack(spacing:0) {
            Masthead(on:active,model:model).environment(\.layoutDirection,.leftToRight)
            Rectangle().fill(rim).frame(height:4)
            VStack(spacing:0) {
                HStack(spacing:10) {
                    Circle().fill(active ? Color(rgb:0x90ffc0) : Color(rgb:0x97744b))
                        .frame(width:10,height:10).overlay(Circle().stroke(.black.opacity(0.3),lineWidth:1))
                        .shadow(color:active ? .green : .clear,radius:4)
                    VStack(alignment:.leading,spacing:5) {
                        Text(tr(model.label)).lineLimit(1).minimumScaleFactor(0.65).font(.system(size:19,weight:.bold))
                        Text(tr(active ? "合盖调暗屏幕，开盖恢复亮度" : model.mode == .off ? "选好时长，打开右边的开关" : "请先保持屏幕打开")).font(.system(size:12)).foregroundStyle(Color(rgb:0xc5d9ce))
                    }
                    Spacer()
                    Button { model.toggle() } label: {
                        if model.mode == .repair { Text(tr("恢复睡眠")).font(.headline).padding().background(Color.redTin,in:Capsule()) }
                        else { Lever(on:active).environment(\.layoutDirection,.leftToRight) }
                    }.buttonStyle(PressStyle()).disabled(model.busy)
                        .accessibilityLabel(tr(model.mode == .repair ? "恢复睡眠" : "合盖工作"))
                        .accessibilityValue(tr(active ? "开启" : "关闭"))
                        .help(tr(active ? "关闭合盖工作，恢复系统睡眠" : "开启合盖工作"))
                }.frame(height:80)
                Rectangle().fill(Color.ecru.opacity(0.23)).frame(height:1)
                HStack(spacing:17) {
                    Gauge(percent:model.percent,plugged:model.plugged,danger:model.protect ? model.threshold : -1).accessibilityLabel(tr(model.power)).help(tr(model.power))
                    VStack(alignment:.leading,spacing:5) {
                        HStack {
                            Text(tr(active ? (model.clock.minutes == 0 ? "已运行" : "剩余时间") : "工作时长")).font(.system(size:12,weight:.semibold))
                            Spacer()
                            Text(tr(model.heat + " · " + (model.plugged ? "已接电源" : "电池供电"))).font(.system(size:12))
                                .foregroundStyle(model.hot ? Color(rgb:0xffb069) : Color.ecru)
                                .help(tr("macOS 报告的整机热状态，不代表某个传感器的摄氏温度。"))
                        }.foregroundStyle(Color.ecru)
                        HStack(spacing:4) {
                            ForEach(Array(model.readout.enumerated()),id:\.offset) { _, digit in
                                if digit == ":" { Text(":").font(type(22)).foregroundStyle(Color.brass) }
                                else {
                                    Text(String(digit)).contentTransition(.numericText()).animation(.easeOut(duration:0.19),value:digit).font(.custom("DINCondensed-Bold",size:36)).padding(.top,4)
                                        .frame(maxWidth:.infinity).frame(height:43)
                                        .background(LinearGradient(colors:[Color(rgb:0x071c20),Color(rgb:0x20312f)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:5))
                                        .overlay(Rectangle().fill(Color.black.opacity(0.38)).frame(height:1))
                                        .overlay(RoundedRectangle(cornerRadius:5).stroke(Color.brass.opacity(0.4),lineWidth:0.8))
                                }
                            }
                        }.accessibilityElement(children:.ignore).accessibilityLabel(model.readout)
                    }
                }.frame(height:111)
                SessionControls(model:model)
                SwitchBank(model:model)
                Rectangle().fill(Color.ecru.opacity(0.23)).frame(height:1)
                HStack {
                    Screw(angle:35)
                    Spacer()
                    Button { model.configure() } label: {
                        Label(tr(model.passwordless ? "撤销免密" : "设置免密"),systemImage:model.passwordless ? "lock.open" : "lock").lineLimit(2).minimumScaleFactor(0.7)
                    }.disabled(model.mode != .off).help(tr("允许当前账户下的所有程序免密阻止和恢复系统睡眠。关闭开关后可以撤销。"))
                    Spacer()
                    Rectangle().fill(Color.brass.opacity(0.36)).frame(width:19,height:1)
                    Image(systemName:"gearshape.2.fill").foregroundStyle(Color.brass).accessibilityHidden(true)
                    Rectangle().fill(Color.brass.opacity(0.36)).frame(width:19,height:1)
                    Spacer()
                    Button(tr(active ? "关闭并退出" : "退出")) { NSApp.terminate(nil) }
                    Spacer()
                    Screw(angle:-28)
                }.font(.system(size:12,weight:.semibold)).buttonStyle(PressStyle()).frame(height:46)
            }.padding(.horizontal,25).frame(height:369)
        }.foregroundStyle(Color.ecru).frame(width:452,height:610)
            .background(LinearGradient(colors:[Color(rgb:0x21606a),Color(rgb:0x0c4850),Color(rgb:0x062c35)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .ignoresSafeArea()
    }
}

final class ContactFeedback: ObservableObject {
    @Published var copied = ""
    @Published var channel: String?
    var reset: DispatchWorkItem?
}

struct AboutPanel: View {
    @ObservedObject var feedback: ContactFeedback
    private func contact(_ title:String,_ value:String) -> some View {
        HStack(spacing:9) {
            Text(tr(title)).lineLimit(1).minimumScaleFactor(0.67).font(.system(size:13)).foregroundStyle(Color(rgb:0xb8d6cd)).frame(width:90,alignment:.leading)
            Text(value).font(.system(size:15,weight:.semibold)).textSelection(.enabled)
            Spacer()
            Button {
                NSPasteboard.general.clearContents()
                if NSPasteboard.general.setString(value,forType:.string) {
                    feedback.copied = title
                    feedback.reset?.cancel()
                    let task = DispatchWorkItem { [weak state = feedback] in state?.copied = "" }
                    feedback.reset = task
                    DispatchQueue.main.asyncAfter(deadline:.now()+1.6,execute:task)
                }
            } label: {
                Image(systemName:feedback.copied == title ? "checkmark.circle.fill" : "doc.on.doc").frame(width:26,height:26)
            }.buttonStyle(PressStyle()).help(tr("复制" + title)).accessibilityLabel(tr(feedback.copied == title ? "已复制" : "复制" + title))
        }.frame(height:39)
    }
    private func tip(_ channel: String) -> some View {
        Button { feedback.channel = channel } label: {
            HStack(spacing:8) {
                Circle().fill(channel == "微信" ? Color(rgb:0x0c955d) : Color(rgb:0x1263bd))
                    .frame(width:9,height:9).overlay(Circle().stroke(.black.opacity(0.17),lineWidth:1))
                Text(tr(channel + "打赏"))
                Image(systemName:"qrcode").font(.system(size:14))
            }.font(.system(size:13,weight:.bold)).foregroundStyle(Color.petrol)
                .frame(maxWidth:.infinity).frame(height:37)
                .background(LinearGradient(colors:[Color.ecru,Color(rgb:0xf0cf94)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(rim,lineWidth:1.5))
                .shadow(color:.black.opacity(0.35),radius:1,y:2)
        }.buttonStyle(PressStyle())
    }
    private func code(_ channel: String) -> NSImage? {
        let id = channel == "微信" ? "WeChat" : "Alipay"
        guard let url = Bundle.main.url(forResource:id,withExtension:"png") else { return nil }
        return NSImage(contentsOf:url)
    }
    @ViewBuilder private var bodyContent:some View {
        if let channel = feedback.channel, let image = code(channel) {
            VStack(spacing:10) {
                ZStack {
                    HStack(spacing:8) {
                        Circle().fill(channel == "微信" ? Color(rgb:0x62e29b) : Color(rgb:0x69bdff)).frame(width:9,height:9)
                        Text(tr(channel+"打赏")).font(.system(size:16,weight:.bold))
                    }
                    HStack {
                        Button { feedback.channel = nil } label: { Label(tr("返回"),systemImage:"chevron.left") }
                        Spacer()
                        let other = channel == "微信" ? "支付宝" : "微信"
                        if code(other) != nil {
                            Button { feedback.channel = other } label: {
                                HStack(spacing:4) { Text(tr(other)); Image(systemName:"arrow.left.arrow.right") }
                            }
                        }
                    }.buttonStyle(PressStyle()).font(.system(size:13,weight:.medium)).foregroundStyle(Color.brass)
                }.frame(height:25)
                Image(nsImage:image).resizable().interpolation(.none).scaledToFit()
                    .frame(width:200,height:200).padding(12)
                    .background(Color.white,in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:11).stroke(rim,lineWidth:3))
                    .shadow(color:.black.opacity(0.4),radius:3,y:3)
                    .accessibilityLabel(tr(channel+"收款码"))
                Text(tr("请用"+channel+"扫码，确认收款人后自愿打赏。"))
                    .font(.system(size:12))
            }.padding(.horizontal,29)
        } else {
            VStack(spacing:0) {
                contact("微信名","热心市民李先生")
                Divider().overlay(Color.ecru.opacity(0.25))
                contact("微信号","lbh1761745734")
                Divider().overlay(Color.ecru.opacity(0.25))
                contact("邮箱","1761745734@QQ.COM")
                if code("微信") != nil || code("支付宝") != nil {
                Rectangle().fill(Color.brass.opacity(0.65)).frame(height:1).padding(.vertical,16)
                Text(tr("喜欢这只夜猫子？")).font(.system(size:16,weight:.bold))
                Text(tr("愿意的话，请我喝杯咖啡。")).font(.system(size:13)).foregroundStyle(Color(rgb:0xc3d8ce)).padding(.top,3)
                HStack(spacing:12) {
                    if code("微信") != nil { tip("微信") }
                    if code("支付宝") != nil { tip("支付宝") }
                }.padding(.top,15)
                }
            }.padding(.horizontal,29)
        }
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:17) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:88,height:88)
                VStack(alignment:.leading,spacing:5) {
                    Text("TOOLBOX   /   NIGHT SHIFT").font(type(11)).foregroundStyle(Color(rgb:0x9c351e))
                    Text(tr("李先生Mac工具箱")).font(.system(size:25,weight:.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(tr("热心市民李先生")).font(.system(size:13,weight:.medium))
                }
                Spacer()
            }.padding(.horizontal,25).frame(height:128).foregroundStyle(Color.petrol).background(Color.ecru)
            Rectangle().fill(rim).frame(height:4)
            PreferencesStrip()
            bodyContent.transition(.opacity).animation(.easeOut(duration:0.18),value:feedback.channel).frame(width:460,height:(code("微信") != nil || code("支付宝") != nil) ? 316 : 154)
            HStack {
                Screw(angle:32)
                Spacer()
                Text("M R .  L I ’ S   W O R K S H O P").font(type(10))
                Spacer()
                Screw(angle:-35)
            }.padding(.horizontal,25).padding(.bottom,20)
        }.frame(width:460).foregroundStyle(Color.ecru).background(Color.petrol)
    }
}
