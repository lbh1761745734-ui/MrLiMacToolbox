import Foundation
@main struct EngineBatteryTest {
 static func main(){
 precondition(EngineBattery.batteryPower(mV:12000,mA:-1300) == -15.6)
 precondition(EngineBattery.batteryPower(mV:12000,mA:1200) == 14.4)
 let result=EngineBattery.read(health:EngineBattery.capacityHealth()); print(result)
 }
}
