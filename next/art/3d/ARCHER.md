# 阿卡狄亚 · 精灵弓手

角色采用设定里的成年女性 B 型，保留金色长辫、长耳、橄榄枝、右肩箭囊和反曲弓。三版都提供近景和场景两个独立 GLB，单位为米，+Y 向上，+Z 朝前，脚下为原点。场景版仍用于近距离视觉测试，大规模同屏性能另行评估。

| 画风 | 文件名前缀 | 近景三角面 | 场景三角面 | 造型 |
| --- | --- | ---: | ---: | --- |
| 奇幻写实 | archer_fantasy | 221,722 | 71,084 | 收窄眼眶，鹿皮护腕，绿金刺绣，木弓 |
| 日系漫画 | archer_comic | 219,634 | 69,976 | 大眼、浅鼻梁、羽饰、白色分片和蓝色内衬 |
| 暗黑游戏 | archer_gothic | 255,970 | 85,416 | 琥珀眼、颊侧旧伤、叠层肩甲、铁弓和红箭羽 |

近景文件后缀为 `.glb`，场景文件后缀为 `_field.glb`。每个文件都内嵌贴图、顶点色、27 根骨骼和 4 秒的 `Idle` 动画。弓的 `BowGrip` 绑定在右手，箭囊的 `ArrowCase` 跟随胸腔，发辫、披风和裙摆有独立的摇摆骨骼。握弓手指按持弓姿势建模。联机客户端通过动作控制器驱动拉弓、射击与移动。场景版按发束减少发片与曲线采样，保留独立发辫骨骼。

## 查看和验证

从包含 `next/` 的目录运行，按 Esc 退出。三个造型可任意搭配三种视图。摄像机固定，三视图由三份同一模型以不同朝向并排展示。

```sh
godot --path next/src/demo3d --script archer.gd -- --style=fantasy --view=folio
godot --path next/src/demo3d --script archer.gd -- --style=comic --view=study
godot --path next/src/demo3d --script archer.gd -- --style=gothic --view=keep --game-mesh
godot --headless --path next/src/demo3d --script archer.gd -- --style=gothic --check
```

追加 `--time=2 --shot=/tmp/elf.png` 可保存指定时间的画面。用 `--check` 验证绑定关系、时长和关键帧是否闭环。黑棘堡只在独立预览中隐藏原弓手并替换为新模型，主场景和客户端保持原样。

日系漫画的分层着色在 Godot 中由 `illustration.gd` 和 `illustration.gdshader` 实现。林地背景由 `woodland.gdshader` 绘制。直接在通用 GLB 查看器打开时，背景、光照和漫画着色会与 Godot 预览不同。

## 重建

Python 3 与 Pillow 可重新生成六个模型。执行 `python3 next/tools/archer/generate.py`，或在末尾追加 `comic` 等造型名只重建一组。脚本覆盖对应的 GLB。角色使用项目共享的 [MakeHuman CC0 底模数据](README.md#底模与素材来源) 制作头颈、肩和手，服装、武器、长耳、发辫、配色、骨骼和动作由本项目的脚本生成。
