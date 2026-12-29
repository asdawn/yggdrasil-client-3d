#!/usr/bin/env python3
# tools/godot/mkmobs.py — P6 C1-4b：把怪物 sheet 切成 52 张**专属**贴图（C2-1 起）
# 用法：python tools/godot/mkmobs.py [--only=<slug,..>] [--dry]
#
# 为什么切图而不是直接拿 sheet：
#   素材库 README 写死了"AI 图不能直接进引擎"——sheet 上有多只怪、有水印、有
#   非严格网格，引擎要的是"一只怪一张带 alpha 的图，脚底贴画布下沿"。
#   而 tools/godot/spriteslice.py 的 --cols/--walk 都按等宽栅格切，这套 sheet
#   根本不是等宽栅格（角色一大一小、间距随机），按栅格切必然把两只切成一半。
#   所以这里走**背景抠除 + 连通块分段**。
#
# 分段为什么不能只看"色差 > 阈值"的连通块（第一版就栽在这）：
#   每张 sheet 脚下都有一圈柔和的**投影**，它离背景色其实很远（实测 s4 投影像素
#   [103,107,116] vs 背景 [175,174,173]，欧氏距离 ~110），于是一只怪的投影会连到
#   隔壁那只的投影，整排怪物被"地面上的灰"串成一坨；再按 bbox 的 x 间距合并，
#   就直接退化成"一整张 sheet 一个 cell"。
#   解法分两层：
#   ① 分段：阈值不写死，对每张 sheet 扫候选值，取"连通块数 == 表里该 sheet 的只数
#      且相邻段不互相吞"的第一个，日志把选中的阈值打出来；扫不出来就报错，让人补
#      MANUAL 矩形（b/s4/s7 三张就是补的：蜘蛛腿搭在傀儡手臂上、龙翼横穿三只怪，
#      任何单一阈值都切不干净）。宁可让日志红，也不要出一张"半只蜘蛛 + 半只甲虫"
#      的图混进包里。
#   ② alpha：低阈值软蒙版 + 从强色块生长（把抗锯齿软边、半透明冰晶/雾翼捞回来）。
#      试过"只用强色块当 alpha"，结果冰晶女王的白裙（d≈75）被洗成一堆蓝色碎片，
#      证据留 test/img/_c14b_exp.png——所以浅色怪只能靠几何削投影，不能靠颜色阈值。
#   ③ 削投影：引擎自己会给每个实体画椭圆阴影（entity_view.gd 影子那段），AI 图里
#       baked 的接地投影必须去掉，否则是"两层阴影 + 矩形硬边"。投影和石头脚分不开
#      （都是中性灰），能分开的是形状：投影是**脚下那条又宽又扁的带**。判据
#      chroma<=22 且 d<150 且该行墨量占带宽 >=40%，从最宽行上下各扩到墨量 <25% 为止。
#      削完必须用**削后的墨范围**重算裁剪框——脚底贴画布下沿是硬不变量，否则投影削掉
#      留一条透明带，怪会悬空半格。
#
# 尺寸口径（这条是跨端契约，别单独改）：
#   输出高度 = round(BASE_H × scale) × HD，BASE_H=46 与 entity_view.gd 里
#   `_draw_sprite(mtex, 46.0 * sc, …)` 的 46 是同一个数，scale 与 `MOB_SCALE`
#   是同一张表（本文件是唯一真值，entity_view.gd 的那份由它抄写）。
#   HD=2（C10 多端分层批）：贴图按 2 倍烘焙，绘制高仍按 46×scale 的世界口径——
#   引擎吃的是"世界比例"这份跨端常量，像素密度只是 PC 表现层的事
#   （_sp_tex/_pd_tex 逐贴图覆写 linear 采样 → PC"普通 2D"质感；项目默认仍是
#   nearest，UI/字体不走样）。ESP32 像素端吃自己的 BMP 管线，不消费这些 PNG。
#   而 Go 侧 TestC14b 拿 GDScript 里的 scale 表反推像素高（×HD 同口径）去核对 PNG
#   真实高度——"美术改了体量、代码没改 scale"这种只能靠肉眼发现的错，变成编译期就红。
#   改任何一只的 scale：先改 entity_view.gd，再重跑本脚本，闸门会替你记住。
# 依赖：numpy / Pillow / scipy（ndimage.label、distance_transform_edt）。
import sys
import glob
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from reporoot import repo_root
ROOT = repo_root()
BASE_H = 46  # 与 entity_view.gd 的 46.0 同值
HD = 2       # C10：烘焙倍率（PNG 高 = round(BASE_H×scale)×HD；绘制世界高不变）
SOFT_DIST = 34  # alpha 阈值：低于它算背景
SEG_THRS = (34, 46, 60, 74, 88, 102, 116, 132)  # 分段阈值候选，按 sheet 自动挑
MIN_AREA = 800  # 小于此面积（px）的连通块当噪点/水印残迹丢掉
GROW = 3  # 强蒙版向外长几像素去接软边（再与 SOFT_DIST 蒙版取交）
HOLE_MAX = 700  # 补洞上限：比它大的空洞（肋骨缝、腿间）保持透明

