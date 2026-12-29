# mkskin.py — C6 界面皮肤批：程序化生成 MU 暗黑石+青铜描边风格的 9-slice UI 贴图。
# 参考早期 MU 主界面（深石底+铜金包边+四角铆钉）与 D2 背包格（内斜面凹槽）质感；
# 全部原创造图，不取任何素材图版。输出 godot/assets/ui/*.png，改完重跑本脚本 +
# Godot --headless --import 即入库。
import os
import sys
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
OUT = os.path.join(repo_root(), "src", "godot", "assets", "ui")
os.makedirs(OUT, exist_ok=True)

# ---- 色板（dark stone + bronze，与 HUD 绿调互补） ----
STONE_HI = (46, 38, 29)      # 面板石底·亮
STONE_LO = (26, 21, 16)      # 面板石底·暗
BRONZE_HI = (176, 141, 79)   # 铜金·高光
BRONZE = (122, 96, 51)       # 铜金·中
BRONZE_LO = (74, 58, 30)     # 铜金·暗
RIM = (10, 8, 6)             # 外圈墨线
RIVET = (201, 168, 106)      # 铆钉亮
RIVET_LO = (90, 70, 40)      # 铆钉影
SLOT_BG = (14, 18, 16)       # 凹槽底
BAR_BG = (16, 15, 13)        # 背板底


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vgrad(w, h, top, bot):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bot, y / max(1, h - 1)))
    return im


def panel_base(w, h, m, bg_top, bg_bot, inner_darken=0):
    """通用 9-slice 底板：外墨线 → 铜框（上亮下暗）→ 内墨线 → 石底（纵向渐变）。"""
    im = vgrad(w, h, bg_top, bg_bot).convert("RGBA")
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w - 1, h - 1], fill=RIM)
    d.rectangle([1, 1, w - 2, h - 2], fill=BRONZE)
    d.line([(1, 1), (w - 2, 1)], fill=BRONZE_HI)          # 上沿高光
    d.line([(1, 1), (1, h - 2)], fill=BRONZE_HI)          # 左沿高光
    d.line([(1, h - 2), (w - 2, h - 2)], fill=BRONZE_LO)  # 下沿暗
    d.line([(w - 2, 1), (w - 2, h - 2)], fill=BRONZE_LO)  # 右沿暗
    d.rectangle([m - 1, m - 1, w - m, h - m], fill=RIM)   # 内墨线
    inner = vgrad(w - 2 * m, h - 2 * m, bg_top, bg_bot).convert("RGBA")
    if inner_darken:  # 四角向中心压暗（石室景深，矩形近似带）
        di = ImageDraw.Draw(inner)
        iw, ih = inner.size
        band = max(4, min(iw, ih) // 5)
        for i in range(band):
            a = int(28 * (1 - i / band) * inner_darken)
            c = (0, 0, 0, a)
            di.rectangle([i, i, iw - 1 - i, ih - 1 - i], outline=c)
    im.paste(inner, (m, m), inner)
    return im


def rivets(im, m, pad=3):
    """四角铆钉：2px 亮点 + 左下 1px 影（直接写像素，绕开 Pillow 12 point(fill=) 缺陷）。"""
    px = im.load()
    w, h = im.size

    def dot(x, y, c):
        if 0 <= x < w and 0 <= y < h:
            px[x, y] = (*c, 255)

    for (cx, cy) in [(m + pad, m + pad), (w - 1 - m - pad, m + pad),
                     (m + pad, h - 1 - m - pad), (w - 1 - m - pad, h - 1 - m - pad)]:
        dot(cx, cy, RIVET)
        dot(cx + 1, cy, RIVET)
        dot(cx, cy + 1, RIVET)
        dot(cx - 1, cy + 1, RIVET_LO)
        dot(cx + 1, cy + 1, RIVET_LO)


def noise(im, m, amt=5, seed=7):
    """石底细噪（确定性 LCG，跨机器可复现）。"""
    d = ImageDraw.Draw(im)
    w, h = im.size
    s = seed
    px = im.load()
    for y in range(m, h - m):
        for x in range(m, w - m):
            s = (1103515245 * s + 12345) & 0x7FFFFFFF
            n = ((s >> 16) % (2 * amt + 1)) - amt
            r, g, b, a = px[x, y]
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)),
                        max(0, min(255, b + n)), a)


