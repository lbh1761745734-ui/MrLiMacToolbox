import SwiftUI
extension Bench {
    func open(_ tool:ToolLink) {go(tool.page,tool.title)}
    func go(_ station:Station,_ title:String=""){
        page=station;destination=title;route=UUID()
    }
}
struct LocalTabs:View {
    @ObservedObject var box:Bench
    var body:some View {
        HStack(spacing:8){
            ForEach(ToolLink.directory(box.page)){ link in
                Button {box.open(link)}label:{
                    Text(tr(link.title)).font(.system(size:13,weight:.semibold)).lineLimit(1).padding(.horizontal,12).frame(height:28)
                        .background(box.destination == link.title ? Color.ecru:Color.white.opacity(0.09),in:Capsule())
                        .foregroundStyle(box.destination == link.title ? Color.petrol:Color.ecru)
                        .animation(.easeOut(duration:0.2),value:box.destination)
                }.buttonStyle(PressStyle())
            }
            Spacer(minLength:0)
        }.frame(width:788).padding(.bottom,12)
    }
}
