"""Combed scalp, swept locks and beards on the field head and ponytail sockets."""
from functools import lru_cache
from math import sin, cos, pi, tau
from random import Random
from PIL import Image, ImageDraw

from cast import HEAD, HAIR, GOLD, SIDE
from field_faces import Model, clamp, rgb, unit
from mane import card
from textiles import png

DYE={"paladin":"664733","swordswoman":"b95336","moon":"ffffff",
     "wizard":"e8e9fa","assassin":"503953"}


@lru_cache(maxsize=2)
def fibres(mask):
    """Neutral fibres. Vertex tint and root occlusion are specific to each lock."""
    rng=Random(81)
    image=Image.new("RGBA",(256,512),(163,163,163,0 if mask else 255))
    pen=ImageDraw.Draw(image)
    for i in range(156 if mask else 395):
        x=rng.uniform(-4,260)
        drift=rng.uniform(-4,4)
        phase=rng.random()*tau
        end=1.-(.36*rng.random()**2 if mask else 0.)
        tone=rng.randint(145 if not mask else 182,255)
        path=[]
        for k in range(29):
            t=end*k/28
            path.append((x+drift*sin(t*6.+phase)+.9*sin(t*12.+.4*x),t*513))
        pen.line(path,(tone,tone,tone,255),rng.choice((1,1,2,2,3)))
    return png(image)


def scalp(m,kind):
    def cap(u,v):
        a=tau*u
        limit=1.84-.77*cos(a)+.11*cos(4*a)
        b=.002+v*limit
        wave=.0012*sin(16*a-v)
        crown=.136 if kind!="assassin" else .098
        nape=max(0.,-cos(a))*clamp((v-.68)/.32)
        if kind=="paladin":
            # The wider brow sits outside the common temple at the parting.
            # Ease the cap back into the hairline above the ear and taper
            # the lower rim towards the neck.
            wave+=.0065*max(0.,cos(a))*clamp((1.50-b)*2.8)
            wave-=.013*clamp((b-1.53)*1.6)
            nape*=1.06
        return ((.098+wave)*sin(b)*sin(a),1.682+crown*cos(b),
                -.005+(.120+wave)*sin(b)*cos(a)+.043*nape*nape)
    m.patch("Hair",56,20,cap,uv=lambda u,v:(u*8,v),close=True,
            color=lambda u,v:(.69,.66,.66))
    # Close the nape behind the ear, where a head turn exposes the back of the scalp.
    if kind=="paladin":
        m.oval("Hair",(0,1.662,-.042),(.074,.054,.061),30,14,
               color=lambda u,t:(.54,.54,.54))
        return
    m.oval("Hair",(0,1.646,-.045),(.077,.078,.068),30,14,
           color=lambda u,t:(.54,.54,.54))
    for s in SIDE:
        # Taper towards the nape. Overlapping ribbons break the solid cap edge.
        for j in range(5):
            a=1.46+j*.381
            limit=1.83-.62*cos(a)
            keys=[]
            for k in range(6):
                t=k/5
                b=.41+(limit-.41)*t
                c=a+.18*sin(pi*t)
                keys.append((s*.103*sin(c)*sin(b),1.68+.138*cos(b)-.012*t*sin(a),
                             -.006+.122*cos(c)*sin(b)+.023*t**6*max(0.,-cos(c)),(.009,.021,.025,.022,.017,.0006)[k]))
            card(m,keys,j,.92,(s*sin(a),0,cos(a)),j%2==1,17)


def temples(m,kind):
    tied=kind in ("moon","swordswoman")
    for s in SIDE:
        outward=(s*.61,0,.79)
        for j in range(3):
            d=j*.012
            path=[(s*(.016+d),1.789,.065-d,.017),
                  (s*(.063+d*.52),1.765,.091-d,.024),
                  (s*(.085+d*.45),1.711,.069-d,.019),
                  (s*.091,1.67,.045-d*.49,.011),
                  (s*.08,1.638-.009*sin(j+s),.037-d,.0004)]
            card(m,path,3*j+s,.89+.05*j,outward,j>0,13)
        if tied:
            for j in range(3):
                d=j*.009
                y=1.566+(s+1)*.023+.021*j
                card(m,[(s*(.01+d),1.772,.071,.004),
                        (s*.043,1.756,.108-d,.014),
                        (s*(.073+d*.4),1.709,.088-d,.009),
                        (s*(.068+d),1.671,.082-d,.006),
                        (s*(.074+d),.50*(1.67+y),.08-d,.007),
                        (s*(.062+d),y+.01,.09-d,.00035)],s+3*j,1.,outward,j>0,19)


