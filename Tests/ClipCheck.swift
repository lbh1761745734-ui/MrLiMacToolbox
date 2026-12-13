import AppKit
@main struct ClipCheck {
 static func main(){
    let p=NSPasteboard.withUniqueName()
    defer {p.releaseGlobally()}
    let m=ClipShelf()
    for i in 0..<36 {
        p.clearContents()
        p.setString("test "+String(i),forType:.string)
        m.insert(Cutout.read(p)!)
    }
    m.insert(Cutout.read(p)!)
    precondition(m.entries.count==30 && m.entries.first?.text=="test 35")
    p.setString("1",forType:.init("org.nspasteboard.ConcealedType"))
    precondition(Cutout.read(p)==nil)
    p.clearContents()
    p.setData(try! Data(contentsOf:URL(fileURLWithPath:"Assets/Key/00.png")),forType:.png)
    precondition(Cutout.read(p)?.image != nil)
    print("OK • private test board, duplicate, cap, exclusion, image")
    precondition(ClipShelf.codes(NSColor(srgbRed:1,green:0.5,blue:0,alpha:1))?.0=="#FF8000")
    print("OK • sRGB and HEX conversion")
 }
}
