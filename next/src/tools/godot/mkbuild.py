# tools/godot/mkbuild.py — C1-4c 建筑贴图（dataspec/structures.toml → godot/assets/buildings/<key>.png）
# 用法：python tools/godot/mkbuild.py [--only=前缀] [--contact]
# 口径：
#   - 每张图**尺寸即占地**：宽 = w*32，高 = h*32 + height（南墙立面/顶部过冲），客户端按原尺寸贴
#     在占地南缘（map_view.gd::Building._draw 的 draw_texture_rect），所以"占地=碰撞=贴图"三者天然对齐。
#   - 长条（城墙/栅栏）同样出整幅，程序化图案重复性极好，PNG 压完很小；单图 VRAM 上限实测见 TODO。
#   - 同 kind 不同 key 用 sha256(key) 播种 → 垛口节奏、裂纹、树冠团块各不相同，但**同机重跑逐字节一致**（闸门可比对）。
#   - 配色按 biome 分套，与 map_view.gd::_pal 的地表色同源，避免"绿草地上立着沙漠城"。
import os, sys, math, hashlib, random, tomllib
from PIL import Image, ImageDraw

TILE = 32
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
_ROOT = repo_root()
SRC = os.path.join(_ROOT, "../../yggdrasil/next/settings", "dataspec", "structures.toml")
MAPS = os.path.join(_ROOT, "../../yggdrasil/next/settings", "dataspec", "maps.toml")
OUT = os.path.join(_ROOT, "src", "godot", "assets", "buildings")


# ---------- 颜色工具 ----------
def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def sh(c, f):
    """f>1 提亮、f<1 压暗（向黑收），保持 alpha 语义由调用方处理。"""
    return tuple(min(255, max(0, int(c[i] * f))) for i in range(3))


def A(c, a=255):
    return (c[0], c[1], c[2], a)


# biome → 素材色板。stone=墙体主色，hi/lo=受光/背光，mortar=灰缝，roof=屋顶，
# wood=木构，leaf=植被，metal=铁件，glow=符文/火焰，ground=落地阴影参考色。
PAL = {
    "town":         dict(stone=(176, 162, 140), hi=(214, 202, 182), lo=(118, 106, 92), mortar=(88, 80, 72),
                         roof=(150, 66, 54), roof_hi=(188, 96, 76), roof_lo=(104, 42, 36),
                         wood=(104, 74, 46), leaf=(58, 104, 52), metal=(74, 72, 78), glow=(226, 176, 84), snow=0),
    "grassland":    dict(stone=(162, 152, 132), hi=(198, 190, 172), lo=(112, 104, 90), mortar=(84, 78, 70),
                         roof=(138, 96, 56), roof_hi=(176, 130, 80), roof_lo=(96, 64, 38),
                         wood=(116, 84, 52), leaf=(64, 116, 54), metal=(78, 74, 70), glow=(220, 180, 96), snow=0),
    "cave":         dict(stone=(96, 92, 104), hi=(134, 130, 142), lo=(58, 56, 66), mortar=(42, 40, 50),
                         roof=(74, 70, 84), roof_hi=(104, 98, 116), roof_lo=(50, 46, 58),
                         wood=(82, 66, 52), leaf=(52, 86, 62), metal=(64, 62, 70), glow=(150, 120, 214), snow=0),
    "snow":         dict(stone=(150, 158, 172), hi=(196, 206, 220), lo=(100, 108, 124), mortar=(76, 84, 98),
                         roof=(96, 116, 142), roof_hi=(150, 176, 200), roof_lo=(64, 80, 104),
                         wood=(96, 82, 70), leaf=(74, 108, 96), metal=(84, 88, 98), glow=(140, 214, 246), snow=1),
    "forest":       dict(stone=(138, 136, 124), hi=(176, 174, 158), lo=(94, 94, 84), mortar=(70, 70, 62),
                         roof=(96, 118, 78), roof_hi=(134, 158, 108), roof_lo=(64, 82, 54),
                         wood=(98, 74, 48), leaf=(46, 104, 52), metal=(70, 68, 64), glow=(176, 226, 140), snow=0),
    "tower":        dict(stone=(104, 98, 118), hi=(146, 140, 164), lo=(64, 60, 78), mortar=(46, 44, 58),
                         roof=(72, 62, 92), roof_hi=(108, 94, 134), roof_lo=(48, 42, 62),
                         wood=(84, 70, 60), leaf=(58, 92, 66), metal=(70, 66, 80), glow=(196, 132, 246), snow=0),
    "sunken_ruins": dict(stone=(128, 132, 130), hi=(168, 174, 172), lo=(84, 88, 88), mortar=(58, 64, 66),
                         roof=(92, 108, 110), roof_hi=(128, 150, 152), roof_lo=(62, 76, 78),
                         wood=(86, 74, 60), leaf=(56, 104, 88), metal=(72, 76, 78), glow=(110, 214, 202), snow=0),
    "desert":       dict(stone=(196, 168, 118), hi=(232, 208, 160), lo=(140, 114, 76), mortar=(112, 88, 58),
                         roof=(166, 122, 70), roof_hi=(204, 158, 96), roof_lo=(120, 84, 48),
                         wood=(122, 92, 56), leaf=(96, 122, 60), metal=(92, 80, 62), glow=(240, 202, 110), snow=0),
    "trial":        dict(stone=(158, 148, 130), hi=(196, 186, 166), lo=(110, 102, 90), mortar=(84, 78, 70),
                         roof=(146, 116, 74), roof_hi=(184, 150, 100), roof_lo=(104, 80, 52),
                         wood=(118, 88, 56), leaf=(66, 118, 58), metal=(78, 74, 70), glow=(226, 196, 120), snow=0),
    "event":        dict(stone=(146, 140, 152), hi=(184, 178, 192), lo=(100, 96, 108), mortar=(72, 68, 80),
                         roof=(128, 74, 92), roof_hi=(168, 108, 128), roof_lo=(90, 50, 64),
                         wood=(104, 78, 54), leaf=(60, 108, 62), metal=(76, 72, 80), glow=(238, 168, 214), snow=0),
    "sand_island":  dict(stone=(190, 176, 140), hi=(226, 214, 180), lo=(138, 126, 96), mortar=(112, 100, 74),
                         roof=(150, 130, 78), roof_hi=(190, 170, 112), roof_lo=(110, 94, 58),
                         wood=(128, 100, 62), leaf=(78, 132, 66), metal=(88, 80, 66), glow=(236, 214, 140), snow=0),
}
DEFAULT_PAL = PAL["town"]


def seed_of(key):
    return int(hashlib.sha256(key.encode()).hexdigest()[:8], 16)


# ---------- 画布 ----------
def _alpha(c):
    if c is None:
        return 0
    if isinstance(c, (tuple, list)):
        return c[3] if len(c) >= 4 else 255
    return 255


class Pen:
    """**ImageDraw 在 RGBA 画布上是替换、不是混合**：fill=(0,0,0,15) 会把该像素直接写成
    "15/255 透明度的黑"，于是屋顶的明暗抖动在游戏里变成一片露出地表的洞（首版塔身/屋顶
    发花的根因）。这里把半透明笔触攒进一张等尺寸临时层，遇到不透明笔触或收尾时统一
    alpha_composite 回主体——笔触之间的先后层次因此与直觉一致。"""

    def __init__(self, im):
        self.im = im
        self.d = ImageDraw.Draw(im)
        self.ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
        self.od = ImageDraw.Draw(self.ov)
        self.dirty = False

    def flush(self):
        if self.dirty:
            self.im.alpha_composite(self.ov)
            self.ov.paste((0, 0, 0, 0), (0, 0) + self.ov.size)
            self.dirty = False

    def _pick(self, *cs):
        if max((_alpha(c) for c in cs), default=0) >= 255:
            self.flush()
            return self.d
        self.dirty = True
        return self.od

    def rectangle(self, xy, fill=None, outline=None, width=1):
        self._pick(fill, outline).rectangle(xy, fill=fill, outline=outline, width=width)

    def line(self, xy, fill=None, width=1, joint="curve"):
        self._pick(fill).line(xy, fill=fill, width=width, joint=joint)

    def ellipse(self, xy, fill=None, outline=None, width=1):
        self._pick(fill, outline).ellipse(xy, fill=fill, outline=outline, width=width)

    def polygon(self, xy, fill=None, outline=None, width=1):
        self._pick(fill, outline).polygon(xy, fill=fill, outline=outline, width=width)


