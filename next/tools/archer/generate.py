"""Standalone, skinned Arcadian ranger. Run from any working directory."""
from pathlib import Path
from math import pi, sin, cos, tau, exp
import sys

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS/'lastiara'))
from mesh import Model, X, Y, Z, O, add, sub, mul, dot, cross, unit, mix, spline, clamp
from anatomy import BASE, anatomy
from portrait import head
from rig import side, wrist, between
from grip import GRIP, D, U, N
from textiles import materials
from mane import card
from equipment import costume, jewel, leaf

STYLES = ('fantasy','comic','gothic')
# All three grips use the same finger contact surface in the local bow frame.
DOWN = unit((.089, -1., .024))
OUT = unit(cross(DOWN,Z))
FRONT = cross(OUT,DOWN)


def rotate_hand(v):
    return add(mul(DOWN,dot(v,D)),add(mul(OUT,dot(v,U)),mul(FRONT,dot(v,N))))


HANDLE = add(wrist(-1),rotate_hand(sub(GRIP,wrist(-1))))


def skeleton(m):
    m.bone('Root',None,O)
    m.bone('Hips','Root',(0,.927,0))
    m.bone('Spine','Hips',(0,1.071,0))
    m.bone('Chest','Spine',(0,1.205,0))
    m.bone('Neck','Chest',(0,1.414,0))
    m.bone('Head','Neck',(0,1.506,0))
    for s in (-1,1):
        b=side(s)
        m.bone('Arm'+b,'Chest',(s*.167,1.38,0))
        m.bone('Elbow'+b,'Arm'+b,(s*.241,1.134,.035))
        m.bone('Hand'+b,'Elbow'+b,wrist(s))
        m.bone('Thigh'+b,'Hips',(s*.09,.913,.0))
        m.bone('Knee'+b,'Thigh'+b,(s*.109,.515,s*.037))
        m.bone('Foot'+b,'Knee'+b,(s*.14,.11,s*.065))
        m.bone('Lock'+b,'Head',(s*.073,1.572,.056))
        m.bone('Cape'+b,'Chest',(s*.09,1.35,-.08))
    m.bone('BowGrip','Hand_R',HANDLE)
    m.bone('ArrowCase','Chest',(-.173,1.411,-.178))
    m.bone('Plait','Head',(.028,1.707,-.105))
    m.bone('BraidTip','Plait',(.118,1.377,-.245))
    m.bone('Skirt','Hips',(0,1.,-.086))
    if m.field:
        for s in (-1,1):
            m.bone('Apron'+side(s),'Hips',(s*.089,1.007,.122))
    # Four-second breathing loop with overlapping movement in the cape and braid.
    times=[i/10 for i in range(41)]
    for bone,axis,angle,delay in [
        ('Chest',X,.9,.3),('Spine',Y,1.65,0),('Head',Y,-6.4,.46),
        ('Neck',X,1.46,.07),('Lock_R',Z,2.85,-.66),('Lock_L',Z,3.2,-.38),
        ('Arm_R',Z,-1.9,.1),('Elbow_R',X,-2.4,.2),('Hand_R',Z,2.6,.34),
        ('Arm_L',Z,1.9,.3),('Hand_L',Y,3.,.3),('Cape_R',X,3.4,-.12),
        ('Cape_L',X,3.9,-.45),('Skirt',Z,1.5,0),('Plait',Z,3.6,-.4),
        ('BraidTip',Z,6.4,-.88)]:
        keys=[]
        for t in times:
            theta=angle*pi/360*(sin(t*tau/4+delay)-sin(delay))
            keys.append((*mul(axis,sin(theta)),cos(theta)))
        m.motion('Idle',bone,times,'rotation',keys)
    rest=m.nodes[m.bones['Chest']]['translation']
    m.motion('Idle','Chest',times,'translation',[add(rest,(0,.005*sin(t*pi*.5),0)) for t in times])


def palette(m):
    materials(m)
    for name,colors,rough,metal in [
        ('Ruby',('1fa985','14ded7','ae241b'),.16,.26),
        ('Gold',('be9047','e6b44e','986130'),.32,.73),
        ('Champagne',('ffe4a2','fff2c2','eac18b'),.28,.6),
        ('Linen',('24795c','157e83','183b35'),.85,0),
        ('Pine',('123933','123355','0c201d'),.79,0),
        ('Silk',('f4e2bd','ffecd4','74684d'),.6,0),
        ('Leather',('643824','714230','361e18'),.62,.08),
        ('Buckskin',('bc8353','d59c60','75503d'),.69,0),
        ('Boots',('37211d','302234','1b1618'),.53,.06),
        ('Ash',('884223','a74f28','563224'),.4,.16),
        ('Iron',('415752','5f7890','63636b'),.33,.65),
        ('Feather',('d6ecda','c1fbff','ba4330'),.6,0),
        ('Moss',('679751','6ecda0','817b43'),.51,.04)]:
        m.material(name,colors[m.style],rough,metal)
    if m.dark:
        for mat in ('Hair','Filaments'):
            _,r,metal,maps,glow=m.materials[mat]
            m.material(mat,'f3c796',r,metal,maps,glow)


