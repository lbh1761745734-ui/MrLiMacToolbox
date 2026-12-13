import Foundation
import AppKit

enum EnginePower {
    static func run(_ tool:String,_ arguments:[String]) -> (Int32,String) {
        let p=Process(),pipe=Pipe()
        p.executableURL=URL(fileURLWithPath:tool)
        p.arguments=arguments
        p.standardOutput=pipe
        p.standardError=FileHandle.nullDevice
        do {try p.run()} catch {return (-1,"")}
        let data=pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus,String(decoding:data,as:UTF8.self))
    }
    static func parse(_ output:String)->Bool? {
        for line in output.components(separatedBy:.newlines) {
            let pair=line.split(whereSeparator:{$0.isWhitespace})
            if pair.count==2 && pair[0]=="lowpowermode" {
                if pair[1]=="1" {return true}
                if pair[1]=="0" {return false}
            }
        }
        return nil
    }
    static func mode() -> Bool? { parse(run("/usr/bin/pmset",["-g"]).1) }
    static func parseScope(_ output:String,plugged:Bool)->Bool? {
        var selected=false
        for raw in output.components(separatedBy:.newlines) {
            let line=raw.trimmingCharacters(in:.whitespacesAndNewlines)
            if line.hasSuffix(":") {selected=line==(plugged ? "AC Power:":"Battery Power:")}
            if selected,let value=parse(line) {return value}
        }
        return nil
    }
    static func authorization(_ command:String, _ message:String) -> String {
        let message=applePrompt(message)
        let code=command.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
        return "do shell script \""+code+"\" with prompt \""+message+"\" with administrator privileges"
    }
    static func setLow(_ on:Bool,plugged:Bool) -> Bool {
        let scope=plugged ? "-c":"-b"
        let cmd="/usr/bin/pmset "+scope+" lowpowermode "+(on ? "1":"0")
        let script=authorization(cmd,"李先生Mac工具箱需要更改当前供电方式的低电量模式。")
        guard run("/usr/bin/osascript",["-e",script]).0 == 0 else {return false}
        func matches()->Bool {parseScope(run("/usr/bin/pmset",["-g","custom"]).1,plugged:plugged) == on}
        if matches() {return true}
        Thread.sleep(forTimeInterval:0.5)
        return matches()
    }
}