def swept_crop(m):
    # Short, swept layers taper towards the neck instead of ending in one
    # oval edge. Follow the comb direction continuously around the crown.
    for s in SIDE:
        for j in range(6):
            a=1.14+.355*j
            locks=[]
            end=1.81+.47*max(0.,-cos(a))+.088*cos(4*j+s)
            for k,width in enumerate((.008,.022,.026,.024,.016,.0003)):
                t=k/5
                b=.46+(end-.46)*t
                u=a+.45*t+.06*sin(pi*t)
                span=sin(b)*(.97+.066*sin(pi*t)-.192*t**6)
                locks.append((s*.101*sin(u)*span,1.682+.14*cos(b),
                              -.006+.122*cos(u)*span-.011*t**4,width))
            outward=(s*sin(a),.16,cos(a))
            card(m,locks,2*j+s,.89+.08*sin(4*j),outward,j%3==1,12)
            if j%3==1:
                continue
            edge=[(x+.004*s,y+.004,z-.006,w*.73) for x,y,z,w in locks]
            card(m,edge,3*j-s,.93,outward,True,11)
    # An offset part with a longer lock at the temple. The upper arcs
    # blend into the crown before the tips sweep forward over the brow.
    for j in range(7):
        t=j/6
        x=.051-.113*t
        dx=(.012,.009,-.023,-.032,-.03,-.023,-.013)[j]
        reach=(.014,.003,.018,.035,.024,.022,.046)[j]
        depth=.119-7.1*(x+dx)**2
        path=[(x*.64,1.763,-.071,.006),
              (x*.8+.014,1.81-4*x*x,-.042,.023),
              (x*.81+.019,1.828-4.9*x*x,.022,.026),
              (x+.016,1.81-5.1*x*x,.078-4*x*x,.025),
              (x+.14*dx,1.784-4.3*x*x,.114-6.4*x*x,.02),
              (x+.65*dx,1.763-reach*.37,.122-6.4*(x+.65*dx)**2,.009),
              (x+dx,1.753-reach,depth,.0004)]
        normal=lambda v:unit((x*6.,1.-v,v))
        card(m,path,j,.93+.05*sin(j*9.),normal,False,17)
        fly=[(u+.003*cos(k+j),v+.003*sin(k),z+.004-.004*cos(k),w*.72)
             for k,(u,v,z,w) in enumerate(path)]
        fly[-1]=(x+dx-.004,1.748-reach,depth+.003,.00025)
        card(m,fly,j+5,1.,normal,True,14)


def fringe(m,kind):
    if kind=="paladin":
        swept_crop(m)
        return
    if kind=="assassin":
        # Loose strands stay inside the diagonal band of the veil.
        for s in SIDE:
            for i in range(3):
                u=i*.006
                card(m,[(s*(.023+u),1.741,.093,.012),
                        (s*(.047+u),1.725,.093-u,.012),
                        (s*(.071+u),1.694,.079-u,.005),
                        (s*(.07+u),1.654+.007*i,.068-u,.0004)],
                     s+i,.86,(s*.58,.08,1.),i>0,12)
        return
    for j in range(6):
        x=-.061+.022*j
        h=.037*(x/.066)**2
        z=.116-7.*x*x
        end=1.751+.01*sin(j*2.)-(.025 if j==2 else 0.)
        delta=.004
        path=[(x*.91,1.764,.027,.012),(x+.01,1.763,.071,.021),
              (x,1.765-h*.6,z-.001,.019),
              (x-delta*.28,end+.013,z+.002,.012),
              (x-delta*.38,end,z-.003,.0005)]
        normal=lambda t:unit((x*4.,.95*(1.-t),.1+t))
        card(m,path,j*.74,.92,normal,False,20)
        out=[(x+.004*sin(k+j),y+.003*sin(pi*k/(len(path)-1)),
              z+.004*k/(len(path)-1),w*.8) for k,(x,y,z,w) in enumerate(path)]
        out[-1]=(x-.013,end-.01,z+.009,.0004)
        card(m,out,2+j,1.,normal,True,19)


def ponytail(m,kind):
    m.bind="Hair"
    length=.56 if kind=="moon" else .45
    def fall(u,t):
        a=tau*u+.46*t
        taper=(1.-.88*t*t)*(.95+.09*cos(8*a))
        return (.017*sin(6*t)+.071*sin(a)*taper,
                1.787-length*t-.032*cos(5*a)*t**3,
                -.111-.134*t**.78+.051*cos(a)*taper)
    m.patch("Hair",40,16,fall,uv=lambda u,t:(6*u,t),close=True,color=lambda u,t:(.75,.71,.68))
    for j in range(10):
        keys=[]
        for k in range(6):
            a=.1*j
            x,y,z=fall(a,k/5)
            tip=(k/5)**4
            keys.append((x+.014*sin(3*j)*tip,y-.046*tip,z-.019*tip,
                         (.013,.022,.024,.019,.011,.0006)[k]))
        card(m,keys,j,1.,(sin(.2*pi*j),0,cos(.2*pi*j)),True,16)
    m.bind="Head"


