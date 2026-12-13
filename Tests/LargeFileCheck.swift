import Foundation
@main struct LargeFileCheck {
    static func main() throws {
        let fm = FileManager.default
        let fixture = URL(fileURLWithPath: "build/" + UUID().uuidString, isDirectory: true)
        let first = fixture.appendingPathComponent("home", isDirectory: true)
        let hidden = fixture.appendingPathComponent(".hidden", isDirectory: true)
        for url in [first, hidden] { try fm.createDirectory(at: url, withIntermediateDirectories: true) }
        defer { try? fm.removeItem(at: fixture) }
        for i in 0...210 {
            try Data(repeating: 1, count: i).write(to: first.appendingPathComponent(String(i)))
        }
        // Parent and child roots plus a symlink to the parent must not duplicate or loop.
        try fm.createSymbolicLink(at: first.appendingPathComponent("loop"), withDestinationURL: fixture)
        var progress = [FileScanResult]()
        let big = LargeFile.scan([first, fixture, first], over: 10, named: "  ", limit: 100,
                                 cancelled: { false }, report: { progress.append($0) })
        precondition(!progress.isEmpty && big.hits == 201 && big.examined == 211 && big.unreadable == 0 && big.denied == 0)
        precondition(big.rows.count == 100 && big.rows.first?.bytes == 210 && big.rows.last?.bytes == 111)
        let tiny = hidden.appendingPathComponent("剪辑 #1.MOV")
        try Data().write(to: tiny)
        let large = first.appendingPathComponent("剪辑 #1.mov.bak")
        try Data(repeating: 1, count: 300).write(to: large)
        try Data(repeating: 1, count: 800).write(to: first.appendingPathComponent("现场 剪辑 #1.mov"))
        try Data(repeating: 1, count: 1000).write(to: first.appendingPathComponent("采访.mp4"))
        try fm.linkItem(at: tiny, to: first.appendingPathComponent("我的剪辑 #1.MOV"))
        try fm.createSymbolicLink(at: first.appendingPathComponent("剪辑 #1.mov"), withDestinationURL: tiny)
        func search(_ text: String, limit: Int = 300) -> FileScanResult {
            LargeFile.scan([first, fixture], over: 5_000_000_000, named: text, limit: limit, cancelled: { false })
        }
        let names = search("  剪辑 #1.mov  ")
        precondition(names.hits == 3 && names.rows.map(\.bytes) == [0, 300, 800])
        precondition(names.rows.first?.url.path == tiny.path)
        precondition(search("剪辑 #1.mov", limit: 1).rows.first?.url.path == tiny.path)
        precondition(search(".MOV").hits == 3 && search("辑 #").hits == 3 && search("no match").hits == 0)
        precondition(search("*").hits == 0 && search(".hidden").hits == 0)
        precondition(search("采访").rows.first?.url.lastPathComponent == "采访.mp4")
        let missing = LargeFile.scan([fixture.appendingPathComponent("404"), hidden], over: 0, named: "", cancelled: { false })
        precondition(missing.unreadable == 1 && missing.hits == 1)
        let blocked = fixture.appendingPathComponent("blocked", isDirectory: true)
        try fm.createDirectory(at: blocked, withIntermediateDirectories: true)
        try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: blocked.path)
        let denied = LargeFile.scan([fixture], over: 0, named: "", cancelled: { false })
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: blocked.path)
        if getuid() != 0 { precondition(denied.denied == 1 && denied.hits == 215) }
        var calls = 0
        let partial = LargeFile.scan([first, fixture], over: 0, named: "", cancelled: {
            calls += 1; return calls > 100
        })
        precondition(partial.examined > 0 && partial.examined < 211)
        precondition(LargeFile.scan([fixture], over: 0, named: "", cancelled: { true }).rows.isEmpty)
        print("OK • recursive drive roots, aliases, size cutoff, progress, cancel, Unicode & exact names, hard links, permission errors")
    }
}
