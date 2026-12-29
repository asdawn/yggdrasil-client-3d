"""Tailored garments, split travelling cloak, boots and fletched arrows."""
from math import pi, sin, cos, tau
from mesh import X, Y, Z, add, sub, mul, unit, cross, spline, mix
from rig import between, side, torso, wrist
from regalia import stone


def jewel(m,p,r):
    stone(m,p,r,r*1.27,r*.62)


def leaf(m,p,delta,width,mat):
    axis=unit(cross(delta,Z))
    def blade(u,v):
        f=2*u-1
        w=(.015+sin(pi*v)**.75)*width
        return add(add(p,mul(delta,v)),add(mul(axis,w*(f+.29*v)),mul(Z,w*(.56-.47*abs(f)))))
    m.patch(mat,6,8,blade,reverse=True)
    if not m.field:
        m.tube('Champagne',[blade(.5,i/6) for i in range(7)],width*.067,5,6,axis=Z)


def band(m,a,b,r,mat='Gold'):
    m.tube(mat,[a,b],r,20,1)


def loft(m,mat,sections,folds=0,hem=0):
    def point(u,v):
        y,x,z,w,d=spline(sections,v)
        a=u*tau
        ripple=folds*v*(.62*sin(14*a+v)+.38*cos(23*a-v))
        return (x+sin(a)*(w+ripple),y-hem*v**3*(.46+.54*cos(6*a)),z+cos(a)*(d+ripple))
    m.patch(mat,96,24,point,close=True,uv=lambda u,v:(u*2,v))
    return point


def trim(m,point,v,mat='Gold',width=.0026):
    m.tube(mat,[point(i/96,v) for i in range(97)],width,7,96,Y)


def cape(m,s):
    m.part='Cloak'
    m.bind=between('Chest','Cape'+side(s),1.39,1.23)
    def fall(u,v):
        ripple=.018*cos(u*5*pi+v)+.009*cos(u*9*pi-v*2)
        return (s*((.006+.187*u)*(1+v*.63)+v*(.025*u-.045)),
                1.391-v*(.52+.21*sin(pi*u)-.077*u+.12*m.dark+.07*s),
                -.12-.149*v+.042*u*u+ripple-.041*sin(pi*v))
    m.patch('Pine' if m.dark else 'Linen',42,24,fall,reverse=s>0,
            color=lambda u,v:mul((.82,1.,.91),.84+.155*cos(u*5*pi+v)))
    if not (m.dark or m.comic):
        # A broad silk facing remains visible from behind the arrow case.
        def facing(u,v):
            return add(fall(u,.825+.134*v+.035*sin(pi*u)),(0,0,-.003))
        m.patch('Silk',36,4,facing,reverse=s>0)
    for v in (.95,1.):
        m.tube('Gold' if v==1 else 'Moss',[fall(i/40,v) for i in range(41)],.0023,6,40,Z)
    for u in (0,1):
        m.tube('Gold',[fall(u,i/20) for i in range(21)],.0025,7,20,Z)


