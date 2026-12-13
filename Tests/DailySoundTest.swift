import CoreAudio
import Foundation
@main struct DailyAudioChecks {
    static func main() {
        let gain=DailyGain()
        var source:[Float]=[0.9,-0.9,0.5,-0.5]
        var dest=[Float](repeating:0,count:source.count)
        func simulate(_ level:Double,channels:UInt32=2) {
            gain.set(level)
            source.withUnsafeMutableBytes { src in
                dest.withUnsafeMutableBytes { target in
                    var input=AudioBufferList(mNumberBuffers:1,mBuffers:.init(mNumberChannels:channels,mDataByteSize:16,mData:src.baseAddress))
                    var out=AudioBufferList(mNumberBuffers:1,mBuffers:.init(mNumberChannels:2,mDataByteSize:16,mData:target.baseAddress))
                    gain.render(&input,&out)
                }
            }
        }
        precondition(!gain.streaming)
        simulate(1);precondition(source==dest && gain.streaming)
        simulate(0.5);precondition(dest[2]==0.25 && dest[3] == -0.25)
        simulate(-1);simulate(0);precondition(dest==[0,0,0,0])
        simulate(1.5);simulate(1);precondition(dest==source)
        simulate(1,channels:1);precondition(gain.incompatible)
        print("OK stereo gain, mute, clipping limits, unsupported format")
        if #available(macOS 14.2,*) {
            let device=DailyHAL.defaultOutput
            let streams=DailyHAL.ids(device,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeOutput) ?? []
            print("Current default output",streams.count,"streams, input count",DailyHAL.ids(device,kAudioDevicePropertyStreams,kAudioObjectPropertyScopeInput)?.count ?? -1)
            if let first=streams.first,let f=DailyHAL.format(first) {
                print("Stereo output supported",DailyHAL.playable(f),"channels", f.mChannelsPerFrame,"bytes/frame",f.mBytesPerFrame)
            }
            print("Read active output process count",DailyProcess.playing().count)
        }
    }
}
