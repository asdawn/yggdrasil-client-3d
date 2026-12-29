# 38 号 Aqua 复验

从 3D 仓库根目录执行。模型和测量记录见[模型目录](../../../models/legends/aqua38/README.md)。原始输入为 Blender 导出的 Aqua.glb，包含蒙皮和贴图。未保存这版的 Blender 工程和完整建模脚本。

## Godot 4.4.1

以下命令在临时目录里写入报告。默认检查 Blender 直出、常规镜头版和 UE 回导修正版。检查涵盖 21 个骨骼及绑定矩阵、各顶点权重、法线、UV、切线、材质、贴图规格、三角面数和客户端法师控制器的七个动作。

```sh
model="$PWD/next/models/legends/aqua38"
tools="$PWD/next/tools/legends/aqua38"
project="$PWD/next/client/3d"
work=$(mktemp -d)
cp "$model"/*.glb "$work/"
godot --headless --path "$project" --script "$tools/validate.gd" -- "$work" "$work/validation.json"
```

有图形设备时，在相同终端执行以下命令。王都场景会按正反顺序各测一轮，将数据及截图写到临时目录。采用固定窗口尺寸并关闭垂直同步。

```sh
godot --path "$project" --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --disable-vsync --script "$tools/plaza_check.gd" -- "$model/../study38/Study38_L0.glb" "$work"
```

## UE 5.5.4 往返

Linux 工作站需要 UE 5.5.4、可用的 Vulkan GPU、Xvfb、Python 3 和 Pillow。使用一个新的临时工程，避免写入已有内容。设置 UE 为引擎安装根目录，默认路径为 $HOME/unreal/UE_5.5.4。沿用上面的变量。

```sh
cp -R "$tools/ue" "$work/ue"
mkdir "$work/ue/inbound"
cp "$model/Aqua.glb" "$work/ue/inbound/"
bash "$work/ue/verify.sh"
cp "$work/ue/out/AquaRaw.glb" "$work/"
python3 "$tools/restore.py" "$work/Aqua.glb" "$work/AquaRaw.glb" "$work"
godot --headless --path "$project" --script "$tools/validate.gd" -- "$work" "$work/validation.json" --full
```

如使用两台设备，只需将 ue 目录和 inbound/Aqua.glb 一起传到工作站，然后把 out/AquaRaw.glb 取回。verify.sh 依次导入、重启后回导、再重启后截取四个机位。原始回导件由工作站生成，不重复入库。

restore.py 用于未编辑骨骼、静止姿势、UV 和材质的往返对照。它校验关节顺序、父子关系和静止姿势，再恢复源文件的绑定矩阵、静止姿势、ORM 贴图和署名信息。对改动过骨架或材质的工程，请保留编辑结果，单独评估差异。--full 会额外验证原始回导件，对其放宽绑定矩阵误差阈值。