def save(im, name):
    p = os.path.join(OUT, name)
    im.save(p)
    print(f"{name} {im.size[0]}x{im.size[1]} OK")


# ---- panel9：主面板（margin 10）——厚石底 + 细双线金边 + 四角铆钉（MU 主界面味） ----
STONE_HI = (56, 47, 36)
STONE_LO = (34, 28, 21)
M = 10
p = vgrad(64, 64, STONE_HI, STONE_LO).convert("RGBA")
d = ImageDraw.Draw(p)
d.rectangle([0, 0, 63, 63], fill=RIM)                       # 外墨线
d.line([(1, 1), (62, 1)], fill=(96, 78, 52))                # 顶·石面受光棱
d.line([(1, 1), (1, 62)], fill=(84, 68, 45))                # 左棱
d.line([(1, 62), (62, 62)], fill=(20, 16, 12))              # 底·石面背光
d.line([(62, 1), (62, 62)], fill=(22, 18, 13))              # 右棱
d.rectangle([M - 2, M - 2, 63 - M + 1, 63 - M + 1], outline=BRONZE_HI)  # 金线（上/左高光位）
d.rectangle([M - 1, M - 1, 63 - M, 63 - M], outline=BRONZE_LO)          # 金线内侧压深
inner = vgrad(64 - 2 * M, 64 - 2 * M, (30, 25, 19), (15, 13, 10))       # 内膛：深石渐变
iw = inner.size[0]
for i in range(6):  # 内膛四边逐级压暗（不透明，直接写像素）
    c = (max(0, 22 - 3 * i), max(0, 19 - 3 * i), max(0, 15 - 2 * i))
    for j in range(i, iw - 1 - i):
        inner.putpixel((j, i), c)
        inner.putpixel((i, j), c)
        inner.putpixel((iw - 1 - i, j), c)
        inner.putpixel((j, iw - 1 - i), c)
p.paste(inner.convert("RGBA"), (M, M))
noise(p, 2, amt=4, seed=11)
rivets(p, M, pad=1)
save(p, "panel9.png")

# ---- bar9：底栏横带（margin 6，单条金线，比主面板轻） ----
b = vgrad(40, 40, (38, 32, 25), (24, 20, 16)).convert("RGBA")
d = ImageDraw.Draw(b)
d.rectangle([0, 0, 39, 39], fill=RIM)
d.line([(1, 1), (38, 1)], fill=(88, 72, 48))
d.line([(1, 38), (38, 38)], fill=(18, 15, 11))
d.rectangle([5, 5, 34, 34], outline=(120, 96, 56))
noise(b, 1, amt=3, seed=5)
save(b, "bar9.png")

# ---- slot9：物品/技能槽（margin 6，内凹） ----
s = Image.new("RGBA", (32, 32), (0, 0, 0, 255))
d = ImageDraw.Draw(s)
d.rectangle([0, 0, 31, 31], fill=(52, 44, 33))            # 铜圈底
d.rectangle([1, 1, 30, 30], fill=(24, 21, 16))            # 圈下沿
d.line([(1, 1), (30, 1)], fill=(96, 78, 50))              # 圈上沿亮
d.rectangle([2, 2, 29, 29], fill=RIM)                     # 内墨线
d.rectangle([3, 3, 28, 28], fill=SLOT_BG)                 # 槽底
d.line([(3, 3), (28, 3)], fill=(4, 6, 5))                 # 凹槽顶影
d.line([(3, 3), (3, 28)], fill=(5, 7, 6))                 # 凹槽左影
d.line([(3, 28), (28, 28)], fill=(38, 46, 42))            # 凹槽底反光
d.line([(28, 3), (28, 28)], fill=(34, 41, 38))            # 凹槽右反光
save(s, "slot9.png")

# ---- btn9 三态（margin 8，高 24） ----
def button(name, face_top, face_bot, edge_hi, edge_lo, inset=False):
    im = Image.new("RGBA", (40, 24), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 39, 23], fill=RIM)
    d.rectangle([1, 1, 38, 22], fill=BRONZE)
    d.line([(1, 1), (38, 1)], fill=edge_hi)
    d.line([(1, 1), (1, 22)], fill=edge_hi)
    d.line([(1, 22), (38, 22)], fill=edge_lo)
    d.line([(38, 1), (38, 22)], fill=edge_lo)
    face = vgrad(36, 20, face_top, face_bot).convert("RGBA")
    if inset:  # 按下：面内收，顶线改影、底线改光
        df = ImageDraw.Draw(face)
        df.line([(0, 0), (35, 0)], fill=(10, 8, 6))
        df.line([(0, 19), (35, 19)], fill=(120, 98, 60))
    im.paste(face, (2, 2), face)
    save(im, name)

