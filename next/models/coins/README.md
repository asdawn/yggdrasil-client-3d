# AQUA · 金银铜币

**AQUA（铜币）是主货币。** 钱包、掉落、报价、奖励和费用均以整数 AQUA 结算。旧存档每个余额单位沿用为 1 AQUA。野外寻宝得到的金币可在背包逐枚兑换，每枚 1,000 AQUA。银币尚未设置兑换率。

![金币、银币、铜币同一比例的正反面，上排为三圈水纹和字母，下排为阿库娅浮雕](aqua.webp)

| 币面铭文 | 字母 | 直径 × 厚度 | 精细浮雕 GLB | 轻量 GLB | 近照 |
| --- | --- | --- | --- | --- | --- |
| 1 GOLD AQUA | G | 40 × 4.0 mm | [153,878 面](gold-aqua.glb) | [1,024 面](gold-aqua-lite.glb) | [金币](gold-aqua.webp) |
| 1 SILVER AQUA | S | 32 × 3.2 mm | [155,444 面](silver-aqua.glb) | [1,024 面](silver-aqua-lite.glb) | [银币](silver-aqua.webp) |
| 1 AQUA | A | 24 × 2.4 mm | [147,442 面](copper-aqua.glb) | [1,024 面](copper-aqua-lite.glb) | [铜币](copper-aqua.webp) |

正面三圈水纹围绕字母。背面沿上弧刻有 IN GOD WE TRUST，头像直接取自[已采纳的 38 号 2D 原画](../../doc/art/legends/approved-2d/38.png)。精细版两面为真实浮雕，侧边有 96 道齿纹。轻量版保留倒角，用法线贴图表现浮雕。两版均内嵌贴图，以米为单位，Y 轴向上，正面朝 +Z。原点在竖立时的最低点，币心位于原点正上方一个半径处。

[3D 资源表](../../client/3d/assets/catalog.json)中的 `gold_aqua`、`silver_aqua` 和 `aqua` 对应三个轻量模型。野外货币掉落使用放大 16 倍的铜币和实际金额标签。二维地面掉落和三维标签共用[铜币图标](../../art/icon/aqua.png)。

## 重建模型

在仓库根目录运行下列命令。需要 Python 3、NumPy、SciPy 和 Pillow。正面使用 TeX Gyre Pagella Bold，背面使用 Liberation Serif Bold。可用 `--initial` 和 `--inscription` 分别指定字体文件。

```sh
python3 next/tools/coins/build.py
```

加 `--metal gold`、`--metal silver` 或 `--metal copper` 可只制作一种。重建铜币同时更新拾取图标。[币面与浮雕](../../tools/coins/dies.py)控制头像取景、字距和水纹。[网格与材质](../../tools/coins/build.py)控制尺寸、金属颜色和细分精度。预览图单独渲染。