SHEETS = {
    # 素材库里的原 sheet（文件名带生成时间戳，用前缀匹配，避免每次重新生成就改表）。
    # 注意：ImageGen 的新图默认落在仓库根的 vibe_images/，入库前必须挪进 素材/02_怪物/，
    # 否则别人 clone 下来跑本脚本就是"找不到 sheet"（vibe_images/ 不入库）。
    "a": "materials/02_怪物/monsters-pixel-sheet-a",
    "b": "materials/02_怪物/monsters-pixel-sheet-b",
    "s1": "materials/02_怪物/mobs-s1-grassland",
    "s2": "materials/02_怪物/mobs-s2-cave",
    "s3": "materials/02_怪物/mobs-s3-undead-frost",
    "s4": "materials/02_怪物/mobs-s4-frost",
    "s5": "materials/02_怪物/mobs-s5-elfwood-sprite",
    "s6": "materials/02_怪物/mobs-s6-colossi",
    "s7": "materials/02_怪物/mobs-s7-tower-sands",
    "s8": "materials/02_怪物/mobs-s8-wasteland",
    "s9": "materials/02_怪物/mobs-s9-tower-sentry",
    "s10": "materials/02_怪物/mobs-s10-sands-deep",
    "s11": "materials/02_怪物/mobs-s11-wasteland-ember",
}

