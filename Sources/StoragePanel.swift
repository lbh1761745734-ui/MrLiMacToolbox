import SwiftUI

final class FileDesk:ObservableObject {
    @Published private(set) var listing:FileScanResult?
    @Published private(set) var stopped=false
    @Published private(set) var search:Progress?
    @Published var size=500 {didSet{if oldValue != size {listing=nil}}}
    @Published var searchPage=0
    @Published var keyword="" {didSet{if oldValue != keyword {listing=nil}}}
    var byName:Bool {!keyword.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
    #if ARTBOARD
    var testRoots:[URL]?
    #endif
    func find(locations:@escaping ()->[URL] = LargeFile.localRoots){
        guard search == nil else {return}
        let cutoff=Int64(size)*1_000_000, query=keyword
        let work=Progress(totalUnitCount:1)
        listing=nil; stopped=false; searchPage=0; search=work
        DispatchQueue.global(qos:.utility).async {
            let result=LargeFile.scan(locations(), over:cutoff, named:query, cancelled:{work.isCancelled}) { partial in
                DispatchQueue.main.async {
                    guard self.search === work, !work.isCancelled else {return}
                    self.listing=partial
                }
            }
            DispatchQueue.main.async {
                guard self.search === work else {return}
                self.listing=result; self.stopped=work.isCancelled; self.search=nil
            }
        }
    }
    func stopSearch(){
        search?.cancel()
        stopped=true
    }
}
struct StoragePanel:View {
    @ObservedObject var disk:DiskRoom
    @ObservedObject var files:FileDesk
    var body:some View {
        VStack(spacing:14){
            BoxCard("硬盘空间与安全弹出","externaldrive.fill"){
                ForEach(disk.volumes){ d in
                    HStack(spacing:16){
                        Image(systemName:d.local ? "internaldrive.fill" : "externaldrive.connected.to.line.below").font(.title).foregroundStyle(Color.brass)
                        VStack(alignment:.leading,spacing:6){
                            HStack{
                                Text(d.name).fontWeight(.semibold).lineLimit(1)
                                Spacer()
                                Text(tr("可用 "+volumeSize(d.available)+"  /  "+volumeSize(d.capacity))).monospacedDigit().foregroundStyle(Color.patina)
                            }
                            ProgressView(value:max(0,min(1,1-Double(d.available)/Double(max(d.capacity,1))))).tint(Color.brass)
                        }
                        if !d.local {BoxButton("弹出","eject.fill"){disk.eject(d)}.disabled(disk.operating)}
                    }
                }
                Toggle(tr("让移动硬盘保持唤醒  ·  "+disk.guardMessage),isOn:$disk.diskGuard)
                HStack {
                    Picker(tr("空间预警"),selection:$disk.spaceGB) {
                        ForEach([0,5,10,20,50,100],id:\.self){i in Text(tr(i==0 ? "关闭" : String(i)+" GB")).tag(i)}
                    }.frame(width:182)
                    Spacer()
                    BoxButton(disk.scanning ? "检测中" : "查找没显示的硬盘","arrow.clockwise"){disk.rescan()}.disabled(disk.scanning || disk.operating)
                }
                ForEach(disk.unmounted){ d in
                    HStack {Text(d.name); Spacer();BoxButton("重新挂载"){disk.mount(d)}.disabled(disk.operating)}
                }
                if !disk.message.isEmpty {Text(tr(disk.message)).foregroundStyle(Color.brass)}
                BoxNote("空间提醒最多按硬盘容量的 20% 计算。保持唤醒无法防止供电中断或连接松动。")
            }
            DriveSearch(files:files)
            BoxCard("连接的设备","cable.connector"){
                BoxNote(disk.accessories.isEmpty ? "正在等待设备信息" : disk.accessories.joined(separator:"    /    "))
                BoxButton("刷新设备"){disk.sample()}
            }
        }
    }
}

private struct DriveSearch: View {
    @ObservedObject var files: FileDesk
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let perPage = 10
    private var scanning: Bool { files.search != nil }

