import AppKit
import SwiftUI

enum EngineFanMode:String,CaseIterable {
    case system="系统",maximum="最大",manual="手动",custom="自定义"

    /// The helper clamps the target to each fan's own limit, including the
    /// faster fan on machines with asymmetric rotors. System mode never boosts.
    func recipe(rpm:Int,point:Int,curve:EngineCoolingRecipe.Mode)->EngineCoolingRecipe? {
        switch self {
        case .system:return nil
        case .maximum:return EngineCoolingRecipe(.manual,rpm:8000,point:62)
        case .manual:return EngineCoolingRecipe(.manual,rpm:rpm,point:62)
        case .custom:
            guard curve == .creator || curve == .render else {return nil}
            return EngineCoolingRecipe(curve,rpm:2600,point:point)
        }
    }
}

struct EngineReadout {
    var fans:[EngineFan]=[]
    var cpu:Double?
    var gpu:Double?
    var battery:Double?
    var ssd:Double?
    var power=EngineBattery()
    var watts:[Double]=[]
    var low:Bool?
    var options:[Int]=[]
    var limit:Int?
    var stamp=Date.distantPast
}

final class EngineModel:ObservableObject {
    @Published private(set) var data=EngineReadout()
    @Published private(set) var competing=false
    @Published private(set) var lease:EngineLease?
    @Published var fanMode:EngineFanMode = .system
    @Published var preset:EngineCoolingRecipe.Mode = .creator
    @Published var rpm=2600.0
    @Published var point=62.0
    @Published var coolingNote=""
    @Published var powerNote=""
    @Published var chargeNote=""
    @Published var screens=[EngineDisplay]()
    @Published var screenNote="接好显示器后点「查找显示器」。需要显示器支持 DDC/CI。"
    @Published var busBusy=false
    @Published var powerBusy=false
    @Published var chargeBusy=false
    private var pending=false
    private var disposed=false
    private var reads=0
    private let sampleQueue=DispatchQueue(label:"li.engine.sensors",qos:.utility)
    private let busQueue=DispatchQueue(label:"li.engine.screen",qos:.userInitiated)
    private var sensor:EngineSMC?
    var minSpeed:Double {Double(max(1500,data.fans.map{$0.min}.max() ?? 1500))}
    var maxSpeed:Double {Double(min(8000,data.fans.map{$0.max}.min() ?? 5000))}
    var controlsLocked:Bool {authorizing || lease != nil}
    var boostBlocked:Bool {controlsLocked || coolingObstacle != nil || mustRestore || fanMode == .system || (fanMode == .manual && minSpeed>maxSpeed)}
    var restoring:Bool {lease != nil && (interrupted || lease?.request.action == .restore)}
    @Published private(set) var fanInstalled=EngineAccess.ready
    @Published private(set) var fanPresent=EngineAccess.hasFiles
    @Published private(set) var authorizing=false
    @Published private(set) var activeBoost=false
    @Published private(set) var testing=false
    @Published private var interrupted=false
    // A second start immediately after spin-down can return the requested
    // targets but zero actual RPM for longer than the stall watchdog allows.
    @Published private(set) var retryIn=0
    private var holdUntil:TimeInterval=0
    private func settleAfterStop() {
        let until=ProcessInfo.processInfo.systemUptime+15
        holdUntil=until
        func count() {
            guard !disposed,holdUntil==until else {return}
            retryIn=max(0,Int(ceil(until-ProcessInfo.processInfo.systemUptime)))
            if retryIn>0 {DispatchQueue.main.asyncAfter(deadline:.now()+1,execute:count)}
        }
        count()
    }
    var trialObstacle:String? {
        if let issue=coolingObstacle {return issue}
        return EngineTrial.obstacle(data.fans,chip:EngineSMC.chip,hot:max(data.cpu ?? 100,data.gpu ?? 100))
    }
    private let sealOK=EngineLease.sealed
    var manualFans:[Int] {data.fans.filter{$0.mode==1}.map{$0.id+1}}
    var mustRestore:Bool { !manualFans.isEmpty }
    var fanProblem:String? {
        if competing {return "请先在其他风扇软件里恢复自动调速，再退出那个软件。"}
        if data.stamp == .distantPast {return "正在检查风扇…"}
        guard !data.fans.isEmpty else {return "没有读到风扇。"}
        guard EngineCoolingRecipe.supported(EngineSMC.chip,data.fans) else {return "这台电脑暂时无法安全调速。"}
        guard EngineAccess.permissionsVisible else {return "当前账户无法查看调速权限，请联系这台电脑的管理员。"}
        guard sealOK else {return "调速组件缺失或已更改，请重新安装工具箱。"}
        return nil
    }
    var coolingObstacle:String? {
        if let reason=fanProblem {return reason}
        if retryIn>0 {return "风扇刚交回系统，\(retryIn) 秒后可以再次调速。"}
        guard let cpu=data.cpu,let gpu=data.gpu else {return "暂时读不到温度，稍后再试。"}
        guard (8..<90).contains(max(cpu,gpu)),ProcessInfo.processInfo.thermalState != .serious,
              ProcessInfo.processInfo.thermalState != .critical else {return "电脑温度过高，先让系统调速。"}
        return nil
    }
    var fanStatus:String {
        if authorizing {return "等待授权"}
        if competing {return "其他软件在运行"}
        if restoring {return "正在恢复自动"}
        if testing {return "试转中"}
        if lease != nil {
            guard activeBoost else {return "正在启动"}
            return fanMode == .custom ? preset.title+"调速中":fanMode.rawValue+"调速中"
        }
        if data.stamp == .distantPast {return "检查中"}
        if fanProblem != nil {return "暂不可用"}
        return mustRestore ? (manualFans.count==1 ? "挡位不一致":"手动挡"):"系统自动"
    }
    var fanExplanation:String {
        if let issue=fanProblem {return issue}
        if restoring {return "正在确认两台风扇的挡位。"}
        if testing {return "试转目标 2,800 转/分，结束后恢复自动。"}
        if lease != nil {return "30 分钟后或退出工具箱时恢复自动。"}
        if authorizing {return "请在系统窗口确认。"}
        if mustRestore {
            if manualFans.count==1 {
                return "风扇 \(manualFans[0]) 仍在手动挡，请先恢复自动。"
            }
            return "两台风扇都在手动挡。请先退出其他调速软件，再恢复自动。"
        }
        if let issue=coolingObstacle {return issue}
        switch fanMode {
        case .system:return trialObstacle ?? "由系统按温度调速。温度低时，风扇可能停转。"
        case .maximum:return "两台风扇各自全速运行，噪声会变大。30 分钟后恢复自动。"
        case .manual:
            if minSpeed>maxSpeed {return "两台风扇转速范围不同，暂时不能同步调节。"}
            return "同时调节两台风扇。温度高时会自动提速，30 分钟后恢复自动。"
        case .custom:return (preset == .creator ? "创作时平缓提速。":"渲染时提速更快。")+"30 分钟后恢复自动。"
        }
    }
    init() {tick()}
    func tick(){
        guard !disposed else {return}
        let conflict=EngineLease.competing
        if competing != conflict {competing=conflict}
        if let lease {
            if competing {interrupted=true;lease.cancel()}
            else {lease.heartbeat()}
        }
        guard !pending else {return}
        pending=true
        let extended=reads % 15==0,healthCheck=reads % 900==0
        let old=data,observedLease=lease
        reads+=1
        sampleQueue.async { [weak self] in
            guard let self else {return}
            var sample=old
            if self.sensor == nil {self.sensor=EngineSMC()}
            if let smc=self.sensor {
                sample.cpu=smc.hottest(smc.cpuKeys)
                sample.gpu=smc.hottest(smc.gpuKeys)
                sample.ssd=smc.hottest(["TH0a","TH0b","TH0x"])
                sample.battery=smc.hottest(["TB0T","TB1T","TB2T"])
                sample.fans=smc.fans
            }
            sample.power=EngineBattery.read(health:healthCheck ? EngineBattery.capacityHealth():old.power.health)
            if let n=sample.power.systemWatts {
                sample.watts=Array((sample.watts+[n]).suffix(60))
            }
            if extended {
                sample.low=EnginePower.mode()
                let charge=EngineCharge()
                sample.options=charge?.limits ?? []
                sample.limit=charge?.current
            }
            sample.stamp=Date()
            let result=sample
            DispatchQueue.main.async {
                self.pending=false
                guard !self.disposed else {return}
                // A delayed pre-stop sample must not replace the final readback.
                guard self.lease === observedLease else {self.tick();return}
                self.data=result
                if !self.testing && !self.interrupted && self.lease?.request.recipe != nil && !self.activeBoost && result.fans.count==2 && result.fans.allSatisfy({$0.mode==1 && $0.rpm>0}) {
                    self.activeBoost=true
                    self.coolingNote=""
                }
                if self.minSpeed<=self.maxSpeed {self.rpm=min(self.maxSpeed,max(self.minSpeed,self.rpm))}
            }
        }
    }
    func shutdown(){disposed=true;lease?.cancel()}
    private func ask(_ title:String,_ body:String)->Bool {
        let alert=NSAlert()
        alert.messageText=tr(title)
        alert.informativeText=tr(body)
        alert.addButton(withTitle:tr("继续"))
        alert.addButton(withTitle:tr("取消"))
        return alert.runModal() == .alertFirstButtonReturn
    }
    func selectFanMode(_ choice:EngineFanMode) {
        guard !controlsLocked else {return}
        fanMode=choice
        coolingNote=""
    }
    func testCooling(){ requestCooling(restoreOnly:false,trial:true) }
    func startCooling(){
        guard !boostBlocked else {return}
        requestCooling(restoreOnly:false)
    }
    func restoreCooling(){
        if lease != nil {stopCooling();return}
        if mustRestore {requestCooling(restoreOnly:true)}
        else {selectFanMode(.system)}
    }
    private func refreshGrant() {
        fanInstalled=EngineAccess.ready
        fanPresent=EngineAccess.hasFiles
    }
    func revokeCooling() {
        guard !authorizing,lease==nil,!disposed,fanPresent else {return}
        authorizing=true
        coolingNote="正在撤销授权…"
        DispatchQueue.global(qos:.userInitiated).async {
            let ok=EngineAccess.configure(remove:true)
            DispatchQueue.main.async {
                self.authorizing=false
                self.refreshGrant()
                self.coolingNote=ok ? "调速授权已撤销。" : "没有撤销授权。请确认风扇已恢复自动，再试一次。"
            }
        }
    }
    #if ARTBOARD
    var testedAction:EngineRequest.Action?
    var testedTrial=false
    var testedRecipe:EngineCoolingRecipe?
    #endif
    private func requestCooling(restoreOnly:Bool,trial:Bool=false) {
        guard lease==nil,!disposed,!authorizing else {return}
        if let issue=restoreOnly ? fanProblem:coolingObstacle {coolingNote=issue;return}
        if trial,let issue=trialObstacle {coolingNote=issue;return}
        let recipe:EngineCoolingRecipe?
        if restoreOnly {recipe=nil}
        else if trial {recipe=EngineTrial.recipe}
        else {
            guard !mustRestore,let option=fanMode.recipe(rpm:Int(rpm),point:Int(point),curve:preset) else {return}
            recipe=option
        }
        let action:EngineRequest.Action=restoreOnly ? .restore:.boost
        #if ARTBOARD
        testedRecipe=recipe
        testedTrial=trial
        testedAction=action
        return
        #else
        if !EngineAccess.ready {
            authorizing=true
            coolingNote="请在系统窗口确认。工具箱不会保存密码。"
            DispatchQueue.global(qos:.userInitiated).async {
                let ok=EngineAccess.configure(remove:false)
                DispatchQueue.main.async {
                    self.authorizing=false
                    self.refreshGrant()
                    guard ok,self.fanInstalled else {self.coolingNote="没有取得调速授权。请再试一次。";return}
                    self.beginCooling(action,recipe:recipe,trial:trial)
                }
            }
        } else {
            beginCooling(action,recipe:recipe,trial:trial)
        }
        #endif
    }
    private func beginCooling(_ action:EngineRequest.Action,recipe:EngineCoolingRecipe?,trial:Bool){
        guard !disposed,lease==nil,!EngineLease.competing else {coolingNote="请先退出其他调速软件。";return}
        let restoreOnly=action == .restore
        if let issue=restoreOnly ? fanProblem:coolingObstacle {coolingNote=issue;return}
        if trial,let issue=trialObstacle {coolingNote=issue;return}
        guard restoreOnly || !mustRestore else {coolingNote="挡位已变化，请先恢复自动。";return}
        guard let session=EngineLease(action,recipe:recipe) else {coolingNote="无法开始调速，请重试。";return}
        activeBoost=false
        interrupted=false
        testing=trial
        lease=session
        coolingNote=restoreOnly ? "正在恢复自动调速…":"正在检查两台风扇…"
        DispatchQueue.global(qos:.userInitiated).async {
            let report=trial ? EngineTrial.run(session) { readings,remaining in
                DispatchQueue.main.async {
                    guard self.lease === session,!self.interrupted,!self.disposed else {return}
                    self.data.fans=readings
                    self.activeBoost=readings.count==2 && readings.allSatisfy{$0.mode==1 && $0.rpm>0}
                    self.coolingNote="还剩 \(remaining) 秒"
                }
            }:nil
            let status=report?.status ?? session.start()
            session.cancel()
            let finalFans=report?.final ?? EngineSMC()?.fans ?? []
            DispatchQueue.main.async {
                guard self.lease === session else {return}
                self.testing=false
                self.lease=nil
                self.activeBoost=false
                self.refreshGrant()
                self.data.fans=finalFans
                let automatic=EngineCoolingRecipe.compatible(EngineSMC.chip,finalFans)
                if !trial && automatic {self.fanMode = .system}
                if automatic && !restoreOnly && [0,16,17,18].contains(status) {self.settleAfterStop()}
                switch status {
                case 0:self.coolingNote=automatic ? "两台风扇都已恢复自动。":"未确认自动挡，请检查风扇状态。"
                case 1,7,10:self.coolingNote="调速组件未能启动。请撤销调速授权，再重新开启。"
                case 8:self.coolingNote="调速已取消。"
                case 11:self.coolingNote="风扇状态已改变。请检查是否有其他调速软件在运行。"
                case 12,15:self.coolingNote="温度偏高或读数异常，已暂停调速。"
                case 13:self.coolingNote="已有一处在调速，请先停止。"
                case 16,17,18:self.coolingNote="风扇没有按预期响应，已停止调速。"
                case 19:self.coolingNote="检测到其他调速操作，请检查风扇状态。"
                case 22:self.coolingNote="调速中断，已重试恢复。请核对两台风扇的挡位。"
                case 20:self.coolingNote="没有确认自动调速。请停止高负载任务，恢复自动调速或重启电脑。"
                default:self.coolingNote="调速中断，请确认两台风扇都已交回系统。"
                }
                if let report {
                    self.coolingNote=report.message(failure:self.coolingNote,interrupted:self.interrupted)
                }
                self.tick()
            }
        }
    }
    func stopCooling(){
        if let lease {interrupted=true;lease.cancel();coolingNote="正在交回系统…"}
    }
    func performance(_ low:Bool){
        guard !powerBusy,data.low != low else {return}
        let ac=data.power.standby
        guard data.low != nil else {powerNote="系统未提供低电量模式。";return}
        let new=low ? "低电量模式":"标准模式"
        guard ask("切换到"+new+"？","只修改"+(ac ? "外接电源":"电池供电")+"时的电源偏好，退出工具箱后仍然生效。可以在此处切回。") else {return}
        powerBusy=true
        DispatchQueue.global(qos:.userInitiated).async {
            let ok=EnginePower.setLow(low,plugged:ac)
            DispatchQueue.main.async {
                self.powerBusy=false
                self.powerNote=ok ? "系统已确认"+new+"。" : "未确认变更，请检查系统设置。"
                self.reads=0;self.tick()
            }
        }
    }
    func changeLimit(_ new:Int) {
        guard !chargeBusy,data.options.contains(new),data.limit != nil,data.limit != new else {return}
        guard ask("充电上限改为 \(new)%？","将更改系统的充电偏好，退出后继续生效。不会主动放电。设置 100% 可恢复原来的全充范围。") else {return}
        chargeBusy=true
        sampleQueue.async {
            let ok=EngineCharge()?.apply(new)==true
            DispatchQueue.main.async {
                self.chargeBusy=false
                self.chargeNote=ok ? "已回读确认 \(new)%。":"系统未确认更改，请使用「系统电池设置」。"
                self.reads=0;self.tick()
            }
        }
    }
    func openSettings(){
        if let u=URL(string:"x-apple.systempreferences:com.apple.Battery-Settings.extension"){NSWorkspace.shared.open(u)}
    }
    func scanDisplays() {
        guard !busBusy else {return}
        busBusy=true
        screenNote="正在检测外接屏…"
        busQueue.async {
            let list=EngineDDC.scan()
            DispatchQueue.main.async {
                self.screens=list;self.busBusy=false
                self.screenNote=list.isEmpty ? "未发现兼容外屏。请确认屏幕已开启 DDC/CI，尽量直连。" : "仅显示器响应过的项目可调节。换线或拔插后请重新检测。"
            }
        }
    }
    func display(_ id:UInt64,_ feature:EngineDDC.Feature,_ value:Int) {
        guard !busBusy else {return}
        if feature == .input {
            guard let name=EngineDDC.inputs[value],ask("切换至 \(name)？","该屏幕可能暂时失去画面。需要切回时，可使用显示器实体按键。") else {return}
        }
        busBusy=true
        busQueue.async {
            let note=EngineDDC.set(id,feature:feature,value:value)
            let list=EngineDDC.scan()
            DispatchQueue.main.async {
                self.screens=list;self.screenNote=note;self.busBusy=false
            }
        }
    }
}