# slug → (sheet, 段序号, scale)。段序号是"从左到右第几只"，与生成时的排版顺序一致。
# 中文名取自 dataspec/monsters.toml 的 name，别凭印象写花名。
# scale 必须与 godot/world/entity_view.gd::MOB_SCALE 逐条相等（Go 闸门核对）。
MOBS = [
    # ---- 翠风草原 grassland ----
    ("tuftkit", "s1", 0, 0.72),              # 草跃兔：新手第一口，就该比人小一圈
    ("dunescarab", "s1", 1, 0.68),           # 沙背甲虫
    ("azurebristle", "s1", 2, 0.95),         # 青鬃獾
    ("greyplumed", "s1", 3, 1.05),           # 灰羽雕
    ("rockhorn_chieftain", "s1", 4, 1.45),   # 岩角牛·头领（精英）
    ("rockhorn", "a", 0, 1.25),              # 岩角牛
    ("windlizard", "a", 1, 1.00),            # 风原蜥
    ("galehound", "a", 2, 1.00),             # 裂风犬
    ("bonesoldier", "a", 3, 1.10),           # 骨兵
    ("duskcaster", "a", 4, 1.15),            # 暮施者
    # ---- 幽暗洞穴 cave ----
    ("webweaver", "s2", 0, 1.10),            # 穴织者
    ("stonebeetle", "s2", 1, 0.80),          # 石背怪
    ("gnawling", "s2", 2, 0.62),             # 蚀骨幼虫
    ("gloomstabber", "s2", 3, 1.00),         # 幽影刺客
    ("cyclopsbrute", "s2", 4, 1.50),         # 独眼壮汉
    ("bonearcher", "s3", 0, 1.05),           # 骨弓手
    ("wailingshade", "s3", 1, 1.20),         # 哭嚎影
    ("cyclopsoverseer", "s3", 2, 1.30),      # 独眼督军（精英）
    ("rockarmguard", "b", 1, 1.30),          # 岩臂守卫
    ("spiderqueen", "b", 0, 1.70),           # 穴蛛女王（区域 Boss）
    # ---- 霜语谷地 frostvalley ----
    ("frostcrawler", "s3", 4, 0.90),         # 霜壳爬兽
    ("frostwolf", "s3", 3, 1.10),            # 霜狼
    ("rimeterror", "s4", 0, 1.20),           # 霜骇妖姬
    ("frostherald", "s4", 1, 1.30),          # 寒晶巫祝
    ("rimehowler", "s4", 2, 1.30),           # 霜脊狼·头领（精英）
    ("cryopriest", "s4", 3, 1.20),           # 冰晶祭司
    ("icequeen", "s4", 4, 1.70),             # 冰晶女王（区域 Boss）
    ("frostgolem", "b", 2, 1.35),            # 霜傀儡
    ("hoarcolossus", "s6", 0, 1.90),         # 衡霜巨像（世界 Boss）
    # ---- 仙踪林 elfwood ----
    ("leafsprite", "s5", 0, 0.75),           # 叶影精
    ("thornsprite", "s5", 1, 0.80),          # 棘精
    ("venomspore", "s5", 2, 0.85),           # 毒孢妖
    ("sporecaller", "s5", 3, 1.00),          # 孢语者
    ("bramblefiend", "s5", 4, 1.30),         # 刺藤魔
    ("thornelder", "s6", 2, 1.35),           # 棘老（精英）
    ("thornmatriarch", "s6", 3, 1.30),       # 棘母（精英）
    ("mosscolossus", "s6", 1, 1.35),         # 苔岩巨像
    ("eldertreant", "b", 3, 1.65),           # 古树人
    # ---- 未开图：高塔 / 沉沙海窟 / 荒原 ----
    ("towergolem", "s6", 4, 1.40),           # 塔卫魔像
    ("runearchon", "s7", 0, 1.30),           # 铭文祭司
    ("floorlord", "b", 4, 1.50),             # 守层统领
    ("vortexdrifter", "s7", 1, 1.10),        # 涡渊游魔
    ("vortexmanta", "s7", 2, 1.70),          # 涡渊海魔（区域 Boss）
    ("deepwatcher", "s7", 3, 1.25),          # 渊视者
    ("ashenreaver", "s7", 4, 1.25),          # 枯焰劫掠者
    ("ashenwarlord", "s8", 0, 1.30),         # 枯焰督军（精英）
    ("chaoslord", "s8", 1, 1.80),            # 区域混沌领主（最终世界 Boss）
    # ---- C2-1 三图补员（阶梯/密度补的 5 只，见 monsters.toml 注） ----
    ("runesentry", "s9", 0, 1.30),           # 符文哨卫（tower Lv93）
    ("brineshade", "s10", 0, 1.15),          # 咸潮魅影（sands Lv114）
    ("drownedmaw", "s10", 1, 1.35),          # 溺渊巨口（sands Lv132）
    ("ashenworm", "s11", 0, 1.15),           # 灰烬钻虫（wasteland Lv145）
    ("emberfiend", "s11", 1, 1.25),          # 余燼魔（wasteland Lv158）
]

