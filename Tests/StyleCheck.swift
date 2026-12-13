import Foundation
@main struct StyleCheck {
    static func main() {
        func luma(_ color:Int)->Double {
            let components = [16,8,0].map{ Double((color >> $0) & 255)/255.0 }.map{$0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4)}
            return components[0]*0.2126+components[1]*0.7152+components[2]*0.0722
        }
        let name="Toolbox.Test."+UUID().uuidString
        let d=UserDefaults(suiteName:name)!
        defer{d.removePersistentDomain(forName:name)}
        d.set(true,forKey:"protect");d.set(15,forKey:"threshold")
        let test=PaintStore(prefs:d)
        precondition(test.choice == .classic)
        for item in Finish.allCases {
            test.select(item)
            let palette=item.material
            precondition(palette.surface(0x062c35) != 0x062c35)
            let contrast=(luma(palette.paper)+0.05)/(luma(palette.ink)+0.05)
            precondition(contrast>6 && PaintStore(prefs:d).choice==item)
            precondition(d.bool(forKey:"protect") && d.integer(forKey:"threshold")==15)
        }
        precondition(Set(ToolLink.all.map(\.title)).count==ToolLink.all.count)
        precondition(ToolLink.favorites.count==8 && Station.allCases.count==7)
        precondition(ToolLink.directory(.dev).map(\.title)==["AI 任务提醒","项目启动器"])
        precondition(ToolLink.directory(.disks).map(\.title)==["硬盘空间与安全弹出","查找文件","连接的设备"])
        for page in Station.allCases where page != .home {precondition(!ToolLink.directory(page).isEmpty)}
        print("OK •",Finish.allCases.count,"colours, contrast, save/restore, no policy changes,",ToolLink.all.count,"internal links")
    }
}
