# 字库（P6 C1-5：中文字体自带）

**这个目录存在的意义是"换台机器不缺字"。** 在这之前仓库里一个字体文件都没有，屏幕上能出
中文纯粹是 Godot 在 Windows 上回落到系统字体（微软雅黑一类）。玩家的机器没装中文字体、
或者用的是精简版系统时，整套 HUD、背包、NPC 面板就全是豆腐块——那不是难看，是没法玩。

## 文件

| 文件 | 说明 |
| --- | --- |
| `reliquia_ui.otf` | **子集字库**（286 KB，1596 码点 / 1448 汉字），客户端默认字体的唯一来源 |
| `ui_theme.tres` | 全局 Theme，只设 `default_font`；由 `project.godot` 的 `gui/theme/custom` 引用 |
| `OFL-NotoSansCJK.txt` | SIL Open Font License 1.1 全文（OFL 要求随字体分发，别删） |

## 来源与许可

- 源字体：**Noto Sans CJK SC Regular**（Adobe/Google，SIL OFL 1.1，允许商用与再分发、要求保留许可与版权声明）。
  `https://github.com/notofonts/noto-cjk` → `Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf`（16.4 MB / 44810 码点）。
  GitHub raw 直连在国内约 2 KB/s，走 `https://cdn.jsdelivr.net/gh/notofonts/noto-cjk@main/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf` 约 1 MB/s。
- 许可：OFL 1.1（见同目录）。名字未改（不是 Reserved Font Name 冲突场景），随包分发合法。
- 16 MB 源字体**不入库**（`.gitignore` 里排了 `server/_scratch/`），子集 286 KB 入库。

## 重建

```bash
# 1) 源字体放到 server/_scratch/fonts/NotoSansCJKsc-Regular.otf（不入库）
# 2) 依赖：pip install fonttools brotli
python tools/godot/mkfont.py            # → godot/assets/fonts/reliquia_ui.otf
python tools/godot/mkfont.py --stats    # 只看字符集规模，不写字库
```

字符集是**从仓库现抠**的，不是手抄：`mkfont.py` 扫 `godot/**.{gd,tscn,tres,cfg}`、
`dataspec/*.toml`、`scripts/*.lua`，把所有非 ASCII 码点 + 全量可打印 ASCII 一起打进子集。
配套闸门 `server/internal/world/c15_font_test.go`：`TestC15BundledFontCoversRepoStrings`
独立扫一遍同样的文件、自己解析 OTF 的 cmap，断言"仓库里出现过的字 ⊆ 字库"，并顺带钉住
"`project.godot` 引了 Theme"与"客户端没有残留 `ThemeDB.fallback_font` 画字"。
**改了中文文案没重跑 `mkfont.py`，这条测试就红**——缺字从此在 CI 里挡，不等玩家截图。

## 已知边界（写清楚，不留假承诺）

- 子集覆盖的是"仓库里出现过的字"。**玩家聊天里别人打出来的任意汉字**不在其中，
  靠 Godot 的字体回落（`Font.fallbacks` + 系统字体）兜。要连聊天也自带，得挂一张
  常用字表（+3500 字约 +600 KB）或整包 16 MB，等上线后看聊天乱码是否真出现再决定。
- 字体走的是矢量（CFF）轮廓，不是点阵：`--worldshot` 在 960×540 下 11 px 的中文偏软。
  像素风更强的替代是缝合像素字体（Fusion Pixel，同样 OFL），换它只需改 `mkfont.py` 的源
  与 `--size` 口径，闸门不变。
- 导出包（`tools/release/export.mjs`）里这份字库怎么活下来，钉了三处：
  `.otf` 是导入资源，`godot --import` 生成的 `reliquia_ui.otf.import` 决定它进不进 pck（两个都要提交）；
  `export_presets.cfg` 两个预设的 `include_filter="assets/fonts/*.txt"` 把 OFL 原文也塞进 pck——
  许可文本不是 Godot 资源，`export_filter="all_resources"` 默认**不带**它；
  发布脚本再把 `OFL-NotoSansCJK.txt` 复制到 zip 根目录（和 `ca.crt` 同级），因为 pck 里那份玩家看不见。
  这三条由 `TestC15ClientWiredToBundledFont` 断，改坏了 CI 就红。
