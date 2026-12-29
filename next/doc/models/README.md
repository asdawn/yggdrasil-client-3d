# 遗迹传说 · 模型图册

打开 [index.html](index.html) 可离线浏览。按名称、模型键或七位物品编号检索，点图放大。右上角可下载 GLB、结构图和渲染图。相同模型下的名称按钮能切换各条目的设计说明。也可从 [美术设定](../art/index.html) 的人物、怪物和物品卡片直达对应条目。

## 当前范围

| 分类 | 条目 | 共用方式 |
| --- | ---: | --- |
| 人物 | 18 | 7 个联机角色、2 个离线造型、3 款额外造型与 6 份设计预览 |
| NPC | 13 | 王都 8 名居民、2 名城镇商人、1 名伤员和 2 名导师预览 |
| 怪物 | 123 | 111 个常规名称与 12 个事件名称共用 34 个基础模型。九头蛇由游戏动态生成，单独显示 |
| 物品和宝物 | 79 + 24 | 7,465 个模板按 102 个美术键归并，另含城市用仓库宝箱 |
| 场景 | 17 | 地标、建筑、柏树、橄榄树、草与野花等 |

合计 274 个条目、183 个 GLB。63 个模型有骨骼，120 个为静物。部分怪物与人形角色共用模型。所有结构图均以当前模型为准，文字说明保留后续精修目标。带「设计预览」的职业、变体和导师尚未作为新角色开放。物品模型用于设计和核对比例，游戏中的图标、身上装备与地面掉落各自保留现有的显示方式。

- 每份 `plates/*-views.webp` 为 2016 × 768。前三栏按同一比例绘制正面、侧面、背面。末栏从蒙皮骨架读取绑定关节和父子关系。多部件静物显示网格原点与中心的连线，单网格静物显示线框。
- 每份 `plates/*-render.webp` 为 768 × 768。使用 Godot 正交镜头、斜角灯光、模型原有颜色及材质。程序纹理按材质名复用织物、皮革、木纹、自然颗粒与金属。单独导出 GLB 时，外部查看器只读取文件中保存的材质，程序生成的细纹需由 Godot 加载。当前属于 Beta 建模稿，未逐件绘制高精度 UV 贴图。

## 同步修改

在项目根目录执行。需要 Python 3.11 或更新版与 Godot 4.4.1。Windows 优先使用仓库的构建工具，也可通过 `--godot 路径` 或环境变量 `GODOT_BIN` 指定引擎。渲染需要图形环境，纯校验无需启动引擎。

```powershell
python -B next/tools/model_book.py --rebuild
python -B next/tools/model_book.py --check
```

`--rebuild` 从美术表更新设定集，并重新生成场景与物品目录中的脚本模型。会覆盖生成文件，手改 GLB 后请只运行不带参数的 `python -B next/tools/model_book.py`。弓手与英灵的 5 份现成场景 GLB 由各自的专用工具维护，图册读取这些文件。脚本对 GLB、图版渲染器和共用材质计算摘要。改一个模型只更新它的两张图，修改共用渲染或材质时刷新整套。只改文字时更新索引。需要强制重绘可加 `--force`。

| 修改对象 | 维护位置 |
| --- | --- |
| 人物、居民、预览与任务地标 | 联机造型与刺绣见 `starters.py`、`heraldry.py`。 `next/tools/field_models/cast.py`、`cast_mesh.py`、`studies.py` 共用人体、关节、服装与附件函数。弓手和英灵另见 `next/art/3d/ARCHER.md` 与 `README.md` |
| 怪物、商人 | `actors.py`、`beasts.py`、`highlands.py`、`wildlife.py`、`rig_mesh.py`。修改 `next/client/3d/assets/bestiary.json` 可让单个名称改用另一套模型 |
| 物品及宝物 | `items.py`、`item_mesh.py`、`item_relics.py`。只重做单剑可运行 `python -B next/tools/field_models/items.py gear.1`，然后刷新图册 |
| 建筑和植被 | `places.py`、`town.py`。地表与分布分别由 `next/client/3d/paving.gdshader`、`assets/groundcover.gd` 控制，草簇只做显示 |
| 画面和图版 | `next/client/3d/assets/finish.gd` 负责共用纹理，`studio.gd` 负责布光、相机和结构图标注 |

世界规则或物品号段变动后先运行 `python -B next/tools/world_catalog.py`，核对美术 CSV 和怪物映射，再运行上述重建命令。图册会检查世界表中的每个物品 ID、各条角色记录及所有怪物是否有对应的模型。

## 离线打包

运行 `python -B next/tools/package_model_book.py` 更新 `builds/Reliquia-Model-Studio.zip`。如有四个职业的实机截图，追加 `--shots .cache/rig-check` 可将指定的八张截图放到首页。整包解压后打开根目录的 `index.html`。压缩包用于查阅，重新生成需要项目源码。

## 校验

```powershell
python -B next/tools/world_catalog.py --check
python -B next/tools/art_catalog.py --check
godot --headless --path next/client/3d --script verify.gd -- --model
godot --headless --path next/client/3d --script verify_actors.gd
godot --headless --path next/client/3d --script res://assets/verify_field.gd
godot --headless --path next/client/3d --script res://assets/verify_field.gd -- --places
godot --headless --path next/client/3d --script ../../tools/field_models/item_check.gd
```

运行和生成均无需旧素材目录。弓手、英灵部分人体曲面来源于 MakeHuman CC0 核心素材，出处与再生成方式见项目内的 `next/art/3d/README.md`。
