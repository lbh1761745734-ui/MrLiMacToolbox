import SwiftUI
typealias LocalState<Value> = State<Value>

// All material colours use the same roles, including in the popover and the heads-up display.
enum Finish:String,CaseIterable,Identifiable {
    case classic="经典",blue="远峰蓝",violet="暗紫",titanium="原色钛",sand="沙漠金",orange="星宇橙",wine="勃艮第红"
    var id:String {rawValue}
    var material:MaterialSet {
        switch self {
        case .classic:return .init(0x061f26,0x073942,0x21606a,0xffebc2,0xe6b254,0xd53c1c,0xb5d4ca)
        case .blue:return .init(0x0a192b,0x1d3d5c,0x426889,0xe6f3ff,0x9cc9f6,0x336fba,0xc0d8ee)
        case .violet:return .init(0x180f24,0x392a50,0x694e80,0xf3eaff,0xcfacf9,0x7b4fa6,0xd4c7e0)
        case .titanium:return .init(0x191b1b,0x323535,0x605f5b,0xf3f2ed,0xc3bdb0,0x716659,0xd6d6cf)
        case .sand:return .init(0x271912,0x4d3429,0x855e48,0xffefe0,0xeebd90,0xb36e4a,0xf2d7bf)
        case .orange:return .init(0x23130f,0x4b2418,0x8f4323,0xffeed8,0xff9c51,0xde511a,0xffd2ae)
        case .wine:return .init(0x210d18,0x4e192c,0x883449,0xffe7e3,0xf098a6,0xac2747,0xf4c2c8)
        }
    }
    var title:String {
        switch self {
        case .classic:return "NIGHT SHIFT"
        case .blue:return "SIERRA"
        case .violet:return "AMETHYST"
        case .titanium:return "TITANIUM"
        case .sand:return "DUNE"
        case .orange:return "SOLAR"
        case .wine:return "BURGUNDY"
        }
    }
}
struct MaterialSet {
    let base:Int,ink:Int,enamel:Int,paper:Int,foil:Int,lacquer:Int,muted:Int
    init(_ a:Int,_ b:Int,_ c:Int,_ d:Int,_ e:Int,_ f:Int,_ g:Int){
        base=a;ink=b;enamel=c;paper=d;foil=e;lacquer=f;muted=g
    }
    static func blend(_ a:Int,_ b:Int,_ weight:Double)->Int {
        var result=0
        for shift in [0,8,16] {
            let p=Double((a >> shift) & 255),q=Double((b >> shift) & 255)
            result |= Int((p+(q-p)*weight).rounded()) << shift
        }
        return result
    }
    func surface(_ source:Int)->Int {
        switch source {
        case 0x073942:return ink
        case 0x061f26,0x061f25,0x071c20,0x081f23,0x031e26,0x1c2828,0x041e20:return base
        case 0x062c35,0x08292e,0x0b3038,0x0b343b,0x12363b,0x20312f,0x0e373c:return Self.blend(base,ink,0.6)
        case 0x123b41:return Self.blend(ink,base,0.45)
        case 0x16454a,0x16484c,0x0c4850:return Self.blend(ink,enamel,0.32)
        case 0x21565a,0x21606a:return enamel
        case 0x208568,0x248764,0x25705b:return Self.blend(lacquer,foil,0.25)
        case 0xffebc2,0xffefcc:return paper
        case 0xe6b254:return foil
        case 0xf5d6a0,0xd7ad70,0xe6c18b,0xe9be79,0xf0cf94,0xdab579:return Self.blend(paper,foil,0.65)
        case 0xff873a,0xf77e46:return Self.blend(lacquer,foil,0.82)
        case 0xb5d4ca,0xb8d6cd,0xc3d8ce,0xc5d9ce,0xc8dbd2:return muted
        case 0xd53c1c,0xc62d14:return lacquer
        case 0x7d1809,0x842109,0x8c3219,0x9c351e,0x9c4426:return Self.blend(base,lacquer,0.40)
        case 0x925821,0x73522b,0x754720,0x97744b,0x86501c,0x916128,0xac6720,0xd9a662:return Self.blend(ink,foil,0.47)
        default:return source
        }
    }
}

