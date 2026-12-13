import CoreGraphics
import Foundation
@main struct CheckInputs {
    static func main(){
        for wheel in [true,false] { for surface in [true,false] {
            let rule = DailyScroll(wheel:wheel,surface:surface)
            precondition(rule.flip(continuous:false) == wheel && rule.flip(continuous:true) == surface)
        }}
        precondition(DailyScroll.reverse(-15) == 15 && DailyScroll.reverse(.min) == .max)
        precondition(DailyInput.remaining(wall:20,monotonic:0)==0)
        precondition(DailyInput.remaining(wall:-1,monotonic:29)==0)
        precondition(DailyInput.remaining(wall:5.3,monotonic:10)==6)
        precondition(DailyInput.remaining(wall:800,monotonic:5)==5)
        precondition(DailyInput.remaining(wall:31,monotonic:40)==30)
        var requests=0
        let blocked=DailyInput(requestPermission:{requests += 1;return false})
        precondition(requests==0)
        blocked.clean()
        precondition(requests==1 && blocked.remaining==0 && !blocked.message.isEmpty)
        blocked.setScroll(wheel:true)
        precondition(requests==2 && !blocked.scroll.wheel && !blocked.scroll.surface)
        blocked.setScroll(wheel:false)
        blocked.endClean()
        blocked.shutdown()
        precondition(requests==2)
        print("OK cleaning auto-release, clock changes and denied input permissions")
        var rule = DailySwitchRule()
        let set:Set<String> = ["en","zh","ja"]
        precondition(rule.next(current:nil,target:"en",enabled:set)==nil)
        precondition(rule.next(current:"zh",target:"missing",enabled:set)==nil)
        precondition(rule.next(current:"zh",target:"en",enabled:set)=="en")
        precondition(rule.next(current:"en",target:"ja",enabled:set)=="ja")
        precondition(rule.next(current:"ja",target:nil,enabled:set)=="zh")
        _ = rule.next(current:"zh",target:"en",enabled:set)
        precondition(rule.next(current:"ja",target:nil,enabled:set)==nil)
        print("OK input restore, manual override, selectable count",DailyLanguage.available().count)
        precondition(DailyDesktopPreference.key(stage:true)=="HideDesktop")
        precondition(DailyDesktopPreference.key(stage:false)=="StandardHideDesktopIcons")
        let desktop = DailyDesktop(); desktop.refresh()
        print("OK desktop settings read, standard / Stage Manager mapping")
        precondition(DailyShelf.length(closed:false,widths:[1024,1920])==16)
        precondition(DailyShelf.length(closed:true,widths:[1024,1920])>1920)
        precondition(DailyShelf.length(closed:true,widths:[20000])==8192)
        print("OK menu shelf geometry and cap")
        let actual=DailyMicStatus.read()
        print("OK CoreAudio input read",actual.available,actual.supportsMute)
        precondition(!DailyMicStatus().muted)
        print("OK discrete/continuous scroll matrix and reverse")
        // Synthetic event exists only in memory. No tap installation, device reads or event posting.
        if let local=CGEvent(scrollWheelEvent2Source:nil,units:.line,wheelCount:2,wheel1:3,wheel2:-1,wheel3:0) {
            local.setIntegerValueField(.scrollWheelEventIsContinuous,value:0)
            let wheel=DailyScroll(wheel:true,surface:false)
            wheel.apply(local)
            precondition(local.getIntegerValueField(.scrollWheelEventDeltaAxis1) == -3)
            precondition(local.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 1)
            local.setIntegerValueField(.scrollWheelEventIsContinuous,value:1)
            wheel.apply(local)
            precondition(local.getIntegerValueField(.scrollWheelEventDeltaAxis1) == -3)
            print("OK synthetic scroll event, both axes and continuous exemption")
        }
    }
}
