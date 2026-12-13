import SwiftUI
import IOKit.pwr_mgt
import IOKit
import DiskArbitration

func volumeSize(_ bytes:Int64)->String { ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file) }
struct Volume:Identifiable,Equatable {
    let id:String, name:String, url:URL, capacity:Int64, available:Int64, local:Bool
    static func read(_ url:URL)->Volume? {
        guard let info=try? url.resourceValues(forKeys:[.volumeIsLocalKey,.volumeIsInternalKey,.volumeNameKey,.volumeTotalCapacityKey,.volumeAvailableCapacityKey,.volumeUUIDStringKey,.volumeIsRemovableKey,.volumeIsEjectableKey]),
              info.volumeIsLocal==true,let total=info.volumeTotalCapacity,let free=info.volumeAvailableCapacity else {return nil}
        let main=url.path=="/"
        guard main || (url.path.hasPrefix("/Volumes/") && (info.volumeIsInternal==false || info.volumeIsRemovable==true || info.volumeIsEjectable==true)) else {return nil}
        return .init(id:info.volumeUUIDString ?? url.path,name:info.volumeName ?? url.lastPathComponent,url:url,capacity:Int64(total),available:Int64(free),local:main)
    }
    static func mounted() -> [Volume] {
        var urls=FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys:nil,options:.skipHiddenVolumes) ?? []
        if !urls.contains(where:{$0.path=="/"}) { urls.insert(URL(fileURLWithPath:"/"),at:0) }
        return urls.compactMap{read($0)}.sorted {($0.local ? 0:1,$0.name)<($1.local ? 0:1,$1.name)}
    }
}
struct SpaceWatch {
    var warned=Set<String>()
    mutating func warnings(_ drives:[Volume], limit:Int64)->[Volume] {
        let low=drives.filter { $0.available < min(limit, $0.capacity/5) }
        defer {warned=Set(low.map{$0.id})}
        return low.filter{ !warned.contains($0.id) }
    }
}
struct Peripheral {
    static func usb()->[String] {
        var it=io_iterator_t()
        guard IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOUSBHostDevice"),&it)==KERN_SUCCESS else {return []}
        defer {IOObjectRelease(it)}
        var labels=[String]()
        while true {
            let device=IOIteratorNext(it)
            guard device != 0 else {break}
            defer {IOObjectRelease(device)}
            if let name=IORegistryEntryCreateCFProperty(device,"USB Product Name" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? String {
                labels.append(name)
            }
        }
        return labels.sorted()
    }
}
struct Unmounted:Identifiable,Equatable {
    var id:String, name:String, uuid:String
    static func plist(_ args:[String])->[String:Any]? {
        let task=Process(),pipe=Pipe()
        task.executableURL=URL(fileURLWithPath:"/usr/sbin/diskutil")
        task.arguments=args;task.standardOutput=pipe;task.standardError=FileHandle.nullDevice
        do {
            try task.run()
            let data=pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard task.terminationStatus==0 else { return nil }
            return try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any]
        } catch {return nil}
    }
    static func detect()->[Unmounted] {
        guard let names=plist(["list","-plist","external"])?["AllDisks"] as? [String] else {return []}
        return names.compactMap { id in
            guard id.range(of:"^disk[0-9]+(s[0-9]+)*$",options:.regularExpression) != nil,
                  let info=plist(["info","-plist",id]),info["Internal"] as? Bool==false, info["Mounted"] as? Bool==false,
                  let uuid=info["VolumeUUID"] as? String,let name=info["VolumeName"] as? String,!name.isEmpty,
                  !["Preboot","Recovery","VM","Update","EFI"].contains(name) else {return nil}
            return Unmounted(id:id,name:name,uuid:uuid)
        }
    }
    func mount()->Bool {
        guard Self.detect().contains(self) else {return false}
        let p=Process()
        p.executableURL=URL(fileURLWithPath:"/usr/sbin/diskutil")
        p.arguments=["mount",id]; p.standardOutput=FileHandle.nullDevice; p.standardError=FileHandle.nullDevice
        do {try p.run();p.waitUntilExit();return p.terminationStatus==0} catch {return false}
    }
}
final class DiskRoom: ObservableObject {
    @Published var volumes=[Volume]()
    @Published var accessories=[String]()
    @Published var unmounted=[Unmounted]()
    @Published var message=""
    @Published var scanning=false
    @Published var operating=false
    @Published var guardMessage="已关闭"
    @Published var diskGuard=false { didSet { setAssertion() } }
    @Published var spaceGB=UserDefaults.standard.object(forKey:"limitGB") as? Int ?? 20 {
        didSet { UserDefaults.standard.set(spaceGB,forKey:"limitGB");sample() }
    }
    var onNotice:((String,String)->Void)?
    private var check=SpaceWatch()
    private var token:IOPMAssertionID=0
    private var waiting=false
    private var initialized=false
    var external:[Volume]{volumes.filter{!$0.local}}
    private func setAssertion(){
        if diskGuard && !external.isEmpty {
            if token==0 {
                var id:IOPMAssertionID=0
                if IOPMAssertionCreateWithName("PreventDiskIdle" as CFString,IOPMAssertionLevel(kIOPMAssertionLevelOn),"素材盘守护" as CFString,&id)==kIOReturnSuccess {token=id}
            }
            guardMessage=token==0 ? "未能开启，请重试" : "已开启"
        } else {
            if token != 0 { IOPMAssertionRelease(token); token=0 }
            guardMessage=diskGuard ? "等你接入硬盘" : "已关闭"
        }
    }
    func shutdown(){ diskGuard=false }
    func sample(){
        if waiting {return}
        waiting=true
        DispatchQueue.global(qos:.utility).async {
            let drives=Volume.mounted(), usb=Peripheral.usb()
            DispatchQueue.main.async {
                self.waiting=false
                let devices=usb+NSScreen.screens.map{$0.localizedName}
                if self.initialized {
                    for d in self.external where !drives.contains(where:{$0.id==d.id}){
                        self.onNotice?("磁盘已离线",d.name+" · 请确认读写已完成。")
                    }
                    for d in drives where !d.local && !self.volumes.contains(where:{$0.id==d.id}){
                        self.onNotice?("磁盘已挂载",d.name)
                    }
                }
                self.initialized=true
                if self.volumes != drives { self.volumes=drives;self.setAssertion() }
                if self.accessories != devices { self.accessories=devices }
                self.unmounted.removeAll{item in drives.contains{$0.id==item.uuid}}
                for d in self.check.warnings(drives,limit:Int64(self.spaceGB)*1_000_000_000) {
                    self.onNotice?("磁盘空间偏低",d.name+" · 剩余 "+volumeSize(d.available))
                }
            }
        }
    }
    func rescan(){
        sample()
        guard !scanning else {return}
        scanning=true
        DispatchQueue.global(qos:.utility).async {
            let list=Unmounted.detect()
            DispatchQueue.main.async {
                self.scanning=false;self.unmounted=list
                self.message=list.isEmpty ? "没有找到可以重新连接的硬盘。" : "请选择要挂载的卷。"
            }
        }
    }
    func mount(_ d:Unmounted){
        guard !operating else {return}
        operating=true
        DispatchQueue.global().async {
            let ok=d.mount()
            DispatchQueue.main.async {
                self.message=ok ? "已挂载 "+d.name : "未能挂载，请检查设备是否仍连接或已解锁。"
                self.operating=false;self.sample()
                if ok {self.unmounted.removeAll{$0==d}}
            }
        }
    }
    func eject(_ d:Volume){
        guard !d.local, !operating else {return}
        let a=NSAlert()
        a.messageText=tr("安全弹出「"+d.name+"」？")
        a.informativeText=tr("同一设备上的其他卷也可能被推出。请先停止读写，正在使用时不会强制弹出。")
        a.addButton(withTitle:tr("取消"));a.addButton(withTitle:tr("安全弹出"))
        guard a.runModal() == .alertSecondButtonReturn, !operating else {return}
        operating=true
        DispatchQueue.global(qos:.userInitiated).async {
            let msg:String
            if Volume.read(d.url)?.id == d.id {
                do {
                    try NSWorkspace.shared.unmountAndEjectDevice(at:d.url)
                    msg="已安全弹出 "+d.name
                } catch {msg="未弹出 · "+error.localizedDescription}
            } else {
                msg="设备已变更，未弹出。"
            }
            DispatchQueue.main.async {self.operating=false;self.message=msg;self.sample()}
        }
    }
}
