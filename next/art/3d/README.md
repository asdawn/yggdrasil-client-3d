# 拉丝媞雅拉 · Lastiara

两套持剑礼服共用一套骨骼。金冠版采用少年剑士的脸型和较窄的肩线，配红宝石额饰、金边立领和蓝绿色披袖，花簪版改用绀蓝、月白和金色，配花簪垂珠、蓝宝石、露肩褶袖和多层裙摆。花簪版还调整了眼眶、鼻梁和下颌。每份 GLB 都可以独立导入 Godot 或 Blender。

| 文件 | 用途 | 三角面 | 网格 | 材质 |
| --- | --- | ---: | ---: | ---: |
| `lastiara_festival.glb` | 花簪版近景 | 277,006 | 12 | 22 |
| `lastiara_festival_field.glb` | 花簪版远景 | 102,224 | 3 | 22 |
| `lastiara.glb` | 金冠版近景 | 286,434 | 11 | 21 |
| `lastiara_field.glb` | 金冠版远景 | 109,954 | 3 | 21 |

Y 轴向上，正面朝 +Z，原点在双脚之间。黑棘堡中按 1.38 倍展示。远景版将身体与服饰按材质合并到同一网格，保留独立头发和直剑。每个文件内嵌 10 张 PNG，脸部着色和发色还用到了顶点色，重新导出时请保留 `COLOR_0`。

26 根骨骼驱动 4 秒的 `Idle` 循环。胸腔随呼吸起伏，头部、发束、裙摆和持剑手跟随摆动。直剑绑定在右手 `Hand_R` 下的 `Sword`。裙下省略了遮蔽部分，握剑手按固定姿势建模。跑跳、挥剑、换装和多人同屏性能尚未验证。两套造型仅用于独立预览，不改变默认演示或正式客户端。

## 金冠近景版 · 自然持剑

`lastiara_carry.glb` 延用成熟版面部，参考工程里的 `next/src/godot/assets/next/preview/lastiara_full.jpg` 调整右臂。肩肘放松，手背向外，剑从右手斜向裙前。护手可绕剑轴单独定向，手指保持固定握姿。该版本供近景预览，未替换场景默认模型。

在仓库根目录执行以下命令重新导出并检查。生成器需要 Python 3 和 Pillow。`--view=stance` 可替换为 `grip`、`study` 或 `folio`。

```sh
python3 next/tools/lastiara/couture.py --low-carry
godot --headless --path next/src/demo3d --script lastiara.gd -- --low-carry --check
godot --path next/src/demo3d --script lastiara.gd -- --low-carry --view=stance
```

## 在 Godot 4.4.1 预览

从含有 `next/` 的目录运行，按 Esc 退出。以下命令分别展示花簪版近景、三视图和黑棘堡固定机位。去掉 `--festival` 即可查看金冠版。

```sh
godot --path next/src/demo3d --script lastiara.gd -- --view=folio --festival
godot --path next/src/demo3d --script lastiara.gd -- --view=study --festival
godot --path next/src/demo3d --script lastiara.gd -- --view=keep --game-mesh --festival
```

`--game-mesh` 选择远景版。追加 `--time=3.25 --shot=/tmp/lastiara.png` 可在指定动作时刻截图并退出。录制一轮待机可运行以下命令。

```sh
godot --path next/src/demo3d --resolution 1280x720 --fixed-fps 30 --quit-after 120 --write-movie /tmp/lastiara.avi --script lastiara.gd -- --view=folio --festival
```

## 《星辉觉醒》两秒短片

在仓库根目录运行以下命令。第一条播放，第二条逐帧检查镜头、剑柄挂点、抬剑高度和表情，最后两条使用 Godot 录制 60 帧并用 FFmpeg 输出 1080p 无声视频。

```sh
godot --path next/src/demo3d --script lastiara.gd -- --view=awakening
godot --headless --path next/src/demo3d --script lastiara.gd -- --view=awakening --check
godot --path next/src/demo3d --audio-driver Dummy --resolution 2560x1440 --fixed-fps 30 --quit-after 60 --write-movie /tmp/awakening.avi --script lastiara.gd -- --view=awakening
ffmpeg -i /tmp/awakening.avi -vf 'scale=1920:1080:flags=lanczos:out_color_matrix=bt709' -an -c:v libx264 -preset medium -crf 15 -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart /tmp/awakening.mp4
```

`awakening.gd` 在近景模型上创建低眉和微笑的表情，按手腕位置计算肩肘关节姿势。`lanterns.gdshader` 绘制远处灯火，`swordlight.gdshader` 根据头部和剑的投影位置绘制赤瞳和流光。为保留独立脸部网格，短片会自动选用近景版。动作只在 Godot 预览时生成，单独导入 GLB 仍只有待机。

