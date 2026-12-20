![Sleep tight. I’ve got the night shift.](宣传素材/Poster-en.png)

# Mr. Li’s Mac Toolbox

[Download DMG](https://github.com/lbh1761745734-ui/MrLiMacToolbox/releases/latest/download/MrLiMacToolbox.dmg) · [简体中文](README.md) · [English User Guide](Manuals/User-Guide-en.pdf) · [中文使用说明](Manuals/User-Guide-zh-Hans.pdf) · [MIT](LICENSE)

Keep a build or video export running with your MacBook closed. Click the owl in the menu bar to check the timer and fan speeds, find large files, or change the volume of one app.

## Install

Use an Apple silicon Mac running macOS 14 or later. Download `MrLiMacToolbox.dmg` from [GitHub Releases](https://github.com/lbh1761745734-ui/MrLiMacToolbox/releases/latest). Drag the app to Applications and launch it from there. Open `Language.html` on the disk image for setup instructions in 19 languages.

This build is ad hoc signed and has no Apple notarization. If you see a warning, verify the source and integrity of the download. See [Apple’s guidance](https://support.apple.com/102445).

## First session

1. Choose a duration in **Lid Mode**, turn it on and review the permission prompt. You can approve just this session. Password-free access lets other programs in the same account prevent and restore sleep too.
2. Wait for the app to confirm that you can close the lid. The screen dims when you close it. Opening it restores brightness. Keep your Mac on a hard, well-ventilated surface. Turn the mode off before putting your Mac in a bag.
3. For **Fan Control**, check [hardware compatibility](docs/Engine.md#fan-control-compatibility) first. Restore automatic control and quit other fan apps. Speed changes require separate approval. Use **Test Fans** first. Manual adjustments end after 30 minutes or on quit.
4. Select the globe near the bottom of the sidebar to change language. The app initially follows macOS. **About & Contact** includes the English and Chinese guides, update settings and contact details. Closing a window leaves the app running in the menu bar.

## Reverse just the mouse wheel

In **Mouse & Audio**, turn on **Reverse mouse wheel** and leave **Reverse trackpad** off. Version 5.0.1 fixes a bug that left some wheels scrolling in the original direction. Magic Mouse and some smooth wheels may follow the trackpad setting.

If prompted, click **View Permissions**. Under **Privacy & Security**, look for **System & App Protection Override** on macOS 27.3 or later, **Device Control and Data Access** on 27.0–27.2, or **Accessibility** on earlier versions. On 27.3, reversing scrolling across apps requires control of the entire Mac. Read [Apple’s explanation of this access](https://support.apple.com/en-us/149699) before deciding whether to allow it.

If the switch turns off after you grant access, quit Toolbox from the menu bar and reopen it from Applications. If macOS still recognizes the old build after an update, remove its permission entry and add the updated app from Applications.

## Updates and removal

On first launch and roughly daily thereafter, the app checks GitHub Releases. Signed updates download in the background and install when you quit. You can turn this off or use **Check for Updates** manually. Older builds without an updater need one manual installation.

Before removal, end lid mode and restore automatic fan control. Revoke both permissions if granted and disconnect any command-line alerts. Quit from the menu bar, then move the app to the Trash. Desktop, power and microphone settings can persist. See the [guide](Manuals/User-Guide-en.pdf) for recovery steps.

## Build

Use the macOS command line tools, Bash and Python 3. The release build downloads and verifies Sparkle. A local preview build uses `bash build.sh review` and has updates disabled. Donation images are excluded from source builds. Forks must use their own app identifier, update feed and signing keys.

```sh
bash test.sh
bash build.sh release
bash Tools/UpdateTests.sh
# With dmgbuild 2.0.0 on PATH
bash Tools/Package.sh
```

The app and documentation are available under the [MIT License](LICENSE). [Sparkle](docs/Sparkle-LICENSE.txt) retains its own license. The clockwork owl artwork was created with assistance from an image generator. Blender is only needed to recreate the animation assets.
