import SwiftUI
import AppKit

// A menu bar control panel. Keep the NSStatusItem itself a high-contrast template.
struct Pocket:View {
    @ObservedObject var box:Bench
    @ObservedObject var lid:Controller
    var open:(Station)->Void
    var fans:()->Void
    var contact:()->Void
    var change:()->Void
    var body:some View {
        VStack(spacing:12) {
            HStack(spacing:7) {
                Image(nsImage:WatchOwl.owl).resizable().interpolation(.high).frame(width:62,height:62)
                    .shadow(color:.black.opacity(0.22),radius:2,y:2)
                VStack(alignment:.leading,spacing:3) {
                    Text("MR. LI’S   /   "+PaintStore.shared.choice.title)
                        .font(.system(size:10,weight:.bold,design:.monospaced)).tracking(1)
                    Text(tr("李先生Mac工具箱")).lineLimit(1).minimumScaleFactor(0.68).font(.system(size:19,weight:.heavy))
                }
                Spacer()
                Button {open(.home)} label:{
                    Image(systemName:"arrow.up.right").font(.system(size:16,weight:.bold)).padding(9)
                        .background(Color.petrol,in:Circle()).foregroundStyle(Color.ecru)
                }.buttonStyle(PressStyle()).help(tr("打开工具箱")).accessibilityLabel(tr("打开工具箱"))
            }.padding(.horizontal,14).frame(height:78)
                .background(LinearGradient(colors:[.ecru,Color(rgb:0xf5d6a0)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .foregroundStyle(Color.petrol)
                .overlay(alignment:.bottom){Rectangle().fill(Color.brass).frame(height:3)}
            VStack(spacing:12){
                HStack{
                    VStack(alignment:.leading,spacing:3){
                        Label(tr(lid.label),systemImage:lid.live ? "bolt.fill":"moon.fill").font(.system(size:13,weight:.semibold))
                        Text(lid.readout).font(.system(size:22,weight:.bold,design:.monospaced)).contentTransition(.numericText())
                            .animation(.easeOut(duration:0.15),value:lid.readout)
                    }
                    Spacer()
                    Button(action:change){
                        if lid.mode == .repair {Text(tr("恢复睡眠"))}
                        else {Lever(on:lid.mode == .on).environment(\.layoutDirection,.leftToRight).scaleEffect(0.8).frame(width:88,height:46)}
                    }.buttonStyle(PressStyle()).disabled(lid.busy).accessibilityLabel(tr(lid.live ? "关闭合盖工作":"开启合盖工作"))
                }
                SessionControls(model:lid)
                VStack(spacing:8) {
                    Divider().overlay(Color.brass.opacity(0.32))
                    PocketFans(engine:box.engine,open:fans)
                }
            }.padding(.horizontal,14).padding(.vertical,12).plate().padding(.horizontal,14)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:7){
                ForEach(Station.allCases.filter{$0 != .home},id:\.self){page in
                    Button {open(page)} label:{
                        HStack(spacing:7) {
                            Image(systemName:page.symbol).foregroundStyle(Color.brass).frame(width:17)
                            Text(tr(page.rawValue)).lineLimit(2).minimumScaleFactor(0.68).font(.system(size:13,weight:.semibold))
                            Spacer(minLength:0)
                        }.padding(.horizontal,10).frame(height:32)
                            .background(Color.white.opacity(0.065),in:RoundedRectangle(cornerRadius:7))
                            .contentShape(Rectangle())
                    }.buttonStyle(PressStyle())
                }
            }.padding(.horizontal,14)
            VStack(spacing:9) {
                HStack {
                    Text(tr("主题")).fontWeight(.semibold)
                    Spacer()
                    Text(tr(PaintStore.shared.choice.rawValue)).foregroundStyle(Color.brass)
                }
                Swatches(box:box,compact:true)
                Divider().overlay(Color.brass.opacity(0.3))
                IslandRow(model:lid)
            }.padding(13).plate().padding(.horizontal,14)
            HStack{
                Button(action:contact){Label(tr("关于与联系"),systemImage:"heart.fill")}
                Spacer()
                Button {lid.sound.toggle()} label:{
                    Image(systemName:lid.sound ? "speaker.wave.2.fill":"speaker.slash.fill").frame(width:28,height:24)
                }.help(tr("音效")).accessibilityLabel(tr("音效"))
                Divider().frame(height:15)
                Button{NSApp.terminate(nil)}label:{Label(tr("退出"),systemImage:"power")}
            }.buttonStyle(PressStyle()).padding(.horizontal,20).padding(.bottom,12)
        }
        .font(.system(size:13,weight:.medium)).controlSize(.small)
        .foregroundStyle(Color.ecru).frame(width:346)
        .background(LinearGradient(colors:[Color(rgb:0x123b41),Color(rgb:0x061f26)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.dark)
    }
}

private struct PocketFans:View {
    @ObservedObject var engine:EngineModel
    let open:()->Void
    var body:some View {
        Button(action:open) {
            HStack(spacing:0) {
                FanSpeedReading(id:0,fans:engine.data.fans,compact:true)
                Spacer(minLength:0)
                Divider().overlay(Color.brass.opacity(0.32)).frame(height:16)
                Spacer(minLength:0)
                FanSpeedReading(id:1,fans:engine.data.fans,compact:true)
            }.frame(height:22).contentShape(Rectangle())
        }.buttonStyle(PressStyle())
            .help(tr("打开风扇调速"))
            .accessibilityHint(tr("打开风扇调速"))
    }
}