button("btn9.png", (82, 66, 40), (40, 32, 20), BRONZE_HI, BRONZE_LO)
button("btn9_h.png", (104, 84, 50), (56, 44, 26), (214, 176, 108), (110, 86, 46))
button("btn9_p.png", (30, 25, 17), (52, 42, 26), (90, 72, 44), (150, 120, 70), inset=True)
button("btn9_d.png", (52, 50, 48), (34, 33, 31), (70, 66, 60), (40, 38, 34))

# ---- edit9：输入框（margin 6，同槽内凹但更宽比） ----
e = Image.new("RGBA", (32, 24), (0, 0, 0, 255))
d = ImageDraw.Draw(e)
d.rectangle([0, 0, 31, 23], fill=(44, 38, 29))
d.rectangle([1, 1, 30, 22], fill=RIM)
d.rectangle([2, 2, 29, 21], fill=(8, 10, 9))
d.line([(2, 2), (29, 2)], fill=(3, 4, 3))
d.line([(2, 21), (29, 21)], fill=(30, 36, 32))
save(e, "edit9.png")

# ---- tip9：提示/浮层框（margin 6，墨底金细线） ----
t = Image.new("RGBA", (28, 28), (0, 0, 0, 255))
d = ImageDraw.Draw(t)
d.rectangle([0, 0, 27, 27], fill=(12, 10, 8, 255))
d.rectangle([1, 1, 26, 26], fill=(6, 5, 4, 255))
d.rectangle([2, 2, 25, 25], outline=(150, 120, 66, 255))
d.rectangle([3, 3, 24, 24], fill=(14, 12, 10, 255))
save(t, "tip9.png")

# ---- divider：金线（左右渐隐，取中段 9-slice） ----
dv = Image.new("RGBA", (96, 6), (0, 0, 0, 0))
px = dv.load()  # Pillow 12 的 point(fill=) 有 NameError 缺陷，直接写像素
for x in range(96):
    a = int(255 * min(1.0, x / 24.0, (95 - x) / 24.0))
    px[x, 1] = (*BRONZE_LO, a // 2)
    px[x, 2] = (*BRONZE_HI, a)
    px[x, 3] = (*BRONZE, a)
save(dv, "divider.png")

# ---- close 两态（16×16 铜板红 X） ----
def close_btn(name, plate, cross):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 15], fill=RIM)
    d.rectangle([1, 1, 14, 14], fill=plate)
    d.line([(1, 1), (14, 1)], fill=BRONZE_HI)
    d.line([(1, 14), (14, 14)], fill=BRONZE_LO)
    for i in range(4, 12):
        for (dx, dy) in [(i, i), (i + 1, i), (i, i + 1),
                         (15 - i, i), (14 - i, i), (15 - i, i + 1)]:
            im.putpixel((dx, dy), (*cross, 255))
    save(im, name)

close_btn("close.png", (58, 46, 28), (214, 92, 74))
close_btn("close_h.png", (84, 64, 36), (255, 128, 96))

# ---- 滚动条：轨道 + 铜钮（margin 5） ----
tr = Image.new("RGBA", (16, 32), (0, 0, 0, 255))
d = ImageDraw.Draw(tr)
d.rectangle([0, 0, 15, 31], fill=(30, 26, 20))
d.rectangle([2, 0, 13, 31], fill=RIM)
d.rectangle([3, 0, 12, 31], fill=(10, 12, 11))
save(tr, "scroll_track.png")
gr = vgrad(16, 32, (120, 96, 54), (70, 56, 32)).convert("RGBA")
d = ImageDraw.Draw(gr)
d.rectangle([0, 0, 15, 31], outline=RIM)
d.line([(1, 1), (14, 1)], fill=BRONZE_HI)
d.line([(1, 30), (14, 30)], fill=BRONZE_LO)
for y in (14, 15, 16, 17):
    d.line([(4, y), (11, y)], fill=(40, 32, 18))
save(gr, "scroll_grab.png")

print("SKIN DONE ->", os.path.normpath(OUT))
