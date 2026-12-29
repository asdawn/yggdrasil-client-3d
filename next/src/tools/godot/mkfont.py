# tools/godot/mkfont.py — P6 C1-5：把中文字体**装进包里**，而不是指望玩家的机器有
#
# 为什么必须有这一步：客户端现在一个字库都没带（仓库里 .ttf/.otf/.fnt 全零），
# 屏幕上能出中文纯粹是 Godot 在 Windows 上回落到了系统字体。换台没装中文字体的机器
# （或精简版 Windows / Linux 主机导出的包），整套 HUD、背包、NPC 面板就是豆腐块——
# 这不是"不好看"，是"没法玩"。判据写在 TODO C1-5：**换台机器不缺字**。
#
# 做法：Noto Sans CJK SC（SIL OFL 1.1，可随包分发）取**子集**，不是整包 16MB 塞进客户端。
# 子集的字符集来源不是猜的，是**从仓库里现抠**：所有会显示给玩家的文本都活在
# .gd 的字符串与 .tscn 的文案里，物品/怪物/技能名则来自 dataspec/*.toml，
# 于是"仓库里出现过的码点"就是"可能需要显示的字"的下界。
#
# 于是这条链是自洽的：本脚本按集合 A 造字体，Go 侧 TestC15BundledFontCoversRepoStrings
# 独立按同一批文件算一遍集合 A' 并读字体 cmap 断言 A' ⊆ cmap。**改了文案没重跑本脚本，
# Go 测试就红**——缺字这件事从此在 CI 里挡，而不是等玩家截图发过来。
#
# 用法：
#   python tools/godot/mkfont.py                # 重新生成 godot/assets/fonts/reliquia_ui.otf
#   python tools/godot/mkfont.py --src=<otf>    # 换源字体（默认读 server/_scratch/fonts/*.otf）
#   python tools/godot/mkfont.py --stats        # 只报字符集大小，不写字库
# 依赖：fonttools（pip install fonttools brotli）。源字体见 godot/assets/fonts/README.md。
#
# 已知边界（写清楚，不留假承诺）：
#   - 子集只覆盖"仓库里出现过的字"。玩家**聊天输入**的任意汉字不在其中，靠 Godot 的
#     系统字体回落兜着；要连聊天都自带，得整包 16MB 或挂一张常用字表，留给上线后的观察期。
#   - 数字/拉丁/标点全量带上（0-9A-Za-z + ASCII 标点），免得"伤害飘字缺个逗号"这种低级事。
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from reporoot import repo_root
ROOT = repo_root()
OUT = ROOT / "src" / "godot" / "assets" / "fonts" / "reliquia_ui.otf"

# 会进到屏幕上的文本源。刻意**不**包含 test/、tools/、firmware/、*.md：
# 那些是给开发者看的，打进字库只是白占体积。
SCAN = {
    "src/godot": {".gd", ".tscn", ".cfg", ".tres"},
    "settings/dataspec": {".toml"},
    "src/scripts": {".lua"},
}
# 排除项：.godot 是引擎缓存；gen/ 里的 build_info.gd 等是转表产物，
# 但 items_data.gd / ui_data.gd 这些**转表产物里就有中文物品名**，所以 gen/ 要留。
SKIP_DIR = {".godot", ".import"}

ASCII = set(range(0x20, 0x7F))  # 全量可打印 ASCII


def collect() -> tuple[set[int], dict[str, int]]:
    cps, per = set(), {}
    for top, exts in SCAN.items():
        project = ROOT if top == "src/godot" else ROOT.parents[1]/"yggdrasil/next"
        base = project / top
        if not base.is_dir():
            continue
        for p in sorted(base.rglob("*")):
            if not p.is_file() or p.suffix not in exts:
                continue
            if SKIP_DIR & set(p.parts):
                continue
            try:
                txt = p.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                continue  # 二进制/异常编码的文件不识字，跳过
            found = {ord(c) for c in txt if ord(c) > 0x7F}
            cps |= found
            rel = str(p.relative_to(project)).replace("\\", "/")
            per[rel] = len(found)
    cps |= ASCII
    return cps, per


def cjk(cps: set[int]) -> int:
    return sum(1 for c in cps if 0x4E00 <= c <= 0x9FFF)


def main(argv):
    cps, per = collect()
    print(f"仓库文本源 {len(per)} 个文件，码点 {len(cps)}（其中汉字 {cjk(cps)}）")
    if "--stats" in argv:
        for rel, n in sorted(per.items(), key=lambda t: -t[1])[:12]:
            print(f"  {n:5d}  {rel}")
        return
    src = next((a[5:] for a in argv if a.startswith("--src=")), None)
    if src is None:
        hits = sorted((ROOT / "server" / "_scratch" / "fonts").glob("NotoSansCJKsc-Regular.otf"))
        if not hits:
            sys.exit("找不到源字体：--src=<NotoSansCJKsc-Regular.otf>，"
                     "或按 godot/assets/fonts/README.md 下载后放回 server/_scratch/fonts/")
        src = hits[0]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    # 源字体本身没有的码点，子集永远切不出来——这种字得**换文案/换字形**，
    # 不是重跑脚本能解决的。Noto Sans CJK SC 就没有 ▸▾☐☑✕（客户端早期用过，
    # 现已换成 ▶▼□■×）；留着不管，Go 侧 TestC15 会红，但报错看着像"忘了重切"，误导人。
    from fontTools.ttLib import TTFont
    have = set(TTFont(src).getBestCmap().keys())
    uncover = sorted(cps - have)
    if uncover:
        sys.exit("源字体缺这些码点，子集补不了：%s\n"
                 "→ 改文案/换成同形常用符号（如 ▸→▶、✕→×、☑→■），或换一张覆盖更广的源字体"
                 % " ".join("%s(U+%04X)" % (chr(c), c) for c in uncover[:40]))
    text = "".join(chr(c) for c in sorted(cps) if unicodedata.category(chr(c))[0] != "C")
    tmp = ROOT / "server" / "_scratch" / "fonts" / "subset.txt"
    tmp.parent.mkdir(parents=True, exist_ok=True)
    tmp.write_text(text, encoding="utf-8")
    args = [
        str(src),
        f"--output-file={OUT}",
        f"--text-file={tmp}",
        "--layout-features=basic",          # 只要 kern/liga/ccmp 一类，砍掉 vert/vrt2
        "--drop-tables+=DSIG,BASE,VORG,vhea,vmtx",
        "--desubroutinize",                 # 子集后 CFF 去共享子例程，Godot 载入更省事
        "--no-hinting",
        "--notdef-outline",
    ]
    from fontTools.subset import main as subset_main
    subset_main(args)
    print(f"写出 {OUT.relative_to(ROOT).as_posix()}：{OUT.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main(sys.argv[1:])
