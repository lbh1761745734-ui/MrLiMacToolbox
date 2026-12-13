import AppKit

struct DailyDesktopPreference {
    static func key(stage:Bool)->String { stage ? "HideDesktop" : "StandardHideDesktopIcons" }
    static func read(_ key:String)->Bool {
        let domain="com.apple.WindowManager" as CFString
        return (CFPreferencesCopyAppValue(key as CFString,domain) as? Bool) ?? false
    }
    static func write(_ key:String,_ value:Bool)->Bool {
        let domain="com.apple.WindowManager" as CFString
        CFPreferencesSetAppValue(key as CFString, value as CFBoolean,domain)
        return CFPreferencesAppSynchronize(domain) && read(key) == value
    }
}

final class DailyDesktop:ObservableObject {
    @Published private(set) var hidden=false
    @Published private(set) var stage=false
    @Published private(set) var message=""
    func refresh() {
        let stage=DailyDesktopPreference.read("GloballyEnabled")
        let hidden=DailyDesktopPreference.read(DailyDesktopPreference.key(stage:stage))
        if self.stage != stage { self.stage = stage }
        if self.hidden != hidden { self.hidden = hidden }
    }
    func setHidden(_ hide:Bool) {
        refresh()
        let changed=DailyDesktopPreference.write(DailyDesktopPreference.key(stage:stage),hide)
        refresh()
        message = changed && hidden == hide ? "已更新桌面设置，退出工具箱后仍保留。若显示未变，请在「桌面与程序坞」中核对。" : "未能保存，请在系统设置的「桌面与程序坞」中调整。"
    }
}

// Uses only this app's status items. Third-party icons keep their native positions.
final class DailyShelf:NSObject,ObservableObject {
    @Published private(set) var installed = false
    @Published private(set) var closed = false
    private var handle:NSStatusItem?
    private var divider:NSStatusItem?
    static func length(closed:Bool, widths:[CGFloat])->CGFloat {
        closed ? min(8192,max(600,(widths.max() ?? 1600)+48)) : 16
    }
    func setEnabled(_ enable:Bool) {
        guard enable != installed else { return }
        if !enable { shutdown();return }
        let handle=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        handle.autosaveName="MrLi.Shelf.Handle"
        handle.button?.target=self
        handle.button?.action=#selector(fold)
        self.handle=handle
        let divider=NSStatusBar.system.statusItem(withLength:16)
        divider.autosaveName="MrLi.Shelf.Divider"
        divider.button?.target=self
        divider.button?.action=#selector(fold)
        self.divider=divider
        installed=true
        NotificationCenter.default.addObserver(self,selector:#selector(layout),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        layout()
    }
    @objc func fold() {
        guard installed else { return }
        closed.toggle()
        layout()
    }
    @objc private func layout() {
        let title=closed ? "展开菜单栏" : "收起分隔线左侧的图标"
        handle?.button?.image=NSImage(systemSymbolName:closed ? "chevron.left" : "chevron.right",accessibilityDescription:title)
        handle?.button?.toolTip=tr(title)
        divider?.button?.title=closed ? "" : "┃"
        divider?.button?.toolTip=tr("按住 ⌘ 键拖动分隔线，左侧为收纳区")
        divider?.length=Self.length(closed:closed,widths:NSScreen.screens.map{$0.frame.width})
    }
    func shutdown() {
        NotificationCenter.default.removeObserver(self)
        if let divider { divider.length=16; NSStatusBar.system.removeStatusItem(divider) }
        if let handle { NSStatusBar.system.removeStatusItem(handle) }
        divider=nil;handle=nil;closed=false;installed=false
    }
}
