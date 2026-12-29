# tools/godot/spriteslice.py — A 线像素图版切片入库（01 走位表 4×3 网格；02 怪 A/B 列投影分列）
# 用法：
#   python tools/godot/spriteslice.py walk   <png> <outdir>
#   python tools/godot/spriteslice.py cols   <png> <outdir> name1,name2,...
#   python tools/godot/spriteslice.py rects  <png> <outdir> name:x0,y0,x1,y1[;...]
from PIL import Image
from collections import deque
import sys


def bgmask(im, tol=14):
    W, H = im.size
    px = im.load()
    bg = px[5, 5]
    isbg = bytearray(W * H)
    q = deque()

    def close(c):
        return abs(c[0]-bg[0]) <= tol and abs(c[1]-bg[1]) <= tol and abs(c[2]-bg[2]) <= tol

    for x in range(W):
        for y in (0, H - 1):
            i = y * W + x
            if not isbg[i] and close(px[x, y]):
                isbg[i] = 1
                q.append((x, y))
    for y in range(H):
        for x in (0, W - 1):
            i = y * W + x
            if not isbg[i] and close(px[x, y]):
                isbg[i] = 1
                q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
            if 0 <= nx < W and 0 <= ny < H:
                i = ny * W + nx
                if not isbg[i] and close(px[nx, ny]):
                    isbg[i] = 1
                    q.append((nx, ny))
    return isbg


def strip_shadow(im, isbg, W, x0, x1, y0, y1):
    # 脚底椭圆灰影：bbox 底部 16% 内的中性灰（|r-g|,|g-b|≤14 且 110≤v≤200）置背景
    bot = y1 - max(4, int((y1 - y0) * 0.16))
    px = im.load()
    n = 0
    for y in range(bot, y1):
        for x in range(x0, x1):
            i = y * W + x
            if isbg[i]:
                continue
            r, g, b = px[x, y][:3]
            v = (r + g + b) // 3
            if abs(r-g) <= 14 and abs(g-b) <= 14 and abs(r-b) <= 14 and 110 <= v <= 200:
                isbg[i] = 1
                n += 1
    return n


def bbox(isbg, W, H, x0, x1, y0, y1):
    mnx, mny, mxx, mxy = x1, y1, x0, y0
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not isbg[y * W + x]:
                if x < mnx: mnx = x
                if x > mxx: mxx = x
                if y < mny: mny = y
                if y > mxy: mxy = y
    return mnx, mny, mxx + 1, mxy + 1


def save(im, isbg, W, r, out, name, tol=14):
    x0, y0, x1, y1 = r
    out_im = Image.new('RGBA', (x1 - x0, y1 - y0), (0, 0, 0, 0))
    po, pp = im.load(), out_im.load()
    bg = po[5, 5]
    for y in range(y0, y1):
        for x in range(x0, x1):
            if isbg[y * W + x]:
                continue
            p = po[x, y]
            # 封闭背景腔（腿缝间与外圈不连通的同色像素）也剔掉，防灰斑
            if abs(p[0]-bg[0]) <= tol and abs(p[1]-bg[1]) <= tol and abs(p[2]-bg[2]) <= tol:
                continue
            pp[x - x0, y - y0] = (p[0], p[1], p[2], 255)
    out_im.save(f"{out}/{name}.png")
    print(name, out_im.size)


def walk(path, out):
    im = Image.open(path).convert('RGB')
    W, H = im.size
    isbg = bgmask(im)
    rows = ["s", "n", "w", "e"]          # 行1正面 行2背面 行3朝左 行4朝右
    cols = ["warrior", "mage", "archer"]  # 列=职业
    cw, ch = W / 3.0, H / 4.0
    for ri in range(4):
        for ci in range(3):
            x0, x1 = int(ci * cw) + 6, int((ci + 1) * cw) - 6
            y0, y1 = int(ri * ch) + 6, int((ri + 1) * ch) - 6
            strip_shadow(im, isbg, W, x0, x1, y0, y1)
            r = bbox(isbg, W, H, x0, x1, y0, y1)
            if r[2] - r[0] < 20:
                print("SKIP", cols[ci], rows[ri]); continue
            save(im, isbg, W, r, out, f"pl_{cols[ci]}_{rows[ri]}")