# 手工矩形兜底：sheet 上真有"翅膀压过隔壁列区间"的情况，自动分段解不开。
# 这时给显式 bbox（x0,y0,x1,y1，源图像素）而不是让自动分段出一个混体的图。
# 手工矩形兜底：sheet 上真有"翅膀压过隔壁列区间"的情况，自动分段解不开。
# 这时给显式 bbox（x0,y0,x1,y1，源图像素）而不是让自动分段出一个混体的图。
# 一格可以是**单个 4 元组**，也可以是**多个 4 元组的列表**（取并集，用于 L 形：
# 比如冰晶女王抬起的左手落在祭司的列区间里，只能主块 + 手块两块拼）。
# 判据：跑一遍看日志里 "候选阈值都切不出 N 段" 的 sheet，对着
# test/img/_grid_<sh>.png（叠了 100px 网格的 sheet）人眼量这几行。
MANUAL = {
    # sheet: [每格的矩形（或矩形列表）, …] 顺序与 MOBS 里该 sheet 的 cell 一致
    "b": [
        (5, 452, 402, 850),       # spiderqueen 穴蛛女王（右腿压到岩臂守卫左臂，402 是分界）
        (403, 392, 692, 838),     # rockarmguard 岩臂守卫（剑身斜到 700，692 才分得开）
        (700, 228, 1052, 838),    # frostgolem 霜傀儡（剑尖垂到 830；693 会带上岩臂守卫的右臂）
        (1053, 252, 1372, 852),   # eldertreant 古树人（根须铺到 1360）
        (1373, 132, 1775, 858),   # floorlord 守层统领（角尖 140 起，盾右缘 1765）
    ],
    "s4": [
        (18, 272, 240, 882),      # rimeterror 霜骇妖姬
        (246, 220, 582, 884),     # frostherald 寒晶巫祝（法杖左缘 250）
        (583, 146, 1166, 896),    # rimehowler 霜脊狼·头领（鬃毛右尖到 1160）
        [(1167, 198, 1360, 560), (1167, 560, 1425, 898)],  # cryopriest 冰晶祭司（上半切到 1360，避开女王抬起的左手）
        [(1426, 32, 1791, 906), (1362, 188, 1426, 344)],  # icequeen 冰晶女王（左手抬在祭司列区间）
    ],
    "s7": [
        (36, 100, 350, 872),      # runearchon 铭文祭司（含头顶铭文环，不含脚下投影）
        [(340, 490, 546, 842), (547, 545, 700, 842)],   # vortexdrifter 涡渊游魔（海魔左翼的翼尖落在 547-700×490-545，宁剪尾须不吞翼）
        [(540, 88, 1035, 560), (1036, 88, 1222, 428), (790, 560, 995, 912)],  # vortexmanta 涡渊海魔（双翼压过游魔与渊视者列区间；下块止于 995 不吞渊视者左爪）
        [(1035, 470, 1356, 882), (1090, 415, 1356, 470)],  # deepwatcher 渊视者（左上让开海魔右翼尖）
        (1360, 372, 1791, 882),   # ashenreaver 枯焰劫掠者（左镰 1375 起，右爪到画布边）
    ],
}


def find_sheet(prefix: str) -> Path:
    hits = sorted(glob.glob(str(ROOT / (prefix + "*.png"))))
    if not hits:
        sys.exit(f"找不到 sheet：{prefix}*.png")
    return Path(hits[-1])  # 同名多版时取最后一次生成


def load_dist(path: Path):
    """返回 (rgb uint8 数组, 与背景色的欧氏距离图, bg)。背景色从四角采样，不写死。"""
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    h, w, _ = a.shape
    cs = 28
    corners = np.concatenate([
        a[0:cs, 0:cs].reshape(-1, 3), a[0:cs, -cs:].reshape(-1, 3),
        a[-cs:, 0:cs].reshape(-1, 3), a[-cs:, -cs:].reshape(-1, 3)])
    bg = np.median(corners, axis=0)
    d = np.sqrt(((a - bg) ** 2).sum(axis=2))
    # 右下角水印（"AI生成"）：整块清掉，比按颜色猜稳。
    d[max(0, h - 150):, max(0, w - 320):] = 0.0
    return a.astype(np.uint8), d, bg


