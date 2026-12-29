# tools/godot/mkpd.py — C1-4d：三职业 T1/T3 纸娃娃切片（素材/14 号 gear 母版 → 96×128 分层）
# 用法：python tools/godot/mkpd.py            # 全量 5 套
#       python tools/godot/mkpd.py --only=archer
#
# 契约（与 warrior_t3 同构，客户端 `entity_view.gd::PD_LAYERS` 零改动即可画）：
#   画布 96×128，锚点=脚底中心 (48,126)；墨高统一 110px（引擎 PD_SCALE 0.55 → 屏上 ~60px）。
#   层：body < armor(整套穿着图) < helm(头区裁片) < weapon(体侧裁片) + glow_front(描边光晕)
#       wings_back 只有战士有（母版翅膀是三形态通用男模，法师/弓手硬贴会穿帮，留素材线）。
#
# 为什么这套走"整套穿着图"而不是 warrior_t3 的六阶段差分：
#   gear 母版每档只给了"穿着图 + 爆炸单件"，**单件与素体没有像素级配准**（README §4 自认
#   AI 母版对齐精度约 80%、±2px 要手修）。逐槽分层在拿不到配准时=每层错位拼脸。
#   首发客户端判定本来就是"整套命中才上纸娃娃"（set_equip 精确匹配 6 件），
#   所以 armor 层=整图、helm/weapon=同图裁片（叠画同像素，零风险且给 B 线留了真图）。
#
# 确定性：纯几何+颜色阈值，无随机；重跑字节一致。
import os
import sys
from collections import deque
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
_ROOT = str(repo_root())
SRC_DIR = os.path.join(_ROOT, "materials", "14_纸娃娃分层")
OUT = os.path.join(_ROOT, "src", "godot", "assets", "pd")
CANVAS = (96, 128)
FOOT_Y = 126          # 脚基线（对齐 warrior_t3 实测 ink y_max=126）
INK_H = 110           # 统一墨高（warrior_t3 body 实测 17..126 = 110）

# 母版顶排穿着图包围盒（ndimage 连通块实测，见 TODO C1-4d 条目；y 上界含地面线，切片时剔除）
GEAR = {
    "warrior_t1": ("paperdoll-gear-warrior", (118, 26, 280, 291)),
    "mage_t1":    ("paperdoll-gear-mage",    (80, 83, 178, 368)),
    "mage_t3":    ("paperdoll-gear-mage",    (819, 84, 940, 368)),
    "archer_t1":  ("paperdoll-gear-archer",  (63, 78, 182, 368)),
    "archer_t3":  ("paperdoll-gear-archer",  (1137, 78, 1304, 368)),
}
# 素体（base-bodies 顶排：战士白T正视图；法师灰帽衫正视图）。弓手母版**没有正视图素体**
# （只有侧/背），故 archer 的 body 用 T1 Scout 穿着图代——body 层在整套命中时恒被 armor
# 盖住，视觉无差，闸门只要求"真实非空"。
BODIES = {
    "warrior": (77, 30, 176, 311),
    "mage": (467, 31, 556, 311),
}


def close(c, ref, tol):
    return all(abs(c[i] - ref[i]) <= tol for i in range(3))


def cut_figure(sheet, box, bg):
    """母版框 → 去背景/去地面线/去脚影的 RGBA 人物（未缩放）。"""
    x0, y0, x1, y1 = box
    crop = sheet.crop((x0 - 4, y0 - 4, x1 + 4, y1 + 10))
    w, h = crop.size
    px = crop.load()
    # 背景：从四边 flood-fill（容差 44，母版底色是平灰；衣服内部的浅色不连通→保住）
    isbg = bytearray(w * h)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            i = y * w + x
            if not isbg[i] and close(px[x, y], bg, 44):
                isbg[i] = 1; q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            i = y * w + x
            if not isbg[i] and close(px[x, y], bg, 44):
                isbg[i] = 1; q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x, y - 1), (x, y + 1), (x - 1, y), (x + 1, y)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not isbg[i] and close(px[nx, ny], bg, 44):
                    isbg[i] = 1; q.append((nx, ny))
    rgba = crop.convert("RGBA")
    pr = rgba.load()
    for y in range(h):
        for x in range(w):
            if isbg[y * w + x]:
                pr[x, y] = (0, 0, 0, 0)
    # 地面线：**只在墨迹底部 20% 内**找"几乎横贯整幅"的行（≥96% 宽）。
    # 首版没有底部限制，把战士的盾臂带、弓手的肩羽带当成"线"整段擦没——穿着图最宽处
    # 恰恰是胸肩，这条规则必须贴着脚底才安全。
    ys0 = [y for y in range(h) for x in range(w) if pr[x, y][3] > 0]
    top0, bot0 = min(ys0), max(ys0)
    for y in range(bot0 - max(4, int((bot0 - top0) * 0.2)), bot0 + 1):
        run = sum(1 for x in range(w) if pr[x, y][3] > 0)
        if run > w * 0.96:
            for x in range(w):
                pr[x, y] = (0, 0, 0, 0)
    # 脚底投影：底部 14 行内的中性灰（母版脚影）
    ys = [y for y in range(h) for x in range(w) if pr[x, y][3] > 0]
    top, bot = min(ys), max(ys)
    for y in range(max(0, bot - 13), bot + 1):
        for x in range(w):
            r, g, b, a = pr[x, y]
            if a and abs(r - g) <= 10 and abs(g - b) <= 10 and 140 <= (r + g + b) // 3 <= 226:
                pr[x, y] = (0, 0, 0, 0)
    ys = [y for y in range(h) for x in range(w) if pr[x, y][3] > 0]
    xs = [x for x in range(w) for y in range(h) if pr[x, y][3] > 0]
    return rgba.crop((min(xs), min(ys), max(xs) + 1, max(ys) + 1))


