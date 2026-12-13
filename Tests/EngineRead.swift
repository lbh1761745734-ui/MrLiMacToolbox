import Foundation
@main struct EngineRead {
    static func main(){
        guard let smc=EngineSMC() else {print("No SMC; controls disabled");return}
        let list=smc.fans
        precondition(list.allSatisfy{(0...18000).contains($0.rpm)})
        precondition(smc.number("invalid")==nil)
        print("Read-only",EngineSMC.chip,"CPU",smc.hottest(smc.cpuKeys) as Any, "GPU",smc.hottest(smc.gpuKeys) as Any, "RPM",list.map{$0.rpm},"modes",list.map{$0.mode ?? -1})
    }
}