def cols(path, out, names):
    im = Image.open(path).convert('RGB')
    W, H = im.size
    isbg = bgmask(im)
    px = im.load()

    def shadowish(p):
        r, g, b = p[0], p[1], p[2]
        v = (r + g + b) // 3
        return abs(r-g) <= 14 and abs(g-b) <= 14 and abs(r-b) <= 14 and 120 <= v <= 196

    def far(p):
        return abs(p[0]-px[5, 5][0]) > 26 or abs(p[1]-px[5, 5][1]) > 26 or abs(p[2]-px[5, 5][2]) > 26

    # 列投影（色距判前景 + 忽略中性灰影，避免相邻脚影桥接）
    hit = [any(far(px[x, y]) and not shadowish(px[x, y]) for y in range(0, H, 3)) for x in range(W)]
    seps, run = [], 0
    for x in range(W + 1):
        if x < W and hit[x]:
            if run > 8:
                seps.append((x - run, x))
            run = 0
        else:
            run += 1
    segs, prev = [], 0
    for (a, b) in seps:
        if a - prev > 100:
            segs.append((prev, a))
        prev = b
    if W - prev > 100:
        segs.append((prev, W))
    if len(segs) != len(names):
        print("WARN segs=%d names=%d %s" % (len(segs), len(names), segs))
    for (a, b), nm in zip(segs, names):
        y0, y1 = 0, H
        strip_shadow(im, isbg, W, a, b, y0, y1)
        r = bbox(isbg, W, H, a, b, y0, y1)
        save(im, isbg, W, r, out, "mon_" + nm)


def rects(path, out, specs):
    # 手动矩形切图：每块独立「局部泛洪」判背景（AI 底图有明暗渐变，全局取色会漏灰斑），
    # 再剥脚影、bbox 收紧存 RGBA
    im = Image.open(path).convert('RGB')
    W, H = im.size
    px = im.load()
    for spec in specs.split(";"):
        nm, rc = spec.split(":")
        x0, y0, x1, y1 = (int(v) for v in rc.split(","))
        rw, rh = x1 - x0, y1 - y0
        corners = [px[x0 + 2, y0 + 2], px[x1 - 3, y0 + 2], px[x0 + 2, y1 - 3], px[x1 - 3, y1 - 3]]
        bgc = tuple(sum(c[k] for c in corners) // 4 for k in range(3))
        tol = 24

        def close(c):
            return abs(c[0] - bgc[0]) <= tol and abs(c[1] - bgc[1]) <= tol and abs(c[2] - bgc[2]) <= tol

        lbg = bytearray(rw * rh)
        q = deque()
        for x in range(rw):
            for y in (0, rh - 1):
                i = y * rw + x
                if not lbg[i] and close(px[x0 + x, y0 + y]):
                    lbg[i] = 1; q.append((x, y))
        for y in range(rh):
            for x in (0, rw - 1):
                i = y * rw + x
                if not lbg[i] and close(px[x0 + x, y0 + y]):
                    lbg[i] = 1; q.append((x, y))
        while q:
            x, y = q.popleft()
            for nx, ny in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
                if 0 <= nx < rw and 0 <= ny < rh:
                    i = ny * rw + nx
                    if not lbg[i] and close(px[x0 + nx, y0 + ny]):
                        lbg[i] = 1; q.append((nx, ny))
        # 封闭背景腔：矩形内与 bgc 几乎同色（tol 10）也剔掉
        for y in range(rh):
            for x in range(rw):
                i = y * rw + x
                if not lbg[i]:
                    p = px[x0 + x, y0 + y]
                    if abs(p[0]-bgc[0]) <= 10 and abs(p[1]-bgc[1]) <= 10 and abs(p[2]-bgc[2]) <= 10:
                        lbg[i] = 1
        # 脚底椭圆灰影（bbox 底部 16% 内中性灰）
        mnx, mny, mxx, mxy = rw, rh, 0, 0
        for y in range(rh):
            for x in range(rw):
                if not lbg[y * rw + x]:
                    if x < mnx: mnx = x
                    if x > mxx: mxx = x
                    if y < mny: mny = y
                    if y > mxy: mxy = y
        bot = mxy + 1 - max(4, int((mxy + 1 - mny) * 0.16))
        for y in range(max(mny, bot), mxy + 1):
            for x in range(mnx, mxx + 1):
                i = y * rw + x
                if lbg[i]:
                    continue
                r, g, b = px[x0 + x, y0 + y][:3]
                v = (r + g + b) // 3
                if abs(r-g) <= 14 and abs(g-b) <= 14 and abs(r-b) <= 14 and 110 <= v <= 200:
                    lbg[i] = 1
        mnx, mny, mxx, mxy = rw, rh, 0, 0
        for y in range(rh):
            for x in range(rw):
                if not lbg[y * rw + x]:
                    if x < mnx: mnx = x
                    if x > mxx: mxx = x
                    if y < mny: mny = y
                    if y > mxy: mxy = y
        if mxx - mnx < 20:
            print("SKIP", nm); continue
        out_im = Image.new('RGBA', (mxx - mnx + 1, mxy - mny + 1), (0, 0, 0, 0))
        pp = out_im.load()
        for y in range(mny, mxy + 1):
            for x in range(mnx, mxx + 1):
                if not lbg[y * rw + x]:
                    p = px[x0 + x, y0 + y]
                    pp[x - mnx, y - mny] = (p[0], p[1], p[2], 255)
        out_im.save(f"{out}/mon_{nm}.png")
        print("mon_" + nm, out_im.size)


if __name__ == "__main__":
    mode, path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    if mode == "walk":
        walk(path, out)
    elif mode == "rects":
        rects(path, out, sys.argv[4])
    else:
        cols(path, out, sys.argv[4].split(","))
