"""Typeset the six game signs directly from the OFL Alcarin Tengwar font.
Run with Python 3.11+, fonttools and resvg-py. The sheet uses Noto Serif SC.
"""
from pathlib import Path
from math import cos, sin, pi
from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from resvg_py import svg_to_bytes
import tomllib

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/runes"
DOC = ROOT / "doc/art/runes"
FONT = TTFont(OUT / "AlcarinTengwar-Bold.ttf")
GLYPHS = FONT.getGlyphSet()
RULES = tomllib.loads((ROOT.parents[1]/"yggdrasil/next/settings/dataspec_next/runes/runes.toml").read_text("utf8"))
ROWS = [
    (0xE00B, "Hwesta", "微风", "缩短技能冷却"),
    (0xE017, "Vilya", "天空", "幸运 +80 · 会心 +1%"),
    (0xE006, "Anga", "铁", "护甲 +3 · 受击减伤"),
    (0xE014, "Órë", "心念", "生命 +20 · 击杀回血"),
    (0xE008, "Súlë", "气息", "法力 +12 · 击杀回蓝"),
    (0xE009, "Formen", "北方", "抗性 +1% · 首技 +1"),
]
COLORS = ["#94f3d9", "#ffdb91", "#a5dfff"]


def svg(w,h,body,size=None):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size or w}" height="{size or h}" viewBox="0 0 {w} {h}">{body}</svg>'


def path(i,x,y,w,h,color):
    glyph=GLYPHS[FONT.getBestCmap()[ROWS[i][0]]]
    bounds=BoundsPen(GLYPHS)
    glyph.draw(bounds)
    l,b,r,t=bounds.bounds
    k=min(w/(r-l),h/(t-b))
    pen=SVGPathPen(GLYPHS)
    glyph.draw(pen)
    return f'<path transform="translate({x-k*(r+l)/2} {y+k*(b+t)/2}) scale({k} {-k})" fill="{color}" d="{pen.getCommands()}"/>'


