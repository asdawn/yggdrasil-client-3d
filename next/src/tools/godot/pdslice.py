# tools/godot/pdslice.py — 14 号图版连通域分析（一次性工具）
from PIL import Image
from collections import deque
import sys

path = sys.argv[1]
minarea = int(sys.argv[2]) if len(sys.argv) > 2 else 400
im = Image.open(path).convert('RGB')
W, H = im.size
px = im.load()
bg = px[5, 5]


def close(c, ref, tol=14):
    return abs(c[0]-ref[0]) <= tol and abs(c[1]-ref[1]) <= tol and abs(c[2]-ref[2]) <= tol


isbg = bytearray(W * H)
q = deque()
for x in range(W):
    for y in (0, H - 1):
        i = y * W + x
        if not isbg[i] and close(px[x, y], bg):
            isbg[i] = 1
            q.append((x, y))
for y in range(H):
    for x in (0, W - 1):
        i = y * W + x
        if not isbg[i] and close(px[x, y], bg):
            isbg[i] = 1
            q.append((x, y))
while q:
    x, y = q.popleft()
    for nx, ny in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
        if 0 <= nx < W and 0 <= ny < H:
            i = ny * W + nx
            if not isbg[i] and close(px[nx, ny], bg):
                isbg[i] = 1
                q.append((nx, ny))

seen = bytearray(W * H)
comps = []
for y in range(H):
    for x in range(W):
        i = y * W + x
        if isbg[i] or seen[i]:
            continue
        seen[i] = 1
        q = deque()
        q.append((x, y))
        minx = maxx = x
        miny = maxy = y
        n = 0
        while q:
            cx, cy = q.popleft()
            n += 1
            if cx < minx:
                minx = cx
            if cx > maxx:
                maxx = cx
            if cy < miny:
                miny = cy
            if cy > maxy:
                maxy = cy
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx2 = cx + dx
                    ny2 = cy + dy
                    if 0 <= nx2 < W and 0 <= ny2 < H:
                        j = ny2 * W + nx2
                        if not isbg[j] and not seen[j]:
                            seen[j] = 1
                            q.append((nx2, ny2))
        if n >= minarea:
            comps.append((minx, miny, maxx, maxy, n))

comps.sort(key=lambda c: (c[1] // 80, c[0]))
for c in comps:
    print(c, 'w=', c[2]-c[0]+1, 'h=', c[3]-c[1]+1)
