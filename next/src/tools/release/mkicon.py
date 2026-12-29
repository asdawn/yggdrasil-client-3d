# tools/release/mkicon.py — 生成 PC 包图标（P6 B0）
# 产物：godot/icon.png（128，运行时窗口图标）+ godot/icon.ico（16/32/48/64/128，导出 exe 资源）
# 重跑：python src/tools/release/mkicon.py
import sys
from pathlib import Path
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from reporoot import repo_root
ROOT = repo_root()

S = 128
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# 背景：墨绿渐变（早期 MU  loading 屏的调子）+ 1px 金边
for y in range(S):
    t = y / (S - 1)
    r = int(14 + 10 * t)
    g = int(26 + 16 * t)
    b = int(22 + 12 * t)
    d.line([(0, y), (S, y)], fill=(r, g, b, 255))
d.rectangle([0, 0, S - 1, S - 1], outline=(198, 150, 60, 255), width=2)

STONE = (176, 168, 150, 255)
STONE_D = (120, 114, 100, 255)
GEM = (86, 226, 196, 255)
GEM_D = (36, 140, 128, 255)

# 遗迹拱门：两柱 + 门楣（16px 缩下去仍是"门"的轮廓）
d.rectangle([26, 44, 44, 108], fill=STONE)      # 左柱
d.rectangle([84, 44, 102, 108], fill=STONE)     # 右柱
d.rectangle([26, 44, 30, 108], fill=STONE_D)    # 柱左侧暗面
d.rectangle([84, 44, 88, 108], fill=STONE_D)
d.rectangle([20, 28, 108, 44], fill=STONE)      # 门楣
d.rectangle([20, 28, 108, 32], fill=STONE_D)
# 破损感：右上角缺口（露出背景色，不用透明——否则 .ico 里是一块白斑）+ 柱脚碎石
d.rectangle([92, 28, 108, 40], fill=(19, 35, 30, 255))
d.rectangle([36, 112, 44, 118], fill=STONE_D)
d.rectangle([78, 114, 86, 120], fill=STONE_D)
d.rectangle([58, 116, 66, 121], fill=STONE_D)

# 门心宝石（菱形，青色发光）——一眼记住的记号
cx, cy, rr = 64, 76, 15
d.polygon([(cx, cy - rr), (cx + rr, cy), (cx, cy + rr), (cx - rr, cy)], fill=GEM)
d.polygon([(cx, cy - rr), (cx + rr, cy), (cx, cy)], fill=GEM_D)
d.rectangle([cx - 2, cy - rr - 8, cx + 2, cy - rr - 2], fill=(220, 255, 245, 200))

img.save(ROOT / "src" / "godot" / "icon.png")

# .ico：手写容器（ICONDIR + 每项 16 字节目录 + PNG 数据）。
# 用 PIL 的 save(sizes=) 会自己双线性缩放，像素边糊掉；这里逐尺寸最近邻缩放后原样内嵌 PNG。
import io
import struct

sizes = [16, 32, 48, 64, 128]
blobs = []
for n in sizes:
    im = img.resize((n, n), Image.NEAREST) if n != S else img
    buf = io.BytesIO()
    im.save(buf, format="PNG")
    blobs.append(buf.getvalue())

hdr = struct.pack("<HHH", 0, 1, len(sizes))
dir_ = b""
off = 6 + 16 * len(sizes)
for n, blob in zip(sizes, blobs):
    w = 0 if n >= 256 else n
    h = 0 if n >= 256 else n
    dir_ += struct.pack("<BBBBHHII", w, h, 0, 0, 1, 32, len(blob), off)
    off += len(blob)
ico_path = ROOT / "src" / "godot" / "icon.ico"
with open(ico_path, "wb") as f:
    f.write(hdr + dir_ + b"".join(blobs))

from PIL import IcoImagePlugin
chk = IcoImagePlugin.IcoImageFile(ico_path)
print("icon.png + icon.ico ok, 内嵌尺寸:", sorted(chk.info["sizes"]))