def stone(i,small=False):
    c=COLORS[i//2]
    out=f"""<path d="M34 6L63 3 79 21 94 75 79 93 31 97 7 80 18 31Z" fill="#051720" stroke="#04141d" stroke-width="3"/>
    <path d="M34 6L63 3 79 21 94 75 79 89 31 93 7 80 18 31Z" fill="#599399"/>
    <path d="M34 6L63 3 75 16 51 11 24 32 7 80 18 31Z" fill="#fff2c8"/>
    <path d="M72 17L94 75 79 89 32 93 16 82 74 83 85 71Z" fill="#785630"/>
    <path d="M24 28L36 12 61 9 74 23 86 72 75 82 32 87 16 76Z" fill="#0a2934" stroke="#c59453" stroke-width="2"/>
    <path d="M24 28L36 12 61 9 74 23 44 21 16 76Z" fill="#1b4b55"/>
    <path d="M86 72L75 82 32 87 68 76Z" fill="#31616a"/>"""
    if small:
        out='<path d="M34 5L66 5 80 23 94 78 78 93 24 95 5 79 19 27Z" fill="#08212d" stroke="#c5ac79" stroke-width="5"/>'
    return out+path(i,50,50,59 if small else 51,70 if small else 58,c)


def text(x,y,s,n,c="#f2d5a0",space=2,f="Noto Serif SC"):
    return f'<text x="{x}" y="{y}" fill="{c}" font-size="{n}" font-family="{f}" text-anchor="middle" font-weight="600" letter-spacing="{space}">{s}</text>'


def star(x,y,r):
    return f'<path transform="translate({x} {y}) scale({r})" d="M0 -1Q.04 -.06 .68 0Q.04 .06 0 1Q-.04 .06 -.68 0Q-.04 -.06 0 -1" fill="#e6c989"/>'


def sprig(x,y,mirror):
    body='<path d="M0 0Q113 38 280 -18" fill="none" stroke="#c7a368" stroke-width="1.6"/>'
    for i in range(8):
        xx=i*32+12
        yy=76*xx/280-94*(xx/280)**2
        for k in [-1,1]:
            body+=f'<path transform="translate({xx} {yy}) rotate({12-i*4+k*31}) scale({1-i*.052} {k*.8})" d="M0 0Q13 -13 43 -2Q21 -5 6 0Q23 -5 43 -2Q17 8 0 0" fill="#bc9c64"/>'
    return f'<g transform="translate({x} {y}) scale({mirror} 1)">{body}</g>'


def board():
    art="""<defs>
    <radialGradient id="night" cx=".5" cy=".32" r=".77"><stop stop-color="#173e43"/><stop offset=".6" stop-color="#0b252e"/><stop offset="1" stop-color="#05131e"/></radialGradient>
    <linearGradient id="foil" x2=".2" y2="1"><stop stop-color="#f7d88d"/><stop offset=".35" stop-color="#fff6d3"/><stop offset=".7" stop-color="#f1c17b"/><stop offset="1" stop-color="#b78b4a"/></linearGradient></defs>
    <rect width="1800" height="1160" fill="url(#night)"/>
    <g stroke="#887451" fill="none"><rect x="25" y="25" width="1750" height="1110"/><rect x="32" y="32" width="1736" height="1096" opacity=".42"/></g>"""
    for x in [32,1768]:
        for y in [32,1128]:
            art+=star(x,y,21)
    art+=sprig(622,125,-1)+sprig(1178,125,1)
    art+=text(900,88,"A R C A D I A    /    T E N G W A R",19,"#8bccc0",3,"Georgia")
    art+=text(900,172,"精灵语符文",68,"#f4dba6",15)
    for j,heading in enumerate(["风与天空","岩与心念","潮与霜"]):
        x=350+550*j
        art+=f'<path d="M{x-247} 246h148m198 0h148" stroke="#7b724d"/>'
        art+=star(x-99,246,9)+star(x+99,246,9)+text(x,255,heading,28,COLORS[j],5)
        if j:
            art+=f'<path d="M{x-275} 298v455" stroke="#557472" stroke-opacity=".5"/>'
    for i,(cp,name,meaning,desc) in enumerate(ROWS):
        x=350+550*(i//2)+(-132 if i%2==0 else 132)
        art+=path(i,x,410,152,193,"url(#foil)")
        art+=text(x,582,RULES["rune"][i]["name"],40,"#faeacc",6)
        art+=text(x,632,name,29,COLORS[i//2],2,"Georgia")
        art+=text(x,674,f"R{i+1}   ·   U+{cp:04X}",18,"#91b4b6",2,"Georgia")
        art+=text(x,736,desc,21,"#d8dfcf",0)
    art+='<path d="M90 804H737M1063 804H1710" stroke="#a89161"/>'
    art+=star(740,804,14)+star(1060,804,14)+text(900,816,"正序刻纹",32,"#f9dfa4",8)
    for j,desc in enumerate(["技能冷却再缩短 8%","击杀回复生命翻倍","技能法力消耗降低 10%"]):
        x=350+550*j
        for k in range(2):
            i=j*2+k
            art+=f'<g transform="translate({x-165+210*k} 856) scale(1.2)">{stone(i)}</g>'
        art+=f'<path d="M{x-35} 916h68m-12 -9l14 9 -14 9" fill="none" stroke="#f3d090" stroke-width="2"/>'
        names=[RULES["rune"][i]["name"] for i in (2*j,2*j+1)]
        art+=text(x,1030,"  ·  ".join(names),30,"#f6e4bd",3)
        art+=text(x,1080,desc,23,COLORS[j],1)
    return svg(1800,1160,art)


if __name__=="__main__":
    DOC.mkdir(parents=True,exist_ok=True)
    for i,row in enumerate(RULES["rune"]):
        assert row["id"]==2000031+i
        for size in (32,64):
            unit=svg(100,100,stone(i,size==32),size)
            (OUT/f'{row["key"]}_{size}.png').write_bytes(svg_to_bytes(svg_string=unit))
        (OUT/f'{row["key"]}.svg').write_text(svg(100,100,path(i,50,50,84,86,"#ffffff")),"utf8")
    (DOC/"tengwar.png").write_bytes(svg_to_bytes(svg_string=board()))
