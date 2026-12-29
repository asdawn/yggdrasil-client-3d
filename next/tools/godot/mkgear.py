# tools/godot/mkgear.py — C11 装备美工批：素材/07~10 母版 → 物品图标库 + 纸娃娃武器/翅膀叠层。
#
# 产出（全部确定性：固定源框 + 背景泛洪裁墨，重跑字节一致）：
#   godot/assets/gear/gi_<key>.png   64×64 物品图标（墨高≤60，居中，HD 2x 口径）
#   godot/assets/pd/wpn_<cls>_t<N>.png 96×128 手持武器叠层（锚=脚底(48,126)，
#                                     摆位对齐 warrior_t3/weapon.png 实测墨框）
#   godot/assets/pd/wing_<gen>.png   96×128 翅膀背层叠层（对齐 warrior_t3/wings_back 墨框）
#   test/img/c11_icons.png           图标总览（效果图交付①）
#   test/img/c11_worn.png            穿身合成效果图（效果图交付②：体+甲+盔+武器+翼）
#
# 母版→物品映射（items.toml id，用户已定稿的原创名对位）：
#   剑表 12 把按 x 序：war_sword_t1←#1 小铁剑 t2←#4 红珠 t3←#10 冰蓝巨剑 t4←#12 金王剑
#   杖表 6 根按 x 序：mage_staff_t1←#1 树枝 t2←#3 金环橙晶 t3←#4 蓝晶 t4←#6 焰杖
#   弓表 6 张按 x 序：arch_bow_t1←#1 木 t2←#2 藤绿 t3←#3 白绿 t4←#6 雷蓝
#   药水按色：hp_s←红 hp_m←橙 hp_l←金闪 mp_s←蓝 mp_m←绿 mp_l←青(蓝改色) atk←粉 def←墨绿 spd←金橙
#   杂项：回城卷←卷轴 兽牙←程序化獠牙 辉石×3←蓝绿红宝珠 谐音石←紫晶 残页←紫牌
#         隼羽/霜羽/衡光羽←橙/白/金羽 书×12←摊开书母版按职业改色
#   甲件 20：armor-hires-sets 四列（皮/链/冰/白金）× 盔/身/手/腿/靴 固定分带框
#   翅膀 3 代：wings-hires-25d 三对
import os
import sys
from collections import deque
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from reporoot import repo_root
ROOT = str(repo_root())
SRC = lambda p: os.path.join(ROOT, "materials", p)
OUT_GEAR = os.path.join(ROOT, "src", "godot", "assets", "gear")
OUT_PD = os.path.join(ROOT, "src", "godot", "assets", "pd")
OUT_IMG = os.path.join(ROOT, "src", "test", "img")
os.makedirs(OUT_GEAR, exist_ok=True)
os.makedirs(OUT_PD, exist_ok=True)
os.makedirs(OUT_IMG, exist_ok=True)

ICON = 64  # 图标画布（HD 2x：屏上 32px 格用）


def load_rgb(path):
    return Image.open(path).convert("RGB")


def ink_mask(im, tol=16, boxes=None):
    """背景=左上角色，四边泛洪标背景；返回 (mask bytearray, W, H, px)。boxes 限定候选区。"""
    W, H = im.size
    px = im.load()
    bg = px[5, 5]
    if sum(bg) < 70:  # 近黑背景：直接亮度阈值，泛洪会把暗部阴影吃掉
        mask = bytearray(W * H)
        for y in range(H):
            for x in range(W):
                r, g, b = px[x, y]
                if r + g + b > 88:
                    mask[y * W + x] = 1
        return mask, W, H, px

    def close(c, ref):
        return abs(c[0] - ref[0]) <= tol and abs(c[1] - ref[1]) <= tol and abs(c[2] - ref[2]) <= tol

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
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < W and 0 <= ny < H:
                i = ny * W + nx
                if not isbg[i] and close(px[nx, ny], bg):
                    isbg[i] = 1
                    q.append((nx, ny))
    mask = bytearray(W * H)  # 1=墨
    for y in range(H):
        for x in range(W):
            i = y * W + x
            if not isbg[i]:
                mask[i] = 1
    return mask, W, H, px


