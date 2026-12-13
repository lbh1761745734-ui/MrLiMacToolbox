import SwiftUI

struct Finished<Content:View>:View {
    @ObservedObject private var language=InterfaceLanguage.shared
    @ObservedObject private var palette=PaintStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    let content:()->Content
    init(@ViewBuilder content:@escaping ()->Content){self.content=content}
    var body:some View {
        content().id(language.code).environment(\.locale,Locale(identifier:language.code)).environment(\.layoutDirection,language.direction).minimumScaleFactor(0.72).id(palette.choice).transition(.opacity)
            .animation(reduce ? nil:.easeInOut(duration:0.22),value:palette.choice)
    }
}
struct FinishButton:View {
    let choice:Finish
    var compact=false
    let select:()->Void
    @LocalState private var hover=false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        let p=choice.material
        let selected=choice==PaintStore.shared.choice
        Button(action:select){
            ZStack {
                Circle().fill(AngularGradient(colors:[.brass,.ecru,.brass,.petrol,.ecru,.brass],center:.center))
                Circle().fill(Color.black.opacity(0.88)).padding(1)
                Circle().fill(LinearGradient(stops:[
                    .init(color:Color(raw:p.paper),location:0),
                    .init(color:Color(raw:p.foil),location:0.36),
                    .init(color:Color(raw:p.lacquer),location:0.38),
                    .init(color:Color(raw:p.lacquer),location:0.54),
                    .init(color:Color(raw:p.enamel),location:0.55),
                    .init(color:Color(raw:p.ink),location:1)
                ],startPoint:.topLeading,endPoint:.bottomTrailing)).padding(2.5)
                if selected {
                    Circle().fill(Color.black.opacity(0.54)).padding(3)
                    Image(systemName:"checkmark").font(.system(size:12,weight:.black)).foregroundStyle(.white)
                }
            }.frame(width:compact ? 31:34,height:compact ? 31:34)
                .shadow(color:.black.opacity(0.55),radius:1,y:2)
                .scaleEffect(hover && !reduce ? 1.10:1)
                .animation(.spring(duration:0.22),value:hover)
                .frame(maxWidth:.infinity).contentShape(Rectangle())
        }.buttonStyle(PressStyle()).help(tr(choice.rawValue))
            .accessibilityLabel(tr(choice.rawValue)).accessibilityAddTraits(selected ? .isSelected:[])
            .onHover{hover=$0}
    }
}
struct Swatches:View {
    let box:Bench
    var compact=false
    var body:some View {
        HStack(spacing:3) {
            ForEach(Finish.allCases) { colour in
                FinishButton(choice:colour,compact:compact) {
                    guard PaintStore.shared.choice != colour else {return}
                    PaintStore.shared.select(colour)
                    box.lid.play(.select)
                }
            }
        }
    }
}

struct ThemeButton:View {
    let box:Bench
    var compact:Bool
    @LocalState private var picking=false
    var body:some View {
        Button {picking.toggle()} label:{
            HStack(spacing:6){
                if !compact {Image(systemName:"paintpalette.fill").foregroundStyle(Color.brass)}
                Text(tr(compact ? "主题" : "主题 · " + PaintStore.shared.choice.rawValue))
                Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
            }.font(.system(size:13,weight:.semibold)).padding(.vertical,6).contentShape(Rectangle())
        }.buttonStyle(PressStyle()).popover(isPresented:$picking,arrowEdge:compact ? .trailing:.bottom) {
            VStack(alignment:.leading,spacing:6){
                ForEach(Finish.allCases){ item in
                    Button {
                        picking=false
                        PaintStore.shared.select(item)
                        box.lid.play(.select)
                    } label:{
                        HStack(spacing:12) {
                            Circle().fill(LinearGradient(colors:[Color(raw:item.material.foil),Color(raw:item.material.lacquer)],startPoint:.top,endPoint:.bottom)).frame(width:17,height:17)
                            Text(tr(item.rawValue))
                            Spacer()
                            if item==PaintStore.shared.choice {Image(systemName:"checkmark")}
                        }.padding(.horizontal,10).frame(height:30).contentShape(Rectangle())
                    }.buttonStyle(PressStyle())
                }
            }.padding(10).frame(width:166).foregroundStyle(Color.ecru).background(Color(rgb:0x061f26))
        }
    }
}
struct ColourBench:View {
    let box:Bench
    var body:some View {
        VStack(alignment:.leading,spacing:11){
            HStack {
                Text(tr("主题")).font(.system(size:16,weight:.bold))
                Spacer()
                Text(tr(PaintStore.shared.choice.rawValue)).font(.system(size:14,weight:.semibold)).foregroundStyle(Color.brass)
            }
            Swatches(box:box)
            Divider().overlay(Color.brass.opacity(0.28))
            IslandRow(model:box.lid)
        }.padding(.horizontal,15).frame(height:162).plate()
    }
}
struct IslandRow:View {
    @ObservedObject var model:Controller
    var body:some View {
        HStack(spacing:9) {
            MiniLever(title:"灵动岛",on:$model.stripEnabled)
                .help(tr("在屏幕顶部显示计时和提醒"))
            Spacer()
            if model.mode == .off {
                BoxButton("预览","play.fill"){model.previewStrip?()}
            } else if model.mode == .on {Text(model.readout).monospacedDigit()}
        }.frame(height:29)
    }
}
