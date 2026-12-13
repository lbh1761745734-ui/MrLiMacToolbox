import AppKit
import ImageIO
import QuartzCore

// All positions are in the main window's logical 1012 × 694 canvas, measured
// from its lower left. The movie exporter uses exactly the same poses and draw.
struct OwlPose {
    static let length=1.94
    static let count=60
    let frame:Int
    let bird:CGRect
    let opacity:Double
    let reveal:Double
    let desktop:CGRect
    let shade:Double
    init(_ seconds:Double) {
        func clamp(_ v:Double)->Double {min(1,max(0,v))}
        func ease(_ from:Double,_ to:Double)->Double {
            let a=clamp((seconds-from)/(to-from))
            return a*a*(3-2*a)
        }
        let lift=1-pow(1-clamp(seconds/0.36),3)
        let u=clamp((seconds-0.34)/1.13)
        // Trapezoidal angular velocity. The middle of the spin advances exactly
        // one rendered view per display refresh at 60 Hz, with eased ends.
        let edge=1-1/1.13
        let travel:Double
        if u<edge {travel=u*u/(2*edge)}
        else if u>1-edge {travel=(1-edge)-(1-u)*(1-u)/(2*edge)}
        else {travel=u-edge/2}
        frame=Int((clamp(travel/(1-edge))*Double(Self.count)).rounded())%Self.count
        let settle=ease(1.47,1.76)
        let bounce=sin(ease(0.07,0.4)*Double.pi)
        let glide=sin(u*Double.pi)
        let side=(0.26+0.74*lift)*322+12*bounce+9*glide-105*settle
        let x=506+31*settle
        let y=347-120*(1-lift)+13*bounce+9*glide+166*settle
        bird=CGRect(x:x-side/2,y:y-side/2,width:side,height:side)
        opacity=ease(0,0.115)*(1-ease(1.805,1.933))
        shade=ease(0,0.21)*(1-ease(1.45,1.685))*(1-0.3*glide)
        reveal=ease(1.66,1.85)
        let expand=1-pow(1-clamp((seconds-1.56)/0.30),3)
        let w=1012*(0.48+0.52*expand)
        let h=694*(0.48+0.52*expand)
        // Keep the printed owl hidden precisely behind the turning one, even
        // during the window expansion and when the display scale changes.
        desktop=CGRect(x:x-537*w/1012,y:y-513*h/694,width:w,height:h)
    }
}

final class OwlFilm {
    let face:CGImage
    private let urls:[URL]
    private let cache=NSCache<NSNumber,CGImage>()
    private let load=OperationQueue()
    private static func read(_ url:URL)->CGImage? {
        let options=[kCGImageSourceShouldCacheImmediately:true] as CFDictionary
        guard let source=CGImageSourceCreateWithURL(url as CFURL,nil) else {return nil}
        return CGImageSourceCreateImageAtIndex(source,0,options)
    }
    init?(){
        let found=(0..<OwlPose.count).compactMap {
            Bundle.main.url(forResource:String(format:"%02d",$0),withExtension:"png",subdirectory:"Flight")
        }
        guard found.count==OwlPose.count,let first=Self.read(found[0]) else {return nil}
        urls=found
        face=first
        cache.countLimit=12
        load.maxConcurrentOperationCount=1
        load.qualityOfService = .userInitiated
        advance(0)
    }
    private var queued=0
    private func advance(_ index:Int){
        let end=min(index+9,urls.count-1)
        guard end>queued else {return}
        for i in (queued+1)...end {
            let url=urls[i]
            load.addOperation { [weak self] in
                guard let im=Self.read(url) else {return}
                self?.cache.setObject(im,forKey:NSNumber(value:i))
            }
        }
        queued=end
    }
    func image(_ index:Int)->CGImage {
        advance(index)
        if index==0 {return face}
        let key=NSNumber(value:index)
        if let im=cache.object(forKey:key){return im}
        guard let im=Self.read(urls[index]) else {return face}
        cache.setObject(im,forKey:key)
        return im
    }
    deinit {load.cancelAllOperations()}
}

