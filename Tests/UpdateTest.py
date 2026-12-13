"""Exercise the real Sparkle downloader and installer using an ephemeral test key."""
import base64
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import plistlib
import secrets
import subprocess
import sys
from threading import Thread
import time

root, binaries = map(Path, sys.argv[1:])
app = root / "old/李先生Mac工具箱-更新测试.app"
probe = app / "Contents/MacOS/SparkleProbe"
identifier = "org.example." + root.name
publish = root / "public"
feed_dir = publish / "releases/latest/download"
release = publish / "releases/download/v2.0"
feed_dir.mkdir(parents=True)
release.mkdir(parents=True)
dmg = release / "MrLiMacToolbox.dmg"
feed = feed_dir / "appcast.xml"
requests = []


class Handler(SimpleHTTPRequestHandler):
    def do_GET(self):
        requests.append(self.path)
        super().do_GET()


def run(*args, **kwargs):
    return subprocess.run(args, check=True, timeout=55, **kwargs)


def version():
    with (app / "Contents/Info.plist").open("rb") as file:
        return plistlib.load(file)["CFBundleVersion"]


def check_release(server):
    # The random signing key is only supplied on stdin, never saved on disk.
    seed = base64.b64encode(secrets.token_bytes(32)) + b"\n"
    derive = """import CryptoKit
import Foundation
let secret = Data(base64Encoded: readLine()!)!
print(try Curve25519.Signing.PrivateKey(rawRepresentation:secret).publicKey.rawRepresentation.base64EncodedString())"""
    public = run("swift", "-e", derive, input=seed, stdout=subprocess.PIPE).stdout.strip().decode()
    base = f"http://127.0.0.1:{server.server_port}/releases"
    for n, directory in enumerate(["old", "new"], start=1):
        fixture = root / directory / "李先生Mac工具箱-更新测试.app"
        plist = fixture / "Contents/Info.plist"
        info = plistlib.loads(plist.read_bytes())
        info.update(CFBundleIdentifier=identifier, CFBundleName="SparkleProbe",
                    CFBundleDisplayName="SparkleProbe", CFBundleExecutable="SparkleProbe",
                    CFBundleVersion=str(n), CFBundleShortVersionString=f"{n}.0",
                    SUPublicEDKey=public, SUFeedURL=base + "/latest/download/appcast.xml")
        info.pop("CFBundleIconFile", None)
        plist.write_bytes(plistlib.dumps(info))
        run("codesign", "--force", "--sign", "-", "--timestamp=none", fixture)
        run("codesign", "--verify", "--deep", "--strict", fixture)
    run("hdiutil", "create", "-quiet", "-srcfolder", root / "new", "-volname",
        "SparkleTest", "-format", "UDZO", "-fs", "HFS+", dmg)
    run(binaries / "generate_appcast", "--ed-key-file", "-", "--download-url-prefix",
        base + "/download/v2.0/", release, input=seed)
    (release / "appcast.xml").rename(feed)
    run(binaries / "sign_update", "--ed-key-file", "-", "--verify", feed, input=seed)
    run(root / "verify", plist, feed, dmg)
    for path in (dmg, feed):
        original = path.read_bytes()
        path.write_bytes(original + b"!")
        result = subprocess.run([root / "verify", plist, feed, dmg], stderr=subprocess.PIPE)
        assert result.returncode == 1 and b"Verification failed" in result.stderr
        path.write_bytes(original)
    run(probe, "--verify-startup")
    assert requests == [], requests
    run(probe, "prepare")
    assert requests == ["/releases/latest/download/appcast.xml", "/releases/download/v2.0/MrLiMacToolbox.dmg"], requests
    for _ in range(90):
        if version() == "2":
            break
        time.sleep(.5)
    assert version() == "2", "Sparkle did not install the signed update on exit"
    run("codesign", "--verify", "--deep", "--strict", app)
    run(probe, "preferences")
    run(probe, "restore")
    print("PASS: protected startup, signatures, tampering, automatic DMG update 1 -> 2, saved preference")


with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=publish)) as server:
    Thread(target=server.serve_forever, daemon=True).start()
    try:
        check_release(server)
    finally:
        server.shutdown()
        subprocess.run(["defaults", "delete", identifier], stderr=subprocess.DEVNULL)
