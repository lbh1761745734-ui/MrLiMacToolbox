import SwiftUI
import Network
import Darwin

struct LinkTotal {
    var index:UInt16
    var inbound:UInt64
    var outbound:UInt64
}
struct NetSample {
    var stamp:Double
    var counters:[LinkTotal]
    var addresses:[String]
    static func read()->NetSample {
        var list:UnsafeMutablePointer<ifaddrs>?, indices=Set<UInt16>(), addresses=[String]()
        if getifaddrs(&list)==0 {
            defer {freeifaddrs(list)}
            var ptr=list
            while let current=ptr {
                let entry=current.pointee;ptr=entry.ifa_next
                let name=String(cString:entry.ifa_name)
                guard name.hasPrefix("en") || name.hasPrefix("pdp_ip"), entry.ifa_flags & UInt32(IFF_UP) != 0,
                      let sa=entry.ifa_addr else {continue}
                indices.insert(UInt16(truncatingIfNeeded:if_nametoindex(entry.ifa_name)))
                if Int32(sa.pointee.sa_family)==AF_INET {
                    var host=[CChar](repeating:0,count:Int(NI_MAXHOST))
                    if getnameinfo(sa,socklen_t(sa.pointee.sa_len),&host,socklen_t(host.count),nil,0,NI_NUMERICHOST)==0 {
                        addresses.append(name+" · "+String(cString:host))
                    }
                }
            }
        }
        var mib:[Int32]=[CTL_NET,PF_ROUTE,0,0,NET_RT_IFLIST2,0]
        var count=0, totals=[LinkTotal]()
        if sysctl(&mib,6,nil,&count,nil,0)==0 && count>0 {
            var bytes=[UInt8](repeating:0,count:count+1024)
            count=bytes.count
            if sysctl(&mib,6,&bytes,&count,nil,0)==0 {
                bytes.withUnsafeBytes { raw in
                    var pos=0
                    while pos+4<=count {
                        let n=Int(raw.loadUnaligned(fromByteOffset:pos,as:UInt16.self))
                        if n<4 || pos+n>count {break}
                        if raw[pos+3]==RTM_IFINFO2 && n>=MemoryLayout<if_msghdr2>.size {
                            let msg=raw.loadUnaligned(fromByteOffset:pos,as:if_msghdr2.self)
                            if indices.contains(msg.ifm_index) {totals.append(LinkTotal(index:msg.ifm_index,inbound:msg.ifm_data.ifi_ibytes,outbound:msg.ifm_data.ifi_obytes))}
                        }
                        pos+=n
                    }
                }
            }
        }
        return .init(stamp:ProcessInfo.processInfo.systemUptime,counters:totals,addresses:addresses.sorted())
    }
    func rates(_ previous:NetSample?)->[Int64] {
        guard let previous,stamp>previous.stamp,stamp-previous.stamp<12 else {return [0,0]}
        var incoming=0.0,outgoing=0.0
        for c in counters {
            if let last=previous.counters.first(where:{$0.index==c.index}) {
                if c.inbound>=last.inbound { incoming+=Double(c.inbound-last.inbound) }
                if c.outbound>=last.outbound { outgoing+=Double(c.outbound-last.outbound) }
            }
        }
        return [incoming,outgoing].map{Int64(min(1e15,$0/(stamp-previous.stamp)))}
    }
}
struct ReachabilityEdge {
    var last:Bool?
    var count=0
    mutating func update(_ available:Bool)->String? {
        if available {count=0}else{count+=1}
        let next=available || count<3
        if last==nil && !available && count<3 {return nil}
        defer {last=next}
        if next && last==false{return "本机网络连接已恢复"}
        if !next && last==true{return "已连续多次检测到无可用网络，请检查传输任务。"}
        return nil
    }
}
