# Aqua · 38 号重制与 UE5 回导

[三维预览](index.html)　[常规镜头 GLB](AquaField.glb)　[UE 近景 GLB](AquaUE.glb)　[造型对照](before_after.png)　[多角度设定](turnaround.png)　[UE 实拍](AquaPortrait.png)

在 HTTP 服务中打开本目录，浏览器需支持 WebGL 2。拖动旋转，双指或滚轮缩放。预览页使用静止网格和单独的灯光，渲染结果以 Godot 与 UE 实拍为准。原版 38.glb 和 Study38 样板保留，未切换正式客户端默认角色。

## 造型与素材
在项目 38 号角色、核准肖像和原有建模脚本基础上，按新三视图调整了面部、虹膜、眼睑、发环、分层长发、立领、蝴蝶结、双层裙褶、金属镶边和手杖。使用原有 21 骨骼，单材质，+Z 朝前，高约 1.78 米。图像与模型来源如下。

- 参考图由内置 ImageGen 根据 3D 仓库的 approved-2d/38.png 和 aqua-compare.png 生成，[提示及输入记录](imagegen.txt)。沿用 38 号的 [julian 视觉参考](https://sketchfab.com/3d-models/aqua-konosuba-ed0a8da0978f4779b3353a84bd21bef2)，未下载该角色网格。
- [Poly Haven Crepe Satin](https://polyhaven.com/a/crepe_satin) 的 1K 漫反射、法线和粗糙度参与衣料图集制作。[Poly Haven 许可](https://polyhaven.com/license) 为 CC0。
- [tevy Oval-Cut Ruby v1](https://tevy.dev/models/oval-cut-ruby) 提供 CC0 切割几何，调整尺寸、方向和颜色后用于胸针。上述素材声明仅适用于相应素材，角色仍为内部评审样板。

## 对照验证
UE 5.5.4 在 RTX 2080 上导入近景 GLB，重开工程，输出 4 个原生机位并导出 GLB。导入、回导、截图均为 0 错误、0 警告。返回网格保留 181,150 个三角面和 21 根骨骼，顶点数由 104,745 变为 104,703。
[同光照对照](pipeline.png) 的左中右分别为 Blender 直接导入、UE 原始回导、恢复原始 ORM 和静止绑定的回导结果。直接回导的粗糙度、金属度平均绝对误差为 52.74 和 31.67 个色阶，恢复原图后这两项为 0。最大绑定矩阵偏差由 1.54×10⁻⁵ 降为 1.85×10⁻⁶。仅适用于此次未修改骨架、ORM 的往返测试。视觉提升主要来自重做造型和材质，未观察到单纯经 UE 回导会提升 Godot 画质。

| Q8B 单角色王都 | 三角面 | 两轮 FPS |
| --- | ---: | ---: |
| 上一版 Study38 近景 | 51,344 | 51.3 / 52.1 |
| 本版 Blender 直出 | 181,150 | 43.5 / 43.0 |
| 本版 UE 回导修正 · 2K | 181,150 | 43.5 / 43.6 |
| 本版 Blender 减面 · 1K | 39,852 | 53.3 / 52.7 |

Godot 4.4.1、FD690 兼容渲染、1280×720，关闭垂直同步，固定广场单人待机，预热 20 帧后各计 90 帧，正反各一轮。四个新版文件各通过 7 种状态、每种 36 帧的骨架检查。未验证联机多人、布料碰撞或自动换档。手杖随左手，尚未拆为可更换武器。
[帧率](plaza.txt)　[动作](poses.png)　[绑定检查](validation.json)　[材质误差](texture_diff.json)　[UE 导入明细](ingest.json)

[Blender 直出 GLB](Aqua.glb)　[复验工具和用法](../../../tools/legends/aqua38/README.md)
