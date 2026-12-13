import Foundation
@main struct EngineFanTest {
    static func main(){
        let fans=[EngineFan(id:0,rpm:0,min:1200,max:5779,mode:0),EngineFan(id:1,rpm:0,min:1200,max:6241,mode:0)]
        precondition(EngineCoolingRecipe.compatible("Apple M1 Pro",fans))
        precondition(!EngineCoolingRecipe.compatible("Apple M3",fans))
        precondition(!EngineCoolingRecipe.compatible("Apple M1 Pro",[]))
        var other=fans;other[1].mode=1
        precondition(!EngineCoolingRecipe.compatible("Apple M1 Pro",other))
        precondition(EngineCoolingRecipe.conflict(["iFan"]))
        precondition(!EngineCoolingRecipe.conflict(["systemstats","Terminal"]))
        precondition(EngineCoolingRecipe(.manual,rpm:1,point:70)==nil)
        for mode in EngineCoolingRecipe.Mode.allCases {
            let data=EngineCoolingRecipe(mode,rpm:2600,point:62)!
            for fan in fans {
                var prev=fan.min
                for t in 40...89 {
                    let goal=data.target(fan,baseline:3000,hot:Double(t))!
                    precondition(goal >= prev && goal<=fan.max && goal>=3000)
                    prev=goal
                }
                precondition(prev==fan.max)
                precondition(data.target(fan,baseline:100,hot:90)==nil)
                precondition(data.target(fan,baseline:100,hot:Double.nan)==nil)
            }
        }
        // On our M1 Pro the first manual acknowledgement arrived at 309 ms.
        var us=0
        precondition(EngineCoolingSafety.settled(pause:{us+=Int($0)}){us>=309000})
        precondition(us==400000)
        us=0
        precondition(!EngineCoolingSafety.settled(pause:{us+=Int($0)}){us==150000})
        precondition(us==2000000)
        var restored=[Int]()
        let ok=EngineCoolingSafety.relinquish([0,1]){id in restored.append(id);return id==1}
        precondition(!ok && restored==[0,1])
        restored=[]
        precondition(EngineCoolingSafety.relinquish([1]){id in restored.append(id);return true})
        precondition(restored==[1])
        precondition(!EngineCoolingSafety.verifiedTarget(nil,previous:2000))
        precondition(!EngineCoolingSafety.verifiedTarget(2100,previous:2000))
        precondition(EngineCoolingSafety.verifiedTarget(2001,previous:2000))
        precondition(EngineCoolingSafety.rotation(fans[0],0,starting:true))
        precondition(!EngineCoolingSafety.rotation(fans[0],1,starting:false))
        precondition(EngineCoolingSafety.rotation(fans[0],1500,starting:false))
        print("Fan control limits, thermal floor, conflict detection and fallback OK")
    }
}