def place(fig):
    """人物 → 96×128 画布：墨高缩到 110，脚基线 y=126，脚心 x=48。"""
    s = INK_H / fig.size[1]
    nw, nh = max(1, round(fig.size[0] * s)), max(1, round(fig.size[1] * s))
    f = fig.resize((nw, nh), Image.LANCZOS)
    fp = f.load()
    # 脚心 = 最底 3 行墨的 x 中点（袍摆/靴都成立）
    bx = [x for y in range(nh - 3, nh) for x in range(nw) if fp[x, y][3] > 40]
    cx = (min(bx) + max(bx)) / 2 if bx else nw / 2
    im = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    im.paste(f, (round(48 - cx), FOOT_Y - nh + 1), f)
    return im, s, cx


def crop_layer(canvas, rows=None, cols_out=None):
    """从已落位画布上按行带/侧带取子层（与 armor 同锚点，叠画零偏移）。"""
    a = canvas.split()[3]
    pa = a.load()
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    po = out.load()
    src = canvas.load()
    n = 0
    for y in range(CANVAS[1]):
        if rows is not None and not (rows[0] <= y <= rows[1]):
            continue
        for x in range(CANVAS[0]):
            if pa[x, y] == 0:
                continue
            if cols_out is not None and abs(x - 48) < cols_out:
                continue
            po[x, y] = src[x, y]
            n += 1
    return out, n


def glow_layer(canvas):
    """glow_front = armor 轮廓外扩 3px 的暖金描边（README §2：只描边/粒子，不改本体）。"""
    a = canvas.split()[3].point(lambda v: 255 if v > 40 else 0)
    big = a.resize((CANVAS[0] * 4, CANVAS[1] * 4), Image.NEAREST)
    from PIL import ImageFilter
    ring = big.filter(ImageFilter.GaussianBlur(7)).resize(CANVAS, Image.LANCZOS)
    pa, pr = a.load(), ring.load()
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    po = out.load()
    for y in range(CANVAS[1]):
        for x in range(CANVAS[0]):
            if pa[x, y]:
                continue
            v = pr[x, y]
            if v > 60:
                po[x, y] = (255, 198, 96, min(190, int(v * 0.85)))
    return out


def main():
    only = ""
    for arg in sys.argv[1:]:
        if arg.startswith("--only="):
            only = arg.split("=", 1)[1]
    for key, (sheet_name, box) in GEAR.items():
        if only and not key.startswith(only):
            continue
        cls = key.split("_")[0]
        sheet = Image.open(os.path.join(SRC_DIR, sheet_name + ".png")).convert("RGB")
        bg = sheet.getpixel((3, 3))
        armor, s, cx = place(cut_figure(sheet, box, bg))
        out_dir = os.path.join(OUT, key)
        os.makedirs(out_dir, exist_ok=True)
        # body
        if cls == "warrior":
            body = Image.open(os.path.join(OUT, "warrior_t3", "body.png")).convert("RGBA")
        elif cls in BODIES:
            base = Image.open(os.path.join(SRC_DIR, "paperdoll-base-bodies.png")).convert("RGB")
            body = place(cut_figure(base, BODIES[cls], base.getpixel((3, 3))))[0]
        else:  # archer：母版无正视素体，用 T1 穿着图代（见文件头注释）
            scout = Image.open(os.path.join(SRC_DIR, "paperdoll-gear-archer.png")).convert("RGB")
            body = place(cut_figure(scout, GEAR["archer_t1"][1], scout.getpixel((3, 3))))[0]
        # helm：头带 = 墨顶起 30% 墨高；weapon：体侧带（|x-48|≥17），太碎则不出文件
        ys = [y for y in range(CANVAS[1]) for x in range(CANVAS[0]) if armor.split()[3].getpixel((x, y)) > 40]
        top = min(ys)
        helm, hn = crop_layer(armor, rows=(top, top + int(INK_H * 0.30)))
        wpn, wn = crop_layer(armor, cols_out=17)
        files = {"body": body, "armor": armor, "glow_front": glow_layer(armor)}
        if hn > 200:
            files["helm"] = helm
        if wn > 260:
            files["weapon"] = wpn
        if cls == "warrior":
            files["wings_back"] = Image.open(os.path.join(OUT, "warrior_t3", "wings_back.png")).convert("RGBA")
        for nm, img in files.items():
            img.save(os.path.join(out_dir, nm + ".png"))
        print(key, "scale=%.3f" % s, "layers:", ",".join(sorted(files)))
    print("done")


if __name__ == "__main__":
    main()
