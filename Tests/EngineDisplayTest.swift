import Foundation
@main struct DisplayTest {
 static func main() {
    precondition(EngineDDC.frame(.light,nil)==[0x82,1,0x10,0xac])
    precondition(EngineDDC.frame(.input,256)==nil)
    precondition(EngineDDC.frame(.input,17) == [0x84,3,0x60,0,17,0xc9])
    var packet:[UInt8]=[0x6e,0x88,2,0,0x10,0,0,100,0,30]
    packet.append(packet.reduce(0x50,^))
    precondition(EngineDDC.unpack(packet,.light)?.current==30)
    precondition(EngineDDC.unpack(packet,.volume)==nil)
    packet[8]=4
    precondition(EngineDDC.unpack(packet,.light)==nil)
    print("DDC frame, checksum, register & input validation OK")
 }
}
