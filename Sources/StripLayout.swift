import Foundation

struct StripLayout {
    let screen:NSRect
    let visible:NSRect
    let safeTop:CGFloat
    let gap:CGFloat
    let center:CGFloat
    var attached: Bool { gap > 0 && safeTop > 0 }
    func frame(expanded:Bool) -> NSRect {
        let width:CGFloat = expanded ? 334 : (attached ? min(302,max(220,gap)) : 220)
        let height:CGFloat = expanded ? 111 : 34
        let top = attached ? screen.maxY - safeTop : visible.maxY - 7
        return NSRect(x:round(center-width/2),y:floor(top-height),width:width,height:height)
    }
}

