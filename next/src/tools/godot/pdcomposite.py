# tools/godot/pdslice.py — 14 号纸娃娃切片（composite-demo 六阶段 → 96×128 分层，锚点=脚底中心(48,128)）
# 用法：python tools/godot/pdslice.py
# 说明：底排 6 阶段（素体→甲→+盔缨→+武器盾→+翼→+光晕）姿态一致、脚基线 y=933。
# 层=相邻阶段差分（后层只含新增像素），天然对齐零手调。
from PIL import Image
from collections import deque
import os

import sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
_ROOT = repo_root()
SRC = os.path.join(_ROOT, "materials", "14_纸娃娃分层", "paperdoll-composite-demo.png")
OUT = os.path.join(_ROOT, "src", "godot", "assets", "pd", "warrior_t3")
CANVAS = (96, 128)
SCALE = 0.46  # 240px 母版高 → ~110px 引擎高（留头顶余量）

# 底排阶段包围盒（pdslice 分析结果，脚基线统一裁 y=933）
STAGES = {
    0: (59, 693, 183, 933),   # body
    1: (289, 699, 449, 933),  # armor（含盔/甲/裤/靴/手，不透明整体）
    2: (546, 685, 697, 933),  # +helm 缨
    3: (785, 690, 973, 933),  # +weapon/shield
    4: (991, 661, 1231, 933), # +wings（可见部分）
    5: (1265, 662, 1497, 933) # +glow
}

im = Image.open(SRC).convert('RGB')
W, H = im.size
px = im.load()
bg = px[5, 5]


def close(c, ref, tol=5):
    return abs(c[0]-ref[0]) <= tol and abs(c[1]-ref[1]) <= tol and abs(c[2]-ref[2]) <= tol


def stage_rgba(idx):
    """裁阶段区域 → RGBA，背景（含投影灰）置透明：区域内部 flood-fill 自边界。"""
    x0, y0, x1, y1 = STAGES[idx]
    w, h = x1-x0+1, y1-y0+1
    crop = im.crop((x0, y0, x1+1, y1+1))
    cp = crop.load()
    isbg = bytearray(w*h)
    q = deque()
    for x in range(w):
        for y in (0, h-1):
            i = y*w+x
            if not isbg[i] and close(cp[x, y], bg):
                isbg[i] = 1; q.append((x, y))
    for y in range(h):
        for x in (0, w-1):
            i = y*w+x
            if not isbg[i] and close(cp[x, y], bg):
                isbg[i] = 1; q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny*w+nx
                if not isbg[i] and close(cp[nx, ny], bg):
                    isbg[i] = 1; q.append((nx, ny))
    # 脚底投影：底部 22 行内的中性灰（|r-g|,|g-b|<=8 且 140<=v<=224）置背景
    for y in range(max(0, h-22), h):
        for x in range(w):
            if isbg[y*w+x]:
                continue
            r, g, b = cp[x, y]
            if max(r, g, b) - min(r, g, b) <= 8 and 140 <= (r+g+b)//3 <= 224:
                isbg[y*w+x] = 1
    out = Image.new('RGBA', (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            if not isbg[y*w+x]:
                r, g, b = cp[x, y]
                op[x, y] = (r, g, b, 255)
    return out, (x0, y0)  # 附带区域左上角全图坐标，用于跨阶段对齐


def place(img, origin, anchor_full):
    """按全图坐标把阶段图放到统一画布：锚点=(48,128)（脚底中心）。"""
    ax, ay = anchor_full  # 脚锚点全图坐标
    canvas = Image.new('RGBA', (CANVAS[0], CANVAS[1]), (0, 0, 0, 0))
    sw, sh = img.size
    nw, nh = max(1, int(sw*SCALE)), max(1, int(sh*SCALE))
    small = img.resize((nw, nh), Image.LANCZOS)
    # 画布上锚点(48,128)：贴图左上 = 锚点 − 锚点在缩放图内的局部坐标
    px_ = int(CANVAS[0]/2 - (ax - origin[0])*SCALE)
    py_ = int(CANVAS[1] - (ay - origin[1])*SCALE)
    canvas.alpha_composite(small, (px_, py_))
    return canvas


os.makedirs(OUT, exist_ok=True)
FOOT_Y = 933
# 各阶段脚锚点全图坐标：x=阶段 bbox 中心（姿态同构，中心即体轴），y=933
anchors = {k: ((v[0]+v[2])//2, FOOT_Y) for k, v in STAGES.items()}
layers = {}
for k in STAGES:
    img, origin = stage_rgba(k)
    layers[k] = place(img, origin, anchors[k])
    layers[k].save(f"{OUT}/_stage{k}.png")


def diff(a, b):
    """b 相对 a 的新增像素（b 有、且与 a 不同处）。"""
    pa, pb = a.load(), b.load()
    out = Image.new('RGBA', a.size, (0, 0, 0, 0))
    po = out.load()
    for y in range(a.size[1]):
        for x in range(a.size[0]):
            ia, ib = pa[x, y], pb[x, y]
            if ib[3] > 0 and (ia[3] == 0 or any(abs(ia[c]-ib[c]) > 40 for c in range(3))):
                po[x, y] = ib
    return out


NAMES = {
    "body": layers[0],
    "armor": layers[1],
    "helm": diff(layers[1], layers[2]),
    "weapon": diff(layers[2], layers[3]),
    "wings_back": diff(layers[3], layers[4]),
    "glow_front": diff(layers[4], layers[5]),
}
for nm, img in NAMES.items():
    img.save(f"{OUT}/{nm}.png")
    print(nm, img.size, "opaque px:", sum(1 for p in img.getdata() if p[3] > 0))
