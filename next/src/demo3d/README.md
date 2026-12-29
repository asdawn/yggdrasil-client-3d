# 黑棘堡

这是一个独立的 Godot 4.4.1 画面演示，使用 Compatibility 渲染器。黑棘堡的城门外有锻炉、车辙和旧补给车。守军的鹿首纹章同时出现在门旗与盾牌上。战士持剑盾，法师手握木杖，弓手背负箭囊。

玩家视角使用一台固定透视相机。位置、朝向和视场角在启动时确定。角色移动、职业切换、战斗、滚轮输入和自动演示均不改变镜头。点击寻路和键盘移动共用画面内的可走区域。

在仓库根目录运行 `godot --path next/src/demo3d`，也可以在编辑器里导入本目录的 `project.godot` 后按 F5。模型和材质由本地代码生成。显示中文需要系统装有中文字体。

| 操作 | 效果 |
| --- | --- |
| 1、2、3 或点击人物或底部职业栏 | 切换战士、法师、弓手 |
| 左键点击地面、WASD 或方向键 | 移动 |
| 左键点击 NPC、物品或怪物 | 靠近后对话、拾取或攻击 |
| 空格或右键 | 攻击最近的怪物，右键点怪物可指定目标 |
| H | 隐藏或恢复界面 |
| R、Esc | 重置演示、退出 |

此演示只预览动作和特效。NPC 对话、拾取、怪物受击和重生都在本地模拟，没有接入服务器或完整的战斗规则。

## 风与水面

草叶、芦苇和树冠共享沿地面传播的阵风。草根固定，叶尖随高度增加摆幅。树枝和树叶按到枝杈根部的距离分配摆幅。落叶飘到池面时触发同位置的环形涟漪，随后短暂漂浮。

右下角的池塘使用固定的水下镜像相机和 832 × 468 的离屏视口。它每帧渲染云层、月亮、岸灯、植被、人物、怪物和物品。水面与界面不在反射层内。额外的镜像渲染会占用显卡资源，倒影的清晰度低于主画面。水波按多组方向波和局部落叶涟漪计算。

进入场景后观察右下方弓手的倒影，按 3 选中弓手并沿岸移动。按 H 可隐藏界面。自动演示的最后两秒也会展示沿岸移动。

## 验证与录制

以下命令从当前目录运行。

- `godot --headless --fixed-fps 60 --script verify.gd` 检查镜头、可走区域和交互。
- `godot --resolution 1440x810 -- --shot=/tmp/blackthorn.png` 保存游戏截图并退出。
- `godot --resolution 1440x810 --fixed-fps 30 --write-movie /tmp/blackthorn.avi --script tour.gd` 录制约 15 秒的固定机位演示。

## 拉丝媞雅拉模型预览

在仓库根目录运行 `godot --path next/src/demo3d --script lastiara.gd -- --view=folio --festival`，并排查看花簪礼服版的胸像与全身。去掉 `--festival` 可切换到金冠版。改用 `--view=study` 查看正、侧、背面，或用 `--view=keep --game-mesh` 在黑棘堡查看远景版。

运行 `godot --path next/src/demo3d --script lastiara.gd -- --view=awakening` 可观看两秒固定机位短片《星辉觉醒》。追加 `--style=meadow` 查看旷野水彩版，或追加 `--style=prism` 查看动漫渲染版。两种材质也可以在 `--view=keep --game-mesh` 下预览。抬眼、微笑、举剑和剑光都由独立预览脚本驱动，默认演示和游戏战斗不受影响。详见[模型规格和录制方式](../../art/3d/README.md)。

## 精灵弓手模型预览

在仓库根目录运行 `godot --path next/src/demo3d --script archer.gd -- --style=fantasy --view=folio`。替换为 `--style=comic` 或 `--style=gothic` 切换日系漫画和暗黑游戏造型。用 `--view=study` 查看正侧背三视图，用 `--view=keep --game-mesh` 观察黑棘堡右侧的弓手。详见[弓手规格与验证方式](../../art/3d/ARCHER.md)。