def canvas(w, h):
    im = Image.new("RGBA", (max(1, int(w)), max(1, int(h))), (0, 0, 0, 0))
    return im, Pen(im)


def shadow(d, rect, strength=70):
    """占地南缘接地阴影：两层椭圆，比纯色块更像站在地面上。"""
    x0, y0, x1, y1 = rect
    cx, cy = (x0 + x1) / 2, y1 - 2
    rw, rh = (x1 - x0) * 0.56, max(4.0, (y1 - y0) * 0.14)
    d.ellipse([cx - rw * 1.12, cy - rh * 1.5, cx + rw * 1.12, cy + rh * 1.5], fill=(0, 0, 0, int(strength * 0.45)))
    d.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], fill=(0, 0, 0, strength))


def speckle(im, rng, n, colors, alpha=(90, 170)):
    """在已有不透明像素上撒旧痕/苔点（只改已有像素，不产生毛边）。
    注意这里是**真混合**：把斑点色按强度插值进底色并保持不透明，
    而不是写低 alpha——低 alpha 在引擎里会透出地表。"""
    p = im.load()
    W, H = im.size
    for _ in range(n):
        x, y = rng.randrange(W), rng.randrange(H)
        r, g, b, a = p[x, y]
        if a > 200:
            c = rng.choice(colors)
            t = rng.randrange(alpha[0], alpha[1]) / 255.0
            p[x, y] = (int(r + (c[0] - r) * t), int(g + (c[1] - g) * t),
                       int(b + (c[2] - b) * t), a)