## 画风对照

| 参数 | 视频 | 画面特点 |
| --- | --- | --- |
| `--style=studio`（默认） | `awakening.mp4` | 修订版，夜城灯火、实时补光和金属反射 |
| `--style=meadow` | `meadow.mp4` | 旷野水彩，日光、层叠山林与柔和色块 |
| `--style=prism` | `prism.mp4` | 动漫渲染，星盘、分层阴影和发束高光 |

三段金冠版短片共用两秒动作和固定镜头。阴影、发丝、皮肤和金属材质由 `illustration.gd` 与 `illustration.gdshader` 切换。脸部线条随表情变形。短片中的远山和星盘由着色器生成，只用于背景。在黑棘堡中，切换风格仅替换主角材质，地形、其他角色与光照环境沿用原场景。随包的 `field-test.png` 从左到右依次为修订版、旷野水彩、动漫渲染。

```sh
godot --path next/src/demo3d --script lastiara.gd -- --view=awakening --style=prism
godot --path next/src/demo3d --script lastiara.gd -- --view=awakening --style=meadow
godot --path next/src/demo3d --audio-driver Dummy --resolution 1280x720 --disable-vsync --print-fps --quit-after 240 --script lastiara.gd -- --view=keep --game-mesh --style=meadow
```

在 FD690、Godot 4.4.1 Compatibility 下关闭垂直同步，黑棘堡中替换一名角色，每种材质各运行 240 帧。引擎报告的每秒帧数为修订版 41–42、旷野水彩 41、动漫渲染 41。短测没有显示明显的帧率差距。风格化材质使用固定光向，正式接入还需处理火光、阴影、倒影以及多人同屏时的性能。原场景的植被与建筑也需单独统一配色和明暗。

## 重新生成与校验

预览已有模型无需 Python。重新生成需要 Python 3、Pillow 和随包的 `next/tools/lastiara/hm08.json.gz`。以下第一条命令会覆盖四份 GLB，其余命令检查导入、骨骼、直剑挂点、动作时长和首尾关键帧。

```sh
python3 next/tools/lastiara/generate.py
godot --headless --path next/src/demo3d --script lastiara.gd -- --check
godot --headless --path next/src/demo3d --script lastiara.gd -- --check --game-mesh
godot --headless --path next/src/demo3d --script lastiara.gd -- --check --festival
godot --headless --path next/src/demo3d --script lastiara.gd -- --check --festival --game-mesh
```

在 `next/tools/lastiara/` 下，`anatomy.py` 和 `portrait.py` 控制皮肤曲面、比例和五官，`mane.py` 负责发束，`wardrobe.py` 与 `festival.py` 分别制作两套服饰。`grip.py` 将手掌和五指弯曲到剑柄周围，`regalia.py` 制作首饰、鞋和剑，`textiles.py` 生成刺绣与材质，`rig.py` 定义骨骼和关键帧，`mesh.py` 负责造型曲面和 GLB 写出。独立预览的背景使用 `next/src/demo3d/atelier.gdshader`。

## 底模与素材来源

头部、颈肩和双手以 [MakeHuman 的 CC0 核心素材](https://static.makehumancommunity.org/about/license.html) 为基础，经过比例调整、局部重塑和曲面细分。随包的 `hm08.json.gz` 是所用区域的顶点、四边形及采样肤色。角色的服装、刺绣图案、发束、首饰和武器由本项目的脚本生成。角色参考图未打包。

只有重新提取底模数据时才需要以下上游输入。将四个文件放在同一目录下，执行 `python3 next/tools/lastiara/prepare.py /path/to/inputs`。脚本核对各文件的 SHA-256 后重写 `hm08.json.gz`。

- [MakeHuman 核心数据目录](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data) 中的 `3dobjs/base.obj`，以及 `targets/macrodetails/` 下的 `asian-female-young.target` 与 `caucasian-female-young.target`。
- [MakeHuman CC0 系统素材包](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip) 中的 `skins/young_caucasian_female/young_lightskinned_female_diffuse.png`，用于采样顶点肤色。

## 拉丝媞雅拉 · R99

游戏默认场景模型为 `lastiara_r99_field.glb`。从混元 3D 测试素材继续完成分件、绘制、蒙皮和六段动作，左袖肘部修订至 R99。保留 `lastiara_field.glb` 与 `lastiara_festival_field.glb`，供原版和礼装切换。R99 的剑和右手分别为 Longsword 与 SwordHand，空手时使用 RelaxGrip 形变。运行时姿势和技能出手点由客户端战斗控制器驱动，倒地时采样模型中的 death 动画。

R99 SHA-256 为 `81cc0ccfe6b3c7ae2a6c20831acf9f9d17103b276043855b93ff14d7b9940c96`。
