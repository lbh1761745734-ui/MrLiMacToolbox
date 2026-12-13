import Foundation
import IOKit

/// Apple Silicon SMC transport. Use the checked byte layout directly so Swift ABI padding
/// and optimization cannot alter the wire structure. Only read calls are compiled into the UI.
final class EngineSMC {
    let handle:io_connect_t
    private var sizes = [String:(Int,String)]()
    init?() {
        let device = IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("AppleSMC"))
        guard device != 0 else {return nil}
        defer {IOObjectRelease(device)}
        var c:io_connect_t=0
        guard IOServiceOpen(device,mach_task_self_,0,&c) == KERN_SUCCESS else {return nil}
        handle=c
    }
    deinit { IOServiceClose(handle) }
    private func transact(_ name:String, op:UInt8, size:Int=0, bytes:[UInt8]=[]) -> [UInt8]? {
        guard name.utf8.count==4, (0...32).contains(size), bytes.count<=32 else {return nil}
        var buffer = [UInt8](repeating:0,count:80), reply=buffer, length=buffer.count
        buffer.replaceSubrange(0..<4,with:name.utf8.reversed())
        buffer[28]=UInt8(size)
        buffer[42]=op
        buffer.replaceSubrange(48..<(48+bytes.count),with:bytes)
        let rc = IOConnectCallStructMethod(handle,2,&buffer,80,&reply,&length)
        guard rc == KERN_SUCCESS, length == 80, reply[40] == 0 else {return nil}
        return reply
    }
    private func description(_ name:String) -> (Int,String)? {
        if let old=sizes[name] {return old}
        guard let info=transact(name,op:9), (1...32).contains(info[28]) else { return nil }
        let desc=(Int(info[28]),String(decoding:info[32..<36].reversed().filter{$0 != 0 && $0 != 32},as:UTF8.self))
        sizes[name]=desc
        return desc
    }
    func number(_ key:String) -> Double? {
        guard let (count,type)=description(key), let result=transact(key,op:5,size:count) else { return nil }
        let raw=result[48..<(48+count)]
        switch (type,count) {
        case ("flt",4):
            let n = raw.withUnsafeBytes { Double($0.loadUnaligned(as:Float.self)) }
            return n.isFinite ? n:nil
        case ("ui8",1),("ui16",2):return Double(raw.reduce(0){ $0*256+Int($1) })
        case ("fpe2",2):return Double(raw.reduce(0){ $0*256+Int($1) })/4
        case ("sp78",2):return Double(Int8(bitPattern:result[48]))+Double(result[49])/256
        default:return nil
        }
    }
    static let chip:String = {
        var b=[CChar](repeating:0,count:128),size=128
        if sysctlbyname("machdep.cpu.brand_string",&b,&size,nil,0) == 0 {return String(cString:b)}
        return ""
    }()
    var cpuKeys:[String] {
        if Self.chip.contains("M1") {return ["Tp01","Tp05","Tp09","Tp0D","Tp0H","Tp0L","Tp0P","Tp0T","Tp0X","Tp0b"]}
        if Self.chip.contains("M2") {return ["Tp01","Tp05","Tp09","Tp0D","Tp0X","Tp0b","Tp0f","Tp0j","Tp1h","Tp1t","Tp1p"]}
        if Self.chip.contains("M3") {return ["Tp04","Tp05","Tp06","Tp0C","Tp0D","Tp0E","Tp0K","Tp0L","Tp0M","Tp0a","Tp0b","Tp0c","Te04","Te05"]}
        return ["TCMb"]
    }
    var gpuKeys:[String] {
        if Self.chip.contains("M1") || Self.chip.contains("M2") {return ["Tg05","Tg0D","Tg0L","Tg0T"]}
        if Self.chip.contains("M3") {return ["Tg04","Tg05","Tg0C","Tg0D","Tg0K","Tg0L"]}
        return []
    }
    func hottest(_ names:[String]) -> Double? {
        names.compactMap{number($0)}.filter{(2...125).contains($0)}.max()
    }
    var fans:[EngineFan] {
        guard let count=number("FNum"), (1...4).contains(count) else {return []}
        return (0..<Int(count)).compactMap { n in
            let prefix="F\(n)"
            guard let rpm = number(prefix+"Ac"), (0...18000).contains(rpm) else {return nil}
            return EngineFan(id:n,rpm:Int(rpm),min:Int(min(18000,max(0,number(prefix+"Mn") ?? 0))),
                             max:Int(min(18000,max(0,number(prefix+"Mx") ?? 0))),mode:number(prefix+"Md"))
        }
    }
}
struct EngineFan:Identifiable,Equatable {
    var id:Int, rpm:Int, min:Int, max:Int
    var mode:Double?
}

#if ENGINE_FAN_HELPER
// Compiled only for the short-lived, separately built tool. No general key writer.
extension EngineSMC {
    func mode(_ id:Int, manual:Bool) -> Bool {
        guard (0...1).contains(id) else {return false}
        let key="F\(id)Md"
        guard let info=description(key),info.0==1,info.1=="ui8" else {return false}
        let bit:UInt8=manual ? 1:0
        guard transact(key,op:6,size:1,bytes:[bit]) != nil else {return false}
        return EngineCoolingSafety.settled {number(key)==Double(bit)}
    }
    func speed(_ fan:EngineFan,_ rpm:Int)->Bool {
        guard EngineCoolingRecipe.fanOK(fan), (fan.min...fan.max).contains(rpm) else {return false}
        let key="F\(fan.id)Tg"
        guard let info=description(key),info.0==4,info.1=="flt",number("F\(fan.id)Md")==1 else {return false}
        let bytes=withUnsafeBytes(of:Float(rpm)){Array($0)}
        guard transact(key,op:6,size:4,bytes:bytes) != nil else {return false}
        return EngineCoolingSafety.settled {
            guard let readback=number(key),number("F\(fan.id)Md")==1 else {return false}
            return abs(readback-Double(rpm))<=3
        }
    }
}
#endif