final class OwlStage:NSView {
    let film:OwlFilm
    let home:CGImage
    var elapsed=0.0
    var skip:(()->Void)?
    init?(window:NSWindow) {
        guard let content=window.contentView,let sequence=OwlFilm() else {return nil}
        content.layoutSubtreeIfNeeded()
        guard let rep=content.bitmapImageRepForCachingDisplay(in:content.bounds) else {return nil}
        content.cacheDisplay(in:content.bounds,to:rep)
        guard let picture=rep.cgImage else {return nil}
        home=picture;film=sequence
        super.init(frame:window.frame)
        wantsLayer=true
        layer?.isOpaque=false
    }
    required init?(coder:NSCoder) {nil}
    override var isOpaque:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent) {skip?()}
    override func draw(_ dirtyRect:NSRect) {
        guard let c=NSGraphicsContext.current?.cgContext else {return}
        c.clear(bounds)
        c.saveGState()
        c.scaleBy(x:bounds.width/1012,y:bounds.height/694)
        paint(c,time:elapsed)
        c.restoreGState()
    }
    func paint(_ c:CGContext,time:Double) {
        let pose=OwlPose(time)
        c.interpolationQuality = .high
        if pose.reveal>0 {
            c.saveGState()
            let r=pose.desktop
            c.setAlpha(pose.reveal)
            c.addPath(CGPath(roundedRect:r,cornerWidth:15,cornerHeight:15,transform:nil))
            c.clip()
            c.draw(home,in:r)
            c.restoreGState()
        }
        if pose.shade>0 {
            c.saveGState()
            c.translateBy(x:pose.bird.midX,y:195)
            c.scaleBy(x:155,y:14)
            let colors=[CGColor(gray:0,alpha:0.36*pose.shade),CGColor(gray:0,alpha:0)] as CFArray
            if let gradient=CGGradient(colorsSpace:nil,colors:colors,locations:[0,1]){
                c.drawRadialGradient(gradient,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
            }
            c.restoreGState()
        }
        if pose.opacity>0 {
            c.saveGState()
            c.setAlpha(pose.opacity)
            c.setShadow(offset:CGSize(width:0,height:-7),blur:13,color:CGColor(gray:0,alpha:0.32))
            c.draw(film.image(pose.frame),in:pose.bird)
            c.restoreGState()
        }
    }
}

// Only this clear, borderless panel is visible during the spin. The fully laid
// out, live window takes its place on the last frame, without changing focus.
final class OwlEntrance:NSObject {
    private var panel:NSPanel?
    private var clock:CADisplayLink?
    private var start=0.0
    private var completion:(()->Void)?
    private var timeout:DispatchWorkItem?
    var playing:Bool {panel != nil}
    #if ARTBOARD
    private(set) var ticks=0
    #endif
    func begin(window:NSWindow,finish:@escaping ()->Void) {
        if playing {return}
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              !NSWorkspace.shared.isVoiceOverEnabled,let screen=window.screen ?? NSScreen.main,
              let view=OwlStage(window:window) else {finish();return}
        let p=NSPanel(contentRect:window.frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        p.isOpaque=false;p.backgroundColor = .clear;p.hasShadow=false;p.isReleasedWhenClosed=false
        p.level = .normal;p.animationBehavior = .none;p.hidesOnDeactivate=false
        p.contentView=view;p.setFrame(window.frame,display:false)
        view.skip={ [weak self] in self?.end() }
        panel=p;completion=finish
        #if ARTBOARD
        p.alphaValue=0;p.ignoresMouseEvents=true
        p.setFrameOrigin(.init(x:-8600,y:-8600))
        p.orderBack(nil)
        #else
        p.orderFront(nil)
        #endif
        start=CACurrentMediaTime()
        let link=screen.displayLink(target:self,selector:#selector(frame(_:)))
        link.preferredFrameRateRange=CAFrameRateRange(minimum:30,maximum:60,preferred:60)
        clock=link
        link.add(to:.main,forMode:.common)
        let fallback=DispatchWorkItem{[weak self] in self?.end()}
        timeout=fallback
        DispatchQueue.main.asyncAfter(deadline:.now()+OwlPose.length+0.18,execute:fallback)
    }
    @objc private func frame(_ link:CADisplayLink){
        guard let view=panel?.contentView as? OwlStage else {end();return}
        let t=CACurrentMediaTime()-start
        if t>=OwlPose.length {end();return}
        #if ARTBOARD
        ticks+=1
        #endif
        view.elapsed=t
        view.needsDisplay=true
    }
    func end(reveal:Bool=true){
        clock?.invalidate();clock=nil
        timeout?.cancel();timeout=nil
        let done=completion
        completion=nil
        if reveal {done?()}
        panel?.orderOut(nil)
        panel?.contentView=nil
        panel=nil
    }
}
