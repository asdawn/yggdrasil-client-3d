# 遗迹传说宣传 CG 和人物图鉴

`doc/teaser/Reliquia.mp4` 是 42 秒预渲染影片，包含原创配乐和工程内音效。日蚀、巨像和战斗镜头为影片编排。它们不改变游戏里的任务和怪物。

在仓库根使用 PowerShell 和工程自带的 Godot 4.4.1。Windows 需要楷体、宋体、微软雅黑和 Palatino Linotype。请开启 Vulkan 图形设备。影片渲染使用 GPU 视口，纯 headless 不能生成画面。中间帧和音频写入仓库根的 `.cache/teaser`，约需 1.2 GB 空间。

```powershell
$godot = Resolve-Path 'builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe'
& $godot --path next/tools/teaser --disable-vsync --script res://film.gd -- test 72 173 283 382 452 568 604 694 744 813 860 946 1004 1195
& $godot --path next/tools/teaser --disable-vsync --script res://film.gd -- render 0 1260
python -B next/tools/teaser/score.py
python -B next/tools/teaser/encode.py
& $godot --path next/tools/teaser --disable-vsync --script res://cast.gd -- all
python -B next/tools/teaser/gallery.py
```

音频和编码脚本使用 numpy、scipy、soundfile、imageio-ffmpeg。帧范围包含起点，不含终点。影片的 14 段切点在 film.gd 的 CUTS 中。编码将 1920 × 960 的画面上下各加 60 像素黑边，并对 MP4 做完整解码检查。

人物图鉴按 cast.json 的五组模型生成。共 39 张不同的单图，包含 35 张人物及造型、4 张交互设施。两组图会重复展示看板或仓库。gallery.py 输出可独立打开的 HTML 和带有中文文件名的 ZIP。
