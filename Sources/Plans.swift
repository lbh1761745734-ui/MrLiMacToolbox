import Foundation

enum Station:String,CaseIterable {
    case home="合盖工作",dev="开发工具",engine="风扇与电池",disks="硬盘与文件",net="网速与内存",daily="鼠标与声音",clips="剪贴板与取色"
    var symbol:String { switch self{
    case .home:return "switch.2"
    case .dev:return "terminal.fill"
    case .engine:return "fanblades.fill"
    case .disks:return "externaldrive.fill"
    case .net:return "waveform.path.ecg"
    case .daily:return "keyboard"
    case .clips:return "eyedropper.halffull"
    }}
    var line:String { switch self {
    case .home:return "WORKBENCH"
    case .dev:return "DEVELOPER"
    case .engine:return "ENGINE ROOM"
    case .disks:return "MEDIA LAB"
    case .net:return "SIGNAL METER"
    case .daily:return "DESKTOP"
    case .clips:return "CLIP STUDIO"
    }}
}
