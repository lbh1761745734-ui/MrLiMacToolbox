import Foundation
@main struct PowerTest {
 static func main(){
    precondition(EnginePower.parse("  lowpowermode 1") == true)
    precondition(EnginePower.parse("lowpowermode 0 ") == false)
    precondition(EnginePower.parse("no lowpowermode 1") == nil)
    let states="Battery Power:\n lowpowermode 1\nAC Power:\n lowpowermode 0"
    precondition(EnginePower.parseScope(states,plugged:true)==false)
    precondition(EnginePower.parseScope(states,plugged:false)==true)
    print(EnginePower.mode() as Any)
 }
}