def face(m):
    head(m, ('06181a','0c584a','87f5bb') if not m.dark else ('170f0b','61381b','ffcc4c'))
    # Refine the bridge, cheekbones and jaw while retaining the lid contact surfaces.
    for (name,mat),(vs,_) in m.groups.items():
        if name not in ('Face','Portrait','Costume'): continue
        for i,(p,n,uv,col,bones,weights) in enumerate(vs):
            x,y,z=p
            if y<1.48 or z<.04: continue
            delta=clamp((z-.04)*17.)*clamp((1.60-y)*16.)*clamp((y-1.48)*30.)
            # Deform eyelids, irises and adjacent skin in the same coordinate space.
            eye=exp(-((abs(x)-.033)/.026)**2-((y-1.604)/.024)**2)*clamp((z-.085)*27)
            x+=(x-(.033 if x>0 else -.033))*eye*(.28 if m.comic else -.12)
            y+=(y-1.604)*eye*(.45 if m.comic else -.25)
            mouth=exp(-(x/.032)**2-((y-1.543)/.014)**2)
            if m.comic:
                z-=.006*exp(-(x/.016)**2-((y-1.571)/.026)**2)
            else:
                x+=x*mouth*.13
                y+=.002*mouth*(abs(x)/.021)**2
            if m.dark and x>.026 and x<.066 and 1.54<y<1.60:
                scar=abs(x-.043-(y-1.57)*.35)
                col=mix(col,(.41,.138,.087),clamp(1.-scar*310)*.65)
            vs[i]=((x*(1.-.063*delta),y-(.002 if m.comic else .008)*delta,z+.006*delta),
                   n,uv,col,bones,weights)
    m.part='EarFins'
    m.bind='Head'
    for s in (-1,1):
        # Raised helix around a shell with a shaded inner fold.
        def ear(t,v):
            a=t*tau
            w=.032*(1-v)**.76+.00032
            return (s*(.076+(.133 if m.comic else .111)*v),
                    1.569+.063*v+.025*v*v+w*cos(a),
                    .006-.046*v+w*.48*sin(a))
        def skin(t,v):
            return mix((.98,.83,.71),(.68,.37,.31),max(0.,sin(t*tau))**3*(1.-v))
        m.patch('Skin',32,17,ear,close=True,color=skin,reverse=s>0)
        for t in (.07,.43):
            m.tube('Skin',[(*ear(t,v/12),.0045*(1.-v/13)) for v in range(13)],sides=9,axis=Y)
        m.tube('Skin',[(*ear(.33-.19*v/12,v/16),.0029-.00017*v) for v in range(13)],sides=8,axis=Y)
        for v in (.23,.285):
            m.tube('Champagne',[ear(j/24,v) for j in range(25)],.00165,7,24,X)
        e=ear(.398,.275)
        m.tube('Gold',[e,add(e,(0,-.02,0))],.0012,7,2,X)
        jewel(m,add(e,(0,-.024,0)),.005)


