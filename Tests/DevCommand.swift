import Foundation

enum DevCommand {
    static func run(_ file:String, _ args:[String], timeout:Double = 6) throws -> (status:Int32,output:String) {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath:file)
        p.arguments = args
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        try p.run()
        let cancel = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global(qos:.utility).asyncAfter(deadline:.now()+timeout,execute:cancel)
        defer { cancel.cancel() }
        let data=pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus,String(decoding:data,as:UTF8.self))
    }
}
