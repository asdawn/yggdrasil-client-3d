# 英灵与神灵 · 三维粗模 05

[离线造型室](index.html)　·　[十人侧面](profiles.png)　·　[十人全身](lineup.png)　·　[卡蒙斯与罗宾汉](details.png)　·　[原始造型档案](../../doc/art/legends/README.md)

## Windows 场景模型

史黛拉、阿库娅和厄里斯分别使用原档案 35、38、39。运行 python -B next/tools/legend_costumes.py（需要 NumPy）可从本目录的 GLB 重建场景用的 [glacier](../field/glacier.glb)、[tide](../field/tide.glb) 和 [grace](../field/grace.glb)。保留原件的网格、配色和来源记录，按各自姿势绑定 26 个骨骼节点。阿库娅以左手杖尖为施法点，史黛拉用右手月纹悠悠球，厄里斯用右手金币。人物职业、装备和技能以当前游戏设定为准。

选角卡由 next/tools/legend_portraits.gd 使用场景模型渲染。用 next/tools/legend_poses.gd 在 1536×896 下输出检查图。上排依次为待机和跑步，下排为施法和换装。检查长裙及手持物的遮挡。以下静态模型说明仅针对原档案。

默认打开[罗宾汉](index.html#36)。点击「半身」检查颈肩和手势，点击「头部」检查发际、耳廓、下颌与眼神。「白模」隐藏配色。用左右方向键切换角色时，保留预设取景、角度和白模状态。拖动可旋转，滚轮可缩放，按住 Shift 拖动可平移。「全身」保留角度，「复位」回到正面全身。网页内嵌十个模型，支持离线使用和逐个下载。

## 05 版 · 罗宾汉与卡蒙斯

[罗宾汉](index.html#36)　·　[卡蒙斯](index.html#37)　·　[四视图](details.png)　·　[半身细节](robin-camoes.png)　·　[白模](robin-camoes-clay.png)　·　[造型脚本](../../tools/legends/robin_camoes.py)

![左侧是罗宾汉，右侧是卡蒙斯。每组依次为 04 版与 05 版](robin-camoes-compare.png)

同一机位、相同比例。每组左边是 04 版，右边是 05 版。旧模型取自提交 `ea03527`，对照图作为历史记录保留。四视图、半身和白模图随当前模型重建。

- **罗宾汉** 抬起持弓手，在倾斜弓面内以握把中心对称生成上下弓臂。弦长约 1.50 米。新做了翻边猎帽、红羽、兜帽、披肩、护臂和箭袋。三角面从 90,994 降至 43,162。
- **卡蒙斯** 沿下颌塑造卷须，保留眼罩。月桂枝沿发际和肩甲曲面排列。重做皱领、胸甲、束膝裤、羽笔、诗集和佩剑。三角面从 115,674 降至 64,856。
- 两人都调整了靴底、肘部和披风。衣褶与配饰间的[环境遮蔽](../../tools/legends/occlusion.py)按三维网格计算并烘入顶点色。白模模式隐藏这些颜色，可直接检查轮廓和接缝。其余八位沿用 04 版 GLB。

## 04 版 · 阿库娅

[新版 Aqua 模型与 UE 回导验证](aqua38/README.md)　·　[新版三维预览](aqua38/index.html)

[旋转查看](index.html#38)　·　[模型文件](38.glb)　·　[四视图](aqua.png)　·　[头肩特写](aqua-portrait.png)　·　[白模对照](aqua-clay.png)　·　[造型脚本](../../tools/legends/aqua.py)

![左为 03 版，右为 04 版，使用相同机位与比例](aqua-compare.png)

左为 03 版，右为 04 版。白模对照图上排为 03 版，下排为 04 版。两张对照图保留历史版本，四视图和头肩特写随模型重建。

参考 julian（@julianmigueldescolado2008）的 [Aqua konosuba](https://sketchfab.com/3d-models/aqua-konosuba-ed0a8da0978f4779b3353a84bd21bef2) 公开预览。参考作品页面标注 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.zh-hans)。本次在项目 38 号模型上调整了头脸比例、发环、长发、双尖角上衣、蓝紫双层裙和高靴，沿用伸手持杖的姿势并将持杖手略向外移。未导入外部网格或贴图。角色发行授权仍需另行核实。

沿曲面重新安排采样点，优先保留眼睑、下颌与头发轮廓。三角面从 137,354 降至 12,836，原定身高 1.65 米，含发饰约 1.78 米。其余九位的 GLB 沿用 03 版。

## 六位女性的比例与细节

[六人全身](women.png)　·　[半身](busts.png)　·　[面部](faces.png)　·　[同机位白模对比](comparison.png)　·　[厄里斯四视图](eris.png)　·　[南丁格尔五视图](nightingale.png)　·　[南丁格尔头部](portrait.png)　·　[南丁格尔白模](clay.png)

![六人半身](busts.png)

身高设定沿用 02 版。按各人的轮廓分别调整颈肩、胸廓、腰胯和四肢。以下比例指左右肩关节中心之间的距离变化，成衣的外轮廓还受披肩、袖型和姿势影响。甘道夫和柏拉图沿用 02 版原模型。

| 角色 | 肩距收窄 | 造型细节 |
|---|---:|---|
| 阿库娅 | 11.0% | 居中发环、分层刘海、双尖角上衣和金边高靴 |
| 赵灵儿 | 13.9% | 交领、花枝刺绣、腰封流苏和莲花蛇杖 |
| 拉丝媞雅拉 | 9.6% | 额冠、红色领结、束身衣褶、泡袖与金锷 |
| 史黛拉·霍华德 | 12.7% | 贝雷帽、衬领、披肩绶带和月纹悠悠球 |
| 厄里斯 | 13.2% | 眨眼、帽沿蕾丝、腰链和双指夹币 |
| 南丁格尔 | 8.3% | 围裙肩带、立领、袖口花边与灯架 |

[白模对照图](comparison.png)每两张为一组，左为 02 版，右为 03 版。每行两位角色，顺序与上表一致。对照图保留 02 版网格的渲染结果，常规重建只更新当前版本的图。

## 十人模型

| 编号 | 角色 | 模型 | 部件数 | 三角面数 | 造型检查重点 |
|---:|---|---|---:|---:|---|
| 38 | [阿库娅](index.html#38) | [38.glb](38.glb) | 28 | 12,836 | 环形发髻、蝴蝶结、蓝紫双层裙、短杖 |
| 32 | [赵灵儿](index.html#32) | [32.glb](32.glb) | 28 | 149,068 | 发髻、双束长发、蛇杖 |
| 25 | [甘道夫](index.html#25) | [25.glb](25.glb) | 27 | 106,238 | 帽檐、长髯、分层灰袍、火杖 |
| 36 | [罗宾汉](index.html#36) | [36.glb](36.glb) | 29 | 43,162 | 红羽猎帽、箭袋、居中握把与对称弓臂 |
| 16 | [拉丝媞雅拉](index.html#16) | [16.glb](16.glb) | 28 | 178,452 | 宝石冠、褶裙、金锷直剑 |
| 35 | [史黛拉·霍华德](index.html#35) | [35.glb](35.glb) | 27 | 135,432 | 侧马尾、短披肩、悠悠球 |
| 39 | [厄里斯](index.html#39) | [39.glb](39.glb) | 30 | 177,916 | 靛色头纱、银发、金币 |
| 37 | [卡蒙斯](index.html#37) | [37.glb](37.glb) | 32 | 64,856 | 金色月桂肩甲、羽笔、诗集、佩剑 |
| 33 | [柏拉图](index.html#33) | [33.glb](33.glb) | 22 | 86,538 | 托举姿势、正十二面体 |
| 34 | [南丁格尔](index.html#34) | [34.glb](34.glb) | 26 | 140,188 | 白帽、长围裙、黄铜灯 |

## 建模说明

- 本版按头骨、眼窝、耳廓、胸廓、肩胛、腰胯、膝和踝等位置建立曲面。鼻唇、头发、手指、领口、衣褶、背带和主要道具使用实体网格或曲面。角色颜色来自顶点与材质。GLB 不包含角色图片、UV 投影或相机朝向面片。
- 款式和色彩以[已采纳的形象](../../doc/art/legends/approved-2d/)和[正背面草图](../../doc/art/legends/draft-3d/)为参考。卡蒙斯使用月桂肩甲，罗宾汉的弓以上下对称的曲线生成。图册中的头像只用于角色选择。
- 长度单位为米，Y 向上，正面朝 +Z。以约 7.2 头身为起点，各人身高与侧面纵深为美术估值。清单中的高度包含帽饰与道具。
- 供静态造型评审。手和衣物为概括造型，多层布料与发束可能存在局部交叠。阿库娅、罗宾汉与卡蒙斯已做减面修订。全员尚未做动画拓扑、骨骼或蒙皮。客户端资源未替换。

## 重建及检查

在仓库根目录运行 `python -B next/tools/legends/build.py`，依赖 NumPy、SciPy、Pillow 和 Numba。生成器复用 [elf_archers 网格工具](../../tools/elf_archers/mesh.py)，[头部造型脚本](../../tools/legends/portrait.py)沿用了 `sword_pair` 的曲面造型方法。脚本导出 GLB 后回读网格渲染，再生成网页与[模型清单](models.json)。

[躯干及四肢](../../tools/legends/anatomy.py)　·　[头像及发型](../../tools/legends/portrait.py)　·　[服饰与道具](../../tools/legends/people.py)　·　[衣饰细节](../../tools/legends/trimwork.py)　·　[几何与导出](../../tools/legends/geometry.py)　·　[渲染](../../tools/legends/render.py)　·　[网页模板](../../tools/legends/viewer.html)

`node next/tools/legends/check_viewer.cjs` 检查离线文件中的数据、网页脚本语法、GLB 解码、文件哈希、三角面索引、罗宾汉的弓弦和握把位置，以及两种屏幕尺寸下的取景计算。以下命令用 Godot 4.4.1 检查导入后的网格数、顶点色、三角面数和高度。

```powershell
New-Item -ItemType Directory -Force -Path .cache/legends-godot | Out-Null
Set-Content -LiteralPath .cache/legends-godot/project.godot -Value 'config_version=5' -Encoding ascii
& .\builds\toolchain\godot\Godot_v4.4.1-stable_win64_console.exe --headless --path "$PWD\.cache\legends-godot" --log-file "$PWD\.cache\legend-check.log" --script "$PWD\next\tools\legends\check.gd" -- "$PWD\next\models\legends"
```
