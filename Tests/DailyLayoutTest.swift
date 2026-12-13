import AppKit
import SwiftUI

@main struct DailyViewCheck {
    static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let model=DailyModel()
        let view=DailyPanel(model:model).frame(width:788).fixedSize(horizontal:false,vertical:true)
            .environment(\.colorScheme,.dark)
        let host=NSHostingView(rootView:view)
        let size=host.fittingSize
        precondition(size.width == 788 && size.height > 400)
        precondition(!model.mic.showIcon && !model.shelf.installed && !model.language.enabled &&
                     !model.mix.watching && model.input.remaining == 0 &&
                     !model.input.scroll.wheel && !model.input.scroll.surface)
        model.mic.setIcon(false)
        model.mic.refresh()
        precondition(!model.mic.showIcon)
        model.shutdown()
        print("OK panel fits / no intrusive startup controls", size)
    }
}