def cells_from_mask(m):
    """连通块 → [(x0,x1,y0,y1,area), …] 从左到右；只认面积 >= MIN_AREA 的块。"""
    lab, n = ndimage.label(m, structure=np.ones((3, 3)))
    out = []
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if len(ys) < MIN_AREA:
            continue
        out.append((int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max()), len(ys)))
    out.sort()
    return out


def pick_threshold(d, want):
    """挑一个分段阈值：连通块数正好等于该 sheet 的只数，且块与块在 x 上基本不互相吞。"""
    for t in SEG_THRS:
        cells = cells_from_mask(d > t)
        if len(cells) != want:
            continue
        # 相邻段若大面积重叠（说明一只被劈成两半 / 两只没分开），换下一个阈值
        bad = any(cells[i + 1][0] < cells[i][0] + (cells[i][1] - cells[i][0]) * 0.5
                  for i in range(len(cells) - 1))
        if not bad:
            return t, cells
    return None, None


def trim_ground(m, rgb, d):
    """从下往上削掉"贴地投影"。
    为什么不能靠颜色一刀切：投影（实测 b 的 [136,134,134]、d≈103）和石怪的**石块**
    （[150,148,140]、d≈86）色距几乎同值；但石怪的**脚**是暗面（[47,43,31] d=267、
    [75,69,61] d=219），投影是中间调（d<150）+ 近中性灰（chroma≤22）。所以
    "投影样像素"= chroma≤22 且 d<150，脚不会被误伤。
    形状判据：投影是"横着铺满大半格宽"的扁带，脚是窄柱。做法是在最下沿 30% 里找
    投影样像素最多的一行，从它向上下两头扩，直到某行的投影样宽度掉到 25% 以下
    （椭圆边缘收窄、或已经进到脚掌区）就停手。
    引擎在 entity_view.gd 里本来就给每个实体画椭圆影子，贴图里再带一圈灰只会打架。
    """
    ys = np.where(m.any(axis=1))[0]
    xs = np.where(m.any(axis=0))[0]
    if ys.size == 0 or xs.size == 0:
        return m
    span = max(1, int(xs[-1]) - int(xs[0]) + 1)
    chroma = rgb.astype(np.int16).max(axis=2) - rgb.astype(np.int16).min(axis=2)
    shadowish = (chroma <= 22) & (d < 150)
    top, bot = int(ys[0]), int(ys[-1])
    band = [y for y in range(int(bot - (bot - top) * 0.3), bot + 1)]
    cnt = {y: int((m[y] & shadowish[y]).sum()) for y in band}
    peak = max(cnt, key=cnt.get) if cnt else None
    if peak is None or cnt[peak] < span * 0.4:
        return m  # 这格没有"宽扁投影"，别乱动
    lim = span * 0.25
    for y in range(peak, top - 1, -1):
        if cnt_row(m, shadowish, y) < lim:
            break
        m[y] &= ~shadowish[y]
    for y in range(peak, bot + 1):
        if cnt_row(m, shadowish, y) < lim:
            break
        m[y] &= ~shadowish[y]
    return m


def cnt_row(m, shadowish, y):
    return int((m[y] & shadowish[y]).sum())