def uniform(m):
    m.part,m.bind='Doublet',torso
    loft(m,'Leather' if m.dark else ('Silk' if m.comic else 'coat'),
         [(1.387,0,0,.151,.095),(1.315,0,.01,.17,.12),(1.253,0,.014,.159,.126),
          (1.18,0,.002,.134,.098),(1.093,0,0,.12,.093),(1.,0,0,.147,.11),(.914,0,0,.172,.123)])
    for s in (-1,1):
        m.tube('Gold',[(.09*s,1.314,.119),(.075*s,1.253,.126),
               (.049*s,1.172,.10),(.057*s,1.081,.086)],.0032,7,19)
        if m.dark:
            for i in range(4):
                y=1.238-.043*i
                leaf(m,(s*.006,y-.028,.145-i*.014),(s*(.139-i*.009),.049,-.068),.037,'Iron')
    if m.field:
        # Share the same weights across the hem, split panels and trim.
        # Side panels lift with the leading knee. The train still trails.
        def folds(p):
            x,y,z=p
            loose=min(1.,max(0.,(1.025-y)*13.))
            front=loose*min(1.,max(0.,(z+.04)*8.))
            left=min(1.,max(0.,.5+x*4.))
            return [('Hips',1.-loose),('Skirt',loose-front),
                    ('Apron_L',front*left),('Apron_R',front*(1.-left))]
        m.bind=folds
    else:
        m.bind=between('Hips','Skirt',1.024,.877)
    hem=loft(m,'Boots' if m.dark else ('Pine' if m.comic else 'Linen'),
              [(1.075,0,0,.132,.103),(.98,0,0,.178,.13),(.906,0,0,.196,.146),
               (.826,0,0,.224,.158),(.785,0,0,.236,.163)],.011,.057)
    trim(m,hem,1.)
    trim(m,hem,.946,'Moss')
    for s in (-1,1):
        def skirt(u,v):
            a=s*(.024+1.36*u+.159*v)
            return ((.187+.098*v)*sin(a),1.025-v*(.198+.155*sin(u*pi)+.061*m.dark),
                    (.137+.092*v)*cos(a)+.007*sin(u*4*pi)*v)
        m.patch('sash' if m.dark else ('Silk' if m.comic else 'coat'),34,16,skirt,reverse=s<0)
        m.tube('Gold',[skirt(i/30,1.) for i in range(31)],.003,7,36,Z)
        m.tube('Champagne',[skirt(0,i/8) for i in range(9)],.002,7,12,Z)
        leaf(m,add(skirt(.4,.87),(0,0,.018)),(-s*.053,.148,.006),.018,'Gold')
    m.bind=torso
    belt=loft(m,'Leather',[(1.097,0,0,.132,.108),(1.065,0,0,.146,.112),(1.023,0,0,.162,.122)])
    for k in (0,1):
        trim(m,belt,k,'Gold',.0031)
    for j in range(16):
        m.oval('Gold',belt(j/16,.5),(.005,.005,.005),8,5)
    m.oval('Gold',(0,1.057,.122),(.051,.039,.012),20,9)
    jewel(m,(0,1.059,.137),.021)
    m.oval('Leather',(-.158,1.,.081),(.056,.078,.042),24,14)
    m.oval('Buckskin',(-.157,1.024,.097),(.057,.045,.039),22,11)
    m.oval('Gold',(-.158,1.008,.136),(.009,.009,.005))
    # A stitched baldric, lifted over the torso as it crosses the sternum.
    path=[(-.18,1.391,.057),(-.091,1.332,.104),(-.012,1.25,.153),(.064,1.168,.112),(.134,1.068,.066)]
    def strap(u,v):
        return add(spline(path,v),mul((.017,.017,.001),2*u-1))
    m.patch('Leather',6,24,strap)
    for u in (.1,.9):
        m.tube('Buckskin',[strap(u,i/16) for i in range(17)],.00185,6,22,Z)
    for i in range(5):
        m.oval('Gold',strap(.5,.45+.1*i),(.0045,.0045,.0035),9,6)


def collar(m):
    """Under the removable mantle, carry the jacket up to the neck."""
    m.part,m.bind='Doublet',between('Neck','Chest',1.455,1.397)
    def point(u,v):
        a=tau*u
        y,width,depth=spline([(1.458,.066,.065),(1.445,.094,.083),
                             (1.425,.157,.096),(1.401,.193,.119),
                             (1.354,.178,.123),(1.322,.165,.119)],v)
        return width*sin(a),y-.013*max(0.,cos(a))**7*v,depth*cos(a)+.002
    m.patch('Pine',42,10,point,close=True)
    for t in (0.,.22):
        m.tube('Gold',[point(i/40,t) for i in range(41)],.0021,5,40,Y)


def batch_mantle(m):
    # The same colour accents fit three shared surfaces instead of eight.
    m.material('Metal','ffffff',.31,.69)
    m.material('Satin','ffffff',.77,.01)
    m.material('Gem','ffffff',.2,.23)
    for part,mat in list(m.groups):
        if part!='StockTorso':
            continue
        paint,_,metal,texture,glow=m.materials[mat]
        assert not texture and not glow
        bucket='Metal' if metal>.5 else 'Gem' if mat in ('Ruby','Ivory') else 'Satin'
        verts,faces=m.groups.pop((part,mat))
        points,indices=m.groups[part,bucket]
        indices.extend(i+len(points) for i in faces)
        for p,n,uv,shade,bones,weights in verts:
            color=tuple(v*c for v,c in zip(shade,paint))
            points.append((p,n,uv,color,bones,weights))


