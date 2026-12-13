import Foundation
@main struct RAMCheck {
 static func main() {
    let m=RAMReading.read(),top=RAMReading.top()
    precondition(m.used>0 && m.used<=RAMReading.total && top.count>0 && top.count<=6)
    precondition(top.map{$0.bytes}.sorted(by:>)==top.map{$0.bytes})
    print("OK • RAM, process ordering, pressure",m.label)
 }
}
