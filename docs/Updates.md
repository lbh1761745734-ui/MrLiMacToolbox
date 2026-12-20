# 工具箱更新

在工具箱里点「检查更新」可以立即查找新版。自动更新默认开启，首次运行时会查一次，之后通常每天检查一次。有新版会在后台下载，正常退出应用时安装。关闭窗口会保留菜单栏，退出请使用工具箱里的「退出」。如果下载失败或验证不通过，原版本继续可用。

更新源是 [GitHub Releases](https://github.com/lbh1761745734-ui/MrLiMacToolbox/releases/latest)。检查和下载会连接 GitHub 及其文件分发服务器。工具箱不发送 Sparkle 系统配置报告。更改自动更新选项只影响后续检查，已经下载并安排安装的更新仍可能在退出时安装。首次装机请把应用拖进「应用程序」，请勿在只读磁盘映像中运行。首次发版前，在线检查会因缺少发布文件而失败。

## 发布流程

正式版用 [Sparkle 2](https://sparkle-project.org/documentation/) 的 Ed25519 签名验证更新列表和安装包。构建时从官方发布页获取固定版本的框架并校验 SHA-256，缓存保存在 build 目录。review 和 art 构建不检查更新。更新签名与 Apple Developer ID、系统公证是三件不同的事，前者无法替代后两者。

维护者首次创建独立分支产品时，请更换 CFBundleIdentifier 和 SUFeedURL，使用自己的钥匙串账户生成密钥，把输出的公钥填入 SUPublicEDKey。原项目无需重复生成密钥。钥匙串账户为应用标识符。私钥不进 Git、不进应用和安装包，需按 [Sparkle 的密钥说明](https://sparkle-project.org/documentation/#3-segue-for-security-concerns) 安全备份。若丢失密钥，现有临时签名安装将无法信任替换密钥的更新，用户需要手动重新安装。

```sh
dist=$(bash Tools/Sparkle.sh)
"$dist/bin/generate_keys" --account "$(plutil -extract CFBundleIdentifier raw -o - Info.plist)"
```

1. 每次发布递增 Info.plist 中的 CFBundleVersion，更新 CFBundleShortVersionString。5.0.1 使用构建号 51，后续版本的构建号应大于 51。
2. 执行 bash build.sh release，验证应用，用最终应用制作 MrLiMacToolbox.dmg。如需 Developer ID 签名与公证，必须在生成更新列表之前完成全部签名和装订。
3. 对最终文件执行下列命令。系统可能询问是否允许 Sparkle 官方工具读取签名密钥。第一个命令会用刚生成的更新列表替换同目录里的 appcast.xml。第二个只用公钥验证，可在没有私钥的机器上运行。

```sh
bash Tools/Package.sh
bash Tools/MakeAppcast.sh build/Release/MrLiMacToolbox.dmg
swift Tools/VerifyAppcast.swift Info.plist build/Release/appcast.xml build/Release/MrLiMacToolbox.dmg
```

4. 在 GitHub 创建与版本匹配的 Release 草稿，例如 v5.0.1。将 MrLiMacToolbox.dmg 和 appcast.xml 原样上传到同一个 Release 后再发布，并将它设为 latest。请勿改名、重新压缩或手改 XML。
5. 在已授权发布后，下载 latest 的两个文件，使用同一命令重新验签，再在隔离机器上跑一次旧版升级。

## 离线回归

执行 bash Tools/UpdateTests.sh。依赖已缓存时不需要外部网络。测试临时生成独立的签名密钥、两个不同版本的测试应用和本机回环 HTTP 服务，验证签名、篡改拒绝、自动下载、退出安装和偏好保存。测试不启动真实工具箱，不会更改电源、风扇或发布仓库。测试成功只代表本地更新链路通过，不代表 GitHub 已上线。
