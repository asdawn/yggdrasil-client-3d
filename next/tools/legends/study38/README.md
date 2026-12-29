# 38 号样板复验

在 3D 仓库根目录运行，使用 Blender 5.0.1、NumPy 和 Godot 4.4.1。原始 04 版 GLB 的网格和顶点顺序决定衣料与头发的纹理位置。构建脚本只接受这个版本。导出时使用独立目录，保留原件与评审样板。

```bash
src="$PWD/next/tools/legends/study38"
base="$PWD/next/models/legends/38.glb"
out="$PWD/builds/study38-local"
mkdir -p "$out/empty"
printf 'config_version=5\n' > "$out/empty/project.godot"
blender --background --factory-startup --python-exit-code 1 --python "$src/build.py" -- "$base" "$out"
godot --headless --path "$out/empty" --script "$src/check.gd" -- "$PWD/next" "$out"
```

使用仓库已有的 GLB 时可以跳过 Blender，将三个样板 GLB 复制到上面的输出目录，再运行检查。用桌面会话执行下列命令生成同机位图、空场测试和王都测试。王都需要完整 3D 仓库，包括 `next/src/client/maps/` 的地图副本。Linux Wayland 环境可追加 `--display-driver wayland`，放在单独的 `--` 之前。

```bash
godot --path "$out/empty" --audio-driver Dummy --rendering-method gl_compatibility --resolution 1600x1000 --script "$src/preview.gd" -- "$base" "$out" sheet
godot --path "$out/empty" --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 --disable-vsync --script "$src/preview.gd" -- "$base" "$out" bench
godot --path next/client/3d --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 --disable-vsync --script "$src/plaza_check.gd" -- "$out"
```

`surface.py` 读取原始曲面及分组，生成 UV 和近景中点。`atlas.py` 生成材质纹理。`bind.py` 用原稿的厘米坐标计算关节位置和过渡权重。`build.py` 在 Blender 中创建网格、骨架与材质，导出三个 GLB 和含贴图的可编辑工程。对照与性能说明见 3D 仓库 `next/models/legends/study38/README.md`。