def mantle(m):
    m.part,m.bind='StockTorso' if m.field else 'Mantle','Chest'
    edge=loft(m,'Pine' if m.dark else 'Linen',
              [(1.471,0,0,.063,.063),(1.438,0,0,.103,.088),(1.416,0,.001,.222,.117),
               (1.366,0,.003,.269,.145),(1.294,0,.003,.295,.16)],.006,.028)
    trim(m,edge,0,'Gold')
    trim(m,edge,1,'Gold',.0042)
    trim(m,edge,.94,'Champagne',.0014)
    trim(m,edge,.32,'Moss',.002)
    for s in (-1,1):
        for i in range(6):
            p=edge(s*(.011+i*.021),.85)
            leaf(m,add(p,(0,0,.003)),(.043*s,.052-.004*i,-.015-.006*i),
                 .012,'Moss' if i%2 else 'Gold')
        if not (m.dark or m.comic):
            # Layered olive leaves flare beyond the shoulder, above the cloak.
            for i in range(3):
                start=(s*(.114+.019*i),1.411-.026*i,.088-.01*i)
                leaf(m,start,(.164*s,.065-.026*i,-.085),.041,'Gold' if i==0 else 'Silk')
                leaf(m,(start[0],start[1]+.006,start[2]+.004),
                     (.143*s,.051-.025*i,-.072),.017,'Pine')
            jewel(m,(s*.169,1.383,.108),.018)
        if m.dark:
            for i in range(3):
                plate=loft(m,'Iron',[(1.435-i*.054,s*(.18+i*.023),0,.026,.034),
                                      (1.39-i*.054,s*(.197+i*.018),0,.076,.122),
                                      (1.355-i*.054,s*(.214+i*.013),0,.084,.127)],0,.016)
                trim(m,plate,1.,'Gold',.004)
        if m.comic:
            for i in range(4):
                leaf(m,(s*(.164+.015*i),1.359,.12-.011*i),(.118*s,.065-.023*i,-.057),.023,'Silk')
        m.tube('Champagne',[(0,1.351,.16),(s*.058,1.383,.142),(s*.146,1.393,.097)],.0032,7,20)
    for j in range(8):
        a=tau*j/8
        leaf(m,(0,1.352,.158),(.045*sin(a),.054*cos(a),-.006),.011,'Gold')
    jewel(m,(0,1.353,.161),.023)
    jewel(m,(0,1.301,.163),.008)


def arm(m,s):
    b=side(s)
    m.part='Sleeves'
    m.bind=between('Arm'+b,'Elbow'+b,1.201,1.09)
    elbow=(s*.241,1.134,.035)
    end=wrist(s)
    def at(t):
        return mix(elbow,end,t)
    m.tube('sleeve' if m.comic else 'Pine',
           [(s*.163,1.358,0,.04),(s*.189,1.32,.002,.062),(s*.21,1.259,.021,.057),
            (s*.226,1.172,.027,.044),(*elbow,.049),(*at(.24),.046),(*at(.87),.032),(*at(1.03),.024)],sides=26)
    band(m,(s*.212,1.244,.021),(s*.216,1.226,.022),.058,'Leather')
    m.bind='Elbow'+b
    m.tube('Iron' if m.dark else 'Buckskin',[(*at(.18),.049),(*at(.38),.051),
           (*at(.82),.037),(*at(.98),.032)],sides=24)
    for t,r in [(.17,.052),(.3,.053),(.76,.042),(.93,.036)]:
        band(m,at(t),at(t+.055),r,'Leather' if t==.3 else 'Gold')
    p=add(at(.67),(0,.022,.039))
    leaf(m,p,(.024*s,.087,-.054),.019,'Gold')
    jewel(m,p,.009)


