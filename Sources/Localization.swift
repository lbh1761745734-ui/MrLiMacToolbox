import SwiftUI

// Keep the original identifiers in model state, storage and navigation. Only
// translate at the point of display. No text ever leaves the computer.
struct InterfaceChoice: Identifiable {
    let id: String
    let name: String
    init(_ id:String,_ name:String){ self.id=id; self.name=name }
}

private struct MessageTemplate {
    let regex:NSRegularExpression
    let value:String
    init?(_ key:String, _ string:String) {
        let pieces=key.components(separatedBy:"{1}")
        guard pieces.count==2 else {return nil}
        let parts=[pieces[0]]+pieces[1].components(separatedBy:"{2}")
        let pattern=parts.map(NSRegularExpression.escapedPattern(for:)).joined(separator:"(.+?)")
        guard let regex=try? NSRegularExpression(pattern:"^"+pattern+"$") else {return nil}
        self.regex=regex; value=string
    }
    func render(_ input:String, words:[String:String])->String? {
        guard let result=regex.firstMatch(in:input,range:NSRange(input.startIndex...,in:input)) else {return nil}
        var text=value
        for i in 1..<result.numberOfRanges {
            guard let r=Range(result.range(at:i),in:input) else {return nil}
            let argument=String(input[r])
            text=text.replacingOccurrences(of:"{\(i)}",with:words[argument] ?? argument)
        }
        return text
    }
}

private struct MessageCatalog {
    var words=[String:String]()
    var formats=[MessageTemplate]()
    var fragments=[String]()
    init(_ code:String) {
        guard code != "zh-Hans" else {return}
        for lang in (code == "en" ? ["en"] : ["en",code]) {
            guard let path=Bundle.main.url(forResource:lang,withExtension:"json",subdirectory:"Locales"),
                  let data=try? Data(contentsOf:path),
                  let messages=try? JSONDecoder().decode([String:String].self,from:data) else {continue}
            words.merge(messages){ _, new in new }
        }
        let keys=words.keys.sorted { $0.count > $1.count }
        formats=keys.compactMap{MessageTemplate($0,words[$0]!)}
        fragments=keys.filter{!$0.contains("{1}") && !$0.isEmpty}
    }
    func text(_ input:String)->String {
        if words.isEmpty || input.isEmpty {return input}
        if let exact=words[input] {return exact}
        guard input.unicodeScalars.contains(where:{(0x3400...0x9fff).contains($0.value)}) else {return input}
        for format in formats {
            if let result=format.render(input,words:words) {return result}
        }
        // Some status lines contain several independent readings and units.
        var result=input
        for key in fragments where result.contains(key) {
            guard let value=words[key] else {continue}
            result=result.replacingOccurrences(of:key,with:value)
        }
        return result
    }
}

final class InterfaceLanguage: ObservableObject {
    static let choices:[InterfaceChoice]=[
        .init("system","跟随系统"), .init("zh-Hans","简体中文"), .init("zh-Hant","繁體中文"),
        .init("en","English"), .init("ja","日本語"), .init("ko","한국어"), .init("es","Español"),
        .init("fr","Français"), .init("de","Deutsch"), .init("it","Italiano"),
        .init("pt-BR","Português (Brasil)"), .init("ru","Русский"), .init("ar","العربية"),
        .init("hi","हिन्दी"), .init("id","Bahasa Indonesia"), .init("tr","Türkçe"),
        .init("vi","Tiếng Việt"), .init("th","ไทย"), .init("nl","Nederlands"), .init("pl","Polski")
    ]
    static let shared=InterfaceLanguage()
    static let key="InterfaceLanguage"
    @Published private(set) var selection:String
    var code:String { selection == "system" ? systemCode : selection }
    var direction:LayoutDirection {code=="ar" ? .rightToLeft : .leftToRight}
    var onChange:(()->Void)?
    private let systemCode:String
    private let lock=NSLock()
    private var catalog:MessageCatalog
    static func supported(_ preferred:[String])->String {
        for item in preferred {
            let normalized=item.lowercased().replacingOccurrences(of:"_",with:"-")
            let segments=normalized.components(separatedBy:"-")
            if segments[0]=="zh" {
                if segments.contains("hans"){return "zh-Hans"}
                return segments.contains(where:{["hant","tw","mo","hk"].contains($0)}) ? "zh-Hant":"zh-Hans"
            }
            if let hit=choices.dropFirst().first(where:{$0.id.lowercased().components(separatedBy:"-")[0]==segments[0]}) {return hit.id}
        }
        return "en"
    }
    private init(){
        let preferred=Self.supported(Locale.preferredLanguages)
        systemCode=preferred
        let saved=UserDefaults.standard.string(forKey:Self.key) ?? "system"
        let valid=Self.choices.contains(where:{$0.id==saved}) ? saved:"system"
        selection=valid
        catalog=MessageCatalog(valid=="system" ? preferred:valid)
    }
    func choose(_ id:String) {
        guard Self.choices.contains(where:{$0.id==id}), id != selection else {return}
        let next=MessageCatalog(id=="system" ? systemCode:id)
        lock.lock(); catalog=next; lock.unlock()
        #if !ARTBOARD
        UserDefaults.standard.set(id,forKey:Self.key)
        #endif
        selection=id
        onChange?()
    }
    func text(_ source:String)->String {
        lock.lock()
        let current=catalog
        lock.unlock()
        return current.text(source)
    }
    static func migratePreferences() {
        // The preview used a separate identifier. Only carry over preferences,
        // never temporary service state, permissions, clipboard or session data.
        let prefs=UserDefaults.standard
        guard Bundle.main.bundleIdentifier == "com.lixiansheng.MacToolbox",
              !CommandLine.arguments.contains("--verify-startup"),
              !prefs.bool(forKey:"migratedReviewPrefs") else{return}
        if let old=prefs.persistentDomain(forName:"com.lixiansheng.MacToolbox.review") {
            for k in ["finish","protect","threshold","sound","stripEnabled","watchNet","watchMemory","limitGB","Box.language.rules","dev.projects","dev.aiAlerts"] where prefs.object(forKey:k)==nil {
                if let value=old[k] {prefs.set(value,forKey:k)}
            }
        }
        prefs.set(true,forKey:"migratedReviewPrefs")
    }
}

func tr(_ text:String)->String { InterfaceLanguage.shared.text(text) }

// Escape localized prompt text as an AppleScript literal, separately from the command.
func applePrompt(_ text:String)->String {
    tr(text).replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
        .replacingOccurrences(of:"\n",with:" ").replacingOccurrences(of:"\r",with:" ")
}
