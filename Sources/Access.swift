import Foundation

// This is an opt-in, per-account rule. Only numeric IDs and fixed command lines
// are interpolated. A privileged script never loads files from the user's app.
enum SleepAccess {
    static let uid = getuid()
    static var name: String { "lixiansheng_lidwork_\(uid)" }
    static var directory: String { "/private/etc/sudoers.d" }
    static var file: String { directory + "/" + name }
    static var present: Bool { FileManager.default.fileExists(atPath:file) }
    static var rule: String {
        "#\(uid) ALL = (root) NOPASSWD: NOSETENV: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
    }
    static func configure(remove: Bool) -> String {
        let header = """
        set -eu
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
        umask 077
        dir='\(directory)'
        dest='\(file)'
        rule='\(rule)'
        [ -d "$dir" ] && [ ! -L "$dir" ] || exit 10
        [ "$(/usr/bin/stat -f %u "$dir")" = 0 ] || exit 11
        [ ! -L "$dest" ] || exit 12
        """
        if remove {
            return header + "\n" + """
            [ -f "$dest" ] || exit 0
            printf '%s\\n' "$rule" | /usr/bin/cmp -s - "$dest" || exit 13
            /bin/rm "$dest"
            """
        }
        return header + "\n" + """
        [ ! -e "$dest" ] || exit 14
        tmp=$(/usr/bin/mktemp -d "$dir/.LidWork.XXXXXXXX")
        trap '/bin/rm -f "$tmp/rule"; /bin/rmdir "$tmp"' EXIT
        printf '%s\\n' "$rule" > "$tmp/rule"
        /usr/sbin/chown root:wheel "$tmp/rule"
        /bin/chmod 0440 "$tmp/rule"
        /usr/sbin/visudo -cqf "$tmp/rule"
        /bin/ln "$tmp/rule" "$dest"
        if ! report=$(/usr/sbin/visudo -c 2>&1) || ! printf '%s\\n' "$report" | /usr/bin/grep -Fq '/\(name): parsed OK'; then
            /bin/rm "$dest"
            exit 15
        fi
        """
    }
    static func request(remove:Bool) -> String {
        let prompt = remove ? "撤销当前账户的合盖免密权限。" : "允许当前账户免密阻止和恢复系统睡眠。同一账户下的其他程序也可以执行这两项操作。"
        return Session.authorize(configure(remove:remove),prompt:prompt)
    }
    static func localCommand(_ command:String) -> String {
        command.replacingOccurrences(of:"/usr/bin/pmset -a disablesleep ",with:"/usr/bin/sudo -n -k -- /usr/bin/pmset -a disablesleep ")
    }
}
