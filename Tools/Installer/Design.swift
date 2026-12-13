import AppKit
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory:true)
let owl = NSImage(contentsOfFile:"Assets/Owl.png")!
let w:CGFloat=670, h:CGFloat=500
func ink(_ val:Int, _ a: CGFloat=1) -> NSColor {
    NSColor(srgbRed: CGFloat((val>>16)&255)/255, green: CGFloat((val>>8)&255)/255, blue: CGFloat(val&255)/255, alpha:a)
}
func box(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat)->NSRect {
    NSRect(x:x,y:h-y-height,width:width,height:height)
}
func gradient(_ rect:NSRect, _ colors:[Int], _ angle:CGFloat = -90) {
    NSGradient(colors:colors.map{ink($0)})!.draw(in:rect,angle:angle)
}
func label(_ str:String, _ x:CGFloat, _ y:CGFloat, _ size:CGFloat, _ weight:NSFont.Weight, _ color:Int, center:Bool = false) {
    let s=NSAttributedString(string:str, attributes:[.foregroundColor:ink(color),.font:NSFont.systemFont(ofSize:size,weight:weight)])
    s.draw(at:NSPoint(x:x-(center ? s.size().width/2 : 0),y:h-y-s.size().height))
}
func pt(_ x:CGFloat,_ y:CGFloat)-> NSPoint {NSPoint(x:x,y:h-y)}
func line(_ points:[NSPoint],_ color:NSColor,_ thick:CGFloat=1) {
    let path=NSBezierPath(); path.move(to:points.first!)
    for p in points.dropFirst() {path.line(to:p)}
    path.lineJoinStyle = .round; path.lineCapStyle = .round
    path.lineWidth=thick; color.setStroke(); path.stroke()
}
func ring(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:NSColor,_ width:CGFloat=1) {
    let p=NSBezierPath(ovalIn:box(x-r,y-r,r*2,r*2))
    color.setStroke(); p.lineWidth=width; p.stroke()
}
func dial(_ x:CGFloat,_ y:CGFloat, _ r:CGFloat) {
    let gold=ink(0xFFC477,0.22)
    for size in [r,r-5,r-19,r-23,r*0.4,r*0.27] {ring(x,y,size,gold,1)}
    for i in 0..<72 {
        let a = CGFloat(i)*CGFloat.pi/36
        func pos(_ n:CGFloat)->NSPoint { pt(x+n*cos(a),y+n*sin(a)) }
        line([pos(r-6),pos(r-(i%3==0 ? 16 : 11))],gold,i%3==0 ? 2 : 1)
        if i%9==0 { line([pos(r*0.4),pos(r-23)],gold,6) }
    }
}
for scale in 1...2 {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(w)*scale,pixelsHigh:Int(h)*scale,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    rep.size=NSSize(width:w,height:h)
    NSGraphicsContext.saveGraphicsState()
    let ctx=NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current=ctx; ctx.imageInterpolation = .high
    gradient(box(0,0,w,h),[0xFFFAEF,0xF5E6CF])
    gradient(box(0,0,w,132),[0x14484A,0x0C3539,0x08262C],-10)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect:box(0,0,w,132)).addClip()
    dial(631,22,81)
    dial(546,116,43)
    NSGraphicsContext.restoreGraphicsState()
    gradient(box(0,130,w,5),[0x99622D,0xF7D596,0xBC773C,0xFFDA93,0xBD7534],0)
    owl.draw(in:box(30,9,115,115),from:.zero,operation:.sourceOver,fraction:1)
    label("李先生Mac工具箱",154,14,23,.bold,0xFFE1AB)
    label("Mr. Li’s Mac Toolbox",354,19,16,.semibold,0xFFE1AB)
    label("把工具箱拖到「应用程序」文件夹",154,58,16,.semibold,0xFFFAEF)
    label("Drag the app to the Applications folder.",154,84,15,.medium,0xFFFAEF)
    let cy:CGFloat=215
    for i in 0..<21 {
        let x=CGFloat(265+i*7)
        line([pt(x,cy+37),pt(x,cy+(i%5==0 ? 30 : 34))],ink(0xA56A34,0.48))
    }
    line([pt(279,cy+2),pt(390,cy+2),pt(370,cy-17)],ink(0xC19155),7)
    line([pt(390,cy+2),pt(370,cy+21)],ink(0xC19155),7)
    line([pt(279,cy),pt(390,cy),pt(370,cy-19)],ink(0x125255),7)
    line([pt(390,cy),pt(370,cy+19)],ink(0x125255),7)
    label("Apple Silicon   ·   macOS 14+",335,297,12,.medium,0x73512B,center:true)
    line([pt(30,326),pt(640,326)],ink(0xB58C57,0.72))
    line([pt(30,327),pt(640,327)],ink(0xFFFFFE,0.92))
    for x:CGFloat in [32,638] {
        ring(x,406,5,ink(0x926231),1)
        line([pt(x-2.2,408.2),pt(x+2.2,403.8)],ink(0x926231),1.5)
    }
    label("多语言安装说明",159,383,17,.bold,0x164346,center:true)
    label("双击中间的文件选择语言",159,413,13,.medium,0x665037,center:true)
    label("Installation guide",509,383,17,.bold,0x164346,center:true)
    label("Open Language to get started",509,412,12,.medium,0x665037,center:true)
    ctx.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent(scale==1 ? "panel.png" : "panel@2x.png"))
}
