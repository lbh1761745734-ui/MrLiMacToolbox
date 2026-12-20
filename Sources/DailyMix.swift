import AppKit
import CoreAudio
import os

extension DailyHAL {
    static func ids(_ object:AudioObjectID,_ selector:UInt32,_ scope:UInt32 = kAudioObjectPropertyScopeGlobal)->[UInt32]? {
        var p=property(selector,scope),size:UInt32=0
        guard object != 0, AudioObjectGetPropertyDataSize(object,&p,0,nil,&size)==noErr,size%4==0 else { return nil }
        if size==0 { return [] }
        var result=Array(repeating:UInt32(0),count:Int(size/4))
        let code=result.withUnsafeMutableBytes { AudioObjectGetPropertyData(object,&p,0,nil,&size,$0.baseAddress!) }
        guard code==noErr else { return nil }
        return Array(result.prefix(Int(size/4)))
    }
    static func format(_ stream:UInt32, tap:Bool=false)->AudioStreamBasicDescription? {
        var p=property(tap ? kAudioTapPropertyFormat : kAudioStreamPropertyVirtualFormat)
        var format=AudioStreamBasicDescription(),size=UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioObjectGetPropertyData(stream,&p,0,nil,&size,&format)==noErr else {return nil}
        return format
    }
    static func playable(_ f:AudioStreamBasicDescription)->Bool {
        f.mFormatID==kAudioFormatLinearPCM && f.mFormatFlags & kAudioFormatFlagIsFloat != 0
        && f.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 && f.mBitsPerChannel==32
        && f.mChannelsPerFrame==2 && f.mBytesPerFrame==8 && f.mSampleRate>0
    }
    static var defaultOutput:UInt32 { number(root,kAudioHardwarePropertyDefaultOutputDevice) ?? 0 }
}