def outline(im, col, rng=None):
    """给剪影加一圈深色描边（像素风读得清边界），只补 alpha=0 且邻接实色的位置。
    描边落在**透明**像素上，所以这里写低 alpha 是对的（软边）；实色区一律不动。"""
    p = im.load()
    W, H = im.size
    add = []
    for y in range(H):
        for x in range(W):
            if p[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and p[nx, ny][3] > 200:
                    add.append((x, y))
                    break
    for x, y in add:
        p[x, y] = col


# ---------- 通用体块 ----------
def stone_face(im, d, rect, pal, rng, vertical=False, course=9, block=21, top_lit=True):
    """砌石面：横向灰缝 + 错缝竖缝 + 每块明度抖动 + 上亮下暗渐变。"""
    x0, y0, x1, y1 = [int(v) for v in rect]
    base, hi, lo, mo = pal["stone"], pal["hi"], pal["lo"], pal["mortar"]
    span = (y1 - y0) if not vertical else (x1 - x0)
    if span <= 0:
        return
    if vertical:
        for x in range(x0, x1):
            t = (x - x0) / max(1, (x1 - x0))
            col = mix(hi, lo, t if top_lit else 1 - t)
            d.line([(x, y0), (x, y1 - 1)], fill=A(col))
        for x in range(x0, x1, block):
            d.line([(x, y0), (x, y1 - 1)], fill=A(mo, 200))
        for y in range(y0, y1, course):
            d.line([(x0, y), (x1 - 1, y)], fill=A(mo, 120))
    else:
        for y in range(y0, y1):
            t = (y - y0) / max(1, (y1 - y0))
            col = mix(hi, lo, t)
            d.line([(x0, y), (x1 - 1, y)], fill=A(col))
        row = 0
        for y in range(y0, y1, course):
            d.line([(x0, y), (x1 - 1, y)], fill=A(mo, 165))
            d.line([(x0, y + 1), (x1 - 1, y + 1)], fill=A(hi, 60))  # 灰缝下沿一道亮边 = 石块有厚度
            off = (block // 2) * (row % 2) + rng.randrange(-3, 4)
            for x in range(x0 + off, x1, block):
                d.line([(x, y), (x, min(y1 - 1, y + course - 1))], fill=A(mo, 130))
            row += 1
    # 石块明度抖动：每块随机压暗一点，避免"印刷感"。幅度必须小——首版 46/0.55 让塔身读成迷彩斑
    row = 0
    for y in range(y0, y1, course):
        off = (block // 2) * (row % 2)
        yb = min(y1 - 1, y + course - 1)
        if y + 1 > yb:
            row += 1
            continue
        for x in range(x0 - (off % block), x1, block):
            if rng.random() < 0.4:
                f = 0.94 + rng.random() * 0.12
                d.rectangle([x + 1, y + 1, x + block - 1, yb],
                            fill=A(mix(pal["stone"], (255, 255, 255) if f > 1 else (0, 0, 0), abs(f - 1) * 1.2), 24))
        row += 1


def shingle_roof(d, poly, pal, rng, ridge, rows=8):
    """屋顶：整体填色 + 沿屋脊方向的瓦行 + 檐口压暗 + 随机缺瓦。
    ridge='h' 屋脊水平（瓦行水平），'v' 屋脊垂直。"""
    d.polygon(poly, fill=A(pal["roof"]))
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    bx0, bx1, by0, by1 = min(xs), max(xs), min(ys), max(ys)
    if ridge == "h":
        step = max(3, (by1 - by0) // rows)
        for i, y in enumerate(range(int(by0), int(by1), step)):
            t = (y - by0) / max(1, (by1 - by0))
            col = mix(pal["roof_hi"], pal["roof_lo"], t)
            d.line([(bx0, y), (bx1, y)], fill=A(col, 235))
            d.line([(bx0, min(int(by1) - 1, y + step - 1)), (bx1, min(int(by1) - 1, y + step - 1))], fill=A(pal["roof_lo"], 150))
            for x in range(int(bx0) + (i % 2) * 7, int(bx1), 14):
                d.line([(x, y), (x, min(int(by1) - 1, y + step - 1))], fill=A(pal["roof_lo"], 90))
    else:
        step = max(3, (bx1 - bx0) // rows)
        for i, x in enumerate(range(int(bx0), int(bx1), step)):
            t = (x - bx0) / max(1, (bx1 - bx0))
            col = mix(pal["roof_hi"], pal["roof_lo"], t)
            d.line([(x, by0), (x, by1)], fill=A(col, 235))
            d.line([(min(int(bx1) - 1, x + step - 1), by0), (min(int(bx1) - 1, x + step - 1), by1)], fill=A(pal["roof_lo"], 150))
            for y in range(int(by0) + (i % 2) * 7, int(by1), 14):
                d.line([(x, y), (min(int(bx1) - 1, x + step - 1), y)], fill=A(pal["roof_lo"], 90))
    d.polygon(poly, outline=A(pal["roof_lo"], 210))


def roof_tiles(d, y0, y1, edge, pal, rng, hi, lo, rows=24):
    """四坡瓦面（按行铺）：edge(t) 给该行左右边界，t=0 屋脊、t=1 檐口。
    与 shingle_roof 的区别是**密度**：瓦行 24 排、竖缝每 10px 且低对比，
    再加单瓦明度抖动。首版用砌石参数（9px 缝 / 21px 块 / 高对比）画屋顶，
    结果整张图读成一面砖墙——屋顶与墙面的差别在"缝的密度与对比"，不在颜色。"""
    step = max(3, max(1, y1 - y0) // rows)
    for i, y in enumerate(range(int(y0), int(y1), step)):
        t = (y - y0) / max(1, y1 - y0)
        a, b = int(edge(t)[0]), int(edge(t)[1])
        if b <= a:
            continue
        ye = min(int(y1), y + step)
        d.rectangle([a, y, b, ye - 1], fill=A(mix(hi, lo, t * t)))
        d.line([(a, ye - 1), (b, ye - 1)], fill=A(lo, 120))                  # 瓦下沿投影
        d.line([(a, y), (b, y)], fill=A(mix(hi, (255, 255, 255), 0.4), 55))  # 瓦上沿受光
        off = 5 if i % 2 else 0
        yb = ye - 1
        if yb < y + 1:  # 末行被檐口切薄时只剩一条线，竖缝与抖动都无从落笔
            continue
        for x in range(a + off, b, 10):
            d.line([(x, y + 1), (x, yb)], fill=A(lo, 62))
        for x in range(a + off, b - 9, 10):
            if rng.random() < 0.18:  # 单瓦明度差要**小**：真混合后 15% 黑白已经很明显
                d.rectangle([x + 1, y + 1, x + 9, yb],
                            fill=A((255, 255, 255) if rng.random() < 0.5 else (0, 0, 0), 10))
    return step


def snow_cap(d, rect, pal, rng, thick=4):
    if not pal.get("snow"):
        return
    x0, y0, x1, y1 = [int(v) for v in rect]
    d.rectangle([x0, y0, x1, y0 + thick], fill=(238, 246, 255, 235))
    for x in range(x0, x1, 5):
        h = rng.randrange(1, thick + 2)
        d.rectangle([x, y0 + thick, x + 3, y0 + thick + h], fill=(226, 236, 250, 190))


# ---------- 各类建筑 ----------
def _merlon_row(d, y0, y1, W, x0, pal, hi_first=True, period=32, ratio=0.58):
    """沿 X 重复的垛口带：实心段（女墙顶）+ 缺口段（走道可见），首版把整幅刷成竖条纹就是缺这一步。"""
    w = int(period * ratio)
    for x in range(x0, W + period, period):
        a, b = x, min(x + w, W)
        d.rectangle([a, y0, b, y1], fill=A(mix(pal["stone"], pal["hi"], 0.62 if hi_first else 0.4)))
        d.rectangle([a, y0, b, y0 + 2], fill=A(pal["hi"], 245))
        d.rectangle([b - 1, y0, b, y1], fill=A(pal["lo"], 200))
        if pal.get("snow"):
            d.rectangle([a, y0, b, y0 + 3], fill=(238, 246, 255, 235))
        if b < W:  # 缺口：压暗的通道 + 内侧阴影
            d.rectangle([b, y0 + 3, min(x + period, W), y1], fill=A(mix(pal["stone"], pal["lo"], 0.72)))


def draw_wall(im, d, W, H, HV, pal, rng, vertical):
    """城墙：占地俯视=**女墙 + 通道**两条带，南缘挤出=砌石立面；长条按 32 节重复。"""
    if vertical:
        # 南北向长墙：看到墙顶带（整幅）+ 南端立面
        d.rectangle([0, 0, W, H], fill=A(mix(pal["stone"], pal["lo"], 0.6)))
        d.rectangle([0, 0, 4, H], fill=A(pal["lo"], 220))
        d.rectangle([W - 4, 0, W, H], fill=A(pal["hi"], 210))
        for y in range(0, H, 32):  # 两侧垛口（沿 Y 重复）
            for (x0, x1, up) in ((0, 4, 0), (W - 4, W, 1)):
                d.rectangle([x0, y, x1, y + 19], fill=A(mix(pal["stone"], pal["hi"], 0.6 if up else 0.35)))
                d.rectangle([x0, y + 19, x1, y + 32], fill=A(mix(pal["stone"], pal["lo"], 0.78)))
        d.rectangle([4, 0, W - 4, H], fill=A(mix(pal["stone"], pal["lo"], 0.45)))
        for y in range(0, H, 26):
            d.line([(5, y), (W - 5, y)], fill=A(pal["mortar"], 120))
        face = HV
        stone_face(im, d, (0, H, W, H + face), pal, rng, course=8, block=15)
        d.rectangle([0, H, W, H + 2], fill=A(pal["lo"], 230))
        if pal.get("snow"):
            d.rectangle([W - 4, 0, W, H], fill=(238, 246, 255, 120))
        speckle(im, rng, max(20, H // 8), [pal["lo"], pal["mortar"], mix(pal["stone"], (90, 120, 80), 0.5)])
        return
    # 东西向长墙：上=北女墙，中=通道，下=南女墙，最下=立面
    band = max(9, int(H * 0.3))
    d.rectangle([0, 0, W, H], fill=A(mix(pal["stone"], pal["lo"], 0.55)))  # 通道
    d.rectangle([0, 0, W, band], fill=A(mix(pal["stone"], pal["hi"], 0.42)))
    d.rectangle([0, H - band, W, H], fill=A(mix(pal["stone"], pal["hi"], 0.30)))
    _merlon_row(d, 0, band, W, 0, pal, True)
    _merlon_row(d, H - band, H, W, 0, pal, False)
    d.line([(0, band), (W, band)], fill=A(pal["lo"], 170))
    d.line([(0, H - band), (W, H - band)], fill=A(pal["lo"], 150))
    d.line([(0, H - 1), (W, H - 1)], fill=A(pal["lo"], 230))
    stone_face(im, d, (0, H, W, H + HV), pal, rng, course=8, block=21)
    d.rectangle([0, H, W, H + 2], fill=A(pal["lo"], 240))
    speckle(im, rng, max(20, W // 3), [pal["lo"], pal["mortar"], mix(pal["stone"], (90, 120, 80), 0.5)])


def draw_fence(im, d, W, H, HV, pal, rng, vertical):
    wood, wlo = pal["wood"], sh(pal["wood"], 0.66)
    if vertical:
        # 南北向栅栏：沿 Y 一排立柱 + 每段两道横栏。**首版这里全是废笔**——横栏写成
        # A(wood, 0)（真透明），只剩中间 5px 宽的柱子，32×252 压成 274 字节的一条虚线。
        ph = max(16, min(26, HV + 8))  # 柱高随遮挡高度，但别超过间距太多
        step = ph + 6
        for y in range(2, H, step):
            x0 = W // 2 - max(3, W // 6)
            x1 = W // 2 + max(2, W // 6)
            d.rectangle([x0, y, x1, min(H, y + ph)], fill=A(wood))
            d.rectangle([x0, y, x0 + 2, min(H, y + ph)], fill=A(sh(wood, 1.24)))
            d.line([(x0, min(H, y + ph) - 1), (x1, min(H, y + ph) - 1)], fill=A(wlo))
            d.polygon([(x0, y), (x1, y), ((x0 + x1) // 2, y - 4)], fill=A(sh(wood, 1.1)))  # 尖头
            ry = y + int(ph * 0.32)
            for off in (0, int(ph * 0.34)):
                d.rectangle([x0 - 5, ry + off, x1 + 5, ry + off + 3], fill=A(sh(wood, 1.02)))
                d.line([(x0 - 5, ry + off + 3), (x1 + 5, ry + off + 3)], fill=A(wlo))
            if rng.random() < 0.3:
                d.line([(x0 + 1, y + 3), (x1 - 1, y + ph - 4)], fill=A(wlo, 90))  # 木纹
        return
    for x in range(0, W, 28):
        d.rectangle([x, H - HV - 2, x + 4, H + 2], fill=A(wood))
        d.rectangle([x, H - HV - 2, x + 1, H + 2], fill=A(sh(wood, 1.22)))
    for off in (4, 11):
        d.rectangle([0, H - HV + off, W, H - HV + off + 3], fill=A(sh(wood, 1.08)))
        d.line([(0, H - HV + off + 3), (W, H - HV + off + 3)], fill=A(wlo))


def draw_house(im, d, W, H, HV, pal, rng, kind):
    """民居/大厅：**占地俯视=屋顶**（四坡瓦面，屋脊沿长轴），**南缘挤出=立面**（门+窗+木构）。
    屋顶与立面必须各占得住：face 太薄时整张图读成"一块红砖地"，正是首版翻车点。"""
    face = max(26, min(int(HV * 0.62), max(30, W // 6)))
    wall_top = H + HV - face
    plaster = mix(pal["stone"], (244, 236, 218), 0.55)
    # --- 立面 ---
    d.rectangle([0, wall_top, W, H + HV], fill=A(plaster))
    d.line([(0, wall_top), (W, wall_top)], fill=A(sh(plaster, 0.7)))
    for x in range(3, W - 3, max(16, W // 7)):
        d.rectangle([x, wall_top, x + 3, H + HV], fill=A(pal["wood"]))
        d.rectangle([x, wall_top, x + 1, H + HV], fill=A(sh(pal["wood"], 1.25)))
    d.rectangle([0, H + HV - 5, W, H + HV], fill=A(mix(pal["stone"], pal["lo"], 0.55)))  # 石基
    d.rectangle([0, wall_top + face // 2, W, wall_top + face // 2 + 2], fill=A(sh(pal["wood"], 0.9), 190))
    # --- 门（含台阶与门楣）---
    dw = max(10, min(18, W // 9))
    dx = W // 2 - dw // 2
    dy = wall_top + max(3, face // 6)
    d.rectangle([dx - 2, dy - 2, dx + dw + 2, dy + 2], fill=A(pal["wood"]))
    d.rectangle([dx, dy, dx + dw, H + HV - 5], fill=A(sh(pal["wood"], 0.72)))
    d.line([(dx + dw // 2, dy + 2), (dx + dw // 2, H + HV - 5)], fill=A(sh(pal["wood"], 0.55)))
    d.ellipse([dx + dw - 6, dy + face // 3, dx + dw - 3, dy + face // 3 + 3], fill=A(pal["glow"], 220))
    d.rectangle([dx - 3, H + HV - 5, dx + dw + 3, H + HV - 2], fill=A(mix(pal["stone"], pal["hi"], 0.4)))
    # --- 窗（暖光，贴立面中段）---
    wy = dy + max(4, face // 4)
    ww = max(6, min(11, W // 26))
    n = max(1, min(3, (W - 2 * dw) // 60))
    for side in (-1, 1):
        for i in range(n):
            wx = W // 2 + side * (dw + 10 + i * (ww + 14))
            if wx < 3 or wx + ww > W - 3:
                continue
            d.rectangle([wx, wy, wx + ww, wy + ww], fill=A(pal["glow"], 235))
            d.rectangle([wx, wy, wx + ww, wy + ww], outline=A(pal["lo"]))
            d.line([(wx + ww // 2, wy), (wx + ww // 2, wy + ww)], fill=A(pal["lo"], 200))
            d.line([(wx, wy + ww // 2), (wx + ww, wy + ww // 2)], fill=A(pal["lo"], 200))
    # --- 四坡屋顶：屋脊压亮、瓦行密铺、四坡斜线；大屋顶再加老虎窗破开大面积 ---
    # 檐口**不外扩**（ov=0）：画布宽=占地宽，外扩 4px 会把檐口板左右各裁平一条边。
    eave = wall_top + 4
    ov = 0
    apex = max(1, int(HV * 0.06))
    rh_hi = mix(pal["roof_hi"], (255, 255, 255), rng.random() * 0.08)
    rh_lo = mix(pal["roof_lo"], (0, 0, 0), rng.random() * 0.12)
    inset = max(6, min(int((W if W >= H else H) * 0.24), int((H if W >= H else W) * 0.5)))
    if W >= H:  # 屋脊水平
        def edge(t, W=W, ov=ov, inset=inset):
            return (inset + (-ov - inset) * t, (W - inset) + (W + ov - (W - inset)) * t)
        roof_tiles(d, apex, eave, edge, pal, rng, rh_hi, rh_lo)
        d.rectangle([inset, apex, W - inset, apex + 3], fill=A(rh_hi, 255))  # 屋脊压顶
        d.rectangle([inset, apex + 3, W - inset, apex + 5], fill=A(rh_lo, 190))
        d.line([(inset, apex + 1), (-ov, eave)], fill=A(rh_lo, 235), width=2)  # 四坡斜线
        d.line([(W - inset, apex + 1), (W + ov, eave)], fill=A(rh_lo, 235), width=2)
        d.line([(inset, apex + 1), (-ov, eave)], fill=A(rh_hi, 70), width=1)
        d.rectangle([-ov, eave - 4, W + ov, eave], fill=A(rh_lo, 255))  # 檐口板
        d.line([-ov, eave - 5, W + ov, eave - 5], fill=A(rh_hi, 130))
        if W > 190:  # 老虎窗：破开"一整块红帆"
            for k in range(max(1, W // 150)):
                dx2 = int(W * (0.3 + 0.4 * k / max(1, W // 150)))
                dy2 = apex + int((eave - apex) * 0.55)
                d.polygon([(dx2, dy2 - 12), (dx2 + 16, dy2 - 4), (dx2 + 16, dy2 + 8), (dx2, dy2 + 8)],
                          fill=A(pal["stone"]))
                d.rectangle([dx2 + 4, dy2, dx2 + 12, dy2 + 7], fill=A(pal["glow"], 225))
                d.rectangle([dx2 + 4, dy2, dx2 + 12, dy2 + 7], outline=A(pal["lo"]))
                d.line([(dx2, dy2 - 12), (dx2 + 16, dy2 - 4)], fill=A(rh_lo, 230))
    else:  # 屋脊垂直（进深大于面宽）
        cxr = W // 2

        def edge(t, cxr=cxr, ov=ov, W=W):
            hw = (W + 2 * ov) * t / 2
            return (cxr - hw, cxr + hw)
        roof_tiles(d, apex, eave, edge, pal, rng, rh_hi, rh_lo, rows=20)
        d.line([(cxr, apex), (-ov, eave)], fill=A(rh_lo, 235), width=2)
        d.line([(cxr, apex), (W + ov, eave)], fill=A(rh_lo, 235), width=2)
        d.line([(cxr, apex), (cxr, eave)], fill=A(rh_hi, 120))
        d.rectangle([-ov, eave - 4, W + ov, eave], fill=A(rh_lo, 255))
    # --- 烟囱：**贴着屋脊冒出来的一截**（首版画成贯穿屋顶的竖条，读起来像墙缝）---
    if rng.random() < 0.8 and W > 60:
        cw = max(8, W // 30)
        cx = rng.choice([inset + cw // 2, W - inset - cw - cw // 2])
        stk = max(12, int(HV * 0.42))
        y0 = max(0, apex - stk // 2)
        d.rectangle([cx, y0, cx + cw, apex + stk], fill=A(pal["stone"]))
        for y in range(y0 + 4, apex + stk, 6):
            d.line([(cx, y), (cx + cw, y)], fill=A(pal["mortar"], 160))
        d.line([(cx + cw // 2, y0 + 3), (cx + cw // 2, apex + stk)], fill=A(pal["lo"], 120))
        d.rectangle([cx - 2, y0, cx + cw + 2, y0 + 4], fill=A(pal["hi"]))
        if pal.get("snow"):
            d.rectangle([cx - 2, y0, cx + cw + 2, y0 + 3], fill=(238, 246, 255, 235))
    speckle(im, rng, max(16, W // 4), [pal["lo"], pal["mortar"], mix(pal["stone"], (80, 110, 70), 0.55)])


def draw_tower(im, d, W, H, HV, pal, rng):
    """塔：**塔身沿整幅占地向上立**（俯视看到的不只是南墙，而是整根柱子），顶一圈垛口 + 小尖顶。"""
    cap_h = max(16, min(int(HV * 0.5), int(H * 0.7)))
    eave = cap_h + max(6, int(HV * 0.1))
    inset = max(3, W // 14)
    # 塔身（从檐口一直画到南缘，占满剩余高度）。块度必须**大**：16px 小块 + 高对比灰缝
    # 在 128px 宽的塔身上等于 8×20 格噪点，首版就是因此读成迷彩。
    stone_face(im, d, (inset, eave, W - inset, H + HV), pal, rng, course=10, block=24)
    body = H + HV - eave
    for i in range(6):  # 下暗上亮的柱体渐变（分 6 段，避免整面一个色温）
        y0 = eave + int(body * i / 6)
        y1 = eave + int(body * (i + 1) / 6)
        d.rectangle([inset, y0, W - inset, y1], fill=A((0, 0, 0), int(34 * (i / 5) ** 1.6)))
    d.rectangle([inset, eave, inset + 3, H + HV], fill=A(pal["hi"], 120))
    d.rectangle([W - inset - 4, eave, W - inset, H + HV], fill=A(pal["lo"], 150))
    # 垛口一圈
    mb = eave + 2
    for x in range(inset, W - inset, 12):
        d.rectangle([x, mb, min(x + 7, W - inset), mb + 8], fill=A(mix(pal["stone"], pal["hi"], 0.55)))
        d.rectangle([x, mb, min(x + 7, W - inset), mb + 2], fill=A(pal["hi"]))
    d.rectangle([inset - 2, mb + 7, W - inset + 2, mb + 10], fill=A(pal["lo"], 210))
    # 尖顶
    d.polygon([(W // 2, 1), (W - inset + 5, mb + 1), (inset - 5, mb + 1)], fill=A(pal["roof"]))
    for i, y in enumerate(range(1, mb, max(4, cap_h // 7))):
        t = (y - 1) / max(1, mb - 1)
        hw = (W - 2 * inset + 10) * t / 2
        d.line([(W // 2 - hw, y), (W // 2 + hw, y)], fill=A(mix(pal["roof_hi"], pal["roof_lo"], t), 225))
    d.line([(W // 2, 1), (inset - 5, mb + 1)], fill=A(pal["roof_hi"], 200))
    d.line([(W // 2, 1), (W - inset + 5, mb + 1)], fill=A(pal["roof_lo"], 220))
    d.line([(W // 2, 1), (W // 2, -1)], fill=A(pal["metal"], 240))
    # 箭窗
    for i in range(max(1, (H + HV - eave) // 26)):
        wy = eave + 16 + i * 26
        if wy + 9 < H + HV - 4:
            d.rectangle([W // 2 - 2, wy, W // 2 + 2, wy + 9], fill=A(pal["mortar"]))
            d.rectangle([W // 2 - 2, wy, W // 2 - 1, wy + 9], fill=A(pal["lo"]))
    speckle(im, rng, max(14, W // 4), [pal["lo"], pal["mortar"]])


def canopy(im, d, cx, cy, r, pal, rng, lobes=6):
    """树冠：多层圆团 + 上亮下暗 + 边缘抖动。"""
    base, hi, lo = pal["leaf"], sh(pal["leaf"], 1.32), sh(pal["leaf"], 0.62)
    pts = []
    for i in range(lobes):
        a = (i / lobes) * math.tau + rng.random() * 0.5
        rr = r * (0.5 + rng.random() * 0.42)
        pts.append((cx + math.cos(a) * r * 0.5, cy + math.sin(a) * r * 0.42, rr))
    pts.append((cx, cy - r * 0.12, r * 0.86))
    for (x, y, rr) in pts:
        d.ellipse([x - rr, y - rr * 0.92, x + rr, y + rr * 0.86], fill=A(base))
    for (x, y, rr) in pts:
        d.ellipse([x - rr * 0.8, y - rr * 0.78, x + rr * 0.15, y - rr * 0.05], fill=A(hi, 115))
        d.ellipse([x - rr * 0.1, y + rr * 0.2, x + rr * 0.8, y + rr * 0.8], fill=A(lo, 105))
    p = im.load()
    for _ in range(int(r * r * 0.45)):
        a = rng.random() * math.tau
        rr = r * (0.8 + rng.random() * 0.4)
        x, y = int(cx + math.cos(a) * rr), int(cy + math.sin(a) * rr * 0.8)
        if 0 <= x < im.width and 0 <= y < im.height and p[x, y][3] == 0:
            p[x, y] = A(base, 200) if rng.random() < 0.55 else A(lo, 175)


def draw_tree(im, d, W, H, HV, pal, rng, big):
    """树：树干立在占地南缘、树冠压在上方并**允许超出占地**（1 格树也要看得像树，
    而不是首版那种"绿色药丸"）。"""
    Hc = H + HV
    cx = W // 2
    trunk_h = max(8, int(Hc * 0.30))
    trunk_w = max(4, W // 8) if not big else max(7, W // 13)
    ty1 = Hc - 1
    ty0 = ty1 - trunk_h
    d.rectangle([cx - trunk_w // 2, ty0, cx + trunk_w // 2, ty1], fill=A(sh(pal["wood"], 0.8)))
    d.rectangle([cx - trunk_w // 2, ty0, cx - trunk_w // 2 + 2, ty1], fill=A(pal["wood"]))
    for k in range(-1, 2, 2):  # 根部外撇
        d.polygon([(cx + k * trunk_w // 2, ty1), (cx + k * (trunk_w // 2 + 5), ty1),
                   (cx + k * trunk_w // 2, ty1 - 6)], fill=A(sh(pal["wood"], 0.7)))
    # 冠径上限受两条硬边约束：canopy() 的 lobes 最远伸到 1.42r（超出画布会被**裁成直边**，
    # 首版世界树左右那道平口就是这么来的），而画布宽=占地宽。巨树还要给两层侧冠留位。
    r = max(9, min(int(W * (0.30 if big else 0.35)), int(Hc * 0.28)))
    cy = max(r + 2, ty0 - int(r * 0.5))
    canopy(im, d, cx, cy, r, pal, rng, lobes=8 if big else 5)
    if big:  # 巨树再加一层冠，撑满占地
        canopy(im, d, cx - W * 0.14, cy - int(r * 0.5), int(r * 0.75), pal, rng, lobes=6)
        canopy(im, d, cx + W * 0.14, cy - int(r * 0.35), int(r * 0.72), pal, rng, lobes=6)
    if pal.get("snow"):
        p = im.load()
        for _ in range(int(r * r * 0.4)):
            a = rng.random() * math.tau
            rr = r * rng.random() * 0.85
            x, y = int(cx + math.cos(a) * rr), int(cy + math.sin(a) * rr * 0.75)
            if 0 <= x < im.width and 0 <= y < im.height and p[x, y][3] > 200:
                p[x, y] = (236, 244, 254, rng.randrange(140, 235))


def _ruined_stub(im, d, W, H, HV, pal, rng, base):
    """残墙段（cave 的 cv_wall_*：占地 4×4 却只有 96px 高）：整幅砌石 + 顶部锯齿断口。
    断口用**擦像素**实现——ImageDraw 没有裁剪，直接在剪影里画会溢出成矩形。"""
    top = base - int(HV + H * 0.5)
    stone_face(im, d, (0, top, W, base), pal, rng, course=10, block=22)
    d.rectangle([0, base - 4, W, base], fill=A(pal["lo"], 200))  # 脚线
    d.flush()
    p = im.load()
    prof = []
    y = top
    while len(prof) < W:
        y = max(top, min(base - 18, y + rng.randrange(-18, 19)))
        for _ in range(rng.randrange(8, 19)):
            prof.append(y)
            if len(prof) >= W:
                break
    for x in range(W):
        for yy in range(prof[x]):
            p[x, yy] = (0, 0, 0, 0)
    for x in range(W):
        yy = prof[x]
        p[x, yy] = mix(pal["hi"], (255, 255, 255), 0.3) + (255,)          # 断口受光棱
        if yy + 2 < base:
            p[x, yy + 1] = pal["stone"] + (255,)
            p[x, yy + 2] = mix(pal["stone"], pal["lo"], 0.35) + (255,)
    for x in range(0, W, 22):  # 断口下的竖向裂缝
        yy = prof[min(x, W - 1)]
        for i in range(rng.randrange(6, 18)):
            if yy + i < base:
                p[x, yy + i] = mix(pal["stone"], pal["mortar"], 0.7) + (255,)
    speckle(im, rng, max(12, W // 3), [pal["lo"], pal["mortar"], mix(pal["stone"], pal["leaf"], 0.4)])


def draw_rock(im, d, W, H, HV, pal, rng, key=""):
    """障碍石类，三种形体按**占地长宽比 + 键名语义**分流：
    - 柱（pillar）：窄占地 + 高 → 一整根带柱头的残柱，首版给它叠了主石，读成"石头插电线杆"；
    - 残墙（stub）：宽而矮的占地 + 明显高于占地的遮挡 → 锯齿断口的砌石块；
    - 巨石：其余 → 一整坨主石 + 脚边碎石。"""
    base = H + HV
    pillar = ("pillar" in key) or ("column" in key) or (W <= 104 and HV >= H * 0.9)
    stub = not pillar and H <= 150 and W >= 88 and HV >= H * 0.62
    if stub:
        _ruined_stub(im, d, W, H, HV, pal, rng, base)
        return
    tall = pillar
    if tall:
        cw = max(10, int(W * (0.5 if W <= 104 else 0.3)))
        ch = int(HV + H * 0.75)
        x0 = W // 2 - cw // 2
        d.polygon([(x0, base), (x0 + cw, base), (x0 + cw - 3, base - ch), (x0 + 3, base - ch)], fill=A(pal["stone"]))
        for y in range(base - 4, base - ch, max(7, ch // 9)):
            t = (base - y) / max(1, ch)
            d.line([(x0 + 1, y), (x0 + cw - 1, y)], fill=A(mix(pal["hi"], pal["lo"], t * 0.8), 130))
        d.rectangle([x0 + cw - 6, base - ch, x0 + cw + 1, base], fill=A(pal["lo"], 190))
        d.rectangle([x0, base - ch, x0 + cw, base - ch + 4], fill=A(pal["hi"]))
        d.polygon([(x0 - 5, base - ch), (x0 + cw + 5, base - ch), (x0 + cw + 2, base - ch - 9),
                   (x0 - 2, base - ch - 9)], fill=A(mix(pal["stone"], pal["hi"], 0.45)))
        d.line([(x0 + cw // 3, base - ch + 3), (x0 + cw // 3, base - 2)], fill=A(pal["mortar"], 120))
        d.line([(x0 + cw * 2 // 3, base - ch + 3), (x0 + cw * 2 // 3, base - 2)], fill=A(pal["mortar"], 80))
        if pal.get("snow"):
            d.rectangle([x0 - 5, base - ch - 9, x0 + cw + 5, base - ch - 4], fill=(238, 246, 255, 230))
        n = 0  # 柱子自身就是主体，脚边只留碎石
    else:
        n = max(1, min(3, W // 46))
    for i in range(n + (0 if tall else 0) + (2 if tall else 0)):
        if i == 0 and not tall:
            cx, cy = W // 2 + rng.randrange(-3, 4), base - max(6, int(H * 0.28))
            rw = max(9, int(W * 0.44))
        else:
            cx = rng.choice([int(W * 0.2), int(W * 0.8)]) + rng.randrange(-4, 5)
            cy = base - rng.randrange(3, max(5, int(H * 0.22)))
            rw = max(6, int(W * (0.16 if tall else 0.2)))
        rh = max(5, int(rw * (0.62 + rng.random() * 0.4)))
        pts = []
        for k in range(8):
            a = (k / 8) * math.tau
            rr = 0.74 + rng.random() * 0.3
            pts.append((cx + math.cos(a) * rw * rr, cy - rh + math.sin(a) * rh * rr))
        if i == 0 and not tall:
            d.polygon(pts, fill=A(pal["stone"]))
            d.polygon([(cx - rw * 0.55, cy - rh * 1.1), (cx - rw * 0.05, cy - rh * 1.7),
                       (cx + rw * 0.55, cy - rh * 1.15), (cx + rw * 0.1, cy - rh * 0.85)], fill=A(pal["hi"], 175))
            d.polygon([(cx - rw * 0.7, cy - rh * 0.55), (cx + rw * 0.7, cy - rh * 0.55),
                       (cx + rw * 0.45, cy), (cx - rw * 0.5, cy)], fill=A(pal["lo"], 185))
            d.line([(cx - rw * 0.2, cy - rh * 1.6), (cx + rw * 0.1, cy - rh * 0.4)], fill=A(pal["mortar"], 150))
            d.polygon(pts, outline=A(pal["lo"], 235))
        else:
            d.polygon(pts, fill=A(mix(pal["stone"], pal["lo"], 0.25)))
            d.polygon(pts, outline=A(pal["lo"], 210))
            d.line([(cx - rw * 0.4, cy - rh * 0.9), (cx + rw * 0.2, cy - rh * 0.3)], fill=A(pal["hi"], 120))
    speckle(im, rng, max(10, W * H // 400), [mix(pal["stone"], pal["leaf"], 0.5), pal["lo"]])


def draw_altar(im, d, W, H, HV, pal, rng):
    """祭坛：**抬高的圆台**（顶面 + 侧壁厚 + 前置台阶）+ 符文圈 + 四角火盆，
    首版画成"地上一滩"就是因为没有侧壁厚度。"""
    base = H + HV
    cx = W // 2
    glow = pal["glow"]
    th = max(8, min(int(HV * 0.55), int(H * 0.5)))
    ry = base - th
    rx = W * 0.47
    ryy = max(6, H * 0.34)
    if W >= 170:  # 大祭坛=**台地**：先铺两级方阶再坐圆台，否则 9×8 的"阶梯塔"读成一滩水
        for k in range(2, 0, -1):
            tw = 0.78 + k * 0.24
            yb = base - (2 - k) * 11
            x0, x1 = cx - rx * tw, cx + rx * tw
            d.rectangle([x0, yb - 11, x1, yb], fill=A(mix(pal["stone"], pal["lo"], 0.18 + k * 0.1)))
            d.line([(x0, yb - 11), (x1, yb - 11)], fill=A(pal["hi"], 200))
            d.line([(x0, yb - 1), (x1, yb - 1)], fill=A(pal["lo"], 200))
            for sx in range(int(x0) + 13, int(x1), 26):
                d.line([(sx, yb - 10), (sx, yb - 2)], fill=A(pal["mortar"], 110))
    d.ellipse([cx - rx, ry - ryy, cx + rx, ry + ryy], fill=A(mix(pal["stone"], pal["hi"], 0.35)))
    d.rectangle([cx - rx, ry, cx + rx, base], fill=A(mix(pal["stone"], pal["lo"], 0.5)))
    d.ellipse([cx - rx, base - ryy, cx + rx, base + ryy], fill=A(mix(pal["stone"], pal["lo"], 0.5)))
    for y in range(int(ry) + 3, int(base), 6):
        d.line([(cx - rx + 3, y), (cx + rx - 3, y)], fill=A(pal["mortar"], 110))
    d.ellipse([cx - rx * 0.78, ry - ryy * 0.78, cx + rx * 0.78, ry + ryy * 0.78],
              fill=A(mix(pal["stone"], pal["lo"], 0.35)))
    for rr in (0.6, 0.36):
        d.ellipse([cx - rx * rr, ry - ryy * rr, cx + rx * rr, ry + ryy * rr], outline=A(glow, 210), width=2)
    for k in range(10):
        a = k * math.tau / 10 + 0.3
        x = cx + math.cos(a) * rx * 0.58
        y = ry + math.sin(a) * ryy * 0.58
        d.line([(x, y), (x + math.cos(a) * 3, y - 5)], fill=A(glow, 200))
    fh = max(9, int(HV * 0.4))
    for sx in (-1, 1):
        bx = cx + sx * rx * 0.66
        d.rectangle([bx - 3, ry - 10, bx + 3, ry], fill=A(pal["metal"]))
        d.polygon([(bx, ry - 10 - fh), (bx + 6, ry - 8), (bx - 6, ry - 8)], fill=A(mix(glow, (255, 240, 200), 0.45), 240))
        d.polygon([(bx, ry - 10 - fh * 0.6), (bx + 3, ry - 9), (bx - 3, ry - 9)], fill=A((255, 250, 225), 235))
        d.ellipse([bx - 12, ry - 12 - fh, bx + 12, ry + 4], fill=A(glow, 20))
    d.rectangle([cx - 16, base - 4, cx + 16, base], fill=A(mix(pal["stone"], pal["hi"], 0.25)))
    d.rectangle([cx - 11, base - 8, cx + 11, base - 4], fill=A(mix(pal["stone"], pal["hi"], 0.45)))


def draw_arch(im, d, W, H, HV, pal, rng):
    base = H + HV
    pier = max(5, W // 4)
    stone_face(im, d, (0, base - HV - 6, pier, base), pal, rng, course=8, block=12)
    stone_face(im, d, (W - pier, base - HV - 6, W, base), pal, rng, course=8, block=12)
    d.rectangle([0, base - HV - 12, W, base - HV - 2], fill=A(mix(pal["stone"], pal["hi"], 0.4)))
    d.line([(0, base - HV - 12), (W, base - HV - 12)], fill=A(pal["hi"]))
    d.line([(pier, base - HV - 2), (W - pier, base - HV - 2)], fill=A(pal["lo"], 200))
    d.rectangle([W // 2 - 4, base - HV - 18, W // 2 + 4, base - HV - 10], fill=A(pal["hi"]))
    d.line([(W // 2, base - HV - 22), (W // 2, base - HV - 18)], fill=A(pal["metal"]))
    d.polygon([(W // 2 - 5, base - HV - 22), (W // 2 + 5, base - HV - 22), (W // 2, base - HV - 30)], fill=A(pal["stone"]))
    d.ellipse([W // 2 - 3, base - HV + 2, W // 2 + 3, base - HV + 10], fill=A(pal["glow"], 220))
    speckle(im, rng, max(8, W), [pal["lo"], pal["mortar"]])


def draw_crystal(im, d, W, H, HV, pal, rng):
    """晶簇：**少而粗的六棱柱**（每根有受光面/背光面/亮棱），首版按 W//10 排细针，
    在 64px 宽上是六根牙签——读成草而不是水晶。"""
    base = H + HV
    glow = pal["glow"]
    n = max(2, min(5, W // 22))
    d.ellipse([W * 0.1, base - 10, W * 0.9, base + 2], fill=A(mix(glow, (0, 0, 0), 0.6), 70))
    for i in range(n):
        hgt = int((HV + H * 0.6) * (0.5 + rng.random() * 0.55))
        wid = max(5, int(W / n * (0.5 + rng.random() * 0.34)))
        cx = max(wid + 1, min(W - wid - 1, int((i + 0.5) * W / n + rng.randrange(-3, 4))))
        y0 = base - rng.randrange(0, 8)
        pts = [(cx, y0 - hgt), (cx + wid, y0 - hgt * 0.42), (cx + wid * 0.6, y0),
               (cx - wid * 0.6, y0), (cx - wid, y0 - hgt * 0.42)]
        d.polygon(pts, fill=A(mix(glow, (255, 255, 255), 0.15), 235))
        d.polygon([(cx, y0 - hgt), (cx + wid, y0 - hgt * 0.42), (cx + wid * 0.6, y0), (cx, y0 - hgt * 0.2)],
                  fill=A(mix(glow, (0, 0, 0), 0.32), 235))
        d.polygon([(cx - wid, y0 - hgt * 0.42), (cx, y0 - hgt), (cx - wid * 0.35, y0 - hgt * 0.5),
                   (cx - wid * 0.6, y0)], fill=A(mix(glow, (255, 255, 255), 0.45), 200))
        d.polygon(pts, outline=A(mix(glow, (255, 255, 255), 0.7), 255))
        d.line([(cx, y0 - hgt + 3), (cx, y0 - 3)], fill=A((255, 255, 255), 120))
    d.ellipse([W * 0.5 - W * 0.55, base - 12, W * 0.5 + W * 0.55, base + 12], fill=A(glow, 26))


def draw_statue(im, d, W, H, HV, pal, rng):
    base = H + HV
    cx = W // 2
    st = mix(pal["stone"], (255, 255, 255), 0.35)
    dk = sh(st, 0.66)
    d.rectangle([cx - W // 3, base - 8, cx + W // 3, base], fill=A(pal["stone"]))
    d.rectangle([cx - W // 4, base - 16, cx + W // 4, base - 8], fill=A(mix(st, pal["stone"], 0.4)))
    body_h = int(HV * 0.72)
    d.polygon([(cx - W // 6, base - 16), (cx + W // 6, base - 16),
               (cx + W // 9, base - 16 - body_h), (cx - W // 9, base - 16 - body_h)], fill=A(st))
    d.ellipse([cx - W // 12, base - 16 - body_h - W // 8, cx + W // 12, base - 16 - body_h + W // 14], fill=A(st))
    d.polygon([(cx - W // 7, base - 16 - body_h * 0.55), (cx - W // 2, base - 16 - body_h * 1.15),
               (cx - W // 9, base - 16 - body_h * 0.2)], fill=A(mix(st, pal["stone"], 0.5), 235))
    d.polygon([(cx + W // 7, base - 16 - body_h * 0.55), (cx + W // 2, base - 16 - body_h * 1.15),
               (cx + W // 9, base - 16 - body_h * 0.2)], fill=A(mix(st, pal["stone"], 0.5), 235))
    d.line([(cx + W // 12, base - 16), (cx + W // 12, base - 16 - body_h)], fill=A(dk, 150))
    d.rectangle([cx - W // 3, base - 8, cx + W // 3, base - 6], fill=A(pal["hi"]))
    speckle(im, rng, max(8, W // 2), [mix(pal["stone"], pal["leaf"], 0.55), dk])


def draw_well(im, d, W, H, HV, pal, rng):
    base = H + HV
    cx = W // 2
    d.ellipse([2, base - 16, W - 2, base], fill=A(pal["stone"]))
    d.ellipse([6, base - 13, W - 6, base - 3], fill=A(mix(pal["stone"], pal["lo"], 0.6)))
    d.ellipse([9, base - 11, W - 9, base - 5], fill=A((28, 40, 56, 235)))
    for x in (cx - W // 3, cx + W // 3 - 4):
        d.rectangle([x, base - 16 - int(HV * 0.6), x + 4, base - 12], fill=A(pal["wood"]))
    ty = base - 16 - int(HV * 0.6)
    d.polygon([(cx, ty - 12), (cx + W // 2 + 3, ty + 2), (cx - W // 2 - 3, ty + 2)], fill=A(pal["roof"]))
    shingle_roof(d, [(cx, ty - 12), (cx + W // 2 + 3, ty + 2), (cx - W // 2 - 3, ty + 2)], pal, rng, "v", rows=4)
    d.line([(cx - W // 3 + 2, ty), (cx + W // 3 - 2, ty)], fill=A(pal["wood"]))
    d.line([(cx, ty), (cx, ty + 10)], fill=A(pal["metal"], 220))
    d.rectangle([cx - 3, ty + 10, cx + 3, ty + 16], fill=A(pal["wood"]))


def draw_fountain(im, d, W, H, HV, pal, rng):
    base = H + HV
    cx = W // 2
    water = mix(pal["glow"], (90, 170, 220), 0.55)
    th = max(6, min(int(HV * 0.5), int(H * 0.4)))
    ry = base - th
    rx, ryy = W * 0.47, max(7, H * 0.34)
    d.ellipse([cx - rx, base - ryy, cx + rx, base + ryy], fill=A(mix(pal["stone"], pal["lo"], 0.55)))
    d.rectangle([cx - rx, ry, cx + rx, base], fill=A(mix(pal["stone"], pal["lo"], 0.45)))
    d.ellipse([cx - rx, ry - ryy, cx + rx, ry + ryy], fill=A(mix(pal["stone"], pal["hi"], 0.3)))
    d.ellipse([cx - rx * 0.76, ry - ryy * 0.76, cx + rx * 0.76, ry + ryy * 0.76], fill=A(mix(pal["stone"], pal["lo"], 0.62)))
    d.ellipse([cx - rx * 0.66, ry - ryy * 0.62, cx + rx * 0.66, ry + ryy * 0.62], fill=A(water, 235))
    for i in range(3):
        rr = 0.2 + i * 0.16
        d.ellipse([cx - rx * rr, ry - ryy * rr, cx + rx * rr, ry + ryy * rr], outline=A((255, 255, 255), 80))
    ph = max(12, int(HV * 0.8))
    d.rectangle([cx - 4, ry - ph, cx + 4, ry], fill=A(mix(pal["stone"], pal["hi"], 0.45)))
    d.ellipse([cx - 11, ry - ph - 5, cx + 11, ry - ph + 6], fill=A(mix(pal["stone"], pal["hi"], 0.55)))
    for k in (-1, 0, 1):
        d.line([(cx, ry - ph + 2), (cx + k * 11, ry - 6)], fill=A(water, 200))
    d.ellipse([cx - 13, ry - ph - 12, cx + 13, ry - ph + 8], fill=A((255, 255, 255), 20))


def draw_tent(im, d, W, H, HV, pal, rng):
    base = H + HV
    cx = W // 2
    canvas_c = mix(pal["roof"], (255, 255, 255), 0.18)
    d.polygon([(cx, base - HV - 6), (W - 2, base), (2, base)], fill=A(canvas_c))
    d.polygon([(cx, base - HV - 6), (W - 2, base), (cx, base)], fill=A(sh(canvas_c, 0.72)))
    d.line([(cx, base - HV - 6), (2, base)], fill=A(sh(canvas_c, 0.6)))
    d.line([(cx, base - HV - 6), (W - 2, base)], fill=A(sh(canvas_c, 0.6)))
    d.polygon([(cx - 5, base), (cx + 5, base), (cx, base - int(HV * 0.55))], fill=A(pal["mortar"], 235))
    d.line([(cx, base - HV - 6), (cx, base - HV - 16)], fill=A(pal["wood"]))
    d.polygon([(cx, base - HV - 16), (cx + 11, base - HV - 12), (cx, base - HV - 9)], fill=A(pal["glow"], 235))
    for x in range(4, W - 4, 9):
        t = abs(x - cx) / max(1, (W / 2))
        d.line([(x, base - int(HV * (1 - t) * 0.9)), (x + 3, base - int(HV * (1 - t) * 0.9) + 3)],
               fill=A(sh(canvas_c, 0.85), 150))


RENDER = {
    "wall": draw_wall, "fence": draw_fence, "house": draw_house, "tower": draw_tower,
    "tree": draw_tree, "rock": draw_rock, "crystal": draw_crystal, "statue": draw_statue,
    "altar": draw_altar, "arch": draw_arch, "well": draw_well, "fountain": draw_fountain,
    "tent": draw_tent,
}


def render(rec, biome):
    key, kind, w, h = rec["key"], rec["kind"], int(rec["w"]), int(rec["h"])
    HV = int(max(0, rec.get("height", 0)))
    pal = dict(PAL.get(biome, DEFAULT_PAL))
    rng = random.Random(seed_of(key))
    W, H = w * TILE, h * TILE
    vertical = H > W * 1.6
    if kind in ("wall", "fence"):
        Hc = H + (HV if kind == "wall" else 0)
    elif kind in ("house", "tower"):
        Hc = H + HV
    elif kind == "tree":
        W = max(W, 40 if w <= 1 else W)
        Hc = H + HV
    elif kind == "rock":
        Hc = H + HV
        if w <= 1:  # 单格乱石至少留一点宽度，否则剪影糊成一粒米
            W = max(W, 34)
    else:
        Hc = H + HV
    im, d = canvas(W, Hc)
    if kind not in ("wall", "fence"):
        # 小占地的高件（水晶/石柱）如果按**占地**铺阴影，会在脚下留一个比本体还黑的洞
        # （霜谷实测）。阴影宽度改随主体剪影收，只有宽体建筑才吃整幅。
        sw = min(W, max(34.0, W * 0.72, H * 1.5))
        shadow(d, (W // 2 - sw / 2, Hc - max(10, min(H, 44) * 0.5), W // 2 + sw / 2, Hc - 1),
               strength=48 if kind in ("crystal", "tree", "rock") else 70)
    if kind == "wall":
        draw_wall(im, d, W, H, HV, pal, rng, vertical)
    elif kind == "fence":
        draw_fence(im, d, W, H, HV, pal, rng, vertical)
    elif kind in ("house",):
        draw_house(im, d, W, H, HV, pal, rng, "house")
    elif kind == "tree":
        draw_tree(im, d, W, H, HV, pal, rng, big=(w * h >= 12))
    elif kind == "rock":
        draw_rock(im, d, W, H, HV, pal, rng, key)
    else:
        RENDER[kind](im, d, W, H, HV, pal, rng)
    d.flush()  # 收尾：把最后一批半透明笔触真正混进主体，否则描边判定会漏看它们
    if kind in ("wall", "fence", "house", "tower", "arch", "well", "fountain", "tent", "statue", "altar"):
        outline(im, A(pal["lo"], 120))  # 有机轮廓（树/岩/水晶）不描边，否则糊成一粒"药丸"
    return im


def main():
    only = None
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = a.split("=", 1)[1]
    structs = tomllib.load(open(SRC, "rb"))["structure"]
    mrows = tomllib.load(open(MAPS, "rb"))["map"]
    biome = {r["key"]: r.get("biome", "town") for r in mrows}
    os.makedirs(OUT, exist_ok=True)
    made, sizes = 0, {}
    for rec in structs:
        if only and not rec["key"].startswith(only):
            continue
        im = render(rec, biome.get(rec["map"], "town"))
        im.save(f"{OUT}/{rec['key']}.png", optimize=True)
        made += 1
        sizes[rec["key"]] = im.size
    print(f"built {made} building textures -> {OUT}")
    if "--contact" in sys.argv:
        contact(sizes)


def contact(sizes):
    """联络表：每张图按占地等比缩进 96×96 格，脚底/南缘对齐，标注 key。"""
    from PIL import ImageFont
    cols = 10
    cell = 112
    rows = (len(sizes) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), (32, 34, 42))
    d = ImageDraw.Draw(sheet)
    try:
        f = ImageFont.load_default()
    except Exception:
        f = None
    for i, (k, (w, h)) in enumerate(sizes.items()):
        im = Image.open(f"{OUT}/{k}.png").convert("RGBA")
        s = min((cell - 10) / w, (cell - 16) / h, 1.0)
        im = im.resize((max(1, int(w * s)), max(1, int(h * s))), Image.NEAREST)
        x0, y0 = (i % cols) * cell, (i // cols) * cell
        sheet.paste(im, (x0 + (cell - im.width) // 2, y0 + cell - 18 - im.height), im)
        d.text((x0 + 3, y0 + cell - 14), k[:15], fill=(210, 210, 220), font=f)
    sheet.save("test/img/c14c_contact.png")
    print("contact sheet -> test/img/c14c_contact.png")


if __name__ == "__main__":
    main()
