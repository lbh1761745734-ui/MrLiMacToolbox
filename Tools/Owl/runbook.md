# 机械猫头鹰

这只发条玩具、合盖电脑、相机和灯光由 Blender 脚本生成。无需下载模型或纹理。

1. 安装 Blender 并确认终端可调用 `blender`。本次使用 Blender 5.2.2 LTS。
2. 在本目录运行 `bash final.sh`。脚本在后台使用 3 个 CPU 线程渲染，不会操作正在打开的 Blender 工程。
3. 打开 `kinetic.blend` 可以调整模型，输出帧位于 `final` 目录。现有同名模型和图片会被新渲染覆盖，请先保存自己的修改。

序列为 60 张 640 × 640 透明 PNG，编号从 00 到 59。每帧绕竖轴转 6 度，转完时接回 00。若仅看原地、侧面和背面，可运行 `FRAMES="0 12 30" SIZE=448 DEST=proof bash run.sh`。

可选检查

- 装有 Python 和 Pillow 时，运行 `python3 check.py` 检查每帧是否完整、透明边距是否足够。
- 装有 Node.js 时，运行 `node stripmeta.js final/*.png` 清除渲染时间等文本元数据，保留图片像素与颜色信息。

重建后把 60 张 PNG 复制到项目的 `Assets/Flight` 目录。使用 `bash build.sh art` 构建，再执行 `build/Artboard.app/Contents/MacOS/Toolbox build/film --flight` 可按应用的开场节奏生成 60 帧/秒的预览图序列。预览使用深色背景，实际启动时背景透明。