def alpha_for(d, seg_thr, box, rects, rgb=None):
    """该 cell 的 alpha。
    自动段（rects=None）：以"强阈值连通块"为种子，长几像素去接软边，再与低阈值蒙版
            取交——这样脚下那圈投影不会被算进贴图（投影与背景色差可达 ~110，是并段元凶）。
    手工段（给 rects）：直接取"低阈值 ∧ 矩形并集"，再丢掉碎块。相邻怪伸进来的那一小截
            只能靠把矩形量准来避免；两只在画面上**真的叠在一起**时（翅膀压过隔壁），
            单矩形切不干净，就多给几个矩形做并集（L 形）。
    最后补小洞，但保留肋骨缝、腿间这类大空洞。
    """
    x0, x1, y0, y1 = box
    soft = d > SOFT_DIST
    if rects is not None:
        keep = np.zeros_like(soft)
        for (a, b, c, e) in rects:
            keep[b:e + 1, a:c + 1] = True
        keep &= soft
        lab, n = ndimage.label(keep, structure=np.ones((3, 3)))
        if n > 1:
            sizes = ndimage.sum(keep, lab, range(1, n + 1))
            drop = [i + 1 for i in range(n) if sizes[i] < MIN_AREA // 3]
            if drop:
                keep[np.isin(lab, drop)] = False
    else:
        strong = d > seg_thr
        lab, n = ndimage.label(strong, structure=np.ones((3, 3)))
        keep = np.zeros_like(soft)
        for i in range(1, n + 1):
            ys, xs = np.where(lab == i)
            if len(ys) < MIN_AREA:
                continue
            cx, cy = xs.mean(), ys.mean()
            if x0 <= cx <= x1 and y0 <= cy <= y1:
                keep |= (lab == i)
    if not keep.any():
        sys.exit(f"box {box} 里种子蒙版是空的，阈值 {seg_thr} 太高或矩形量偏了")
    grown = ndimage.binary_dilation(keep, np.ones((3, 3)), iterations=GROW) & soft
    grown |= keep
    if rgb is not None:
        grown = trim_ground(grown, rgb, d)  # 先削投影，再补洞，否则灰带会把腿间填成一块
    filled = ndimage.binary_fill_holes(grown)
    # 大空洞（肋骨缝、腿间、张开的嘴）保持透明，只填"与背景同色的小亮块"
    holes, hn = ndimage.label(filled & ~grown, structure=np.ones((3, 3)))
    if hn:
        sizes = ndimage.sum(filled & ~grown, holes, range(1, hn + 1))
        big = [i + 1 for i in range(hn) if sizes[i] > HOLE_MAX]
        if big:
            filled[np.isin(holes, big)] = False
    filled = ndimage.binary_closing(filled, np.ones((2, 2)))
    return filled, (x0, x1, y0, y1)


def bake(rgb, d, seg_thr, box, scale, slug, rects=None):
    """按 bbox 抠图 → 反污染 → 缩到 round(BASE_H*scale) 高，脚底贴画布下沿。"""
    m, _ = alpha_for(d, seg_thr, box, rects, rgb)
    if m.sum() < 60:
        sys.exit(f"{slug}：抠完只剩 {int(m.sum())} px，阈值或 bbox 有问题")
    # 以"削完之后的实际有墨范围"定 crop：脚底必须贴画布下沿（引擎按底边落地画），
    # 用矩形原始下沿会把削掉的投影留成一条透明带，怪就"悬空"了。
    ys = np.where(m.any(axis=1))[0]
    xs = np.where(m.any(axis=0))[0]
    y0, y1 = int(ys[0]), int(ys[-1])
    x0, x1 = int(xs[0]), int(xs[-1])
    sub_rgb = rgb[y0:y1 + 1, x0:x1 + 1].copy()
    sub_m = m[y0:y1 + 1, x0:x1 + 1]
    # 把"背景侧"像素的 RGB 拉成最近的实体色，否则缩放时灰底会渗进轮廓形成一圈亮边
    idx = ndimage.distance_transform_edt(~sub_m, return_distances=False, return_indices=True)
    sub_rgb[~sub_m] = sub_rgb[tuple(idx)][~sub_m]
    # +0.5 取整：和 Go 闸门 math.Round 同为 round-half-up。Python 内置 round 是
    # 银行家舍入（34.5→34），leafsprite 这种半整数档会把闸门卡红。
    h_t = max(8, int(BASE_H * scale + 0.5)) * HD
    w_t = max(1, int(round(sub_m.shape[1] * h_t / sub_m.shape[0])))
    im = Image.fromarray(sub_rgb, "RGB").resize((w_t, h_t), Image.LANCZOS)
    am = Image.fromarray((sub_m * 255).astype(np.uint8)).resize((w_t, h_t), Image.LANCZOS)
    out = im.convert("RGBA")
    out.putalpha(am)
    return out, (x1 - x0 + 1, y1 - y0 + 1)


def main():
    argv = sys.argv[1:]
    dry = "--dry" in argv
    only = None
    for x in argv:
        if x.startswith("--only="):
            only = set(x[7:].split(","))
    out_dir = ROOT / "src" / "godot" / "assets" / "sprites"
    rows, contact = [], []
    per_sheet = {}
    for slug, sh, cell, scale in MOBS:
        per_sheet.setdefault(sh, []).append((slug, cell, scale))
    cache = {}
    for sh, items in per_sheet.items():
        items = sorted(items, key=lambda t: t[1])
        path = find_sheet(SHEETS[sh])
        if path not in cache:
            cache[path] = load_dist(path)
        rgb, d, bg = cache[path]
        plan = []  # [(slug, scale, (x0,x1,y0,y1), rects|None), …]
        if sh in MANUAL:
            boxes = MANUAL[sh]
            if len(boxes) != len(items):
                sys.exit(f"{sh}：手工矩形 {len(boxes)} 组，表里 {len(items)} 只，对不上")
            seg_thr, src = SOFT_DIST, "手工"
            for (slug, cell, scale), b in zip(items, boxes):
                rects = [b] if isinstance(b[0], int) else list(b)  # 一格可多矩形（L 形并集）
                box = (min(r[0] for r in rects), max(r[2] for r in rects),
                       min(r[1] for r in rects), max(r[3] for r in rects))
                plan.append((slug, scale, box, rects))
        else:
            seg_thr, cells = pick_threshold(d, len(items))
            src = "自动"
            if cells is None:
                sys.exit(f"{sh}（{path.name}）候选阈值 {SEG_THRS} 都切不出 {len(items)} 段\n"
                         f"→ 两只贴在了一起，给这张 sheet 补 MANUAL 矩形（对着 _grid_{sh}.png 量 bbox）")
            plan = [(slug, scale, box[:4], None)
                    for (slug, cell, scale), box in zip(items, cells)]
        for slug, scale, box, rects in plan:
            if only and slug not in only:
                continue
            im, sz = bake(rgb, d, seg_thr, box, scale, slug, rects)
            dst = out_dir / f"mon_{slug}.png"
            rows.append(f"{slug:20s} {src} t{seg_thr:<3d} 源{sz[0]}x{sz[1]} → {im.size[0]}x{im.size[1]}"
                        f"  scale={scale}")
            contact.append((slug, im))
            if not dry:
                im.save(dst)
    print("\n".join(rows))
    # 联络表：47 张一起看才能发现"某只是灰底没抠干净/某只被切成半只"
    cw, ch = 120, 110
    sheet = Image.new("RGBA", (cw * 8, ch * 6), (24, 26, 30, 255))
    from PIL import ImageDraw
    dr = ImageDraw.Draw(sheet)
    for i, (slug, im) in enumerate(contact):
        ox, oy = (i % 8) * cw, (i // 8) * ch
        s = min((cw - 14) / im.size[0], (ch - 22) / im.size[1])
        r = im.resize((max(1, int(im.size[0] * s)), max(1, int(im.size[1] * s))), Image.NEAREST)
        sheet.alpha_composite(r, (ox + (cw - r.size[0]) // 2, oy + ch - 22 - r.size[1]))
        dr.text((ox + 4, oy + ch - 16), slug, fill=(210, 210, 210, 255))
    if not dry:
        p = ROOT / "test" / "img" / "c14b_contact.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        sheet.convert("RGB").save(p)
    print(f"{'[dry] ' if dry else ''}共 {len(contact)} 张｜BASE_H={BASE_H}｜联络表 test/img/c14b_contact.png")


main()
