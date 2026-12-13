import AppKit
import CoreAudio

enum DailyHAL {
    static let root=AudioObjectID(kAudioObjectSystemObject)
    static func property(_ key:AudioObjectPropertySelector,_ scope:AudioObjectPropertyScope=kAudioObjectPropertyScopeGlobal)->AudioObjectPropertyAddress {
        .init(mSelector:key,mScope:scope,mElement:kAudioObjectPropertyElementMain)
    }
    static func number(_ object:AudioObjectID,_ key:AudioObjectPropertySelector,_ scope:AudioObjectPropertyScope=kAudioObjectPropertyScopeGlobal)->UInt32? {
        var p=property(key,scope)
        var n:UInt32=0,size:UInt32=4
        guard object != 0,AudioObjectGetPropertyData(object,&p,0,nil,&size,&n)==noErr,size==4 else {return nil}
        return n
    }
    static func string(_ object:AudioObjectID,_ key:AudioObjectPropertySelector)->String? {
        var p=property(key)
        var value:Unmanaged<CFString>?
        var size=UInt32(MemoryLayout.size(ofValue:value))
        guard object != 0,AudioObjectGetPropertyData(object,&p,0,nil,&size,&value)==noErr else {return nil}
        return value?.takeRetainedValue() as String?
    }
    static func writable(_ object:AudioObjectID,_ key:AudioObjectPropertySelector)->Bool {
        var p=property(key,kAudioDevicePropertyScopeInput)
        var yes:DarwinBoolean=false
        return object != 0 && AudioObjectIsPropertySettable(object,&p,&yes)==noErr && yes.boolValue
    }
    static func writeInput(_ object:AudioObjectID,_ key:AudioObjectPropertySelector,_ value:UInt32)->Bool {
        var p=property(key,kAudioDevicePropertyScopeInput),v=value
        guard writable(object,key),object==number(root,kAudioHardwarePropertyDefaultInputDevice) else {return false}
        return AudioObjectSetPropertyData(object,&p,0,nil,4,&v)==noErr
    }
}
struct DailyMicStatus:Equatable {
    var device:UInt32=0
    var name="未检测到默认输入"
    var uid:String=""
    var control:UInt32=0
    var value:UInt32=0
    var supportsMute:Bool { control==kAudioDevicePropertyMute }
    var available:Bool { control != 0 }
    var muted:Bool { supportsMute ? value != 0 : available && Float(bitPattern:value)==0 }
    var key:String { uid.isEmpty ? String(device)+"."+name : uid }
    var label:String {
        if !available { return "无可调输入" }
        if supportsMute { return muted ? "已静音" : "未静音" }
        return muted ? "输入增益为零" : "输入增益 " + String(Int(Float(bitPattern:value)*100)) + "%"
    }
    static func read()->DailyMicStatus {
        guard let d=DailyHAL.number(DailyHAL.root,kAudioHardwarePropertyDefaultInputDevice),d != 0 else {return DailyMicStatus()}
        var status=DailyMicStatus(device:d,name:DailyHAL.string(d,kAudioObjectPropertyName) ?? "默认麦克风")
        status.uid=DailyHAL.string(d,kAudioDevicePropertyDeviceUID) ?? ""
        for key in [kAudioDevicePropertyMute,kAudioDevicePropertyVolumeScalar] {
            guard DailyHAL.writable(d,key),let value=DailyHAL.number(d,key,kAudioDevicePropertyScopeInput) else {continue}
            if key==kAudioDevicePropertyVolumeScalar && !(0...1).contains(Float(bitPattern:value)) {continue}
            status.control=key
            status.value=value
            break
        }
        return status
    }
}
final class DailyMicrophone:NSObject,ObservableObject {
    @Published private(set) var current=DailyMicStatus()
    @Published private(set) var message=""
    @Published private(set) var showIcon=false
    @Published private(set) var applying=false
    private var saved:[String:UInt32]=[:]
    private let read:()->DailyMicStatus
    private let write:(UInt32,UInt32,UInt32)->Bool
    init(read:@escaping ()->DailyMicStatus = DailyMicStatus.read, write:@escaping (UInt32,UInt32,UInt32)->Bool = DailyHAL.writeInput) {
        self.read=read; self.write=write
    }
    var needsManualRestore:Bool { current.available && !current.supportsMute && current.muted && saved[current.key]==nil }
    var canToggle:Bool { current.available && !applying && !needsManualRestore }
    private var status:NSStatusItem?
    func refresh() {
        let new=read()
        if new != current {
            if new.key != current.key {message=""}
            current=new
            if !applying && !new.muted {saved.removeValue(forKey:new.key)}
            updateIcon()
        }
    }
    @objc func toggle() {
        guard !applying else {return}
        let old=current
        refresh()
        guard current.key == old.key, current.device == old.device, current.control == old.control,
              current.muted == old.muted else {message="麦克风状态已变化，请确认后重试。";return}
        guard current.available else {message="这个麦克风不支持调节。";return}
        let state=current
        let target:UInt32
        if state.supportsMute {target=state.muted ? 0 : 1}
        else if state.muted {
            guard let previous=saved[state.key] else {message="请在系统设置的「声音」里调整输入音量。";return}
            target=previous
        } else {target=0}
        guard write(state.device,state.control,target) else {message="输入设备没有接受更改。";return}
        if !state.supportsMute && !state.muted { saved[state.key]=state.value }
        applying=true; message=""; updateIcon()
        DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { [weak self] in
            guard let self else {return}
            self.applying=false
            self.refresh()
            if self.current.key != state.key || self.current.control != state.control || self.current.muted == state.muted {
                self.message="设置未生效，请检查默认麦克风。"
            }
            self.updateIcon()
        }
    }
    private func updateIcon(){
        let title=current.name+" · "+(needsManualRestore ? "请在系统设置里调整输入音量" : current.label)
        let symbol=current.available ? (current.muted ? "mic.slash.fill" : "mic.fill") : "questionmark.circle"
        status?.button?.image=NSImage(systemSymbolName:symbol,accessibilityDescription:title)
        status?.button?.toolTip=tr(title)
        status?.button?.isEnabled=canToggle
    }
    func setIcon(_ show:Bool) {
        guard show != showIcon else{return}
        if !show {shutdown();return}
        let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.target=self
        item.button?.action=#selector(toggle)
        status=item
        showIcon=true
        refresh()
        updateIcon()
    }
    func shutdown(){
        if let status { NSStatusBar.system.removeStatusItem(status) }
        status=nil
        showIcon=false
    }
}