def crop_trim(im, mask, W, box, pad=2):
    """box=(x0,y0,x1,y1[,area]) 内取墨紧裁 → 带 alpha 的 RGBA 裁片（背景透明）。"""
    x0, y0, x1, y1 = box[:4]
    mnx, mny, mxx, mxy = 10 ** 9, 10 ** 9, -1, -1
    for y in range(max(0, y0), min(H_of(mask), y1)):
        for x in range(max(0, x0), min(W_of(mask), x1)):
            if mask[y * W + x]:
                if x < mnx:
                    mnx = x
                if x > mxx:
                    mxx = x
                if y < mny:
                    mny = y
                if y > mxy:
                    mxy = y
    if mxx < 0:
        raise RuntimeError(f"box {box} 内无墨")
    mnx, mny = max(0, mnx - pad), max(0, mny - pad)
    mxx, mxy = min(W - 1, mxx + pad), min(H_of(mask) - 1, mxy + pad)
    crop = im.crop((mnx, mny, mxx + 1, mxy + 1)).convert("RGBA")
    cp = crop.load()
    for y in range(mny, mxy + 1):
        for x in range(mnx, mxx + 1):
            if not mask[y * W + x]:
                r, g, b, a = cp[x - mnx, y - mny]
                # 1px 软边：邻域有墨则半透明，避免硬锯齿
                near = False
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx2, ny2 = x + dx, y + dy
                        if 0 <= nx2 < W and 0 <= ny2 < H_of(mask) and mask[ny2 * W + nx2]:
                            near = True
                            break
                    if near:
                        break
                cp[x - mnx, y - mny] = (r, g, b, 120 if near else 0)
    return crop


# mask 尺寸回传（避免多返回一个值搞乱签名）
_MASK_DIM = {}


def ink_mask2(im, tol=16):
    m, W, H, px = ink_mask(im, tol)
    _MASK_DIM["W"] = W
    _MASK_DIM["H"] = H
    return m, px


def W_of(mask):
    return _MASK_DIM["W"]


def H_of(mask):
    return _MASK_DIM["H"]


