import SwiftUI
import AppKit

struct LanguageMenu:View {
    @ObservedObject private var language=InterfaceLanguage.shared
    var compact=false
    @LocalState private var showing=false
    var body:some View {
        Button {showing.toggle()} label: {
            HStack(spacing:7) {
                Image(systemName:"globe").font(.system(size:15,weight:.medium)).foregroundStyle(Color.brass).frame(width:21)
                Text(tr("语言")).lineLimit(1)
                if !compact {
                    Spacer(minLength:4)
                    let selection=InterfaceLanguage.choices.first{$0.id==language.selection}
                    Text(verbatim:language.selection=="system" ? tr("跟随系统"):selection?.name ?? "")
                        .foregroundStyle(Color.patina).lineLimit(1)
                }
                Image(systemName:"chevron.down").font(.caption)
                if compact {Spacer(minLength:0)}
            }.frame(minHeight:27).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle()).font(.system(size:13,weight:.semibold)).foregroundStyle(Color.ecru)
        .accessibilityLabel(tr("语言")).help("Language · "+tr("语言"))
        .popover(isPresented:$showing,arrowEdge:compact ? .trailing:.bottom) {
            LanguageChoices { showing=false }
        }
    }
}

struct LanguageChoices:View {
    @ObservedObject private var language=InterfaceLanguage.shared
    let dismiss:()->Void
    var body:some View {
        LazyVGrid(columns:[GridItem(.flexible()), GridItem(.flexible())],spacing:4) {
            ForEach(InterfaceLanguage.choices) { choice in
                let selected=language.selection==choice.id
                Button {
                    dismiss()
                    language.choose(choice.id)
                } label: {
                    HStack(spacing:5) {
                        Text(verbatim:choice.id=="system" ? tr("跟随系统"):choice.name)
                            .lineLimit(1).minimumScaleFactor(0.72)
                        Spacer(minLength:1)
                        if selected {Image(systemName:"checkmark")}
                    }
                    .font(.system(size:13,weight:selected ? .bold:.medium))
                    .padding(.horizontal,9).frame(height:30)
                    .foregroundStyle(selected ? Color.petrol : Color.ecru)
                    .background(selected ? Color.ecru : Color.white.opacity(0.05),in:RoundedRectangle(cornerRadius:6))
                    .contentShape(Rectangle())
                }.buttonStyle(PressStyle()).accessibilityAddTraits(selected ? .isSelected:[])
            }
        }.frame(width:346).padding(12).background(Color.petrol)
    }
}

enum Guide {
    static func url(chinese:Bool)->URL? {
        Bundle.main.url(forResource:chinese ? "User-Guide-zh-Hans" : "User-Guide-en",withExtension:"pdf")
    }
    static func open(){
        let chinese=InterfaceLanguage.shared.code.hasPrefix("zh")
        if let file=url(chinese:chinese) ?? url(chinese:!chinese) {NSWorkspace.shared.open(file)}
    }
}

@MainActor struct PreferencesStrip:View {
    @ObservedObject private var updates=Updates.shared
    var body:some View {
        VStack(spacing:11) {
            HStack(spacing:18){
                LanguageMenu().frame(maxWidth:.infinity)
                if Guide.url(chinese:true) != nil || Guide.url(chinese:false) != nil {
                    Button(action:Guide.open) {Label(tr("使用说明"),systemImage:"book")}
                        .buttonStyle(PressStyle()).foregroundStyle(Color.brass)
                }
            }
            Divider().overlay(Color.brass.opacity(0.35))
            HStack(spacing:10) {
                Toggle(tr("自动更新"),isOn:$updates.automatic).toggleStyle(.switch).controlSize(.small)
                    .help(tr("有新版本时自动下载，退出后安装。"))
                Spacer(minLength:3)
                Button {updates.check()} label:{Label(tr("检查更新"),systemImage:"arrow.clockwise")}
                    .buttonStyle(TinStyle()).disabled(!updates.canCheck)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .font(.system(size:13,weight:.semibold)).padding(.horizontal,14).padding(.vertical,12)
        .background(Color.black.opacity(0.20),in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.brass.opacity(0.4)))
        .padding(.horizontal,21).padding(.top,16).environment(\.colorScheme,.dark)
    }
}
