import Foundation
import Darwin

struct LargeFile: Identifiable {
    let url: URL
    let bytes: Int64
    var id: String { url.path }
    fileprivate let rank: Int
    fileprivate let key: DiskKey

    // Search the normal paths first. Some APFS data is visible at two paths.
    // A second pass over Data only visits directories absent from the first pass.
    static func localRoots() -> [URL] {
        let fm = FileManager.default
        let system = URL(fileURLWithPath: "/", isDirectory: true)
        let data = URL(fileURLWithPath: "/System/Volumes/Data", isDirectory: true)
        let home = fm.homeDirectoryForCurrentUser
        let keys: Set<URLResourceKey> = [.volumeIsInternalKey, .volumeIsLocalKey]
        func internalDisk(_ url: URL) -> Bool {
            guard let info = try? url.resourceValues(forKeys: keys) else { return false }
            return info.volumeIsInternal == true && info.volumeIsLocal == true
        }
        var roots = [system]
        if home.path.hasPrefix("/Users/"), internalDisk(home) { roots.insert(home, at: 0) }
        if fm.fileExists(atPath: data.path) { roots.append(data) }
        let volumes = fm.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: [.skipHiddenVolumes]) ?? []
        roots += volumes.filter { $0.path.hasPrefix("/Volumes/") && internalDisk($0) }
        return roots
    }

    static func scan(_ roots: [URL], over: Int64, named: String, limit: Int = 300,
                     cancelled: () -> Bool, report: (FileScanResult) -> Void = { _ in }) -> FileScanResult {
        let scan = DiskWalker(query: named.trimmingCharacters(in: .whitespacesAndNewlines),
                              minimum: max(0, over), limit: max(1, limit))
        for root in roots {
            if cancelled() { break }
            scan.visit(root, cancelled: cancelled, report: report)
        }
        return scan.result
    }
}

struct FileScanResult {
    var rows = [LargeFile]()
    var examined = 0
    var hits = 0
    var denied = 0
    var unreadable = 0
}

fileprivate struct DiskKey: Hashable {
    let disk: dev_t
    let inode: ino_t
    init(_ info: stat) { disk = info.st_dev; inode = info.st_ino }
}

// Only stat metadata. No file contents, shell filters, symlink traversal or child mounts.
// Keep one directory handle per depth, a set of visited directories and bounded results.
private final class DiskWalker {
    private let query: String
    private let minimum: Int64
    private let limit: Int
    private(set) var result = FileScanResult()
    private var directories = Set<DiskKey>()
    private var linkedHits = Set<DiskKey>()
    private var nextUpdate = UInt64(0)
    private var steps = 0
    private let flags = O_DIRECTORY | O_RDONLY | O_CLOEXEC | O_NOFOLLOW

    init(query: String, minimum: Int64, limit: Int) {
        self.query = query
        self.minimum = minimum
        self.limit = limit
    }

    private func recordError(_ code: Int32) {
        switch code {
        case EACCES, EPERM: result.denied += 1
        default: result.unreadable += 1
        }
    }

