import SwiftUI

struct Console:View {
    @ObservedObject var box:Bench
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        HStack(spacing:0){
            Rail(box:box)
            Rectangle().fill(LinearGradient(colors:[.brass,Color(rgb:0x73522b),.brass],startPoint:.top,endPoint:.bottom)).frame(width:1)
            VStack(spacing:0) {
                Heading(box:box,lid:box.lid)
                if box.page == .home {
                    HStack(alignment:.top,spacing:16){
                        Panel(model:box.lid).clipShape(RoundedRectangle(cornerRadius:15))
                            .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.brass.opacity(0.6),lineWidth:1.2))
                            .shadow(color:.black.opacity(0.35),radius:6,y:4)
                        VStack(spacing:12) {
                            Favorites(box:box)
                            MiniMeters(engine:box.engine,vitals:box.vitals){box.go(.engine)}
                            ColourBench(box:box)
                        }.frame(width:320,height:610,alignment:.top)
                    }.frame(width:788,height:610)
                    Spacer(minLength:0)
                } else {
                    LocalTabs(box:box)
                    ScrollViewReader { proxy in
                        ScrollView {
                            page.frame(width:788).padding(.bottom,24).environment(\.destination,box.destination)
                        }.frame(maxWidth:.infinity)
                         .onAppear {
                             let key=box.destination
                             if !key.isEmpty {DispatchQueue.main.async {proxy.scrollTo(key,anchor:.top)}}
                         }
                    }.id(box.route).transition(.opacity.combined(with:.offset(y:reduceMotion ? 0:6)))
                }
            }.animation(reduceMotion ? nil : .easeOut(duration:0.18),value:box.page).frame(width:828).background(LinearGradient(colors:[Color(rgb:0x123b41),Color(rgb:0x031e26)],startPoint:.topLeading,endPoint:.bottomTrailing))
        }.frame(width:1012,height:694).foregroundStyle(Color.ecru)
            .background(Color(rgb:0x08292e)).environment(\.colorScheme,.dark).tint(Color(rgb:0x208568))
            .toggleStyle(.switch).controlSize(.small).font(.system(size:13)).ignoresSafeArea()
    }
    @ViewBuilder var page:some View {
        switch box.page {
        case .home: EmptyView()
        case .dev:
            VStack(spacing:14){
                TaskPanel(model:box.dev)
                DevPanel(model:box.dev)
            }
        case .engine: EnginePanel(model:box.engine)
        case .disks: StoragePanel(disk:box.disk,files:box.files)
        case .net: VitalsPanel(m:box.vitals)
        case .daily: DailyPanel(model:box.daily)
        case .clips: ClipPanel(m:box.clips)
        }
    }
}
private struct Rail:View {
    @ObservedObject var box:Bench
    var body:some View {
        VStack(alignment:.leading,spacing:4){
            HStack(spacing:9){
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:49,height:49)
                VStack(alignment:.leading,spacing:2){
                    Text("MR. LI’S").tracking(2).font(.system(size:11,weight:.heavy,design:.monospaced)).foregroundStyle(Color.brass)
                    Text(tr("Mac 工具箱")).lineLimit(1).minimumScaleFactor(0.70).font(.system(size:17,weight:.bold))
                }
            }.padding(.top,41).padding(.bottom,19)
            ForEach(Array(Station.allCases.enumerated()),id:\.offset){ i, dest in
                if i==0 || i==2 || i==5 {
                    Text(tr(["工作","设备","常用设置"][i==0 ? 0 : (i==2 ? 1:2)])).lineLimit(1).minimumScaleFactor(0.70).tracking(InterfaceLanguage.shared.direction == .rightToLeft ? 0:1.4).font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(Color.brass).padding(.leading,11).padding(.top,i==0 ? 0:22).padding(.bottom,4)
                }
                let chosen=box.page == dest
                Button{
                    box.go(dest)
                } label:{
                    HStack(spacing:7){
                        Image(systemName:dest.symbol).font(.system(size:15,weight:.medium)).frame(width:21)
                        Text(tr(dest.rawValue)).font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.68)
                        Spacer(minLength:1)
                        if chosen {Circle().fill(Color.redTin).frame(width:7,height:7)}
                    }.foregroundStyle(chosen ? Color.petrol:Color.ecru).padding(.horizontal,11).frame(height:43)
                        .background(chosen ? Color.ecru:Color.clear,in:RoundedRectangle(cornerRadius:8))
                        .contentShape(Rectangle())
                }.buttonStyle(PressStyle()).accessibilityAddTraits(chosen ? .isSelected:[])
            }
            Spacer(minLength:1)
            LanguageMenu(compact:true).padding(.horizontal,11).frame(height:32)
            HStack(spacing:7){
                Image(systemName:"paintpalette.fill").foregroundStyle(Color.brass).frame(width:21)
                ThemeButton(box:box,compact:true)
                Spacer()
            }.padding(.horizontal,11).frame(height:40)
            Divider().overlay(Color.brass.opacity(0.3))
            Button{box.lid.showAbout?()}label:{
                HStack {
                    Image(systemName:"info.circle")
                    Text(tr("关于与联系")).lineLimit(1).minimumScaleFactor(0.71)
                    Spacer()
                    Image(systemName:"heart.fill").foregroundStyle(Color(rgb:0xf57145))
                }.padding(.horizontal,11).frame(height:43).contentShape(Rectangle())
            }.buttonStyle(PressStyle())
        }.padding(.horizontal,13).padding(.bottom,11).frame(width:183,height:694)
        .background(Color(rgb:0x061f26))
    }
}
private struct Heading:View {
    @ObservedObject var box:Bench
    @ObservedObject var lid:Controller
    var body:some View {
        HStack(spacing:12){
            Text(tr(box.page.rawValue)).font(.system(size:23,weight:.heavy))
            Spacer()
            if box.page != .home {ThemeButton(box:box,compact:false)}
            if box.page != .home { Divider().frame(height:15) }
            Button {box.go(.home)} label: {
                HStack(spacing:7){
                    Circle().fill(lid.mode == .on ? Color.mint:Color.brass).frame(width:8,height:8)
                    Text(tr(lid.mode == .on ? "合盖工作  "+lid.readout : lid.label)).monospacedDigit()
                }
            }.buttonStyle(PressStyle())
        }.padding(.horizontal,22).frame(height:64)
    }
}
private struct Favorites:View {
    @ObservedObject var box:Bench
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text(tr("常用工具")).font(.system(size:17,weight:.bold))
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:2),spacing:8){
                ForEach(ToolLink.favorites){ item in
                    Button {box.open(item)} label:{
                        HStack(spacing:8){
                            Image(systemName:item.icon).font(.system(size:15)).frame(width:21).foregroundStyle(Color.brass)
                            Text(tr(item.label)).lineLimit(1).minimumScaleFactor(0.66).font(.system(size:14,weight:.semibold))
                            Spacer(minLength:2)
                        }.padding(.horizontal,10).frame(height:36)
                            .background(LinearGradient(colors:[Color(rgb:0x21565a),Color(rgb:0x0e373c)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:7))
                            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Color.brass.opacity(0.36)))
                            .shadow(color:.black.opacity(0.35),radius:1,y:2)
                    }.buttonStyle(PressStyle())
                }
            }
        }.padding(.horizontal,15).frame(height:230).plate()
    }
}
extension View {
    func plate()->some View {
        self.background(LinearGradient(colors:[Color(rgb:0x16484c),Color(rgb:0x0b3038)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(Color.brass.opacity(0.4),lineWidth:0.85))
    }
}
private struct MiniMeters:View {
    @ObservedObject var engine:EngineModel
    @ObservedObject var vitals:Vitals
    let jump:()->Void
    private func meter(_ title:String,_ n:Double?,_ unit:String)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(tr(title)).font(.system(size:11,weight:.semibold)).foregroundStyle(Color.patina)
            Text(n.map{String(Int($0.rounded()))+unit} ?? "—").font(.system(size:18,weight:.heavy,design:.monospaced)).contentTransition(.numericText()).animation(.easeOut(duration:0.25),value:n)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var body:some View {
        VStack(spacing:9){
            HStack {
                Text(tr("电脑状态")).font(.system(size:16,weight:.bold))
                Spacer()
                Button(tr("详情  →"),action:jump).buttonStyle(PressStyle()).foregroundStyle(Color.brass).font(.system(size:12,weight:.semibold))
            }
            HStack {
                meter("CPU",engine.data.cpu,"°")
                meter("GPU",engine.data.gpu,"°")
                meter("整机功耗",engine.data.power.systemWatts," W")
            }
            TrafficGraph(points:vitals.history).frame(height:52)
            HStack {
                Text("↓ "+volumeSize(vitals.rates[0])+"/s").foregroundStyle(Color.mint)
                Spacer()
                Text("↑ "+volumeSize(vitals.rates[1])+"/s").foregroundStyle(Color.brass)
            }.font(.system(size:11,weight:.medium,design:.monospaced))
        }.padding(.horizontal,16).frame(height:194).plate()
    }
}
