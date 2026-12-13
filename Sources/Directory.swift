import Foundation
// Named destinations are shared by the home controls and the local navigation row.
struct ToolLink:Identifiable,Equatable {
    let page:Station, title:String, label:String, icon:String
    var id:String {title}
    init(_ page:Station,_ title:String,_ label:String,_ icon:String){
        self.page=page;self.title=title;self.label=label;self.icon=icon
    }
    static let all:[ToolLink]=[
        .init(.engine,"温度与转速","温度与转速","thermometer.medium"),
        .init(.engine,"风扇调速","风扇调速","fanblades.fill"),
        .init(.engine,"电池与充电","充电上限","battery.75percent"),
        .init(.engine,"外接显示器","外接屏","display"),
        .init(.dev,"AI 任务提醒","AI 提醒","bell.badge.fill"),
        .init(.dev,"项目启动器","打开项目","folder"),
        .init(.disks,"硬盘空间与安全弹出","硬盘与弹出","externaldrive"),
        .init(.disks,"查找文件","查找文件","doc.text.magnifyingglass"),
        .init(.disks,"连接的设备","外接设备","cable.connector"),
        .init(.net,"网速与本机 IP","网速与 IP","wifi"),
        .init(.net,"内存使用情况","内存","memorychip"),
        .init(.daily,"鼠标与触控板","滚动方向","computermouse.fill"),
        .init(.daily,"麦克风静音","麦克风","mic.slash"),
        .init(.daily,"单独调节应用音量","应用音量","speaker.wave.2.fill"),
        .init(.daily,"桌面与菜单栏","桌面与菜单栏","desktopcomputer"),
        .init(.daily,"自动切换输入法","输入法","globe"),
        .init(.clips,"屏幕取色","取色","eyedropper"),
        .init(.clips,"剪贴板历史","剪贴板","doc.on.clipboard.fill")
    ]
    static let favorites:[ToolLink] = ["风扇调速","充电上限","AI 提醒","硬盘与弹出","剪贴板","滚动方向","应用音量","查找文件"].compactMap{key in all.first{$0.label==key}}
    static func directory(_ page:Station)->[ToolLink] {all.filter{$0.page==page}}
}
