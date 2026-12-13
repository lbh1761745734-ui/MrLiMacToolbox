import SwiftUI
import AVFoundation

enum Cue: String { case wind, rest, select, extend, bell }
final class Chimes {
    private var voices = [Cue:AVAudioPlayer]()
    func play(_ cue:Cue, enabled:Bool) {
        #if !ARTBOARD
        guard enabled else { return }
        if voices[cue] == nil, let url = Bundle.main.url(forResource:cue.rawValue,withExtension:"wav",subdirectory:"Sounds") {
            voices[cue] = try? AVAudioPlayer(contentsOf:url)
        }
        if cue != .select { silence() }
        if let voice = voices[cue] {
            voice.currentTime = 0
            voice.play()
        }
        #endif
    }
    func silence() { for player in voices.values { player.stop() } }
}

// Independent clock. Only the owl invalidates while the movement is turning.
final class Escapement: ObservableObject {
    @Published var t: Double = 0
    var running = false
    var preview = false
    var returning = false
    var visible = false { didSet { if visible != oldValue { schedule() } } }
    private var origin = 0.0
    private var timer:Timer?
    func wind(powered:Bool, sample:Bool = false) {
        origin = ProcessInfo.processInfo.systemUptime
        running = powered
        preview = sample
        returning = !powered && !sample
        t = 0
        schedule()
    }
    func schedule() {
        timer?.invalidate()
        timer = nil
        #if !ARTBOARD
        guard visible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let age = ProcessInfo.processInfo.systemUptime-origin
        let stop = returning ? 0.7 : 2.5
        t = age
        if age >= stop && !running { return }
        let fast = age < stop
        let pulse = Timer(timeInterval:fast ? 1.0/60 : 1.0/12,repeats:true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let elapsed = ProcessInfo.processInfo.systemUptime-self.origin
            self.t = elapsed
            if fast && elapsed >= stop { self.schedule() }
        }
        timer = pulse
        RunLoop.main.add(pulse,forMode:.common)
        #endif
    }
    deinit { timer?.invalidate() }
}

