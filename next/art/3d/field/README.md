# 王都与原野 · 第一组造型样例

原创静态网格，单位米，Y 向上，正面朝 +Z。四个生物的原点在脚底，日轮短剑的原点在握柄。单材质、顶点色与面法线，无外部贴图、UV、骨骼或动作。导入后保留 COLOR_0。样例独立于正式角色和替换清单，不会覆盖原有角色。

| 文件 | 对象 | 三角面 |
| --- | --- | ---: |
| sentinel.glb | 狮门巡守，含剑盾 | 1388 |
| sunblade.glb | 日轮短剑 | 356 |
| cragbull.glb | 岩角牛 | 1066 |
| lastiara.glb | 金冠版拉丝媞雅拉，含佩剑 | 1552 |
| archer.glb | 阿卡狄亚弓手，含反曲弓及箭囊 | 1177 |

仓库根运行以下命令重建模型与 1600×1000 预览图。图片输出到 /tmp/field_proofs。合照保持相同比例，单件图为便于观察分别调整了大小。角色服装与武器均属同一网格，暂未拆件换装。

```sh
python3 next/tools/field_models/build.py
godot --path next/client/3d --script ../../tools/field_models/preview.gd
```
