import Foundation
@main struct DiskCheck {
 static func main() {
    var test=SpaceWatch()
    let main=Volume.mounted()
    precondition(main.contains{$0.local && $0.capacity>0 && $0.available>0})
    func fixture(_ n:Int64)->Volume { Volume(id:"fixture",name:"Test",url:URL(fileURLWithPath:"/Volumes/test"),capacity:100,available:n,local:false) }
    precondition(test.warnings([fixture(20)],limit:40).isEmpty)
    precondition(test.warnings([fixture(19)],limit:40).count==1)
    precondition(test.warnings([fixture(18)],limit:40).isEmpty)
    precondition(test.warnings([fixture(90)],limit:40).isEmpty)
    precondition(test.warnings([fixture(10)],limit:20).count==1)
    precondition(test.warnings([fixture(10)],limit:0).isEmpty)
    print("OK • live capacity for",main.count,"volumes, peripherals",Peripheral.usb().count,"unmounted",Unmounted.detect().count,", warning edges & dedup")
 }
}
