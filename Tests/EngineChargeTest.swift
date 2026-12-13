import Foundation
@main struct ChargeTest {
    static func main(){
        precondition(EngineCharge.allowed([60,95,90,85,100,70,80,120,-2]) == [80,85,90,95,100])
        guard let charge=EngineCharge() else {print("No native charge support");return}
        print("Options",charge.limits,"current",charge.current as Any)
    }
}
