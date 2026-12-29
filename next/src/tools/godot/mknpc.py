#!/usr/bin/env python3
# tools/godot/mknpc.py — C11 装备美工批（NPC 段）：素材/23_NPC 母版 → 5 张 NPC 立绘贴图。
#
# 为什么需要这一步：P1 起 NPC 一直是 entity_view.gd 里的一块纯色矩形（_npc_colors），
# 玩家一眼就能看出"商店是个蓝方块、铁匠是个橙方块"。C11 把装备/图标/纸娃娃做完之后，
# 画面里最刺眼的占位就剩它。这里按 mkmobs.py 的同一口径补真贴图：
#   背景泛洪抠除 → 连通块分段 → 只留主体（丢掉右下角"AI生成"水印）→ 墨框裁剪 →
#   脚底贴画布下沿 → 高度 = round(BASE_H × HD)。
#
# 尺寸口径（与 entity_view.gd 的 _draw_sprite(ntex, NPC_H, …) 是同一个数）：
#   BASE_H=50（比怪 46 略高：NPC 是"人"，站店里要压得住门面），HD=2（C10 多端分层，
#   像素密度只是 PC 表现层的事）→ 输出高 100px。
#
# 用法：python tools/godot/mknpc.py [--only=merchant,..] [--dry]
import os
import sys
from collections import deque
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
ROOT = str(repo_root())
SRC = lambda p: os.path.join(ROOT, "materials", "23_NPC", p)
OUT = os.path.join(ROOT, "src", "godot", "assets", "sprites")
os.makedirs(OUT, exist_ok=True)

BASE_H = 50  # 世界绘制高（entity_view.gd 里同一个数）
HD = 2       # 贴图烘焙倍率
# model(npcs.toml) → 母版 slug；3105 是传送口光环（kind=5），不是 NPC，别加进来
NPCS = {
    "merchant": 3101,   # 杂货商/行商（func=shop）
    "smith": 3102,      # 锻造师/铁匠（func=enhance）
    "scholar": 3103,    # 书商/游学者（func=book）
    "priest": 3104,     # 转职导师（func=job）
    "wingwright": 3106, # 羽翼匠（func=mix）
}

ONLY = [a.split("=")[1] for a in sys.argv if a.startswith("--only=")]
DRY = "--dry" in sys.argv


def flood_bg(px, W, H, tol=20):
    """四边泛洪标背景。返回 bytearray：1=背景。"""
    isbg = bytearray(W * H)
    q = deque()
    seeds = [(x, 0) for x in range(W)] + [(x, H - 1) for x in range(W)] + \
            [(0, y) for y in range(H)] + [(W - 1, y) for y in range(H)]
    bg = px[W // 2, 2]  # 上边中点：母版背景是纯色，取它当基准比左上角更稳（避开暗角）
    for (x, y) in seeds:
        c = px[x, y]
        if abs(c[0] - bg[0]) <= tol and abs(c[1] - bg[1]) <= tol and abs(c[2] - bg[2]) <= tol:
            i = y * W + x
            if not isbg[i]:
                isbg[i] = 1
                q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if nx < 0 or ny < 0 or nx >= W or ny >= H:
                continue
            i = ny * W + nx
            if isbg[i]:
                continue
            c = px[nx, ny]
            if abs(c[0] - bg[0]) <= tol and abs(c[1] - bg[1]) <= tol and abs(c[2] - bg[2]) <= tol:
                isbg[i] = 1
                q.append((nx, ny))
    return isbg


def components(isbg, W, H):
    """墨区（非背景）8 邻域连通块：返回 [(area, x0, y0, x1, y1, label)]，label 是像素→块号表。"""
    lab = [-1] * (W * H)
    out = []
    for y in range(H):
        for x in range(W):
            i = y * W + x
            if isbg[i] or lab[i] != -1:
                continue
            k = len(out)
            q = deque([(x, y)])
            lab[i] = k
            area = 0
            x0 = x1 = x
            y0 = y1 = y
            while q:
                cx, cy = q.popleft()
                area += 1
                if cx < x0:
                    x0 = cx
                if cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                if cy > y1:
                    y1 = cy
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if nx < 0 or ny < 0 or nx >= W or ny >= H:
                            continue
                        j = ny * W + nx
                        if not isbg[j] and lab[j] == -1:
                            lab[j] = k
                            q.append((nx, ny))
            out.append((area, x0, y0, x1, y1, k))
    return out, lab


def build(slug, model):
    src = SRC("npc_%s_master.png" % slug)
    if not os.path.exists(src):
        print("FAIL: 缺母版 %s" % src)
        return False
    im = Image.open(src).convert("RGB")
    W, H = im.size
    px = im.load()
    isbg = flood_bg(px, W, H)
    comps, lab = components(isbg, W, H)
    if not comps:
        print("FAIL: %s 抠不出任何墨区（背景泛洪吃干净了？tol 需要调小）" % slug)
        return False
    comps.sort(reverse=True)
    body = comps[0]
    # 主体墨框外扩 16px 之内的块才算"同一个人"（飘带、法杖、帽尖会被切成独立块）；
    # 右下角"AI生成"水印离主体上百像素，落不进这个窗 → 自动丢。
    bx0, by0, bx1, by1 = body[1], body[2], body[3], body[4]
    keep = set()
    dropped = []
    for (area, x0, y0, x1, y1, k) in comps:
        near = not (x1 < bx0 - 16 or x0 > bx1 + 16 or y1 < by0 - 16 or y0 > by1 + 16)
        if near and area >= max(120, body[0] * 0.002):
            keep.add(k)
        else:
            dropped.append((area, x0, y0, x1, y1))
    mask = Image.new("L", (W, H), 0)
    mp = mask.load()
    for y in range(H):
        for x in range(W):
            i = y * W + x
            if not isbg[i] and lab[i] in keep:
                mp[x, y] = 255
    box = mask.getbbox()
    if box is None:
        print("FAIL: %s 保留块为空" % slug)
        return False
    x0, y0, x1, y1 = box
    ink_h = y1 - y0
    # 母版是 1024×1536，人物墨高一般 1300+；缩放后宽度必须留在引擎可接受的画布内
    h_out = BASE_H * HD
    scale = h_out / float(ink_h)
    w_out = max(1, int(round((x1 - x0) * scale)))
    fig = im.crop(box).resize((w_out, h_out), Image.LANCZOS)
    alpha = mask.crop(box).resize((w_out, h_out), Image.LANCZOS)
    rgba = fig.convert("RGBA")
    rgba.putalpha(alpha)
    dst = os.path.join(OUT, "npc_%s.png" % slug)
    if DRY:
        print("DRY %s → %s %dx%d（墨 %d×%d，丢块 %d 个）" % (slug, dst, w_out, h_out, x1 - x0, ink_h, len(dropped)))
        return True
    rgba.save(dst)
    print("OK npc_%s.png %dx%d  model=%d  墨=%dx%d  丢块=%d %s" % (
        slug, w_out, h_out, model, x1 - x0, ink_h, len(dropped),
        ["%dx%d@%d,%d" % (a[1] - a[0], a[3] - a[2], a[0], a[2]) for a in dropped[:3]]))
    return True


def main():
    ok = True
    for slug, model in NPCS.items():
        if ONLY and slug not in ONLY:
            continue
        ok = build(slug, model) and ok
    print("MKNPC %s" % ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