final class PaintStore:ObservableObject {
    static let shared=PaintStore()
    @Published private(set) var choice:Finish
    private let prefs:UserDefaults?
    init(prefs:UserDefaults? = .standard) {
        #if ARTBOARD
        self.prefs=nil;choice = .classic
        #else
        self.prefs=prefs
        choice=Finish(rawValue:prefs?.string(forKey:"finish") ?? "") ?? .classic
        #endif
    }
    func select(_ value:Finish) {
        guard value != choice else {return}
        choice=value
        prefs?.set(value.rawValue,forKey:"finish")
    }
}
extension Color {
    static var petrol:Color {Color(rgb:0x073942)}
    static var ecru:Color {Color(rgb:0xffebc2)}
    static var redTin:Color {Color(rgb:0xd53c1c)}
    static var brass:Color {Color(rgb:0xe6b254)}
    static var patina:Color {Color(rgb:0xb5d4ca)}
    init(raw:Int) {self.init(.sRGB,red:Double(raw >> 16)/255,green:Double(raw >> 8 & 255)/255,blue:Double(raw & 255)/255)}
    init(rgb:Int) {
        let finish=PaintStore.shared.choice
        self.init(raw:finish == .classic ? rgb:finish.material.surface(rgb))
    }
}
struct PressStyle:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72:1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.963:1)
            .animation(.easeOut(duration:0.13),value:configuration.isPressed)
    }
}

struct BoxCard<Content:View>:View {
    @Environment(\.destination) private var active
    @Environment(\.accessibilityReduceMotion) private var reduce
    @LocalState private var entered=false
    @LocalState private var over=false
    let title:String
    let icon:String
    let content:Content
    init(_ title:String,_ icon:String="gearshape", @ViewBuilder content:()->Content) {
        self.title=title; self.icon=icon; self.content=content()
    }
    var body:some View {
        VStack(alignment:.leading, spacing:12) {
            HStack(spacing:9) {
                Image(systemName:icon).foregroundStyle(Color.brass).font(.system(size:16,weight:.semibold))
                    .symbolEffect(.bounce,options:.nonRepeating,value:entered)
                    .rotationEffect(.degrees(over && !reduce && icon.contains("fanblades") ? 120:0))
                    .scaleEffect(over && !reduce ? 1.12:1)
                    .animation(.spring(duration:0.36),value:over)
                Text(tr(title)).font(.system(size:16,weight:.bold))
                Spacer()

            }
            Divider().overlay(Color.brass.opacity(0.3))
            content
        }.frame(maxWidth:.infinity,alignment:.leading).padding(17)
            .background(LinearGradient(colors:[Color(rgb:0x16454a),Color(rgb:0x0b343b)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(Color.brass.opacity(active==title ? 1:(over ? 0.64:0.35)),lineWidth:active==title ? 1.8:0.8))
            #if ARTBOARD
            .background(GeometryReader{geo in
                Color.clear.onChange(of:geo.frame(in:.global),initial:true){_,value in
                    LinkAudit.positions[title]=value
                }
            })
            #endif
            .onHover{over=$0}
            .onAppear{if !reduce {entered=true}}
            .id(title)
            .foregroundStyle(Color.ecru)
    }
}
struct BoxButton:View {
    let title:String
    let icon:String
    let action:()->Void
    init(_ title:String,_ icon:String="",action:@escaping ()->Void) { self.title=title;self.icon=icon;self.action=action }
    var body:some View {
        Button(action:action) {
            HStack(spacing:5) {
                if !icon.isEmpty { Image(systemName:icon) }
                Text(tr(title))
            }.lineLimit(1)
        }.buttonStyle(TinStyle())
    }
}
struct TinStyle:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold)).foregroundStyle(Color.petrol)
            .padding(.horizontal,11).frame(minHeight:28)
            .background(LinearGradient(colors:[.ecru,Color(rgb:0xe9be79)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:6))
            .shadow(color:.black.opacity(0.32),radius:1,y:2).opacity(!enabled ? 0.52 : configuration.isPressed ? 0.78 : 1)
            .offset(y:configuration.isPressed && !reduce ? 1.6:0)
            .scaleEffect(configuration.isPressed && !reduce ? 0.97:1)
            .animation(.spring(duration:0.20),value:configuration.isPressed)
    }
}
struct BoxNote:View {
    let text:String
    init(_ text:String){ self.text=text }
    var body:some View { Text(tr(text)).font(.system(size:13)).foregroundStyle(Color.patina).fixedSize(horizontal:false,vertical:true) }
}
struct DestinationKey:EnvironmentKey { static var defaultValue:String {""} }
extension EnvironmentValues {
    var destination:String {
        get {self[DestinationKey.self]}
        set {self[DestinationKey.self]=newValue}
    }
}

#if ARTBOARD
enum LinkAudit {static var positions=[String:CGRect]()}
#endif
