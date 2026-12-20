![你睡吧，我值夜班。](宣传素材/Poster-zh-Hans.png)

# 李先生Mac工具箱 · Mr. Li’s Mac Toolbox

[下载 DMG · Download](https://github.com/lbh1761745734-ui/MrLiMacToolbox/releases/latest/download/MrLiMacToolbox.dmg) · [English README](README.en.md) · [中文说明书](Manuals/User-Guide-zh-Hans.pdf) · [English User Guide](Manuals/User-Guide-en.pdf) · [MIT](LICENSE)

视频还在导出，代码还在编译，想合上 MacBook？点菜单栏里的猫头鹰，选好时长，打开「合盖工作」。平时还能用它找大文件、单独调每个应用的音量、看电池和风扇转速。

**适用范围**　搭载 Apple 芯片的 Mac，macOS 14 及以上。支持 19 种语言。合盖工作适用于 MacBook，风扇调速取决于机型。

Keep a video export or a build running with your MacBook closed. Click the owl in the menu bar, set a timer and turn on Lid Mode. You can also find large files, adjust the volume of individual apps and check battery health and fan speeds.

**Requirements**　Apple silicon Mac with macOS 14 or later. Available in 19 languages. Lid Mode requires a MacBook. Fan control depends on your hardware.

## 安装和更新

1. 在 [GitHub Releases](https://github.com/lbh1761745734-ui/MrLiMacToolbox/releases/latest) 下载 `MrLiMacToolbox.dmg`，打开后把左边的工具箱拖进「应用程序」。双击 `Language.html` 可以换一种语言看安装步骤。
2. 从「应用程序」打开。若看到开发者验证提示，请先确认文件来源和完整性，参阅 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。当前安装包没有 Developer ID 签名和公证。
3. 点击侧栏底部的地球图标切换语言。默认跟随系统，提供简体中文、繁体中文、英语、日语、韩语、西班牙语、法语、德语、意大利语、葡萄牙语（巴西）、俄语、阿拉伯语、印地语、印尼语、土耳其语、越南语、泰语、荷兰语和波兰语。
4. 在「关于与联系」里打开说明书、检查更新或关闭自动更新。首次运行会检查新版，之后通常每天检查一次。下载并验证通过后，正常退出时安装。关窗口会保留菜单栏。首次从不带更新功能的旧版升级，请先关掉合盖工作、恢复风扇自动调速并退出旧版，再拖入新应用。

## 只反转鼠标滚轮

打开「鼠标与声音」里的「反转鼠标滚轮」，让「反转触控板」保持关闭。5.0.1 修复了部分鼠标打开开关后滚动方向仍不变的问题。妙控鼠标和部分平滑滚轮可能跟随触控板。

第一次使用时点「查看权限」。在系统设置的「隐私与安全」里，macOS 27.3 起找「系统与 App 保护覆盖」，27.0 至 27.2 找「设备控制和数据访问」，更早版本找「辅助功能」。在 27.3 上，全局反转需要允许工具箱控制整台 Mac。这项权限范围很大，请先看完[系统权限说明](https://support.apple.com/zh-cn/149699)，再决定是否开启。

授权后如果开关仍自动关闭，从菜单栏退出工具箱，再从「应用程序」打开。升级后如果系统仍认旧版，可移除工具箱的旧授权，再添加「应用程序」里的新版。

## 从菜单栏开始

合上电脑继续干活，想找文件时直接搜名字。点击菜单栏里的猫头鹰，可以看两台风扇的当前转速，点读数就能调速。风扇停转时显示 0，横线表示暂时读不到。

## 常用操作

- **合盖工作**　选时长，打开开关。看到「已开启，可以合盖」再合上电脑，开盖会恢复亮度。低电量保护可单独开关。关掉窗口后工具箱仍在菜单栏运行。装包前要先关闭合盖工作，确认恢复正常睡眠。使用时请把电脑放在通风的硬质桌面上。
- **风扇调速**　先看[支持调速的机型](docs/Engine.md#风扇调速)。若有其他风扇软件，先交回系统并退出。点「试转」可检查两台风扇的转速和恢复情况，约 12 秒后会交回系统。遇到「挡位不一致」时，先点「恢复自动」。首次由系统询问管理员密码。授权成功后，使用同一组件不需要重复输入。手动调速最长 30 分钟，随时可恢复自动。
- **查找文件**　点首页「查找文件」。输入文件名或一部分名字，点「搜索全盘」。留空按大小查，默认至少 500 MB。查找范围包括有权访问的内置磁盘，不含外接盘和网络盘。结果会显示总数和最符合条件的前 300 个文件，遇到权限限制会说明。不会自动删除文件。
- **日常工具**　点「鼠标与声音」可调整滚轮、清洁键盘、静音麦克风、管理桌面和输入法。要调单个应用的音量，先让它播放声音。剪贴板记录默认关闭，打开后才开始记录，退出即清空。
- **开发工具**　可接入 Codex 和 Claude Code 命令行提醒。用「项目启动器」一起打开编辑器、终端和本地网页。
- **外观**　直接点首页右下角的色块，或者从菜单栏选。默认「经典」。换色只改外观。启动时，猫头鹰从桌面升起，转一圈后回到首页。点猫头鹰可跳过开场。开启系统「减弱动态效果」可跳过开场。关闭窗口和退出没有过场动画。

## 权限与移除

合盖免密和风扇调速分别授权，工具箱不会保存管理员密码。授权按账户生效，同一账户下的其他程序也能调用获准的受限操作。删除应用前请先结束合盖工作，恢复自动调速，分别点「撤销免密」和「撤销调速授权」。如果曾接入命令行提醒，先取消接入。部分系统偏好在退出后仍保留。

- [睡眠、文件与恢复](docs/permissions.md)
- [风扇、电池和外接显示器](docs/Engine.md)
- [开发工具](docs/Dev.md)
- [日常工具](docs/Daily.md)

## 构建和验收

[自动更新与发布流程](docs/Updates.md) · [Sparkle 许可](docs/Sparkle-LICENSE.txt)

正式版构建时下载固定版本的 Sparkle 并核对 SHA-256。离线试做可以使用 `bash build.sh review`，此时更新功能不可用。

面向 Apple 芯片和 macOS 14 及以上系统。需要近期的命令行开发工具。测试还使用 Python 3 标准库。默认构建不含打赏码。将自己的 WeChat.png 和 Alipay.png 放到 Support 文件夹后重新构建即可启用。任何拿到应用包的人都能提取这些图片。

```sh
bash test.sh
bash build.sh release
open "build/李先生Mac工具箱.app"
```

用 `bash build.sh art` 可单独构建离屏检查版，再执行 `build/Artboard.app/Contents/MacOS/Toolbox build/验收 --controls` 测试按钮、文件工作流和动画。该测试使用独立的应用标识和临时目录，合盖开关与风扇调速按钮止于控制请求，不修改硬件。测试版不能替代日常应用。

执行 `bash Tools/UpdateTests.sh` 可在本机验证自动更新和篡改拦截。安装 `dmgbuild==2.0.0` 后执行 `bash Tools/Package.sh` 生成磁盘映像。正式发布必须使用维护者自己的密钥签名。派生项目请更换更新地址、标识符和密钥。

## 许可

本项目代码与随附文档采用 [MIT 许可](LICENSE)。应用内置的第三方框架保留其各自的许可。个人联系方式、收款账户以及支付标识不代表对派生软件的认可。

作者　热心市民李先生。猫头鹰插画使用图像生成工具辅助制作，机械动画由程序绘制，钥匙和音效生成脚本在 Tools 目录。

启动动画使用 60 帧透明素材。模型、灯光和重建方法见 [Blender 工程脚本](Tools/Owl/runbook.md)。运行工具箱无需安装 Blender。
