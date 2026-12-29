"""Procedural UV textiles. The gold on each cloth has a distinct metal/roughness mask."""
from io import BytesIO
from math import pi, sin, cos
from random import Random
from PIL import Image, ImageDraw


def png(canvas):
    stream = BytesIO()
    canvas.save(stream, format='PNG')
    return stream.getvalue()


def silk(kind,festival):
    # Symmetric, tiled linden leaves with a long taper and hooked tendrils.
    color = {'coat':'#145055', 'sleeve':'#18565b', 'dress':'#e6e4ee', 'sash':'#483024'}[kind]
    if festival:
        color = {'coat':'#202844', 'sleeve':'#30365b', 'dress':'#fff7f3', 'sash':'#282035'}[kind]
    gold = '#cc9a46' if kind == 'dress' else '#eeb85d'
    glint = '#ffe9a0'
    width, height = (1024,256) if kind == 'sash' else (1024,1024)
    cloth = Image.new('RGB', (width,height), color)
    pbr = Image.new('RGB', cloth.size, (255,174,10))
    base, mask = ImageDraw.Draw(cloth), ImageDraw.Draw(pbr)

    def thread(pts, w=3, shade=gold, fill=False):
        for pen, ink in ((base,shade),(mask,(255,98,165))):
            if fill:
                pen.polygon(pts,ink)
            else:
                pen.line(pts,ink,w,joint='curve')

    def sprig(x,y,scale,side,rot=0):
        def at(a,b):
            return (x+scale*(a*side*cos(rot)-b*sin(rot)), y+scale*(a*side*sin(rot)+b*cos(rot)))
        def stitch(points, w=3, shade=gold, fill=False):
            thread([at(*p) for p in points], max(1,round(scale*w)), shade, fill)
        stitch([(0,0),(15,-22),(38,-33),(48,-47),(49,-65),(43,-74),(33,-75),
                (26,-68),(30,-60),(36,-63)])
        stitch([(13,-18),(18,-44),(16,-69),(7,-90),(11,-113)], 2, glint)
        stitch([(17,-40),(25,-53),(27,-78),(19,-66)], 2,gold,True)
        stitch([(31,-29),(45,-29),(64,-43),(49,-42)], 2,gold,True)
        stitch([(10,-92),(16,-103),(12,-122),(6,-110)], 2,gold,True)
        stitch([(0,-25),(6,-43),(0,-65),(-6,-43)], 2,glint,True)
        stitch([(0,-119),(5,-128),(0,-142),(-5,-128)], 2,gold,True)

    def rule(x, w, horizontal=False, shade=gold):
        thread([(0,x),(width,x)] if horizontal else [(x,0),(x,height)],w,shade)

    if kind == 'sash':
        for edge in (0,256):
            direction = 1 if not edge else -1
            for i,w in [(9,15),(27,5),(39,3)]:
                rule(edge+direction*i,w,True,glint if w==5 else gold)
        for x in range(0,1025,128):
            thread([(x-66,128),(x,54),(x+66,128),(x,202),(x-66,128)],10)
            thread([(x-42,128),(x,78),(x+42,128),(x,178),(x-42,128)],5,glint)
            thread([(x-18,128),(x,99),(x+18,128),(x,157)],4,gold,True)
    else:
        is_dress = kind=='dress'
        if festival:
            # Six-petal woven brocade on the formal gown.
            thread_color = '#e9d7c6' if is_dress else '#40406a'
            for j in range(12):
                for x in range((j%2)*48,1050,96):
                    y=j*92
                    for n in range(6):
                        a=pi*n/3
                        c,s=cos(a),sin(a)
                        ring=[(x+t*c-h*s,y+t*s+h*c) for t,h in [(4,0),(18,6),(32,0),(18,-6),(4,0)]]
                        base.line(ring,thread_color,2)
                    base.ellipse((x-3,y-3,x+3,y+3),thread_color)
        for x in range(0,width,16) if not festival else []:
            base.line([(x,0),(x,height)], '#d7d3df' if is_dress else '#1c6061', 2)
        for y,w in [(1016,14),(1002,3),(989,4),(977,2),(8,11),(22,3)]:
            rule(y,w,True,glint if w==3 else gold)
        for x in range(0,1025,128):
            for s in (-1,1):
                sprig(x,975, .9 if kind=='sleeve' else .66,s)
                sprig(x,28,.44,s,pi)
                thread([(x,972),(x+27*s,960),(x+64*s,923)],2,glint)
        if kind=='coat':
            for x,s in ((0,1),(1024,-1)):
                for i,w in ((5,10),(16,3),(65,3),(77,1)):
                    rule(x+i*s,w)
                for y in range(55,950,82):
                    sprig(x+29*s,y+42,.56,s)
        elif is_dress:
            for x in range(0,1025,256):
                for s in (-1,1):
                    for y,size in ((213,1.18),(375,.86),(495,.59)):
                        sprig(x,y-152*size,size,s,pi)
                    sprig(x,902,1.06,s)
                    thread([(x+s*39,245),(x+s*7,562),(x+s*29,781)],2)
        elif kind=='sleeve':
            for x in range(0,1025,256):
                for s in (-1,1):
                    sprig(x,831,.78,s)
    return png(cloth), png(pbr)


def locks(mask,festival):
    """Tapering strand groups in a repeatable local UV space."""
    rng = Random(403 if mask else 452)
    img = Image.new('RGBA',(512,1024),(196,135,70,0 if mask else 255))
    draw = ImageDraw.Draw(img)
    for i in range(653 if mask else 1198):
        base=rng.randrange(512)
        hue=rng.uniform(-.18,.14)+.079*cos(base*.13)+.028*sin(base*.83)
        length=1 if not mask else min(1.,rng.uniform(.63,1.23)*(1.-.39*abs(base/256.-1)**3))
        if i%8==0:
            length=1.
        angle=rng.uniform(-.4,.4)
        drift=rng.uniform(-1,1)
        points=[]
        for j in range(41):
            v=j*length/40
            points.append((base+5*drift*sin(v*8+angle)+2*sin(v*20+base*.011),v*1024))
        c=tuple(min(255,int(v*(1+hue))) for v in ((251,206,143) if festival else (224,175,107)))
        draw.line(points, (*c,255),rng.choice([1,2,2,3]))
    return (png(img),)


def materials(m):
    for name, color, rough, metal in [
            ('Skin','f2b79b',.7,0),('Brows','84513a',.78,0),('Lashes','28161c',.76,0),
            ('Lips','9b5353',.54,0),('Ivory','fff8e9',.3,0),('Onyx','261f24',.43,.08),
            ('Gold','c3893f',.35,.68),('Champagne','ffda88',.32,.54),
            ('Velvet','09262e',.74,0), ('Ribbon','83182a',.49,.04),
            ('Steel','bccde1',.27,.51),('Edge','effaff',.21,.4)]:
        m.material(name,color,rough,metal)
    m.material('Ruby','af0a2b',.18,.12,glow='36000b')
    m.material('Sunlight','eec17e',.57,.01)
    m.material('Hair','ffffff',.55,.02,locks(False,m.festival))
    m.material('Filaments','ffffff',.54,.01,locks(True,m.festival))
    if m.festival:
        m.material('Ruby','284bb6',.17,.22,glow='091344')
        m.material('Satin','283153',.54,.12)
        m.material('Pearl','fff3ef',.25,.13)
        m.material('Petal','fff0e6',.52,.025)
        m.material('Rose','c45d72',.52,.025)
    for kind in ('dress','coat','sleeve','sash'):
        m.material(kind,'ffffff',1.,1.,silk(kind,m.festival))
