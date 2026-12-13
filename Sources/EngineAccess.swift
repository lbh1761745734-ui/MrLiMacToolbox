import Foundation
import CryptoKit

// Grant exactly one no-argument binary to one numeric account. A new binary hash
// requires a new grant. The executable never runs from the app or the staging area.
enum EngineAccess {
    static let uid=getuid()
    static var ruleName:String {"lixiansheng_fan_\(uid)"}
    static var rulePath:String {"/private/etc/sudoers.d/"+ruleName}
    static var origin:URL {Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/Cooling")}
    static var digest:String {
        #if SIGNED_ENGINE
        return engineHelperHash
        #else
        return ""
        #endif
    }
    static func hash(_ data:Data)->String {
        SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
    }
    static func matches(_ data:Data,_ expected:String)->Bool {
        !data.isEmpty && data.count<8*1024*1024 && hash(data)==expected
    }
    static var sealed:Bool {
        guard let data=try? Data(contentsOf:origin) else {return false}
        return matches(data,digest)
    }
    static var hasFiles:Bool {
        FileManager.default.fileExists(atPath:rulePath) ||
        FileManager.default.fileExists(atPath:EngineLocation.tool(uid))
    }
    static var permissionsVisible:Bool {
        // On managed systems avoid an endless first-use authorization loop.
        access("/private/etc/sudoers.d",X_OK)==0 &&
            (access(EngineLocation.root,X_OK)==0 || errno==ENOENT)
    }
    static var ready:Bool {
        guard EngineLocation.protectedPath(uid),
              FileManager.default.isExecutableFile(atPath:EngineLocation.tool(uid)),
              EngineLocation.trusted("/private/etc/sudoers.d",directory:true),
              EngineLocation.trusted(rulePath,directory:false),
              let data=try? Data(contentsOf:URL(fileURLWithPath:EngineLocation.tool(uid))) else {return false}
        return matches(data,digest)
    }
    static func rule(_ hash:String)->String {
        "#\(uid) ALL = (root) NOPASSWD: NOSETENV: sha256:\(hash) \(EngineLocation.tool(uid)) \"\""
    }
    static func stage(_ token:UUID)->String {"/private/tmp/LiFan-"+token.uuidString}
    static func installer(token:UUID,remove:Bool,expected:String)->String? {
        guard uid>0, expected.count==64,expected.allSatisfy({$0.isASCII && $0.isHexDigit && !$0.isUppercase}) else {return nil}
        let header="""
        set -eu
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
        umask 077
        base='\(EngineLocation.root)'
        file='\(EngineLocation.tool(uid))'
        policy='\(rulePath)'
        rules=/private/etc/sudoers.d
        trusted() {
          [ ! -L "$1" ] && [ "$(/usr/bin/stat -f %u "$1")" = 0 ] || return 1
          mode=$(/usr/bin/stat -f %Lp "$1")
          [ "$((0$mode & 022))" = 0 ]
        }
        digest() { /usr/bin/env -i PATH="$PATH" LC_ALL=C /usr/bin/shasum -a 256 "$1" | /usr/bin/cut -c1-64; }
        for d in /Library /private /private/etc "$rules"; do
          [ -d "$d" ] && trusted "$d" || exit 31
        done
        parent=/Library/PrivilegedHelperTools
        if [ ! -e "$parent" ]; then /bin/mkdir -m 755 "$parent"; fi
        [ -d "$parent" ] && trusted "$parent" || exit 31
        if [ ! -e "$base" ]; then /bin/mkdir -m 755 "$base"; fi
        [ -d "$base" ] && trusted "$base" || exit 32
        [ ! -L "$file" ] && [ ! -L "$policy" ] || exit 33
        old=0
        if [ -e "$file" ] || [ -e "$policy" ]; then
          for f in "$file" "$policy"; do
            [ -f "$f" ] && trusted "$f" && [ "$(/usr/bin/stat -f %l "$f")" = 1 ] || exit 35
          done
          oldhash=$(digest "$file")
          printf '%s\\n' "\(rule("$oldhash").replacingOccurrences(of:"\"",with:"\\\""))" | /usr/bin/cmp -s - "$policy" || exit 36
          old=1
        fi
        """
        if remove {
            return header+"\n"+"""
            for slot in "$base"/.fan-\(uid)-*; do
              [ -e "$slot" ] || continue
              [ -d "$slot" ] && trusted "$slot" || exit 34
              printf '%s\\n' "${slot##*/}" | /usr/bin/grep -Eq '^\\.fan-\(uid)-[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}-[01]$' || exit 34
              /bin/rmdir "$slot"
            done
            if [ "$old" = 1 ]; then /bin/rm "$policy" && /bin/rm "$file"; fi
            /bin/rmdir "$base" 2>/dev/null || true
            """
        }
        return header+"\n"+"""
        tmp=$(/usr/bin/mktemp -d "$base/.install.XXXXXXXX")
        rollback=0
        clean() {
          if [ "$rollback" = 1 ]; then
            if [ "$old" = 1 ]; then
              /bin/mv -f "$tmp/prevtool" "$file"
              /bin/mv -f "$tmp/prevrule" "$policy"
            else
              /bin/rm -f "$policy" "$file"
            fi
          fi
          /bin/rm -f "$tmp/tool" "$tmp/rule" "$tmp/prevtool" "$tmp/prevrule"
          /bin/rmdir "$tmp"
        }
        trap clean EXIT
        /usr/bin/sudo -n -k -u '#\(uid)' -- /bin/cat '\(stage(token))/source' > "$tmp/tool"
        [ "$(digest "$tmp/tool")" = '\(expected)' ] || exit 37
        /usr/bin/codesign --verify --strict "$tmp/tool"
        printf '%s\\n' '\(rule(expected))' > "$tmp/rule"
        /usr/sbin/chown root:wheel "$tmp/rule" "$tmp/tool"
        /bin/chmod 0440 "$tmp/rule"
        /bin/chmod 0755 "$tmp/tool"
        /usr/sbin/visudo -cqf "$tmp/rule"
        if [ "$old" = 1 ]; then
          /bin/cp -p "$file" "$tmp/prevtool"
          /bin/cp -p "$policy" "$tmp/prevrule"
        fi
        rollback=1
        /bin/mv -f "$tmp/tool" "$file"
        /bin/mv -f "$tmp/rule" "$policy"
        trusted "$file" && trusted "$policy" || exit 38
        [ "$(digest "$file")" = '\(expected)' ] || exit 39
        if ! report=$(/usr/sbin/visudo -c 2>&1) || ! printf '%s\\n' "$report" | /usr/bin/grep -Fq '/\(ruleName): parsed OK'; then exit 40; fi
        rollback=0
        """
    }
    static func configure(remove:Bool)->Bool {
        // A running helper holds this same exclusive lock. Never change the
        // executable or grant while a fan session is in flight, even on another login.
        var gate:Int32 = -1
        defer {if gate>=0 {close(gate)}}
        if FileManager.default.fileExists(atPath:EngineLocation.root) {
            guard EngineLocation.trusted(EngineLocation.root,directory:true) else {return false}
            gate=open(EngineLocation.root,O_RDONLY|O_DIRECTORY|O_NOFOLLOW|O_CLOEXEC)
            guard gate>=0,flock(gate,LOCK_EX|LOCK_NB)==0 else {return false}
            if remove {
                guard let entries=try? FileManager.default.contentsOfDirectory(atPath:EngineLocation.root) else {return false}
                if entries.contains(where:{$0.hasPrefix(".fan-\(uid)-")}) {
                    guard let smc=EngineSMC(),EngineCoolingRecipe.compatible(EngineSMC.chip,smc.fans) else {return false}
                }
            }
        }
        let token=UUID(),path=stage(token)
        guard let script=installer(token:token,remove:remove,expected:digest) else {return false}
        let source=URL(fileURLWithPath:path+"/source")
        guard mkdir(path,0o700)==0 else {return false}
        defer { _=unlink(source.path); _=rmdir(path) }
        if !remove {
            guard let data=try? Data(contentsOf:origin),matches(data,digest) else {return false}
            do {try data.write(to:source,options:.withoutOverwriting)} catch {return false}
        }
        let message=remove ? "移除本账户的风扇调速授权和组件。" : "安装调速组件。此账户的程序将可免密调节风扇，可随时撤销。"
        let code=EnginePower.authorization(script,message)
        guard EnginePower.run("/usr/bin/osascript",["-e",code]).0==0 else {return false}
        return remove ? !hasFiles : ready
    }
}
