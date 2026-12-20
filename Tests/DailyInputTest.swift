import AppKit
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
        func os(_ major: Int, _ minor: Int) -> SystemPermissions {
            SystemPermissions(.init(majorVersion:major, minorVersion:minor, patchVersion:1))
        }
        precondition(!os(14,1).supportsAppAudio && os(14,2).supportsAppAudio)
        for (major,minor,expected) in [(14,0,"辅助功能"), (26,4,"辅助功能"),
            (27,0,"设备控制和数据访问"), (27,2,"设备控制和数据访问"),
            (27,3,"系统与App保护覆盖"), (27,10,"系统与App保护覆盖"), (28,0,"系统与App保护覆盖")] {
            let policy = os(major,minor)
            precondition(policy.inputPane == expected && policy.inputHelp.contains(expected))
            precondition(policy.settings(.input)?.query == "Privacy_Accessibility")
            precondition(policy.settings(.files)?.query == "Privacy_AllFiles")
            precondition(policy.skippedLocations(7).contains("文件夹") == policy.scopedAccess)
        }
        var versionChecks = 0, legacy = 0, requests = 0, granted = false
        let access = InputAccess(system:{
            versionChecks += 1
            return os(27,legacy == 0 ? 2 : 3)
        },canFilter:{granted},requestFilter:{requests += 1;return true},
          requestLegacy:{legacy += 1;return true})
        precondition(!access.request() && versionChecks == 1 && legacy == 1 && requests == 0)
        precondition(!access.request() && versionChecks == 2 && legacy == 1 && requests == 1)
        granted = true
        precondition(access.request() && versionChecks == 3 && legacy == 1 && requests == 1)
        granted = false
        requests = 0
        let blocked=DailyInput(access:access)
        precondition(requests==0)
        blocked.clean()
        precondition(requests==1 && blocked.remaining==0 && !blocked.message.isEmpty)
        blocked.setScroll(wheel:true)
        precondition(requests==2 && !blocked.scroll.wheel && !blocked.scroll.surface)
        precondition(blocked.needsPermission && blocked.permissionHelp.contains("系统与App保护覆盖"))
        blocked.checkAccess()
        blocked.refreshPermission()
        precondition(blocked.needsPermission && requests==2)
        granted = true
        blocked.refreshPermission()
        precondition(!blocked.needsPermission && !blocked.scroll.wheel && blocked.remaining==0)
        blocked.setScroll(wheel:false)
        blocked.endClean()
        blocked.shutdown()
        precondition(requests==2)
        print("OK version routing, limited access, no repeated prompts, cleaning timeouts and denied input")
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
        // A CGEvent line change may also rewrite the point and fixed deltas.
        // Check the deltas an application sees, including both axes and exact travel.
        func deltas(_ event:CGEvent) -> [Double] {
            let n=NSEvent(cgEvent:event.copy()!)!
            return [Double(n.scrollingDeltaY), Double(n.scrollingDeltaX),
                    Double(n.deltaY), Double(n.deltaX),
                    Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis1)),
                    Double(event.getIntegerValueField(.scrollWheelEventDeltaAxis2)),
                    Double(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)),
                    Double(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)),
                    event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1),
                    event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)]
        }
        var checked=0
        for unit:CGScrollEventUnit in [.line,.pixel] {
            for y:Int32 in [-17,-3,-1,0,1,3,17] {
                for x:Int32 in [-3,0,3] {
                    for wheel in [false,true] { for surface in [false,true] {
                        let event=CGEvent(scrollWheelEvent2Source:nil,units:unit,wheelCount:2,wheel1:y,wheel2:x,wheel3:0)!
                        let before=deltas(event)
                        let enabled = unit == .line ? wheel : surface
                        let setting=DailyScroll(wheel:wheel,surface:surface)
                        setting.apply(event)
                        precondition(deltas(event) == (enabled ? before.map { -$0 } : before))
                        precondition(event.getIntegerValueField(.scrollWheelEventIsContinuous) == (unit == .pixel ? 1 : 0))
                        setting.apply(event)
                        precondition(deltas(event) == before)
                        checked+=1
                    }}
                }
            }
        }
        print("OK",checked,"wheel / surface combinations, AppKit directions, distance and round trip")
    }
}