    var body: some View {
        BoxCard("查找文件", "magnifyingglass") {
            HStack(spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.brass)
                        .symbolEffect(.pulse, isActive: scanning && !reduce)
                    TextField(tr("输入文件名或关键词"), text: $files.keyword)
                        .textFieldStyle(.plain).onSubmit { start() }
                    if !files.keyword.isEmpty {
                        Button { files.keyword = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(PressStyle()).accessibilityLabel(tr("清空文件名"))
                    }
                }.padding(.horizontal, 10).frame(height: 32)
                    .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.brass.opacity(0.42)))
                    .disabled(scanning)
                Group {
                    if files.byName {
                        Text(tr("不限大小")).foregroundStyle(Color.patina)
                    } else {
                        Picker(tr("至少"), selection: $files.size) {
                            ForEach([50,100,500,1000,5000], id: \.self) { size in
                                Text(tr(size >= 1000 ? "\(size / 1000) GB" : "\(size) MB")).tag(size)
                            }
                        }.disabled(scanning)
                    }
                }.frame(width: 144)
                if scanning {
                    BoxButton(files.stopped ? "正在停止" : "停止", "stop.fill") { files.stopSearch() }
                        .disabled(files.stopped).fixedSize(horizontal:true,vertical:false).frame(minWidth:118)
                } else {
                    BoxButton("搜索全盘", "internaldrive") { start() }.fixedSize(horizontal:true,vertical:false).frame(minWidth:118)
                }
            }
            if let listing = files.listing {
                results(listing)
            } else {
                BoxNote(scanning ? "正在查找…" : "查找内置硬盘上的文件。留空按大小查，输入文件名后不限大小。")
            }
        }
        .animation(reduce ? nil : .easeInOut(duration: 0.18), value: files.byName)
        .animation(reduce ? nil : .easeInOut(duration: 0.18), value: scanning)
    }

    private func start() {
        guard !scanning else { return }
        #if ARTBOARD
        if let roots=files.testRoots {files.find(locations:{roots})}
        #else
        files.find()
        #endif
    }

    @ViewBuilder private func results(_ listing: FileScanResult) -> some View {
        let count = listing.rows.count
        let page = files.searchPage
        let pages = (count + perPage - 1) / perPage
        let caption = files.stopped ? (scanning ? "正在停止" : "已停止") : (scanning ? "查找中" : "查找完成")
        HStack(spacing: 10) {
            if scanning { ProgressView().controlSize(.small) }
            Text(tr(caption)).fontWeight(.medium).foregroundStyle(Color.brass)
            Text(tr("已查 \(listing.examined.formatted()) 个文件，找到 \(listing.hits.formatted()) 个"))
                .monospacedDigit().contentTransition(.numericText())
                .animation(reduce ? nil : .easeOut(duration: 0.16), value: listing.examined)
            Spacer()
            if pages > 1 {
                BoxButton("上一页") { files.searchPage = max(0, page - 1) }.disabled(page == 0)
                Text("\(page + 1) / \(pages)").monospacedDigit()
                BoxButton("下一页") { files.searchPage = min(pages - 1, page + 1) }.disabled(page >= pages - 1)
            }
        }
        if !scanning {
            if listing.hits > count { BoxNote("仅列出前 \(count) 个。可输入更完整的文件名缩小范围。") }
            if listing.denied > 0 {
                HStack {
                    BoxNote("有 \(listing.denied) 处没有访问权限，已跳过。需要时可允许完全磁盘访问。")
                    Spacer()
                    BoxButton("查看权限", "lock") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            }
            if listing.unreadable > 0 { BoxNote("有 \(listing.unreadable) 项读取失败，已跳过。") }
        }
        ForEach(Array(listing.rows.dropFirst(page * perPage).prefix(perPage))) { file in
            HStack(spacing: 12) {
                Image(systemName: "doc.text").foregroundStyle(Color.brass)
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.url.lastPathComponent).fontWeight(.medium)
                    Text(file.url.deletingLastPathComponent().path).font(.caption).foregroundStyle(Color.patina)
                }.lineLimit(1).truncationMode(.middle).help(file.url.path)
                Spacer()
                Text(volumeSize(file.bytes)).monospacedDigit().foregroundStyle(Color.brass).fixedSize()
                BoxButton("在访达中显示") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
            }
        }
    }
}