def fit_icon(crop, size=ICON, margin=2):
    """紧裁片 → size×size 画布等比居中（保持长宽比，整数缩放后 LANCZOS 微调）。"""
    w, h = crop.size
    s = min((size - 2 * margin) / w, (size - 2 * margin) / h)
    nw, nh = max(1, int(round(w * s))), max(1, int(round(h * s)))
    c = crop.convert("RGBA").resize((nw, nh), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(c, ((size - nw) // 2, (size - nh) // 2), c)
    return out


def tint(im, mul, add=(0, 0, 0, 0)):
    """RGBA 乘色 + 加色（保留 alpha），用于同母版改色系。"""
    out = Image.new("RGBA", im.size)
    src = im.convert("RGBA").load()
    dst = out.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            nr = min(255, max(0, int(r * mul[0] + add[0])))
            ng = min(255, max(0, int(g * mul[1] + add[1])))
            nb = min(255, max(0, int(b * mul[2] + add[2])))
            dst[x, y] = (nr, ng, nb, min(255, a + add[3]))
    return out


def place_on(canvas, crop, bbox):
    """把 crop 等比塞进 canvas 的 bbox=(x0,y0,x1,y1)（脚底锚画布用）。"""
    x0, y0, x1, y1 = bbox
    bw, bh = x1 - x0, y1 - y0
    w, h = crop.size
    s = min(bw / w, bh / h)
    nw, nh = max(1, int(round(w * s))), max(1, int(round(h * s)))
    c = crop.convert("RGBA").resize((nw, nh), Image.LANCZOS)
    canvas.alpha_composite(c, (x0 + (bw - nw) // 2, y0 + (bh - nh) // 2))


def ink_bbox(im):
    a = im.split()[3]
    return a.getbbox()  # None if empty


def hue_class(im):
    """按有效像素均色分类：red/orange/gold/green/cyan/blue/purple/pink/white/dark。"""
    import colorsys
    rgba = im.convert("RGBA")
    px = rgba.load()
    rs = gs = bs = n = 0
    for y in range(0, rgba.size[1], 3):
        for x in range(0, rgba.size[0], 3):
            r, g, b, a = px[x, y]
            if a > 40:
                rs += r
                gs += g
                bs += b
                n += 1
    if not n:
        return "dark"
    r, g, b = rs / n, gs / n, bs / n
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    deg = h * 360
    if s < 0.16:
        return "white" if v > 0.72 else "dark"
    if deg < 18 or deg >= 342:
        return "red"
    if deg < 42:
        return "bronze" if v < 0.72 else "orange"
    if deg < 68:
        return "gold"
    if deg < 170:
        return "green"
    if deg < 205:
        return "cyan"
    if deg < 258:
        return "blue"
    if deg < 295:
        return "purple"
    return "pink"


# ---------- 源框定义 ----------
# 剑表（1024×1024）：上排 12 把按 x 升序；下排是强化光晕进程，不取
SWORDS = [
    (25, 205, 81, 423), (110, 151, 164, 423), (192, 135, 245, 423), (265, 126, 324, 428),
    (337, 105, 412, 431), (419, 112, 489, 435), (495, 96, 551, 432), (557, 82, 631, 438),
    (639, 67, 722, 438), (733, 67, 813, 434), (823, 95, 900, 433), (906, 53, 1003, 458),
]
# 杖/弓表（1024×1024）：上排 6 杖、下排 6 弓（白绿弓与弩粘连，取弓的左半框）
STAVES = [
    (13, 111, 75, 425), (145, 70, 232, 431), (302, 70, 400, 431),
    (504, 67, 577, 431), (681, 86, 775, 430), (866, 46, 972, 435),
]
BOWS = [
    (22, 538, 153, 857), (164, 542, 266, 851), (328, 510, 500, 888),
    (500, 560, 684, 860), (693, 520, 861, 891), (869, 513, 1023, 891),
]
# 药水/杂项表（1792×1024）：上排 6 瓶、下排 书/卷/钥/袋/晶/牌
POTS = [
    (70, 130, 330, 480), (390, 130, 640, 480), (700, 130, 950, 480),
    (1010, 130, 1240, 480), (1290, 90, 1520, 490), (1560, 90, 1790, 480),
]
MISC = [
    (60, 560, 420, 880), (470, 540, 760, 860), (800, 540, 1020, 860),
    (1060, 560, 1330, 850), (1370, 570, 1560, 830), (1600, 550, 1790, 850),
]
# 宝石/羽毛表（1536×1024 实测 2304×1536? 先按连通域自动序）
# 四列甲表（1792×1024）：每列 5 带（盔/身/手/腿/靴）——列心 x 与分带 y 由组件实测
ARMOR_SETS = {
    # key 前缀: (列 x0,x1)；带内取墨紧裁
    1: (20, 440),
    2: (455, 850),
    3: (880, 1300),
    4: (1340, 1790),
}
ARMOR_BANDS = {  # slot: (y0,y1[,x分带])  1=武器 2=盔 3=身 5=手 4=腿 6=靴
    2: (40, 210),
    3: (225, 560),
    5: (280, 630, "left"),   # 手=列左缘手臂带
    4: (560, 780),
    6: (720, 975),
}
# 翅膀表（1792×1024）三对按 x
WINGS = [(20, 20, 500, 980), (500, 20, 1050, 980), (1050, 20, 1780, 980)]

# 武器叠层摆位：warrior_t3/weapon.png 的墨框（相对 96×128 画布）
def kit_weapon_bbox():
    p = os.path.join(OUT_PD, "warrior_t3", "weapon.png")
    im = Image.open(p)
    bb = ink_bbox(im)
    return bb  # (x0,y0,x1,y1)


def kit_wings_bbox():
    p = os.path.join(OUT_PD, "warrior_t3", "wings_back.png")
    im = Image.open(p)
    return ink_bbox(im)


def main():
    made = {}

    # ---- 1) 武器图标 + 手持叠层 ----
    sw = load_rgb(SRC("07_武器/weapons-pixel-swords_1796946357836_84f5e53b.png"))
    msw, _ = ink_mask2(sw, tol=14)
    mb = load_rgb(SRC("07_武器/weapons-pixel-magic-bow_1796946377072_1475a89b.png"))
    mbm, _ = ink_mask2(mb, tol=14)
    wbox = kit_weapon_bbox()
    weapons = {
        "war_sword_t1": (sw, msw, SWORDS[0]), "war_sword_t2": (sw, msw, SWORDS[3]),
        "war_sword_t3": (sw, msw, SWORDS[9]), "war_sword_t4": (sw, msw, SWORDS[11]),
        "mage_staff_t1": (mb, mbm, STAVES[0]), "mage_staff_t2": (mb, mbm, STAVES[2]),
        "mage_staff_t3": (mb, mbm, STAVES[3]), "mage_staff_t4": (mb, mbm, STAVES[5]),
        "arch_bow_t1": (mb, mbm, BOWS[0]), "arch_bow_t2": (mb, mbm, BOWS[1]),
        "arch_bow_t3": (mb, mbm, BOWS[2]), "arch_bow_t4": (mb, mbm, BOWS[5]),
    }
    cls_of = {"war": 1, "mage": 2, "arch": 3}
    for key, (im, m, box) in weapons.items():
        crop = crop_trim(im, m, im.size[0], box)
        fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_{key}.png"))
        made[key] = crop
        # 手持叠层：弓横放、剑/杖斜垂——统一按墨框塞进 kit weapon 位置
        ov = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
        place_on(ov, crop, wbox)
        ov.save(os.path.join(OUT_PD, f"wpn_{key}.png"))

    # ---- 2) 甲件图标（20） ----
    ar = load_rgb(SRC("08_防具/armor-hires-sets_1796946409058_2b93b066.png"))
    arm, _ = ink_mask2(ar, tol=18)
    slots = {2: "helm", 3: "armor", 5: "gloves", 4: "pants", 6: "boots"}
    for setn, (x0, x1) in ARMOR_SETS.items():
        for slot, band in ARMOR_BANDS.items():
            key = f"{slots[slot]}_t{setn}"
            if len(band) == 3 and band[2] == "left":
                bx = (x0, band[0], x0 + int((x1 - x0) * 0.30), band[1])
            else:
                bx = (x0, band[0], x1, band[1])
            crop = crop_trim(ar, arm, ar.size[0], bx)
            fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_{key}.png"))
            made[key] = crop

    # ---- 3) 翅膀：图标 + 背层（按色相定代，不靠 x 序赌对位） ----
    wg = load_rgb(SRC("10_翅膀/wings-hires-25d_1796946501983_f1155471.png"))
    wgm, _ = ink_mask2(wg, tol=14)
    wboxb = kit_wings_bbox()
    wing_hue = {"bronze": "falcon", "orange": "falcon", "white": "frost", "blue": "frost",
                "cyan": "frost", "gold": "balance"}
    for box in WINGS:
        crop = crop_trim(wg, wgm, wg.size[0], box)
        gen = wing_hue.get(hue_class(crop), "falcon")
        fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_wing_{gen}.png"))
        made[f"wing_{gen}"] = crop
        ov = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
        place_on(ov, crop, wboxb)
        ov.save(os.path.join(OUT_PD, f"wing_{gen}.png"))

    # ---- 4) 药水/药剂（9）：母版自动切组件 + 色相定键 ----
    po = load_rgb(SRC("09_消耗品与材料/consumables-pixel_1796946443157_2dedc035.png"))
    pom, PW, PH, _ = ink_mask(po, tol=14)
    _MASK_DIM["W"], _MASK_DIM["H"] = PW, PH
    comps = comps_sorted(pom, PW, PH, minarea=2500)
    up = sorted([c for c in comps if c[1] < PH // 2], key=lambda c: c[0])
    down = sorted([c for c in comps if c[1] >= PH // 2], key=lambda c: c[0])
    print("pots up:", [(c[0], c[1], c[2], c[3]) for c in up])
    print("pots down:", [(c[0], c[1], c[2], c[3]) for c in down])
    pot_hue = {("orange", 1): "potion_hp_m", ("bronze", 1): "potion_hp_m",
               ("gold", 1): "potion_hp_l", ("yellow", 1): "potion_hp_l",
               ("orange", 2): "potion_hp_l", ("bronze", 2): "potion_hp_l",
               ("red", 1): "potion_hp_s", ("red", 2): "elixir_atk", ("pink", 1): "elixir_atk",
               ("blue", 1): "potion_mp_s", ("cyan", 1): "potion_mp_s",
               ("green", 1): "potion_mp_m", ("purple", 1): "elixir_atk",
               ("white", 1): "potion_mp_s", ("dark", 1): "potion_mp_s"}
    bottles = {}
    seen_hue = {}
    for c in up:
        crop = crop_trim(po, pom, PW, c)
        hc = hue_class(crop)
        seen_hue[hc] = seen_hue.get(hc, 0) + 1
        k = pot_hue.get((hc, seen_hue[hc]))
        if k and k not in bottles:
            bottles[k] = crop
    for k in ["potion_hp_s", "potion_hp_m", "potion_hp_l", "potion_mp_s", "potion_mp_m", "elixir_atk"]:
        if k not in bottles:
            print("!! 色相没配到瓶:", k, [hue_class(crop_trim(po, pom, PW, c)) for c in up])
            continue
        fit_icon(bottles[k]).save(os.path.join(OUT_GEAR, f"gi_{k}.png"))
        made[k] = bottles[k]
    # 改色系三件：mp_l 青辉、def 墨绿、spd 金橙
    cyan = tint(made["potion_mp_s"], (0.5, 1.25, 1.5))
    fit_icon(cyan).save(os.path.join(OUT_GEAR, "gi_potion_mp_l.png"))
    made["potion_mp_l"] = cyan
    dfc = tint(made["potion_mp_m"], (0.7, 1.1, 0.8))
    fit_icon(dfc).save(os.path.join(OUT_GEAR, "gi_elixir_def.png"))
    made["elixir_def"] = dfc
    spc = tint(made["potion_hp_m"], (1.2, 0.95, 0.5))
    fit_icon(spc).save(os.path.join(OUT_GEAR, "gi_elixir_spd.png"))
    made["elixir_spd"] = spc

    # ---- 5) 杂项/宝石/羽毛（12） ----
    book_crop = crop_trim(po, pom, PW, down[0])
    fit_icon(book_crop).save(os.path.join(OUT_GEAR, "gi_book_base.png"))
    scroll_crop = card_crop = None
    for c in down[1:]:
        crop = crop_trim(po, pom, PW, c)
        hc = hue_class(crop)
        if card_crop is None and hc == "purple":
            card_crop = crop
        elif scroll_crop is None and hc in ("orange", "gold", "white", "yellow", "bronze"):
            scroll_crop = crop
    if scroll_crop is None:
        scroll_crop = crop_trim(po, pom, PW, down[1])
    if card_crop is None:
        card_crop = crop_trim(po, pom, PW, down[-1])
    fit_icon(scroll_crop).save(os.path.join(OUT_GEAR, "gi_scroll_recall.png"))
    made["scroll_recall"] = scroll_crop
    fit_icon(card_crop).save(os.path.join(OUT_GEAR, "gi_chaos_page.png"))
    made["chaos_page"] = card_crop
    gm = load_rgb(SRC("09_消耗品与材料/gems-materials-hires_1796946468910_a3618f13.png"))
    gmm, GW, GH, _ = ink_mask(gm, tol=12)
    _MASK_DIM["W"], _MASK_DIM["H"] = GW, GH
    gcomps = comps_sorted(gmm, GW, GH, minarea=2500)
    print("gems:", [(c[0], c[1], c[2], c[3]) for c in gcomps])
    gem_hue = {"blue": "gem_bless", "cyan": "gem_bless", "green": "gem_soul",
               "red": "gem_life", "purple": "gem_harmony"}
    fea_hue = {"orange": "falcon_feather", "bronze": "falcon_feather", "white": "frost_feather",
               "gold": "balance_feather", "yellow": "balance_feather"}
    for c in gcomps:
        crop = crop_trim(gm, gmm, GW, c)
        hc = hue_class(crop)
        if c[1] < GH // 2:
            k = gem_hue.get(hc)
            if k and k not in made:
                fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_{k}.png"))
                made[k] = crop
    # 羽毛：下排去黑书（最暗大件）后按 x 序 = 橙→白→金（母版实测布局）
    low = sorted([c for c in gcomps if c[1] >= GH // 2], key=lambda c: c[0])
    low = [c for c in low if hue_class(crop_trim(gm, gmm, GW, c)) != "dark"]
    for key, c in zip(["falcon_feather", "frost_feather", "balance_feather"], low[:3]):
        crop = crop_trim(gm, gmm, GW, c)
        fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_{key}.png"))
        made[key] = crop
    # 兽牙：程序化弯獠牙（母版无对位件）
    fang = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    from PIL import ImageDraw
    d = ImageDraw.Draw(fang)
    d.polygon([(22, 8), (30, 8), (40, 46), (34, 52), (26, 44)], fill=(232, 226, 208, 255))
    d.polygon([(24, 10), (29, 10), (36, 40)], fill=(255, 252, 240, 255))
    d.line([(22, 8), (30, 8)], fill=(120, 100, 80, 255), width=3)
    fang.save(os.path.join(OUT_GEAR, "gi_quest_fang.png"))
    made["quest_fang"] = fang

    # ---- 6) 技能书 12：摊开书母版 × 职业色系 ----
    book_cols = {
        "war": [(1.25, 0.55, 0.45), (1.35, 0.7, 0.4), (1.45, 0.5, 0.55)],
        "mage": [(0.7, 0.5, 1.35), (0.6, 0.6, 1.5), (0.85, 0.5, 1.4)],
        "arch": [(0.6, 1.2, 0.6), (0.75, 1.25, 0.5), (0.55, 1.1, 0.8)],
    }
    for cls in book_cols:
        for t in range(2, 5):
            key = f"book_{cls}_{t}"
            crop = tint(book_crop, book_cols[cls][t - 2])
            fit_icon(crop).save(os.path.join(OUT_GEAR, f"gi_{key}.png"))
            made[key] = crop

    # ---- 7) 效果图：图标总览 + 穿身合成 ----
    keys = sorted(made.keys())
    cols = 10
    rows = (len(keys) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * (ICON + 6) + 6, rows * (ICON + 6) + 6), (24, 20, 16, 255))
    for i, k in enumerate(keys):
        x = 6 + (i % cols) * (ICON + 6)
        y = 6 + (i // cols) * (ICON + 6)
        ic = fit_icon(made[k])
        sheet.alpha_composite(ic, (x, y))
    sheet.save(os.path.join(OUT_IMG, "c11_icons.png"))

    # 穿身合成：6 套 kit（body+armor+helm）× 职业武器 4 档 + 翼 3 代
    kits = [("warrior", 1), ("mage", 2), ("archer", 3)]
    tiles = []
    for cname, cid in kits:
        for tier in [1, 2, 3, 4]:
            for kit in ["t1", "t3"]:
                base_dir = os.path.join(OUT_PD, f"{cname}_{kit}")
                body = os.path.join(base_dir, "body.png")
                if not os.path.exists(body):
                    continue
                canvas = Image.open(body).convert("RGBA")
                for lay in ["armor", "helm"]:
                    p = os.path.join(base_dir, lay + ".png")
                    if os.path.exists(p):
                        canvas.alpha_composite(Image.open(p).convert("RGBA"))
                wkey = {"warrior": f"war_sword_t{tier}", "mage": f"mage_staff_t{tier}", "archer": f"arch_bow_t{tier}"}[cname]
                wp = os.path.join(OUT_PD, f"wpn_{wkey}.png")
                if os.path.exists(wp):
                    canvas.alpha_composite(Image.open(wp).convert("RGBA"))
                tiles.append((f"{cname}-{kit}+{wkey}", canvas))
                break  # 每 tier 一张：优先 t1 体
    for gen in ["falcon", "frost", "balance"]:
        canvas = Image.open(os.path.join(OUT_PD, "warrior_t3", "body.png")).convert("RGBA")
        for lay in ["armor", "helm", "weapon"]:
            p = os.path.join(OUT_PD, "warrior_t3", lay + ".png")
            if os.path.exists(p):
                canvas.alpha_composite(Image.open(p).convert("RGBA"))
        # 翼在体后：back 先铺翼，再叠 body/armor/helm/weapon
        back = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
        back.alpha_composite(Image.open(os.path.join(OUT_PD, f"wing_{gen}.png")).convert("RGBA"))
        comp = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
        comp.alpha_composite(back)
        for lay in ["body", "armor", "helm", "weapon"]:
            p = os.path.join(OUT_PD, "warrior_t3", lay + ".png")
            if os.path.exists(p):
                comp.alpha_composite(Image.open(p).convert("RGBA"))
        tiles.append((f"wing_{gen}", comp))
    S = 2
    sheet2 = Image.new("RGBA", (len(tiles) * 96 * S + 8, 128 * S + 8), (24, 20, 16, 255))
    for i, (nm, im2) in enumerate(tiles):
        sheet2.alpha_composite(im2.resize((96 * S, 128 * S), Image.LANCZOS), (8 + i * 96 * S, 8))
    sheet2.save(os.path.join(OUT_IMG, "c11_worn.png"))
    print(f"mkgear: {len(made)} 物品图标 + {len(weapons)} 武器叠层 + 3 翼层；tiles={len(tiles)}")


def comps_sorted(mask, W, H, minarea=2000):
    """8 邻域连通域，返回 (minx,miny,maxx,maxy,area) 按 (行, x) 排序。"""
    seen = bytearray(W * H)
    out = []
    q = deque()
    for y in range(H):
        for x in range(W):
            i = y * W + x
            if not mask[i] or seen[i]:
                continue
            seen[i] = 1
            q.clear()
            q.append((x, y))
            mnx = mxx = x
            mny = mxy = y
            n = 0
            while q:
                cx, cy = q.popleft()
                n += 1
                mnx = min(mnx, cx)
                mxx = max(mxx, cx)
                mny = min(mny, cy)
                mxy = max(mxy, cy)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx2, ny2 = cx + dx, cy + dy
                        if 0 <= nx2 < W and 0 <= ny2 < H:
                            j = ny2 * W + nx2
                            if mask[j] and not seen[j]:
                                seen[j] = 1
                                q.append((nx2, ny2))
            if n >= minarea:
                out.append((mnx, mny, mxx, mxy, n))
    out.sort(key=lambda c: (c[1] // 120, c[0]))
    return out


if __name__ == "__main__":
    sys.exit(main())
