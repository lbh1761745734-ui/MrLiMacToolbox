import AppKit

struct DevProject:Codable,Identifiable,Equatable {
    let folder:String
    let editor:String
    let terminal:Bool
    let port:Int?
    var id:String { folder }
    var name:String { (folder as NSString).lastPathComponent }
    var url:URL? {
        guard let port, (1...65535).contains(port) else {return nil}
        return URL(string:"http://127.0.0.1:\(port)")
    }
    static let editors=[
        ("Finder","com.apple.finder"),("VS Code","com.microsoft.VSCode"),("Cursor","com.todesktop.230313mzl4w4u92"),
        ("Zed","dev.zed.Zed"),("Xcode","com.apple.dt.Xcode"),("Sublime Text","com.sublimetext.4"),
        ("Windsurf","com.exafunction.windsurf"),("PyCharm","com.jetbrains.pycharm"),("WebStorm","com.jetbrains.WebStorm")
    ]
    static func choose(existing:DevProject?=nil) throws -> DevProject? {
        let path:String
        if let existing { path=existing.folder }
        else {
            let panel=NSOpenPanel()
            panel.canChooseFiles=false;panel.canChooseDirectories=true;panel.allowsMultipleSelection=false
            panel.prompt=tr("选择项目")
            guard panel.runModal() == .OK, let folder=panel.url else { return nil }
            path=folder.path
        }
        let alert=NSAlert()
        alert.messageText=tr("项目启动器")
        alert.informativeText=path
        alert.addButton(withTitle:tr("保存"))
        alert.addButton(withTitle:tr("取消"))
        let view=NSView(frame:NSRect(x:0,y:0,width:310,height:114))
        let apps=editors.filter{ $0.0=="Finder" || NSWorkspace.shared.urlForApplication(withBundleIdentifier:$0.1) != nil }
        let picker=NSPopUpButton(frame:NSRect(x:0,y:82,width:304,height:27))
        picker.addItems(withTitles:apps.map{$0.0})
        picker.selectItem(at:apps.firstIndex(where:{$0.1==existing?.editor}) ?? (apps.count>1 ? 1:0))
        let terminal=NSButton(checkboxWithTitle:tr("同时打开终端"),target:nil,action:nil)
        terminal.frame=NSRect(x:0,y:46,width:304,height:27)
        terminal.state=existing?.terminal == false ? .off : .on
        let port=NSTextField(frame:NSRect(x:0,y:5,width:304,height:25))
        port.placeholderString=tr("本地网页端口，如 5173（选填）")
        if let number=existing?.port {port.stringValue=String(number)}
        for control in [picker as NSView,terminal,port] {view.addSubview(control)}
        alert.accessoryView=view
        guard alert.runModal() == .alertFirstButtonReturn else {return nil}
        let value=port.stringValue.trimmingCharacters(in:.whitespaces)
        let number=Int(value)
        guard value.isEmpty || (1...65535).contains(number ?? 0) else {throw DevError("端口应为 1 到 65535")}
        return DevProject(folder:path,editor:apps[picker.indexOfSelectedItem].1,terminal:terminal.state == .on,port:number)
    }
    func launch(error:@escaping(String)->Void) {
        var dir:ObjCBool=false
        guard folder.hasPrefix("/"),FileManager.default.fileExists(atPath:folder,isDirectory:&dir),dir.boolValue else {
            error("项目目录已移动或无法访问");return
        }
        guard Self.editors.contains(where:{$0.1==editor}),
              editor=="com.apple.finder" || NSWorkspace.shared.urlForApplication(withBundleIdentifier:editor) != nil else {
            error("找不到编辑器，请点「编辑」重新选择。");return
        }
        let root=URL(fileURLWithPath:folder,isDirectory:true)
        func open(_ bundle:String){
            guard let app=NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle) else {error("找不到指定的应用");return}
            NSWorkspace.shared.open([root],withApplicationAt:app,configuration:.init()){ _,e in
                if let e { DispatchQueue.main.async {error(e.localizedDescription)} }
            }
        }
        if editor=="com.apple.finder" {
            guard NSWorkspace.shared.open(root) else {error("访达无法打开这个项目。");return}
        } else {open(editor)}
        if terminal {open("com.apple.Terminal")}
        if let url,!NSWorkspace.shared.open(url) {error("无法打开网页，请检查默认浏览器。")}
    }
}