private struct BodyMask: Shape {
    func path(in r:CGRect) -> Path {
        var p=Path(r)
        p.addRect(CGRect(x:0,y:380,width:250,height:397).applying(.init(scaleX:r.width/1254,y:r.height/1254)))
        return p
    }
}
struct WatchOwl: View {
    @ObservedObject var drive: Escapement
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let owl=NSImage(contentsOf:Bundle.main.url(forResource:"Owl",withExtension:"png")!)!
    static let keys = (0..<48).map { i in
        NSImage(contentsOf:Bundle.main.url(forResource:String(format:"%02d",i),withExtension:"png",subdirectory:"Key")!)!
    }
    static func ease(_ k:Double) -> Double { (1-cos(.pi*min(1,max(0,k))))/2 }
    var body: some View {
        let t = reduceMotion ? 40 : drive.t
        let powered = drive.running
        let sample = drive.preview && t < 2.5
        let home = drive.returning
        let turn = home ? -Self.ease(t/0.52) : 4*Self.ease((t-0.055)/1.32)
        let key = (Int((turn*48).rounded())+48)%48
        let light = home ? 1-Self.ease(t/0.47) : (powered || sample ? Self.ease((t-0.09)/0.38)*(powered ? 1 : 1-Self.ease((t-2)/0.5)) : 0)
        let angle = turn * .pi * 0.5 + (powered ? max(0,t-1.375)*0.46 : 0)
        let spin = turn * .pi/2 + t*0.19
        let k: CGFloat = 202/1254
        ZStack(alignment:.topLeading) {
            if light>0 {
                Canvas { context,_ in
                    let center = CGPoint(x:109,y:102)
                    for j in 0..<48 {
                        let a = Double(j)*Double.pi/24
                        let r = j%4 == 0 ? 79.0 : 83.0
                        var tick = Path()
                        tick.move(to:CGPoint(x:center.x+cos(a)*r,y:center.y+sin(a)*r))
                        tick.addLine(to:CGPoint(x:center.x+cos(a)*85,y:center.y+sin(a)*85))
                        context.stroke(tick,with:.color(Color.ecru.opacity(light*0.87)),lineWidth:j%4 == 0 ? 1.6 : 0.7)
                    }
                    for i in 0...1 {
                        let a = spin+Double(i)*Double.pi
                        let x = center.x+94*cos(a), y = center.y+94*sin(a)
                        var trail = Path()
                        trail.addArc(center:center,radius:94,startAngle:.radians(a-0.69),endAngle:.radians(a),clockwise:false)
                        context.stroke(trail,with:.color(Color.redTin.opacity(light)),lineWidth:1.8)
                        var spark = Path()
                        for m in 0...8 {
                            let r = m%2 == 0 ? 7.0 : 2
                            let b = Double(m)*Double.pi/4
                            let p = CGPoint(x:x+cos(b)*r,y:y+sin(b)*r)
                            if m == 0 { spark.move(to:p) } else { spark.addLine(to:p) }
                        }
                        context.fill(spark,with:.color(Color.petrol.opacity(light)))
                    }
                }
            }
            Image(nsImage:Self.owl).resizable().interpolation(.high)
                .clipShape(BodyMask(),style:FillStyle(eoFill:true))
                .shadow(color:.black.opacity(0.28),radius:4,x:2,y:6)
            Image(nsImage:Self.keys[key]).resizable().interpolation(.high)
                .frame(width:304*k,height:416*k).offset(x:12*k,y:370*k)
                .shadow(color:.black.opacity(0.28),radius:2,y:3)
            Canvas { context,_ in
                context.scaleBy(x:k,y:k)
                if powered || sample || (home && t<0.7) {
                    var mechanism = context
                    movement(&mechanism, angle:angle,flash:home ? -2 : (t-1.12)*3)
                }
                guard light>0 else { return }
                context.blendMode = .plusLighter
                for (x,y,r) in [(611.0,357.0,76.0),(883,353,68)] {
                    let point=CGPoint(x:x,y:y)
                    let strength = light*(0.76+0.16*cos(4*t)+0.08*cos(7*t))
                    let glow = Gradient(stops:[
                        .init(color:.clear,location:0.26),
                        .init(color:Color(rgb:0xff9e12).opacity(strength*0.92),location:0.44),
                        .init(color:Color(rgb:0xff7e00).opacity(strength*0.43),location:0.58),
                        .init(color:.clear,location:1)])
                    context.fill(Path(ellipseIn:CGRect(x:x-r*1.75,y:y-r*1.75,width:r*3.5,height:r*3.5)),with:.radialGradient(glow,center:point,startRadius:0,endRadius:1.75*r))
                    var arc=Path()
                    arc.addArc(center:point,radius:r*0.73,startAngle:.radians(angle),endAngle:.radians(angle+1.4),clockwise:false)
                    context.stroke(arc,with:.color(.ecru.opacity(strength*0.86)),style:.init(lineWidth:8,lineCap:.round))
                }
                let shine = light * (0.55+0.45*cos(t*3.8))
                let pos=CGPoint(x:730,y:161)
                context.fill(Path(ellipseIn:CGRect(x:640,y:71,width:180,height:180)),with:.radialGradient(.init(colors:[.brass.opacity(shine),.clear]),center:pos,startRadius:5,endRadius:90))
            }.allowsHitTesting(false)
        }.frame(width:202,height:202)
    }
    private func movement(_ c:inout GraphicsContext, angle:Double,flash:Double) {
        let glass=Path(ellipseIn:CGRect(x:665,y:581,width:218,height:234))
        c.clip(to:glass)
        c.fill(glass,with:.linearGradient(.init(colors:[Color(rgb:0x090f12),Color(rgb:0x462413)]),startPoint:.init(x:774,y:580),endPoint:.init(x:774,y:810)))
        // Pitch radii share a module. Meshing wheels rotate at reciprocal tooth counts.
        Self.wheel(c,center:.init(x:731,y:656),teeth:18,angle:angle)
        Self.wheel(c,center:.init(x:839,y:713),teeth:10,angle:1.03-angle*1.8)
        Self.wheel(c,center:.init(x:755,y:789),teeth:16,angle:0.26+angle*1.125)
        c.fill(glass,with:.radialGradient(.init(colors:[.clear,.black.opacity(0.48)]),center:.init(x:775,y:702),startRadius:74,endRadius:120))
        if (0...1).contains(flash) {
            let x=565+410*flash
            c.fill(glass,with:.linearGradient(.init(colors:[.clear,.white.opacity(0.58),.clear]),startPoint:.init(x:x,y:662),endPoint:.init(x:x+83,y:696)))
        }
    }
    static func wheel(_ parent:GraphicsContext, center:CGPoint, teeth:Int,angle:Double) {
        var c=parent
        c.translateBy(x:center.x,y:center.y)
        let r=Double(teeth)*4.36
        func circle(_ radius:Double) -> Path {Path(ellipseIn:.init(x:-radius,y:-radius,width:2*radius,height:2*radius))}
        var teethPath=Path()
        for j in 0..<(teeth*4) {
            let theta=angle+Double(j)*Double.pi/Double(teeth*2)
            let radius=r+([1,2].contains(j%4) ? 6.0 : -7.0)
            let p=CGPoint(x:cos(theta)*radius,y:sin(theta)*radius)
            if j == 0 { teethPath.move(to:p) } else { teethPath.addLine(to:p) }
        }
        teethPath.closeSubpath()
        teethPath.addPath(circle(r*0.69))
        var spokes=Path()
        for j in 0..<5 {
            let a=angle+Double(j)*2*Double.pi/5
            spokes.move(to:.zero)
            spokes.addLine(to:.init(x:r*0.73*cos(a),y:r*0.73*sin(a)))
        }
        let metal=GraphicsContext.Shading.linearGradient(.init(colors:[.ecru,.brass,Color(rgb:0x95551c),.ecru,Color(rgb:0xc37a27)]),startPoint:.init(x:-r,y:-r),endPoint:.init(x:r,y:r))
        c.translateBy(x:2,y:6)
        c.fill(teethPath,with:.color(Color(rgb:0x703810)),style:.init(eoFill:true))
        c.translateBy(x:-2,y:-6)
        c.stroke(spokes,with:metal,lineWidth:11)
        c.fill(teethPath,with:metal,style:.init(eoFill:true))
        c.stroke(circle(r*0.72),with:.color(.ecru.opacity(0.83)),lineWidth:2.5)
        c.fill(circle(19),with:metal)
        c.fill(circle(10),with:.color(Color(rgb:0x553016)))
        c.fill(circle(6),with:.color(.brass))
    }
}
