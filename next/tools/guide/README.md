# 玩家公式书

读者可以直接打开 `next/doc/guide/Reliquia-Guide.html`。图片、目录以及等级和装备试算均在单个 HTML 内，无需联网。相邻的 PDF 是固定排版，适合 A4 双面打印。

## 更新

正文和表格源稿在 book.py，样式在 guide.css。编辑后从仓库根执行以下命令。若缓存中没有影片原帧，book.py 的第一个参数传入 ffmpeg 可执行文件完整路径，脚本会从成片取帧。重新生成角色图见同级 teaser 目录的说明。

```powershell
python -B next/tools/guide/book.py
node next/tools/guide/print.cjs
python -B next/tools/guide/verify.py
```

构建 HTML 只使用 Python 标准库。导出使用 Node 的 playwright 包和本机 Chrome，可通过 LOCAL_BROWSER 指定浏览器程序。校验使用 pypdf、pypdfium2 和 Pillow，页面校对图在仓库根 `.cache/guide`。

怪物种类与等级、公共地图出口和技能消耗从世界图册及技能表读取。怪物属性和经验算法在书稿中独立计算。版本变化后应同时核对 src/server/internal/next、gate、nxstore 和客户端实际可选技能，尤其是首季强化上限、英灵特例和副本入口。
