# 野外模型与场景物件

## 美术方向

**最终目标为偏写实奇幻。** 当前低多边形模型只供 Beta 试玩与交互验收。现有造型偏 Q 版，轮廓和材质仍显粗糙，保留至最终美术轮集中调整。后续细化时保留原 2D 图中能辨认职业、阵营和敌我关系的颜色、轮廓与武器，人物沿用项目自有的骨架和绑定参数。

- 调整人体头身比、四肢长度与关节位置，按角色设定区分体型。俯视镜头仍应能分清近战、远程和商人。
- 细化脸部骨点、眼眶、嘴角、耳廓和发束，减少头部与四肢的球形感。检查走动、攻击中的轮廓和穿插。
- 完善肩甲分片、皮带扣合、武器握持与布料层叠。区分金属、皮革、布料、岩石的表面纹理与反光，降低纯色块和大平面造成的粗糙感。
- 最终在角色近景和实际游玩距离各检查一遍，确认换装、动作、场景遮挡及目标辨识度。

## 角色与野外轮廓

- [联机角色](../../tools/field_models/starters.py)共用 24 关节骨架。五款披风或腰饰采用独立 UV，256² 纹样由 [heraldry.py](../../tools/field_models/heraldry.py) 生成并写入 GLB。圣骑士的盾牌另有翼剑纹。更改后运行 `python3 -B next/tools/field_models/starters.py`。
- [四足野兽](../../tools/field_models/highlands.py)与原有四足动作共用关节命名。野狼、战犬、雪狼、雪豹、冰犀与岩羊由 `beasts.py` 调用生成。迷宫之主由 `actors.py` 生成，使用独立的冠冕、披肩和背环。九头蛇由 [hydra.gd](../../client/3d/assets/hydra.gd) 构建。
- [场景模型](../../client/3d/assets/field_lod.gd)首次载入时为较大的蒙皮表面生成多级索引，后续实例共用网格，保留各自的骨骼姿态。引擎按投影大小选用层级。图册标注 GLB 完整面数，游戏运行时的实际绘制量随距离和分辨率变化。

## 主要分组

[模型图册](../../doc/models/index.html)提供全量索引。人物、城镇、异形、野生动物和设计预览共用[生成工具](../../doc/models/README.md)。

| 用途 | 模型键和外形 |
| --- | --- |
| greenmarch | `goblin` 哥布林、`hobgoblin` 大哥布林、`orc_archer` 强兽人、`golem` 魔像、`scorpion` 钩尾蝎 |
| shadowmoor | `spider` 蜘蛛、`kobold` 狗头人、`skeleton` 骷髅怪、`orc` 半兽人、`lich` 亡灵巫师 |
| sylvan 和 arcana 商人 | `apothecary` 药商、`armorer` 铁匠 |
| 城镇及野外 | `forge` 铁匠铺、`gate` 城门、`brazier` 火盆、`treasure` 仓库宝箱、`crag` 断岩、`column` 石柱、`crystal` 蓝晶矿、`portal` 传送门 |

2D 造型参考位于 `next/art/fauna/{greenmarch,shadowmoor}.png`、`next/art/actor/{spider,healer,smith}.png` 和 `next/art/journey/landmarks.png`。早期野外人形采用 23 节点 Bip01 主骨架，保留颈部连接锁骨的父子关系。网格、尺寸、材质、绑定姿势和蒙皮由本项目脚本生成。蜘蛛与钩尾蝎分别采用独立的 20 骨、28 骨结构。

`next/client/3d/assets/library.gd` 的 `FIELD` 和 `SCENERY` 负责键名与 GLB 文件映射。相同物种复用网格和材质，每个角色实例保留独立骨架。GLB 含绑定和蒙皮，动作由 Godot 运行时的 `original_actor.gd`、`humanoid.gd` 、`beast.gd` 和 `arachnid.gd` 驱动，外部查看器只显示绑定姿势。场景物件沿用原坐标、交互与通行数据。其他地图的复用外形仍需逐批替换。

## 生成和验收

在仓库根目录运行，生成仅需 Python 3 标准库，验证使用 Godot 4.4.1。

```sh
python -B next/tools/model_book.py --rebuild
godot --headless --path next/client/3d --script res://assets/verify_field.gd
godot --headless --path next/client/3d --script res://assets/verify_field.gd -- --places
```

第一组检查 14 个骨骼模型的蒙皮绑定、实例独立性、移动时的骨骼变化和攻击、受击、死亡、待机姿势的数值。第二组确认 10 件场景物件使用新网格且包围盒有效。需要合照时，移除 `--headless` 并在命令末尾加 `--out=C:/已有目录/models.png` 或 `--out=C:/已有目录/places.png`。
