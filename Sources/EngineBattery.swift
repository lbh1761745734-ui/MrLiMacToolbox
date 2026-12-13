import Foundation
import IOKit
import IOKit.ps

struct EngineBattery {
    var cycles:Int?, health:String?, capacity:Int?, design:Int?, charge:Int?
    var systemWatts:Double?, batteryWatts:Double?, adapterRating:Int?
    var estimate:String?
    var standby: Bool = false
    static func read(health:String? = nil) -> EngineBattery {
        var data=EngineBattery(health:health)
        let battery=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("AppleSmartBattery"))
        guard battery != 0 else {return data}
        defer {IOObjectRelease(battery)}
        func get(_ key:String) -> Any? {
            IORegistryEntryCreateCFProperty(battery,key as CFString,kCFAllocatorDefault,0)?.takeRetainedValue()
        }
        let pack=get("BatteryData") as? [String:Any]
        data.cycles=get("CycleCount") as? Int
        data.capacity=pack?["AppleRawMaxCapacity"] as? Int ?? get("AppleRawMaxCapacity") as? Int
        data.design=pack?["DesignCapacity"] as? Int ?? get("DesignCapacity") as? Int
        data.charge=get("CurrentCapacity") as? Int
        data.adapterRating=(get("AdapterDetails") as? [String:Any])?["Watts"] as? Int
        if let volts=get("Voltage") as? NSNumber, let current=get("InstantAmperage") as? NSNumber {
            data.batteryWatts=batteryPower(mV:volts.doubleValue,mA:current.int32Value)
        }
        if let telemetry=get("PowerTelemetryData") as? [String:Any], let load=telemetry["SystemLoad"] as? NSNumber, (0...500000).contains(load.intValue) {
            data.systemWatts=load.doubleValue/1000
        }
        if get("ExternalConnected") as? Bool == false {
            let seconds=IOPSGetTimeRemainingEstimate()
            if seconds>0 && seconds<864000 {data.estimate=String(format:"%d 小时 %02d 分钟",Int(seconds)/3600,Int(seconds)/60%60)}
        } else {data.standby=true}
        return data
    }
    static func batteryPower(mV:Double,mA:Int32) -> Double? {
        let watts=mV*Double(mA)/1e6
        return abs(watts)<500 ? watts:nil
    }
    static func capacityHealth() -> String? {
        let p=Process(),pipe=Pipe()
        p.executableURL=URL(fileURLWithPath:"/usr/sbin/system_profiler")
        p.arguments=["SPPowerDataType","-json","-timeout","5"]
        p.standardOutput=pipe;p.standardError=FileHandle.nullDevice
        guard (try? p.run()) != nil else {return nil}
        let contents=pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0, let dict=(try? JSONSerialization.jsonObject(with:contents)) as? [String:Any],
              let items = dict["SPPowerDataType"] as? [[String:Any]] else {return nil}
        for d in items {
            if let info=d["sppower_battery_health_info"] as? [String:Any],
               let health=info["sppower_battery_health_maximum_capacity"] as? String {
                return health
            }
        }
        return nil
    }
}
