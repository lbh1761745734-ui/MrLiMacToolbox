import SwiftUI
import Network
struct RAMReading {
    var pressure:Int32=0
    var used:Int64=0
    static let total=Int64(ProcessInfo.processInfo.physicalMemory)
    var label:String {switch pressure{case 1:return "正常";case 2:return "偏高";case 4:return "紧张";default:return "未知"}}
    static func read()->RAMReading {
        var level:Int32=0,n=MemoryLayout<Int32>.size
        _=sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&n,nil,0)
        var v=vm_statistics64()
        var count=mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride/MemoryLayout<integer_t>.stride)
        let port=mach_host_self()
        defer {mach_port_deallocate(mach_task_self_,port)}
        let status=withUnsafeMutablePointer(to:&v){p in
            p.withMemoryRebound(to:integer_t.self,capacity:Int(count)){host_statistics64(port,HOST_VM_INFO64,$0,&count)}
        }
        let pages=Int64(v.wire_count)+Int64(v.internal_page_count)+Int64(v.compressor_page_count)-Int64(v.purgeable_count)
        return .init(pressure:level,used:status==KERN_SUCCESS ? max(0,min(total,pages*Int64(vm_kernel_page_size))) : 0)
    }
    struct Entry:Identifiable {var id:Int;var label:String;var bytes:Int64}
    static func top()->[Entry] {
        let p=Process(),out=Pipe()
        p.executableURL=URL(fileURLWithPath:"/bin/ps"); p.arguments=["-A","-o","pid=,rss=,ucomm="]
        p.standardOutput=out;p.standardError=FileHandle.nullDevice
        do {try p.run()} catch{return []}
        let text=String(decoding:out.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
        p.waitUntilExit()
        let list:[Entry]=text.split(separator:"\n").compactMap{line in
            let parts=line.split(maxSplits:2,whereSeparator:{$0==" "})
            guard parts.count==3,let pid=Int(parts[0]),let rss=Int64(parts[1]) else {return nil}
            return Entry(id:pid,label:String(parts[2]).trimmingCharacters(in:.whitespaces),bytes:rss*1024)
        }
        return Array(list.sorted{$0.bytes>$1.bytes}.prefix(6))
    }
}
final class Vitals:ObservableObject {
    @Published var memory=RAMReading()
    @Published var top=[RAMReading.Entry]()
    @Published var rates=[Int64(0),0]
    @Published var history=[[Int64]]()
    @Published var addresses=[String]()
    @Published var online:Bool?
    @Published var watchNet=UserDefaults.standard.bool(forKey:"watchNet"){didSet{UserDefaults.standard.set(watchNet,forKey:"watchNet")}}
    @Published var watchMemory=UserDefaults.standard.bool(forKey:"watchMemory"){didSet{UserDefaults.standard.set(watchMemory,forKey:"watchMemory")}}
    @Published var copied=""
    var onNotice:((String,String)->Void)?
    private var busy=false, ticks=0,lastLevel:Int32=1
    private var prev:NetSample?
    private var edge=ReachabilityEdge()
    private var monitor=NWPathMonitor()
    private var live:Bool?
    func start(){
        monitor.pathUpdateHandler={ [weak self] path in
            DispatchQueue.main.async{ self?.live=path.status == .satisfied }
        }
        monitor.start(queue:DispatchQueue(label:"toolbox.path"))
    }
    func shutdown(){monitor.cancel()}
    func tick(showTop:Bool){
        guard !busy else {return}
        busy=true;ticks+=1
        let list=(showTop && (top.isEmpty || ticks%4==0)) || (watchMemory && ticks%15==1)
        DispatchQueue.global(qos:.utility).async {
            let point=NetSample.read(),mem=RAMReading.read()
            let large=list ? RAMReading.top():[]
            DispatchQueue.main.async {
                self.busy=false
                self.rates=point.rates(self.prev)
                self.prev=point;self.addresses=point.addresses;self.memory=mem
                if list {self.top=large}
                self.history.append(self.rates)
                if self.history.count>60 {self.history.removeFirst()}
                if let available=self.live {
                    self.online=available
                    if let event=self.edge.update(available),self.watchNet { self.onNotice?("网络",event) }
                }
                if self.watchMemory && mem.pressure>self.lastLevel && mem.pressure>=2 {
                    self.onNotice?("内存压力"+mem.label,"可在「网速与内存」查看占用较高的进程。")
                }
                if mem.pressure != 0 {self.lastLevel=mem.pressure}
            }
        }
    }
    func copyIP(_ label:String) {
        guard let ip=label.components(separatedBy:" · ").last else {return}
        NSPasteboard.general.clearContents()
        if NSPasteboard.general.setString(ip,forType:.string) {
            copied=ip
            DispatchQueue.main.asyncAfter(deadline:.now()+1.4){if self.copied==ip{self.copied=""}}
        }
    }
}
struct TrafficGraph:View {
    let points:[[Int64]]
    var body:some View {
        Canvas { c,size in
            let peak=max(1024,Double(points.flatMap{$0}.max() ?? 0))
            for i in 0...10 {
                let x=CGFloat(i)*size.width/10
                c.fill(Path(CGRect(x:x,y:0,width:0.6,height:size.height)),with:.color(.patina.opacity(0.12)))
            }
            for i in 0...4 {
                let y=CGFloat(i)*size.height/4
                c.fill(Path(CGRect(x:0,y:y,width:size.width,height:0.6)),with:.color(.patina.opacity(0.12)))
            }
            for (i,tint) in [Color.mint,Color.brass].enumerated(){
                var p=Path()
                for (j,sample) in points.enumerated() {
                    let pt=CGPoint(x:size.width*Double(60-points.count+j)/59,y:size.height-4-(size.height-10)*Double(sample[i])/peak)
                    if j==0 {p.move(to:pt)} else {p.addLine(to:pt)}
                }
                c.stroke(p,with:.color(tint),style:.init(lineWidth:1.8,lineJoin:.round))
            }
        }.padding(7).background(Color(rgb:0x061f25),in:RoundedRectangle(cornerRadius:8))
    }
}
struct VitalsPanel:View {
    @ObservedObject var m:Vitals
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        VStack(spacing:14){
            BoxCard("网速与本机 IP","waveform.path.ecg"){
                HStack {
                    Text("↓ "+volumeSize(m.rates[0])+"/s").foregroundStyle(Color.mint)
                    Text("↑ "+volumeSize(m.rates[1])+"/s").foregroundStyle(Color.brass)
                    Spacer()
                    Text(tr(m.online.map{$0 ? "网络可用" : "当前离线"} ?? "正在检测"))
                    Toggle(tr("断网与恢复提醒"),isOn:$m.watchNet).font(.body)
                }.font(.system(size:17,weight:.bold,design:.monospaced))
                .contentTransition(.numericText()).animation(reduce ? nil:.easeOut(duration:0.22),value:m.rates)
                TrafficGraph(points:m.history).frame(height:106)
                BoxNote("最近两分钟的上传和下载速度。断网提醒只看这台电脑有没有连上网络。")
                ForEach(m.addresses,id:\.self){address in
                    HStack {
                        Text(address).monospacedDigit().textSelection(.enabled);Spacer()
                        BoxButton(address.hasSuffix(m.copied) && !m.copied.isEmpty ? "已复制" : "复制 IP","doc.on.doc"){m.copyIP(address)}
                    }
                }
            }
            BoxCard("内存使用情况","memorychip"){
                HStack {
                    Text(tr(m.memory.label)).font(.title2).bold().foregroundStyle(m.memory.pressure>1 ? Color.orange:.mint)
                    Text(tr("估算用量  "+volumeSize(m.memory.used)+" / "+volumeSize(RAMReading.total))).monospacedDigit()
                    Spacer()
                    Toggle(tr("压力升高时提醒"),isOn:$m.watchMemory)
                }
                ProgressView(value:Double(m.memory.used)/Double(RAMReading.total)).tint(.brass).animation(reduce ? nil:.easeOut(duration:0.34),value:m.memory.used)
                ForEach(m.top){entry in
                    HStack {
                        Text(tr(entry.label)).fontWeight(.semibold);BoxNote("PID "+String(entry.id))
                        Spacer();Text(volumeSize(entry.bytes)).monospacedDigit()
                    }
                }
                BoxNote("占内存较多的程序排在前面。它们可能共用一部分内存。")
            }
        }
    }
}