def hair(m):
    # Keep the centre part and the plait silhouette at playing distance.
    def lock(path,seed,tone,normal,outer,steps):
        card(m,path,seed,tone,normal,outer,max(10,steps//2) if m.field else steps)
    m.part='Hair'
    m.bind='Head'
    def cap(u,v):
        a=tau*u
        b=.003+v*(1.841-.779*cos(a))
        return (.096*sin(b)*sin(a),1.603+.137*cos(b),.009+.121*sin(b)*cos(a))
    m.patch('Hair',44 if m.field else 88,18 if m.field else 32,cap,close=True,uv=lambda u,v:(u*7.,v))
    # Brush wisps from the centre part to the temples and break up the hairline.
    for i in range(0,25,3 if m.field else 1):
        f=i/24.
        side_s=1 if i%2 else -1
        lock([(.004,1.736,-.004,.005),(-.018,1.722,.074,.012),
             (.003*side_s,1.696,.113,.017),(.039*side_s,1.677+.008*f,.121,.014),
             ((.073+.013*f)*side_s,1.64+.029*f,.094,.011),
             (.084*side_s,1.6+.048*f,.062,.00013)],i,.84+.115*cos(i),Z,i%4!=0,24)

    for s in (-1,1):
        for i in range(0,10,2 if m.field else 1):
            f=i/9
            path=[(-.016,1.69+.046*f,.108-.11*f,.011),
                  (s*.045,1.68+.049*f,.108-.113*f,.022),
                  (s*(.079+.012*f),1.651+.047*f,.078-.099*f,.023),
                  (s*(.097-.024*f),1.631+.059*f,.002-.063*f,.017),
                  (s*.065,1.658+.044*f,-.087,.021),(.012,1.721,-.125,.001)]
            lock(path,i,.91+.11*cos(13*f),lambda t:unit((s*.52,1.-f*.33,1.-2.*t)),i%3!=1,28)
        # Two long framing locks leave a clear window for each ear.
        m.bind=between('Head','Lock'+side(s),1.59,1.50)
        for i in range(0,7,2 if m.field else 1):
            a=i/6
            path=[(.021*s,1.696,.108,.011),(.051*s,1.661,.108,.014),
                  (s*(.068+.014*a),1.618,.084,.012),
                  (s*(.073+.017*a),1.545,.078+.011*a,.012),
                  (s*(.096+.024*a),1.459,.082+.018*a,.013),
                  (s*(.114+.016*a),1.376,.141,.012),
                  (s*(.094+.038*a),1.336+.031*a,.165,.01),
                  (s*(.078+.049*a),1.265+.076*a+.013*sin(i*14),.177,.00015)]
            lock(path,i,1.+.08*cos(i),Z,i%3!=1,33)
        m.bind='Head'
    for i in range(0,13,2 if m.field else 1):
        f=i/12.
        path=[(-.034,1.694,.1,.007),(-.01+.017*f,1.67+.018*f,.119,.014),
              (.016+.019*f,1.64+.026*f,.128,.011),(.043+.012*f,1.628+.015*f,.12,.007),
              (.067+.009*f,1.582+.04*f,.083,.0001)]
        if i<3:
            path=[(-x-.001,y-.006,z,w*.74) for x,y,z,w in path]
        lock(path,i,.93+.085*sin(i),Z,i%4!=0,30)
    # A three-strand plait wound around the curved tail, with loose flyaways.
    spine=[(.015,1.7,-.08),(.054,1.755,-.158),(.106,1.696,-.233),
           (.116,1.531,-.248),(.131,1.318,-.252),(.182,1.156,-.283),
           (.164,.987,-.324),(.102,.896,-.318)]
    m.bind=lambda p: between('Head','Plait',1.692,1.578)(p) if p[1]>1.46 else between('Plait','BraidTip',1.445,1.30)(p)
    for k in range(3):
        path=[]
        for i in range(79):
            t=i/78
            a=9*tau*t+tau*k/3
            x,y,z=spline(spine,t)
            r=.022*(1.-.62*t)
            path.append((x+r*sin(a),y,z+.70*r*sin(2*a),r*1.25))
        m.tube('Hair',path,sides=9 if m.field else 13,steps=105 if m.field else 160,uv=lambda u,v:(u,v),color=lambda u,v:(.82+.06*k,.76+.05*k,.61+.06*k))
    m.bind='BraidTip'
    for i in range(8):
        x,y,z=spine[-1]
        lock([(x,y,z,.006),(x-.044+.009*i,y-.057,z,.009),(x-.098+.014*i,y-.146+.012*cos(i),z-.036,.0001)],i,.97,Z,True,14)
    for b,p in [('BraidTip',spine[-1]),('Head',spine[1])]:
        m.bind=b
        m.oval('Gold',p,(.03,.022,.032) if b=='Head' else (.019,.013,.019),23,12)
    for s in (-1,1):
        m.tube('Gold',[(.048*s,1.644,.125),(.071*s,1.668,.106),(.094*s,1.679,.057),(.102*s,1.679,.008)],.0024,7,12)
        for j in range(4 if not m.dark else 7):
            p=(s*(.055+.009*j),1.65+.008*j,.122-.013*j)
            leaf(m,p,(.034*s,.036+.005*j,-.021),.009,'Gold' if j%2==0 else 'Moss')
        jewel(m,(s*.061,1.652,.122),.0067)


def bow(m):
    m.part='Longbow'
    m.bind='BowGrip'
    def at(length,x=0,z=0):
        return add(HANDLE,add(mul(DOWN,length),add(mul(OUT,x),mul(FRONT,z))))
    m.tube('Boots',[at(-.128),at(.128)],.0158,18,4,axis=Z)
    for i in range(13):
        a=-.098+.016*i
        m.tube('Buckskin',[at(a),at(a+.003)],.0162,14,1,axis=Z)
    tips=[]
    for s in (-1,1):
        pts=[(.086,0,.02),(.138,.012,.025),(.199,.036,.019),(.344,.051,.015),
             (.526,.011,.013),(.665,-.078,.010),(.746,-.101,.008),(.796,-.082,.002)]
        path=[(*at(s*d,w),r,r*.68) for d,w,r in pts]
        m.tube('Ash' if not m.dark else 'Iron',path,sides=16,steps=58,axis=Z)
        for k in (-1,1):
            m.tube('Champagne' if k>0 else 'Gold',[at(s*d,w+k*.61*r,r*.61) for d,w,r in pts],.00175,7,45,Z)
        for d in (.083,.098,.14):
            m.tube('Gold',[at(s*d,.003),at(s*(d+.011),.006)],.023,12,2,axis=Z)
        for k in range(3 if m.comic else 2):
            a=.141+k*.06
            p=at(s*a,.028+.008*k,.004)
            leaf(m,p,add(mul(OUT,.065-.01*k),mul(DOWN,.152*s)),.014,'Gold' if k%2==0 else 'Linen')
        jewel(m,at(s*.154,.029,.024),.014)
        tips.append(at(.746*s,-.101))
    m.tube('Silk',tips,.0015,7,2,axis=Z)


def hook_string(m):
    """Curl the three drawing fingers around the string, with a relaxed little finger."""
    key='StringHand','Complexion'
    anatomy(m,hand=True,part=key[0])
    hand=m.groups[key][0]
    points=[]
    # In wrist space, s runs from the cuff to the fingertips and x across
    # the palm. Each digit follows a circular bend with a short straight tip.
    # The first four islands of the hand cage have 277 points each (see grip.py).
    for i,(point,*_) in enumerate(hand):
        x,y,z=sub(point,wrist(1))
        s=-y
        if i<4*277:
            start,cx,radius,angle,spread=[
                (.100,-.002,.014,2.04,-.018),(.102,0.,.015,2.23,-.010),
                (.096,.005,.015,2.35,.001),(.083,.012,.015,2.39,.004)][i//277]
            travel=max(0.,s-start)
            turn=min(angle,travel/radius)
            end=travel-turn*radius
            depth=radius-(x-cx)
            x=cx+radius-depth*cos(turn)+end*sin(turn)
            y=min(s,start)+depth*sin(turn)+end*cos(turn)
            z+=spread*clamp((s-start+.016)/.052)
            point=add(wrist(1),(x,-y,z))
        elif z>.036 and x>0.:
            # Fold the thumb towards the index knuckle about its base.
            t=.57*clamp((z-.036)/.024)*clamp(x/.014)
            dy,dz=y+.034,z-.039
            point=add(wrist(1),(x,-.034+dy*cos(t)-dz*sin(t),.039+dy*sin(t)+dz*cos(t)))
        points.append(point)
    normals=[O]*len(points)
    for a,b,c,d in BASE['hand'][1]:
        n=cross(sub(points[c],points[a]),sub(points[d],points[b]))
        for v in (a,b,c,d):
            normals[v]=add(normals[v],n)
    m.morphs[key]='Hook',list(zip(points,map(unit,normals)))


def build(style,field=False):
    m=Model(field,style=='comic','Arcadia')
    m.style=STYLES.index(style)
    m.comic=style=='comic'
    m.dark=style=='gothic'
    skeleton(m)
    palette(m)
    face(m)
    hair(m)
    if field:
        hook_string(m)
    else:
        anatomy(m,hand=True)
    anatomy(m,hand=True,gripping=True,part='BowHand' if m.field else None)
    for (name,mat),(vs,_) in m.groups.items():
        if mat!='Complexion': continue
        for i,(p,n,uv,c,b,w) in enumerate(vs):
            if b[0]==m.bones['Hand_R']:
                vs[i]=(add(wrist(-1),rotate_hand(sub(p,wrist(-1)))),rotate_hand(n),uv,c,b,w)
    if field:
        # The mirrored hand cage has the same vertex order, with the two
        # wrists offset in depth. Bend only the right hand when the bow is worn.
        def mirror(v):
            return -v[0],v[1],v[2]
        loose=m.groups['StringHand','Complexion'][0]
        def release(p):
            local=mirror(sub(p,wrist(1)))
            # The bow wrist sits 72 mm further forward than its mate. Guide
            # only the concealed forearm back down the tapered bracer axis.
            if local[1]>0:
                axis=sub((-.241,1.134,.035),wrist(-1))
                center=mul(axis,local[1]/axis[1])
                radial=sub(local,center)
                limit=min(1.,.021/max(1e-6,dot(radial,radial)**.5))
                local=mix(local,add(center,mul(radial,limit)),clamp(local[1]/.021))
            return add(wrist(-1),local)
        target=[(release(p),mirror(n)) for p,n,*_ in loose]
        m.morphs['BowHand','Complexion']='Relax',target
    costume(m)
    bow(m)
    target=TOOLS.parent/'art/3d'/('archer_'+style+('_field' if field else '')+'.glb')
    m.write(target)


if __name__=='__main__':
    for style in sys.argv[1:] or STYLES:
        build(style)
        build(style,True)