def leg(m,s):
    b=side(s)
    m.part='Legs'
    m.bind=between('Thigh'+b,'Knee'+b,.584,.46)
    def at(y):
        return mix((s*.109,.515,s*.037),(s*.14,.11,s*.065),(.515-y)/.405)
    m.tube('Boots' if m.dark else 'Pine',[(s*.081,.957,0,.081,.098),(s*.089,.846,0,.096,.106),
           (s*.1,.728,s*.019,.085,.089),(s*.108,.582,s*.027,.064,.072),
           (*at(.516),.058,.064),(*at(.398),.056,.059)],sides=30)
    m.bind=between('Knee'+b,'Foot'+b,.161,.074)
    m.tube('Boots',[(*at(y),w,w*1.09) for y,w in [(.492,.063),(.448,.068),
          (.389,.073),(.325,.062),(.209,.044),(.145,.044),(.091,.05),(.047,.051)]],sides=24)
    for y,w in [(.481,.074),(.41,.074),(.187,.05),(.13,.05)]:
        band(m,at(y+.012),at(y-.017),w,'Leather')
        band(m,at(y+.011),at(y+.006),w+.001)
    for i in range(7):
        for j in (-1,1):
            y=.387-.026*i
            z=[.082,.079,.074,.069,.063,.058,.055,.053][i:i+2]
            m.tube('Buckskin',[add(at(y),(.022*j,0,z[0])),
                    add(at(y-.022),(-.022*j,0,z[1]))],.0028,6,2)
    leaf(m,add(at(.424),(0,0,.077)),(0,.121,-.014),.052,'Iron' if m.dark else 'Gold')
    jewel(m,add(at(.482),(0,0,.081)),.013)
    m.bind='Foot'+b
    def foot(d,y):
        return (s*(.14+d*.21),y,s*.065+d)
    m.tube('Boots',[(*foot(-.049,.062),.014,.038),(*foot(0,.078),.054,.067),
           (*foot(.066,.062),.058,.047),(*foot(.127,.055),.056,.035),
           (*foot(.179,.054),.034,.026),(*foot(.2,.055),.002,.003)],sides=22)
    m.oval('Leather',foot(.076,.027),(.063,.027,.135),22,9,
           basis=(unit((1,0,-s*.21)),Y,unit((s*.21,0,1))))
    m.oval('Boots',foot(.006,.034),(.056,.033,.054),18,8)
    m.tube('Gold',[(*foot(.143,.053),.056,.033),(*foot(.181,.054),.036,.026),
                   (*foot(.204,.055),.002,.003)],sides=16)


def quiver(m):
    m.part,m.bind='Quiver','ArrowCase'
    base=(.056,.965,-.357)
    top=(-.218,1.48,-.191) if m.comic or m.dark else (-.264,1.539,-.205)
    forward=unit(sub(top,base))
    lateral=unit(cross(forward,Z))
    m.tube('sash',[(*base,.042),(*mix(base,top,.56),.052),(*top,.065)],sides=30)
    for t in [0,.086,.89,.97]:
        band(m,mix(base,top,t),mix(base,top,t+.035),.047+.024*t)
    m.oval('Boots',base,(.044,.026,.044),basis=(lateral,forward,Z))
    m.oval('Boots',top,(.068,.003,.068),basis=(lateral,forward,Z))
    for k in range(5):
        a=k*tau/5
        offset=add(mul(lateral,cos(a)),mul(Z,sin(a)))
        def end(v):
            return add(add(top,mul(forward,v)),mul(offset,.042+.185*v))
        t=.236+.032*sin(a*2) if m.comic or m.dark else .28+.039*sin(a*2)
        m.tube('Ash',[end(-.066),end(t)],.0056,10,4)
        for d in (.009,.132):
            band(m,end(t-d-.011),end(t-d),.0068)
        for j in range(3):
            axis=add(mul(lateral,cos(j*tau/3)),mul(Z,sin(j*tau/3)))
            def vane(u,v):
                return add(end(t-.141+.106*v+.018*u),mul(axis,.003+u*(.008+.014*sin(pi*v*.66))))
            m.patch('Feather' if j else 'Moss',4,12,vane,
                    color=lambda u,v:mul((1.,1.,1.),.85+.15*cos(35*v)))
            m.tube('Gold',[vane(1.,i/8) for i in range(9)],.0009,5,9)


def costume(m):
    uniform(m)
    for s in (-1,1):
        cape(m,s)
        arm(m,s)
        leg(m,s)
    if m.field:
        collar(m)
    mantle(m)
    if m.field:
        batch_mantle(m)
    quiver(m)
