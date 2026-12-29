# PC 3D 场景材质

[同机位对照](index.html)　·　[原始材质及许可清单](../../../client/3d/assets/surfaces/SOURCES.txt)

地面按地图组合两套 Poly Haven 的 [CC0 材质](https://polyhaven.com/license)。主城另加城墙和木板。山壁与石块用三个方向投射石纹。场景模型按材质共用贴图和几何，角色服装、皮革及金属沿用原来的配色。角色、敌人的基础模型和骨架不变。

[枝叶透明图集](../../../client/3d/assets/surfaces/canopy.png) 使用内置 imagegen 生成。四区分别映射到随风弯折的几何枝片，颜色受树种、枝条高度和积雪影响。原始提示词如下。

> Create one square TRANSPARENT RGBA foliage texture atlas for a realistic high-end 3D fantasy RPG, 2 by 2 perfectly even grid with NO visible gridlines, NO BACKGROUND. Each quadrant contains an isolated photoreal botanical specimen entire with transparent negative space between tiny individual leaves and between all the slender twigs. Straight-on orthographic flat albedo photography, no cast shadows, no rim highlight, no air outline, consistent neutral diffused illumination, detailed veins and subtle natural warm yellow-green variations with dark shaded gaps. Strictly FOUR separate upright wide fan shapes. In each quadrant, branch stem originates from exact bottom center of its own cell and forks toward top and both upper corners, filling 94 percent of its quadrant but leaving a 3 percent transparent margin. Top left: a broad irregular spreading, extremely finely detailed, lush olive oak branch, dense clusters of around 120 separate small green leaves, light sage at the tips, natural spacing. Top right: a dense dark evergreen spruce bough oriented up, many outward-pointing pine needle sprays, botanical blue-green. Bottom left: wide fern frond cluster in moss green, crisp fine segmented pinnate fronds starting from bottom center. Bottom right: irregular spreading flowering berry bush branch with many small green leaves and clusters of many tiny ivory-white blossoms, subtle yellow stamens, natural. Texture for branch cards. No trunk, no roots, no pots, no background, NO TEXT, no frames, no dividers, no watermarks, no vignettes. No ground.

## 重拍与复测

使用同一个 Windows 发行版自带的 Godot 4.4.1，GL Compatibility，1280 × 720，镜头距离 18.5，隐藏战斗界面。每个点完成预热后测 120 帧，包括逐帧更新镜头、风、粒子、倒影和屏幕后处理。关闭垂直同步。图册的对照只切换静态截图。下面的命令从仓库根目录运行。

```powershell
python -B next/tools/check_landscapes.py --shots .cache/rig-check/samples --benchmark
```

测试没有同时运行联网怪群、战斗特效和完整 UI。结果只适用于取景时的这台机器。F9 关闭粒子、实时倒影和屏幕后处理，保留高清贴图。

### 2026-12-20 单机渲染抽测

NVIDIA GeForce RTX 4060 Laptop GPU，驱动 552.27。下表使用打包任务结束后单独复测的数据。旧版只测了七处。每处取样较短，显卡频率和后台负载会影响结果，不宜从两次测试推算提速比例。

| 取景点 | 旧版平均 FPS | 高清版平均 FPS | 高清版帧时间中位数（ms） | 高清版第 95 百分位（ms） |
|---|---:|---:|---:|---:|
| 迈锡尼 | 153.1 | 229.9 | 3.25 | 10.72 |
| 阿尔戈斯农田 | 596.2 | 201.2 | 2.81 | 9.88 |
| 艾露森 | — | 505.8 | 1.93 | 2.20 |
| 奥瑟兰 | — | 512.0 | 1.90 | 2.30 |
| 荆棘林地 | 202.1 | 330.1 | 1.92 | 6.87 |
| 暮影荒原 | — | 504.1 | 1.73 | 2.58 |
| 阿卡狄亚森林 | 171.0 | 495.0 | 1.94 | 2.21 |
| 帕尔纳索斯山 | 608.4 | 545.3 | 1.82 | 2.06 |
| 亚特兰蒂斯 | 455.8 | 386.9 | 2.39 | 3.16 |
| 德尔斐营地 | — | 657.8 | 1.41 | 2.00 |
| 克诺索斯迷宫 | — | 639.7 | 1.52 | 1.99 |
| 塔尔塔罗斯 | 576.5 | 614.6 | 1.61 | 1.82 |
| 迈锡尼水池 | — | 302.5 | 3.23 | 3.96 |
| 德尔斐高塔第九层 | — | 785.8 | 1.25 | 1.46 |
| 废矿场 | — | 510.0 | 1.82 | 2.36 |
| 腐化林地 | — | 509.7 | 1.94 | 2.17 |

第一次与打包任务重叠的测试中，迈锡尼水池测得平均 88.5 FPS，帧时间第 95 百分位为 25.10 ms。单独复测时为 302.5 FPS 和 3.96 ms。尚未验证集成显卡、长时间游戏或多人同屏的表现。

[主城雨天](rain.png)　·　[猎场地图](hunting.png)　·　[战斗界面](fight.png)

## 2026-12-20 场景与地图复核

[主城地图](map.png)和[猎场地图](hunting.png)共用客户端实际可通行区间，纹理明暗为装饰性地形示意，不表示实际海拔。地图坐标及点击事件保持原定义。集市增加布篷、木架、货箱和果品。野外火盆使用几何火焰和局部灯光，出口改为圆形光纹。上表为上一版材质的性能抽测，未在本次细节更新后重新测帧。

Windows 测试包基于 `1ebfb2b` 的内容构建，SHA-256 为 `0e04b0adcd0f38776844d2e6480b9a2bdbc541b8da79c58283b44fe9bf4dd670`。发行包有 487 个清单文件以及校验清单本身。运行 `python -B next/tools/check_art_release.py` 可用仓库内的文件指纹检查当前提交和发行包，无需下载历史版本。单独检查当前提交可加 `--tree-only`。检查覆盖原文件和旧格式，无法判定转换后的作品来源。