def tied_locks(m,actor):
    for s in SIDE:
        for j in range(4):
            t=j/3
            path=[(s*.012,1.775,.063,.006),
                  (s*(.048+.011*t),1.768+.021*t,.090-.045*t,.019),
                  (s*(.077+.011*t),1.735+.042*t,.054-.043*t,.022),
                  (s*.084,1.728+.052*t,-.012,.021),
                  (s*.066,1.743+.044*t,-.081,.024),
                  (s*.018,1.789,-.108,.004)]
            card(m,path,s+5*t,.92+.08*t,(s*.58,.72,.28),j%2==1,22)
    for s in SIDE:
        for i in range(3):
            c=i*.007
            card(m,[(0,1.766+c,.066,.007),
                    (s*.023,1.751+c,.107,.013),
                    (s*.055,1.734+c,.094,.019),
                    (s*.078,1.708+c,.068,.012),
                    (s*.085,1.661,.046,.0004)],s+i,.93,(s*.48,.2,1.),i!=1,21)
    m.bind="Hair"
    m.oval("Hair",(0,1.786,-.114),(.063,.031,.048),24,9)
    actor.ring(HAIR,GOLD,(0,1.779,-.115),.068,.004,(1,0,0),(0,0,.82))
    ponytail(m,actor.output)


def wizard_beard(m):
    # Embed the roots under the chin. Each temple feeds shorter, swept-in
    # locks instead of terminating the beard at a straight line on the cheek.
    def goatee(u,t):
        a=tau*u+.31*t
        side=abs(sin(a))
        width=.05*(1.-.81*t**1.58)
        return (width*sin(a)+.004*sin(5*t),
                1.589+.025*side**3-t*(.113-.023*side),
                .076+.055*t+.018*cos(a)*(1.-.69*t))
    m.patch("Hair",26,12,goatee,uv=lambda u,t:(u*5,t),close=True,
            color=lambda u,t:(.48+.24*t,.49+.23*t,.56+.2*t))
    for j in range(-6,7):
        f=j/6
        a=abs(f)
        x=.066*f
        edge=a**2
        taper=.069*a+.009*sin(4*j)
        keys=[(x,1.599+.055*edge,.091-.043*edge,.003),
              (x,1.586+.043*edge,.103-.05*edge,.011),
              (.97*x,1.565+.021*edge,.115-.035*edge,.014),
              (.83*x+.004*sin(j),1.53+.038*edge,.125-.024*edge,.014),
              (.58*x-.003,1.488+.71*taper,.138-.019*edge,.009),
              (.38*x+.008*cos(3*j),1.462+taper,.146-.023*edge,.0003)]
        normal=(f*.71,.01,1.-.36*edge)
        card(m,keys,j,.78+.1*cos(j*5),normal,False,15)
        fly=[(x+.004*sin(2*k+j),y-.004*sin(k),z+.003,w*.79)
             for k,(x,y,z,w) in enumerate(keys)]
        card(m,fly,j+4,.93,normal,True,14)
    for s in SIDE:
        card(m,[(s*.079,1.664,.026,.003),(s*.073,1.636,.044,.01),
                (s*.067,1.616,.059,.012),(s*.061,1.584,.079,.008),
                (s*.044,1.55,.097,.0003)],s,.87,(s*.9,0,.43),True,12)
        for j in range(3):
            t=j*.5
            keys=[(s*.0005,1.631,.11,.0015),
                  (s*.009,1.629+.001*t,.113,.0045),
                  (s*.021,1.625+.003*t,.106,.0055),
                  (s*.033,1.616+.003*t,.097,.005),
                  (s*.041,1.601+.009*t,.091,.0055),
                  (s*(.04+.009*t),1.574+.008*t,.107,.0003)]
            card(m,keys,s+2*t,.88+.09*t,(s*.55,0,.91),j>0,14)


def hair(actor):
    m=Model(field=True)
    m.bones={"Head":0,"Hair":1}
    m.part,m.bind="Hair","Head"
    kind=actor.output
    scalp(m,kind)
    temples(m,kind)
    if actor.woman:
        tied_locks(m,actor)
    else:
        fringe(m,kind)
    if kind=="wizard":
        wizard_beard(m)
    dye=rgb(DYE[kind])
    for (_,mat),(vs,indices) in m.groups.items():
        mask=mat=="Filaments"
        material="wisps" if mask else "tresses"
        actor.textures[material]=fibres(mask)
        offset=len(actor.verts)
        for i,(p,n,uv,tint,bones,_) in enumerate(vs):
            x,y,z=p
            if actor.woman and not bones[0]:
                lift=clamp((y-1.778)*32)*clamp((z-.022)*33.)
                p=(x,y-.016*lift,z)
            # Under the occipital ridge, the short locks turn inward at the nape.
            shadow=0. if bones[0] else .48*clamp((1.661-y)*19.)*clamp(-z*28.)
            actor.verts.append(p)
            actor.norms.append(n)
            actor.rgb.append(tuple(k*v*(1.-shadow) for k,v in zip(dye,tint)))
            actor.bones.append((actor.joints[HAIR if bones[0] else HEAD][0],0,0,0))
            actor.weights.append((1.,0.,0.,0.))
            actor.uv[offset+i]=uv
        faces=actor.parts.setdefault(material,[])
        for i in range(0,len(indices),3):
            faces.append(tuple(offset+j for j in indices[i:i+3]))