struct DailyProcess:Identifiable,Equatable {
    let id:UInt32
    let pid:pid_t
    let name:String
    @available(macOS 14.2,*)
    static func playing()->[DailyProcess] {
        let list=DailyHAL.ids(DailyHAL.root,kAudioHardwarePropertyProcessObjectList) ?? []
        let output=DailyHAL.defaultOutput
        return list.compactMap { id in
            guard let raw=DailyHAL.number(id,kAudioProcessPropertyPID), raw>1, raw<=Int32.max,
                  pid_t(raw) != getpid(), DailyHAL.number(id,kAudioProcessPropertyIsRunningOutput)==1,
                  DailyHAL.ids(id,kAudioProcessPropertyDevices,kAudioObjectPropertyScopeOutput)?.contains(output)==true else {return nil}
            let name=NSRunningApplication(processIdentifier:pid_t(raw))?.localizedName
                ?? DailyHAL.string(id,kAudioProcessPropertyBundleID) ?? "应用"
            return DailyProcess(id:id,pid:pid_t(raw),name:name)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct DailyMixIssue:LocalizedError {
    let errorDescription:String?
    init(_ text:String){errorDescription=text}
}

final class DailyGain {
    struct State { var desired:Float = 1; var incompatible=false; var streaming=false }
    private let state=OSAllocatedUnfairLock(initialState:State())
    private var last:Float=1 // Only the audio callback touches this field.
    var incompatible:Bool { state.withLock{$0.incompatible} }
    var streaming:Bool { state.withLock{$0.streaming} }
    func set(_ level:Double){ state.withLock{$0.desired=Float(min(1,max(0,level)))} }
    // Operate on a single stereo float buffer. Never retain samples or block the audio thread.
    func render(_ input:UnsafePointer<AudioBufferList>,_ output:UnsafeMutablePointer<AudioBufferList>){
        guard input.pointee.mNumberBuffers==1, output.pointee.mNumberBuffers==1,
              input.pointee.mBuffers.mNumberChannels==2, output.pointee.mBuffers.mNumberChannels==2,
              input.pointee.mBuffers.mDataByteSize==output.pointee.mBuffers.mDataByteSize,
              input.pointee.mBuffers.mDataByteSize%8==0,
              let src=input.pointee.mBuffers.mData?.assumingMemoryBound(to:Float.self),
              let dest=output.pointee.mBuffers.mData?.assumingMemoryBound(to:Float.self) else {
            _ = state.withLockIfAvailable{$0.incompatible=true}
            return
        }
        let count=Int(output.pointee.mBuffers.mDataByteSize/8)
        guard count>0 else {return}
        let target=state.withLockIfAvailable{ $0.streaming=true; return $0.desired } ?? last
        let step=(target-last)/Float(count)
        for i in 0..<count {
            last += step
            dest[i*2]=src[i*2]*last
            dest[i*2+1]=src[i*2+1]*last
        }
        last=target
    }
}

protocol DailyRoute:AnyObject {
    var info:DailyProcess {get}
    var output:UInt32 {get}
    var gain:DailyGain {get}
    func close()
}

@available(macOS 14.2,*)
final class DailyStereo:DailyRoute {
    let info:DailyProcess
    let gain=DailyGain()
    let output:UInt32
    private var tap:AudioObjectID=0
    private var device:AudioObjectID=0
    private var io:AudioDeviceIOProcID?
    private let incompatible=DailyMixIssue("仅支持默认双声道浮点输出，请改用内置扬声器或兼容耳机。")
    init(info:DailyProcess) throws {
        self.info=info
        output=DailyHAL.defaultOutput
        do { try start() } catch { close();throw error }
    }
    private func start() throws {
        guard let uid=DailyHAL.string(output,kAudioDevicePropertyDeviceUID),
              DailyHAL.ids(output,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeInput)?.isEmpty == true,
              let streams=DailyHAL.ids(output,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeOutput),
              streams.count==1,let format=DailyHAL.format(streams[0]),DailyHAL.playable(format) else { throw incompatible }
        guard DailyProcess.playing().contains(info) else {throw DailyMixIssue("该进程已停止播放，请重新选择。")}
        let description=CATapDescription(processes:[info.id],deviceUID:uid,stream:0)
        description.name="李先生Mac工具箱 · "+info.name
        description.isPrivate=true
        description.muteBehavior = .mutedWhenTapped
        let status=AudioHardwareCreateProcessTap(description,&tap)
        guard status==noErr,tap != 0 else {throw DailyMixIssue("未能接入应用音频，请检查「隐私与安全性 → 屏幕与系统音频录制」权限（\(status)）。")}
        guard let tapFormat=DailyHAL.format(tap,tap:true),DailyHAL.playable(tapFormat),
              tapFormat.mSampleRate==format.mSampleRate else {throw incompatible}
        let spec:[String:Any]=[
            kAudioAggregateDeviceNameKey:description.name,
            kAudioAggregateDeviceUIDKey:"MrLi.Audio."+UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey:uid,
            kAudioAggregateDeviceIsPrivateKey:true,
            kAudioAggregateDeviceIsStackedKey:false,
            kAudioAggregateDeviceSubDeviceListKey:[[kAudioSubDeviceUIDKey:uid]],
            kAudioAggregateDeviceTapListKey:[[kAudioSubTapUIDKey:description.uuid.uuidString,kAudioSubTapDriftCompensationKey:true]],
            kAudioAggregateDeviceTapAutoStartKey:true
        ]
        let creation=AudioHardwareCreateAggregateDevice(spec as CFDictionary,&device)
        guard creation==noErr, device != 0 else {throw DailyMixIssue("音频通道创建失败（\(creation)）。")}
        let gain=self.gain
        let proc=AudioDeviceCreateIOProcIDWithBlock(&io,device,nil){ _,input,_,output,_ in gain.render(input,output) }
        guard proc==noErr, let io,DailyHAL.defaultOutput==output, AudioDeviceStart(device,io)==noErr else {
            throw DailyMixIssue("音频通道未启动，请确认授权和当前输出。")
        }
    }
    func close() {
        if let io { AudioDeviceStop(device,io);AudioDeviceDestroyIOProcID(device,io);self.io=nil }
        if device != 0 {AudioHardwareDestroyAggregateDevice(device);device=0}
        if tap != 0 {AudioHardwareDestroyProcessTap(tap);tap=0}
    }
    deinit {close()}
}

final class DailyMix:ObservableObject {
    @Published private(set) var list:[DailyProcess]=[]
    @Published private(set) var levels:[UInt32:Double]=[:]
    @Published private(set) var message=""
    @Published private(set) var watching=false
    private var routes:[UInt32:DailyRoute]=[:]
    private let connect:(DailyProcess)throws->DailyRoute
    init(connect:@escaping (DailyProcess)throws->DailyRoute = { item in
        guard #available(macOS 14.2,*) else {throw DailyMixIssue("需要 macOS 14.2 或更高版本。")}
        return try DailyStereo(info:item)
    }) {self.connect=connect}
    func refresh() {
        guard #available(macOS 14.2,*) else {message="系统音频调节需要 macOS 14.2 或更高版本。";return}
        reconcile(playing:DailyProcess.playing(),output:DailyHAL.defaultOutput)
    }
    func reconcile(playing now:[DailyProcess],output:UInt32) {
        watching=true
        if now != list {list=now}
        for (id,item) in routes {
            if item.output != output || !now.contains(item.info) || item.gain.incompatible {
                let issue=item.gain.incompatible
                release(id)
                message=issue ? "音频格式不兼容，已恢复原输出。" : "设备或播放进程已变化，已释放对应的音量控制。"
            }
        }
    }
    func attach(_ item:DailyProcess) {
        guard SystemPermissions().supportsAppAudio else {message="系统音频调节需要 macOS 14.2 或更高版本。";return}
        guard routes[item.id]==nil else {return}
        do {
            guard list.contains(item) else {message="应用已停止播放，请刷新。";return}
            let route=try connect(item)
            routes[item.id]=route
            levels[item.id]=1
            message="正在检查 "+item.name+" 的声音…"
            DispatchQueue.main.asyncAfter(deadline:.now()+1.5) { [weak self,weak route] in
                guard let self,let route else {return}
                self.verify(route)
            }
        } catch { message=error.localizedDescription }
    }
    func verify(_ route:DailyRoute) {
        guard routes[route.info.id] === route else {return}
        if !route.gain.streaming || route.gain.incompatible {
            release(route.info.id)
            message="没有收到兼容的声音，已解除调节。请检查系统音频权限和输出设备。"
        } else if message=="正在检查 "+route.info.name+" 的声音…" {
            message="如果听不到声音，点「恢复」并检查系统音频权限。"
        }
    }
    func set(_ id:UInt32,_ level:Double) {
        guard let route=routes[id], level.isFinite else {return}
        let target=min(1,max(0,level))
        route.gain.set(target)
        levels[id]=target
    }
    func release(_ id:UInt32){
        routes.removeValue(forKey:id)?.close()
        levels.removeValue(forKey:id);message=""
    }
    func shutdown(){
        for item in routes.values { item.close() }
        routes.removeAll();levels.removeAll();list=[];watching=false;message=""
    }
}
