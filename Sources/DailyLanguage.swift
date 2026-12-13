import AppKit
import Carbon

struct DailySource: Hashable {
    let id:String
    let name:String
}
struct DailySwitchRule {
    private(set) var requested:String?
    private var original:String?
    mutating func next(current:String?, target:String?, enabled:Set<String>) -> String? {
        // Respect a manual change instead of restoring over it.
        if current != requested { original = nil; requested = nil }
        guard current != nil else {return nil}
        if let target,enabled.contains(target) {
            if requested == nil { original = current }
            requested = target
            return target == current ? nil : target
        }
        defer { original = nil; requested = nil }
        guard let original, original != current, enabled.contains(original) else { return nil }
        return original
    }
}

final class DailyLanguage:ObservableObject {
    @Published private(set) var enabled = false
    @Published private(set) var apps:[DailySource] = []
    @Published private(set) var sources:[DailySource] = []
    @Published private(set) var rules:[String:String] = UserDefaults.standard.dictionary(forKey:"Box.language.rules") as? [String:String] ?? [:]
    @Published var selectedApp = ""
    @Published var selectedSource = ""
    @Published var message = ""
    private var observer:NSObjectProtocol?
    private var state = DailySwitchRule()

    private static func property(_ source:TISInputSource, _ key:CFString) -> String? {
        guard let value = TISGetInputSourceProperty(source,key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String
    }
    private static func choices() -> [TISInputSource] {
        let query = [kTISPropertyInputSourceCategory as String:kTISCategoryKeyboardInputSource as Any,
                     kTISPropertyInputSourceIsSelectCapable as String:true,
                     kTISPropertyInputSourceIsEnabled as String:true] as CFDictionary
        guard let list = TISCreateInputSourceList(query,false)?.takeRetainedValue() else { return [] }
        return list as? [TISInputSource] ?? []
    }
    static func available() -> [DailySource] {
        choices().compactMap { s in
            guard let id = property(s,kTISPropertyInputSourceID) else { return nil }
            return DailySource(id:id,name:property(s,kTISPropertyLocalizedName) ?? id)
        }
    }
    func refresh() {
        var seen = Set<String>()
        apps = NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular,let id = app.bundleIdentifier,
                  id != Bundle.main.bundleIdentifier,seen.insert(id).inserted else { return nil }
            return DailySource(id:id,name:app.localizedName ?? id)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        sources = Self.available()
        if !apps.contains(where:{$0.id == selectedApp}) { selectedApp = apps.first?.id ?? "" }
        if !sources.contains(where:{$0.id == selectedSource}) { selectedSource = sources.first?.id ?? "" }
    }
    func switchAuto(_ on:Bool) {
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observer = nil
        enabled = on && !rules.isEmpty
        message = ""
        guard enabled else { apply(nil); return }
        observer = NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didActivateApplicationNotification,object:nil,queue:.main) { [weak self] note in
            guard let self, self.enabled else { return }
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self.apply(app?.bundleIdentifier)
        }
    }
    func save() {
        guard !selectedApp.isEmpty,!selectedSource.isEmpty else { return }
        guard !NSRunningApplication.runningApplications(withBundleIdentifier:selectedApp).isEmpty,
              Self.available().contains(where:{$0.id==selectedSource}) else {
            refresh();message="应用或输入法已变，请重新选择。";return
        }
        message=""
        rules[selectedApp] = selectedSource
        persist()
        if !enabled { switchAuto(true) }
    }
    func remove(_ id:String) {
        rules.removeValue(forKey:id)
        persist()
        if rules.isEmpty { switchAuto(false) }
    }
    private func persist() { UserDefaults.standard.set(rules,forKey:"Box.language.rules") }
    private func apply(_ app:String?) {
        let target = app.flatMap { rules[$0] }
        if target == nil && state.requested == nil { return }
        let sources = Self.choices()
        let keys = Set(sources.compactMap { Self.property($0,kTISPropertyInputSourceID) })
        let now = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        let current = now.flatMap { Self.property($0,kTISPropertyInputSourceID) }
        guard current != nil else {
            state=DailySwitchRule()
            message="无法确认当前输入法，已跳过切换。";return
        }
        message = target.map{ keys.contains($0) ? "" : "指定输入法不可用，请重新选择。" } ?? ""
        let previous=state
        guard let next = state.next(current:current,target:target,enabled:keys),
              let selected = sources.first(where:{ Self.property($0,kTISPropertyInputSourceID) == next }) else { return }
        if TISSelectInputSource(selected) != noErr {
            state=previous
            message = "没能切换输入法，请检查当前应用是否允许。"
        }
    }
    func shutdown() { if enabled { switchAuto(false) } }
}