    private func match(_ name: String) -> Int? {
        if query.isEmpty { return 0 }
        guard let range = name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) else { return nil }
        if range.lowerBound != name.startIndex { return 2 }
        return range.upperBound == name.endIndex ? 0 : 1
    }

    // Exact names first, then prefixes, then partial matches. Largest first within a group.
    private func offer(_ path: String, _ info: stat, _ rank: Int) {
        let key = DiskKey(info)
        let duplicate = info.st_nlink > 1 && !linkedHits.insert(key).inserted
        if !duplicate { result.hits += 1 }
        if result.rows.count == limit, let last = result.rows.last {
            if rank > last.rank || (rank == last.rank && info.st_size < last.bytes) { return }
        }
        let entry = LargeFile(url: URL(fileURLWithPath: path, isDirectory: false), bytes: info.st_size, rank: rank, key: key)
        func precedes(_ lhs: LargeFile, _ rhs: LargeFile) -> Bool {
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            if lhs.bytes != rhs.bytes { return lhs.bytes > rhs.bytes }
            return lhs.id < rhs.id
        }
        if duplicate, let index = result.rows.firstIndex(where: { $0.key == key }) {
            guard precedes(entry, result.rows[index]) else { return }
            result.rows.remove(at: index)
        }
        var low = 0, high = result.rows.count
        while low < high {
            let middle = (low + high) / 2
            if precedes(entry, result.rows[middle]) { high = middle } else { low = middle + 1 }
        }
        guard low < limit else { return }
        result.rows.insert(entry, at: low)
        if result.rows.count > limit { result.rows.removeLast() }
    }

    func visit(_ root: URL, cancelled: () -> Bool, report: (FileScanResult) -> Void) {
        let rootPath = root.standardizedFileURL.path
        let rootFD = open(rootPath, flags)
        guard rootFD >= 0 else { recordError(errno); return }
        var rootInfo = stat()
        guard fstat(rootFD, &rootInfo) == 0 else { recordError(errno); close(rootFD); return }
        guard directories.insert(DiskKey(rootInfo)).inserted else { close(rootFD); return }
        guard let rootHandle = fdopendir(rootFD) else { recordError(errno); close(rootFD); return }
        typealias Folder = (handle: UnsafeMutablePointer<DIR>, path: String)
        var stack: [Folder] = [(rootHandle, rootPath == "/" ? "" : rootPath)]
        defer { for folder in stack { closedir(folder.handle) } }
        let nameOffset = MemoryLayout<dirent>.offset(of: \.d_name)!
        while let folder = stack.last {
            if cancelled() { break }
            steps += 1
            if steps == 1 || steps % 128 == 0 {
                let now = DispatchTime.now().uptimeNanoseconds
                if now >= nextUpdate {
                    report(result)
                    nextUpdate = now + 350_000_000
                }
            }
            errno = 0
            guard let entry = readdir(folder.handle) else {
                if errno != 0 { recordError(errno) }
                closedir(folder.handle)
                stack.removeLast()
                continue
            }
            let kind = Int32(entry.pointee.d_type)
            guard kind == DT_DIR || kind == DT_REG || kind == DT_UNKNOWN else { continue }
            // Use readdir's buffer directly. Its name is valid until the next read on this handle.
            let ptr = UnsafeRawPointer(entry).advanced(by: nameOffset).assumingMemoryBound(to: CChar.self)
            if ptr[0] == 46 && (ptr[1] == 0 || (ptr[1] == 46 && ptr[2] == 0)) { continue }
            let fd = dirfd(folder.handle)
            var rank: Int?
            if kind == DT_REG && !query.isEmpty {
                rank = match(String(cString: ptr))
                if rank == nil { result.examined += 1; continue }
            }
            var info = stat()
            guard fstatat(fd, ptr, &info, AT_SYMLINK_NOFOLLOW) == 0 else { recordError(errno); continue }
            guard info.st_dev == rootInfo.st_dev else { continue }
            switch info.st_mode & S_IFMT {
            case S_IFDIR:
                let path = folder.path + "/" + String(cString: ptr)
                if path == "/Volumes" || path == "/System/Volumes" || path == "/dev" ||
                    path == "/System/Volumes/Data/Volumes" || path == "/System/Volumes/Data/System/Volumes" { continue }
                let key = DiskKey(info)
                if directories.contains(key) { continue }
                let child = openat(fd, ptr, flags)
                guard child >= 0 else { recordError(errno); continue }
                var actual = stat()
                guard fstat(child, &actual) == 0, DiskKey(actual) == key else {
                    result.unreadable += 1; close(child); continue
                }
                guard let handle = fdopendir(child) else { recordError(errno); close(child); continue }
                directories.insert(key)
                stack.append((handle, path))
            case S_IFREG:
                result.examined += 1
                guard !query.isEmpty || info.st_size >= minimum else { continue }
                let name = String(cString: ptr)
                guard let priority = rank ?? match(name) else { continue }
                offer(folder.path + "/" + name, info, priority)
            default: continue
            }
        }
    }
}
