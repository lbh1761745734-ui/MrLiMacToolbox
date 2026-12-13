import Foundation
import IOKit

struct EngineDisplay: Identifiable {
    let id:UInt64
    var title:String
    var light:Int?
    var volume:Int?
    var input:Int?
    var available:Bool {light != nil || volume != nil || input != nil}
}
enum EngineDDC {
    enum Feature:UInt8 {case light=0x10,volume=0x62,input=0x60}
    static let inputs = [15:"DP 1",16:"DP 2",17:"HDMI 1",18:"HDMI 2"]
    private typealias Link = @convention(c)(CFAllocator?,io_service_t)->Unmanaged<CFTypeRef>?
    private typealias Bus = @convention(c)(CFTypeRef,UInt32,UInt32,UnsafeMutableRawPointer,UInt32)->Int32
    private static let kit=dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY|RTLD_LOCAL)
    private static let create=kit.flatMap {dlsym($0,"IOAVServiceCreateWithService")}.map {unsafeBitCast($0,to:Link.self)}
    private static let send=kit.flatMap {dlsym($0,"IOAVServiceWriteI2C")}.map {unsafeBitCast($0,to:Bus.self)}
    private static let receive=kit.flatMap {dlsym($0,"IOAVServiceReadI2C")}.map {unsafeBitCast($0,to:Bus.self)}
    private static func walk(_ body:(UInt64,CFTypeRef)->Void) {
        guard let create,send != nil,receive != nil else {return}
        var iter:io_iterator_t=0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("DCPAVServiceProxy"),&iter) == KERN_SUCCESS else {return}
        defer {IOObjectRelease(iter)}
        while true {
            let node=IOIteratorNext(iter)
            if node == 0 {break}
            defer {IOObjectRelease(node)}
            var uid:UInt64=0
            guard IORegistryEntryCreateCFProperty(node,"Location" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? String == "External",
                  IORegistryEntryGetRegistryEntryID(node,&uid) == KERN_SUCCESS,
                  let device=create(kCFAllocatorDefault,node)?.takeRetainedValue() else {continue}
            body(uid,device)
        }
    }
    static func frame(_ feature:Feature,_ raw:Int?) -> [UInt8]? {
        let bytes:[UInt8]
        if let raw {
            guard (0...65535).contains(raw),feature != .input || inputs[raw] != nil else {return nil}
            bytes=[0x84,0x03,feature.rawValue,UInt8(raw>>8),UInt8(raw&255)]
        } else { bytes=[0x82,0x01,feature.rawValue] }
        return bytes+[bytes.reduce(0x6e^0x51,^)]
    }
    static func unpack(_ packet:[UInt8],_ feature:Feature) -> (current:Int,maximum:Int)? {
        guard packet.count==11,packet.reduce(0x50,^)==0,
              Array(packet[0...4])==[0x6e,0x88,0x02,0,feature.rawValue] else {return nil}
        let maxValue=Int(packet[6])*256+Int(packet[7])
        let current=Int(packet[8])*256+Int(packet[9])
        guard feature == .input || (maxValue>0 && current<=maxValue) else {return nil}
        return (current,maxValue)
    }
    private static func transmit(_ endpoint:CFTypeRef,_ feature:Feature,_ value:Int?) -> Bool {
        guard let send,var data=frame(feature,value) else {return false}
        return data.withUnsafeMutableBytes {buf in
            send(endpoint,0x37,0x51,buf.baseAddress!,UInt32(buf.count))==0
        }
    }
    private static func read(_ endpoint:CFTypeRef,_ feature:Feature) -> (current:Int,maximum:Int)? {
        guard let receive else {return nil}
        for offset:UInt32 in [0x51,0x00] {
            guard transmit(endpoint,feature,nil) else {continue}
            Thread.sleep(forTimeInterval:0.06)
            var packet=[UInt8](repeating:0,count:11)
            let ok=packet.withUnsafeMutableBytes {buf in
                receive(endpoint,0x37,offset,buf.baseAddress!,UInt32(buf.count))==0
            }
            Thread.sleep(forTimeInterval:0.05)
            if ok,let result=unpack(packet,feature) {return result}
        }
        return nil
    }
    static func percent(_ n:Int,_ full:Int) -> Int {
        Int((100.0*Double(n)/Double(max(1,full))).rounded())
    }
    static func scan() -> [EngineDisplay] {
        var result=[EngineDisplay]()
        walk { id,endpoint in
            let light=read(endpoint,.light).map{percent($0.current,$0.maximum)}
            let sound=read(endpoint,.volume).map{percent($0.current,$0.maximum)}
            let input=read(endpoint,.input)?.current
            result.append(EngineDisplay(id:id,title:"外屏 "+String(result.count+1)+" · "+String(id,radix:16).suffix(4).uppercased(),light:light,volume:sound,input:input))
        }
        return result
    }
    static func set(_ id:UInt64,feature:Feature,value:Int) -> String {
        var feedback="显示器状态已改变，请重新检测。"
        walk { current,endpoint in
            guard id==current,let start=read(endpoint,feature) else {return}
            let raw:Int
            if feature == .input {
                guard inputs[value] != nil else {return}
                raw=value
            } else {
                guard (0...100).contains(value) else {return}
                raw=Int((Double(start.maximum)*Double(value)/100).rounded())
            }
            guard transmit(endpoint,feature,raw) else {feedback="显示器未接受指令。";return}
            Thread.sleep(forTimeInterval:0.3)
            if let readback=read(endpoint,feature),readback.current==raw {
                feedback="已通过显示器回读确认。"
            } else {feedback=feature == .input ? "切换指令已发出，若画面消失可用显示器按键切回。" : "显示器未确认，请查看屏幕实际状态。"}
        }
        return feedback
    }
}
