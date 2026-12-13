import Foundation
@main struct TrafficCheck {
 static func main(){
    let live=NetSample.read()
    func sample(_ t:Double,_ i:UInt64)->NetSample {.init(stamp:t,counters:[.init(index:9,inbound:i,outbound:2*i)],addresses:[])}
    precondition(sample(2,201).rates(sample(0,1))==[100,200])
    precondition(sample(4,50).rates(sample(2,900))==[0,0])
    precondition(sample(90,900).rates(sample(2,0))==[0,0])
    var edge=ReachabilityEdge()
    precondition(edge.update(true)==nil && edge.update(false)==nil && edge.update(false)==nil)
    precondition(edge.update(false) != nil && edge.update(false)==nil && edge.update(true) != nil)
    print("OK • network counters",live.counters.count,"IPv4",live.addresses.count,"drop, debounce, recover, reset")
 }
}
