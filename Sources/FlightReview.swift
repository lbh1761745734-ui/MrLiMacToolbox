#if ARTBOARD
import AppKit
extension Delegate {
    func previewFlight(_ folder:URL) {
        guard let stage=OwlStage(window:window) else {fatalError("Missing launch film")}
        let count=Int(ceil(OwlPose.length*60.0))
        let scale=1.5
        let width=1728,height=1200
        print("FLIGHT",stage.home.width,stage.home.height)
        var poses=Set<Int>()
        for i in 0...count {
            autoreleasepool {
                let time=Double(i)/60
                poses.insert(OwlPose(time).frame)
                let space=CGColorSpace(name:CGColorSpace.sRGB)!
                let c=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                // A neutral backdrop stands in for the desktop only in the exported example.
                let bg=[CGColor(red:0.20,green:0.37,blue:0.39,alpha:1),CGColor(red:0.055,green:0.14,blue:0.19,alpha:1),CGColor(red:0.017,green:0.047,blue:0.079,alpha:1)] as CFArray
                let gradient=CGGradient(colorsSpace:space,colors:bg,locations:[0,0.66,1])!
                c.drawRadialGradient(gradient,startCenter:.init(x:780,y:790),startRadius:0,endCenter:.init(x:780,y:790),endRadius:1100,options:[.drawsAfterEndLocation])
                c.translateBy(x:105,y:79)
                c.scaleBy(x:scale,y:scale)
                stage.paint(c,time:time)
                let rep=NSBitmapImageRep(cgImage:c.makeImage()!)
                try! rep.representation(using:.jpeg,properties:[.compressionFactor:0.95])!.write(to:folder.appendingPathComponent(String(format:"frame-%03d.jpg",i)))
            }
        }
        print("Live opening poses",poses.count)
        precondition(poses.count==60)
        box.shutdown()
        exit(0)
    }
}
#endif
