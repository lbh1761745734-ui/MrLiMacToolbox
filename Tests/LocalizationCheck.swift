import SwiftUI
@main struct LocalizationCheck {
    static func main() throws {
        let lang=InterfaceLanguage.shared
        precondition(InterfaceLanguage.supported(["zh_HK"])=="zh-Hant")
        precondition(InterfaceLanguage.supported(["zh-Hans-CN"])=="zh-Hans")
        precondition(InterfaceLanguage.supported(["pt-PT"])=="pt-BR")
        precondition(InterfaceLanguage.supported(["unknown","ja-JP"])=="ja")
        precondition(InterfaceLanguage.supported(["xyz"])=="en")
        let choices=InterfaceLanguage.choices.filter{$0.id != "system"}
        precondition(Set(choices.map(\.id)).count==19)
        for item in choices {
            lang.choose(item.id)
            precondition(lang.code==item.id)
            precondition(lang.direction == (item.id=="ar" ? LayoutDirection.rightToLeft : .leftToRight))
            if item.id != "zh-Hans" && item.id != "zh-Hant" {
                precondition(tr("关于与联系") != "关于与联系")
                precondition(tr("自动更新") != "自动更新")
                precondition(tr("风扇 2").contains("2"))
                let count=tr("已查 890 个文件，找到 57 个")
                precondition(count.contains("890") && count.contains("57") && !count.contains("已查"))
                precondition(!count.contains("{1}"))
                for name in ["辅助功能","设备控制和数据访问","系统与App保护覆盖"] {
                    let hint=tr("请在「隐私与安全 → \(name)」中允许工具箱，再试一次。")
                    precondition(hint.contains(tr(name)) && !hint.contains("{1}") && !hint.contains("请在"))
                }
                let skipped=tr("已跳过 42 处没有权限的位置。可以只允许访问需要的文件夹。")
                precondition(skipped.contains("42") && !skipped.contains("{1}") && !skipped.contains("已跳过"))
            }
            precondition(tr("2026 / Ω") == "2026 / Ω")
            print("PASS",item.id,tr("语言"),tr("检查更新"))
        }
        lang.choose("en")
        precondition(tr("选择项目")=="Choose project" || tr("选择项目")=="Choose Project")
        precondition(tr("主题 · 经典")=="Theme · Classic")
        precondition(tr("风扇 2")=="Fan 2")
        lang.choose("../unknown")
        precondition(lang.code=="en")
        lang.choose("zh-Hans")
        precondition(tr("检查更新")=="检查更新")
        print("PASS 19 languages, dynamic data, Arabic RTL, fallback and switching")
    }
}
