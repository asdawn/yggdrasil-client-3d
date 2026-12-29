"""Anatomy, limb frames, hands and footwear for the standing studies."""
from geometry import *

# Shoulder pivot from centre, shoulder height, arm girth, neck, ribs, waist,
# pelvis and lower leg factors. Joint heights below the shoulder are retained.
frames={
    38:(14.68,132.86,.829,.80,.889,.877,.939,.873),
    32:(14.21,133.04,.801,.785,.865,.855,.930,.854),
    16:(14.92,133.15,.847,.815,.887,.871,.932,.887),
    35:(14.41,132.76,.812,.78,.86,.86,.915,.842),
    39:(14.33,132.68,.812,.795,.872,.859,.924,.864),
    34:(15.13,133.12,.88,.857,.919,.917,.947,.90),
}

def torso(m,cloth,lo=84):
    m.partname('Neck')
    k=m.key
    b=1 if m.male else 0
    if b:
        m.loft([[131,9,7,-1],[137,6.95+b,6.2,-1],[142,5.25+b,5.28,-.62],
            [145,4.73+b,5.17,-.37],[148,4.97+b,5.71,.24],[152,5.71+b,6.2,.78]],m.skin,'skin',32,23)
    else:
        shoulder,h,m.girth,n,rib,waist,hip,_=frames[k]
        m.loft([[133,9.11,6.6,-1.25],[137,6.7*n,6.2*n,-1.01],[140,5.56*n,5.52*n,-.77],
          [144.3,4.72*n,5.23*n,-.39],[147,4.98*n,5.86*n,.24],[152,5.7,5.83,.78]],
          m.skin,'skin',36,26)
    m.partname('Torso')
    # Shoulders sit behind the clavicles. The back of the waist curves inward
    # between the rib cage and the posterior volume of the pelvis.
    if b:
        rows=[[82,15.77,10.26,-.6],[89,16.52,11.52,-.91],[104,15.03,10.58,.27],
              [111,15.81,10.94,0],[119,17.66,11.95,-.44],[126,19.2,12.74,-.63],
              [133,20.48,10.69,-1.65],[136.1,19.27,9.16,-1.63],[138.7,13,7.7,-1.16],
              [141.55,6.68,6.18,.02]]
    else:
        rows=[[82,14.72*hip,9.14,-.65],[88,16.39*hip,10.91,-1.53],[94,15.42*hip,9.96,-1.22],
              [99,12.98*hip,8.75,-.28],[104,12.36*waist,8.72*waist,.26],
              [109,12.87*waist,9.10*waist,.51],[114,14.03*rib,9.62*rib,.18],
              [120,15.03*rib,10.62*rib,-.21],[125,15.57*rib,10.35*rib,-.55],
              [130,16.17*rib,9.74*rib,-1.11],[133,shoulder+.7,8.38*rib,-1.24],
              [135.42,shoulder-.18,7.61*rib,-1.32],[137.18,shoulder-2.65,6.81*rib,-1.28],
              [139.13,8.56,6.48*n,-1.21],[140.01,6.46,5.83*n,-.99],[141.18,5.32*n,5.42*n,-.67]]
    prof=PchipInterpolator([r[0] for r in rows],[r[1:] for r in rows])
    def surface(y,a,off=0):
        y,a=np.broadcast_arrays(y,a)
        rx,rz,zc=np.moveaxis(prof(y),-1,0)
        x=(rx+off)*sin(a)
        c=cos(a)
        bust=(1.2 if b else 3.94 if k==38 else 2.87)*np.exp(-((abs(x)-6.15)/6.76)**2-((y-(126 if b else 122.5))/6.27)**2)
        blade=1.26*np.exp(-((abs(x)-8.46)/5.5)**2-((y-128)/8.5)**2)
        z=zc+(rz+off)*c+bust*np.maximum(c,0)-blade*np.maximum(-c,0)
        if not b:
            clavicle=135.42+.19*abs(x)
            z+=np.maximum(0,c)*(.34*np.exp(-((y-clavicle)/.68)**2)-.25*np.exp(-((y-clavicle-1.)/1.2)**2))
        return xyz(x,y,z)
    m.body=surface
    N=48 if b else 64
    a=np.arange(N)[None,:]*tau/N
    if k in (16,39):
        # Collarbones, shoulders and tailored neckline meet along the same edge.
        def neckline(angle):
            return 126.9+.65*cos(2*angle)-2.76*np.exp(-((1-cos(angle))/.08)**2)+.63*sin(angle)**2
        m.neckline=neckline
        top=neckline(a)
        m.grid(surface(lerp(lo,top,np.linspace(0,1,43)[:,None]),a),cloth,'cloth',True)
        ys=lerp(top,141.16,np.linspace(0,1,34)[:,None])
        skin=mix(m.skin,'ba6755',.16*np.exp(-((ys-140)/2)**2))
        m.grid(surface(ys,a),skin,'skin',True)
    else:
        y=np.linspace(max(82,lo),rows[-1][0],40 if b else 58)[:,None]
        m.grid(surface(y,a),cloth,'cloth',True,True)
    for d in signs:
        m.arm[d]=(V(d*(18.74 if b else shoulder),134.26 if b else h,-1.23),
                  V(d*(23.05 if b else 18.72),104.6,-3.35),
                  V(d*(25.95 if b else 22.7),80.02,4.32))
    if not b and k!=38:
        m.partname('Shoulders')
        bare=k in (16,39)
        width=m.girth*(5.23 if bare else 5.96)
        # Join the trapezius to the rounded deltoid, sloping down laterally.
        sweep=PchipInterpolator([0,.23,.57,.77,.92,1],[
            [8.52,139.22,129.2,4.16],[11.61,138.12,127.35,4.57],
            [shoulder-.26,h+3.84,h-6.15,width],[shoulder+width*.48,h+2.79,h-5.72,width*.93],
            [shoulder+width*.85,h+1.73,h-4.33,width*.63],[shoulder+width,h-1.11,h-1.67,.43]])
        x,yt,yb,depth=sweep(np.linspace(0,1,24)).T[:,:,None]
        a=np.arange(28)[None,:]*tau/28
        for d in signs:
            m.grid(xyz(d*x,(yt+yb)*.5+(yt-yb)*.5*cos(a),-1.18+depth*sin(a)),
                m.skin if bare else cloth,'skin' if bare else 'cloth',True,True,flip=d<0)

def panel(m,lo,hi,left,right,c,off=.38,mat='cloth',edging=None):
    y=np.linspace(lo,hi,26)[:,None]
    a=np.linspace(0,1,24 if m.male else 57)
    p=m.body(y,lerp(left(y) if callable(left) else left,right(y) if callable(right) else right,a),off)
    m.grid(p,c,mat)
    if edging:
        for q in (p[:,0],p[:,-1]):m.pipe(q,.21,edging,'edge',6,side=Z)
    return p

def band(m,y,w,c,trim=None,off=.73):
    if not m.male:
        # The belt must enclose the pleats where they gather over the lower back.
        t=np.linspace(y-w/2,y+w/2,18)[:,None]
        a=np.linspace(-pi,pi,89)
        p=m.body(t,a,off+.25+np.maximum(-cos(a),0)**2*.84+(.54 if m.key==32 else 0))
        m.grid(p,c,'leather')
    else:
        p=panel(m,y-w/2,y+w/2,-pi,pi,c,off,'leather')
    if trim:
        for q in (p[0],p[-1]):m.pipe(q,.23,trim,'edge',7,side=Y)
    return p

def legs(m,thigh,boot,top,trim=None,lining=None):
    man=m.male
    scale=1.10 if man else frames[m.key][-1]
    for s in signs:
        gap=(12.7 if man else 9.97) if m.key not in (36,16) else 13.87
        if not man:gap*=.90
        if m.key==38:gap=6.39
        hip=V(s*7.7,88,-.95)
        if not man:hip[0]*=frames[m.key][-2]
        knee=V(s*(gap*.63+3.3),48,2.25-s*1.7)
        ankle=V(s*gap,7.1,-s*3.2)
        m.leg[s]=(hip,knee,ankle)
        # The tall boot, stocking and thigh use shared edges in aqua.footwear.
        if m.key==38:continue
        m.partname('Leg_'+str(s+1))
        # One continuous contour from ankle to hip. The kneecap projects
        # forward, while the calf muscle sits behind the tibia.
        rows=[]
        for y,w,d,z in [(6,3.42,3.82,0),(11,3.03,3.71,0),(20,3.67,4.46,-.62),
             (29,5.13,5.92,-1.31),(34,5.37,6.06,-1.34),(39,4.97,5.48,-1.04),
             (44,4.26,4.77,-.57),(47,4.51,5.11,.04),(49,4.46,5.07,.31),
             (52,4.61,5.23,.29),(58,5.37,6.03,.95),(67,6.7,7.47,1.27),
             (79,7.82,8.94,.31),(88,7.7,8.81,0)]:
            q=lerp(ankle,knee,(y-7.1)/40.9) if y<=48 else lerp(knee,hip,(y-48)/40)
            f=scale if man else np.interp(y,[6,13,31,47,58,82],[.855,.84,scale,scale-.021,scale,frames[m.key][-2]])
            rows.append([y,w*f,d*f,q[2]+z,q[0]])
        m.loft(rows,thigh,'cloth',22,45)
        R=frame(knee-ankle,Z)
        with m.at(ankle,R@np.diag([scale,1,scale])):
            m.partname('Boot_'+str(s+1))
            bootrows=[[-2.76,3.62,4.51],[3.2,3.82,4.51]]
            if top>=20:
                bootrows.extend([[9,3.96,4.72,-.2],[16,5.16,6.28,-.91],[24,6.18,7.12,-1.12]])
            bootrows.append([top,4.33+top*.078,4.86+top*.086,-.74])
            m.loft(bootrows,boot,'leather',22,20)
            if trim:
                for h,r in [(4.9,4.16 if man else 4.84),(top,4.61+top*.08)]:
                    m.loft([[h-1.22,r,r*1.11,-.6],[h+.56,r+.12,r*1.13,-.6]],trim,'edge',24)
                if lining:
                    m.loft([[top-5.4,6.71,7.32,-.6],[top,7.67,8,-.75]],lining,'leather',24)
        foot=[scale,1,scale] if man else [.92,.946,.955]
        with m.at(ankle-Y*7.1,rot(Y,9*s+5)@np.diag(foot)):
            def shoe(rows,c):
                a=np.arange(20)[None,:]*tau/20
                z,w,b,t=np.array(rows).T[:,:,None]
                m.grid(xyz(w*sin(a),(t+b)/2+(t-b)*cos(a)/2,z),c,'leather',True,True,flip=True)
            shoe([[-5.6,2.65,1.46,7.4],[-4,3.83,1.25,10],[0,4.01,1.64,12.5],[3,4.22,1.69,11.4],
                 [9,4.69,1.21,7.4],[14,4.65,.92,5.64],[17,3.81,1.12,5.18],[19.5,1.46,1.67,3.95],[20,.26,2.2,3.31]],boot)
            shoe([[-5.75,2.64,.54,2.59],[-4,3.95,.43,2.26],[0,4.16,.34,2.24],[5,4.46,.22,2.15],
                 [10,4.91,0,1.81],[15,4.92,0,1.74],[18,3.69,.29,1.93],[20.23,1.23,1.22,2.5]],'362632')
            m.loft([[0,3.59,3.34,-1.94],[1.72,3.95,3.53,-1.94]],'362632','leather',16)
            if trim:
                m.pipe([[-4.59,4,5],[-3.16,9.12,5],[0,10.5,5],[3.16,9.12,5],[4.59,4,5]],.45,trim,'edge',8,17,side=Z)

def pose(m,s,elbow,wrist):
    e,w=V(*elbow),V(*wrist)
    if not m.male:
        # Keep the old reach to the prop and preserve both segment lengths.
        # Lower the shoulder before bending the elbow in the original plane.
        shoulder=m.arm[s][0]
        upper=np.linalg.norm(e-V(16.5*s,134.26,-1.23))
        lower=np.linalg.norm(w-e)
        axis=unit(w-shoulder)
        length=np.linalg.norm(w-shoulder)
        u=(length**2+upper**2-lower**2)/(2*length)
        lateral=e-shoulder
        bend=unit(lateral-axis*(lateral@axis))
        e=shoulder+u*axis+bend*np.sqrt(max(0,upper**2-u**2))
    m.arm[s]=m.arm[s][0],e,w

def sewn_sleeve(m,s,color):
    """A continuous sleeve for a softly flexed arm. The fabric bunches
    above the cuff and follows the crook of the elbow without a joint cut."""
    sh,el,wr=m.arm[s]
    a=unit(el-sh); b=unit(wr-el)
    cp=[sh+3.19*Y-1.89*s*X,sh+1.57*Y-.93*s*X,sh-1.21*Y,sh+6*a,sh+15*a,
        el-6*a,el-3.13*a+.28*b,el+1.41*(b-a),el+3.13*b-.28*a,el+6*b,el+12*b,
        wr-6.55*b,wr-5.24*b,wr-4.35*b,wr]
    width=[1.02,4.11,5.95,6.08,5.61,4.93,4.86,4.77,4.92,5.21,4.61,4.15,3.81,3.08,2.93]
    t=np.linspace(0,len(cp)-1,46)
    centers=curve(cp,len(t))
    radii=PchipInterpolator(np.arange(len(cp)),width)(t)[:,None]*m.girth
    tangent=unit(np.gradient(centers,axis=0))
    side=unit(np.cross(X,tangent))
    across=np.cross(tangent,side)
    theta=np.arange(32)[None,:]*tau/32
    fold=1+.034*cos(7*theta+t[:,None]*.23)+.032*sin(3*theta-t[:,None]*.71)
    wave=side[:,None,:]*cos(theta)[...,None]*1.05+across[:,None,:]*sin(theta)[...,None]
    m.grid(centers[:,None,:]+wave*(radii*fold)[...,None],color,'cloth',True,True)

def limb(m,s,sleeve,cuff,mode='long',trim=None):
    sh,el,wr=m.arm[s]
    k=m.key
    size=1.13 if m.male else m.girth
    arm=unit(el-sh); d=unit(wr-el)
    if mode=='long' and arm@d>.58 and k in (34,35,39,32):
        m.partname('Tailored_sleeve_'+str(s+1))
        sewn_sleeve(m,s,sleeve)
        return finish_cuff(m,wr,d,cuff,trim,size)
    m.partname('Upper_arm_'+str(s+1))
    bare=mode in ('bare','glove','draped')
    c=m.skin if bare else sleeve
    mat='skin' if bare else 'cloth'
    start=sh+4.11*Y-X*s*1.32 if m.male else sh+2.92*Y-X*s*2.63
    crest=sh-2.13*arm if m.male else sh+1.38*Y-.91*s*X
    width=([2.12,4.84,5.44,5.13,4.84,4.08,3.88] if bare else [2.73,5.49,6.15,5.92,5.66,4.98,4.49])
    if not m.male:width[:2]=[1.12,3.64] if bare else [1.14,4.02]
    deep=mode=='draped' or (k in (32,35) and mode=='long')
    ctrl=[start,crest,sh+1.71*arm,lerp(sh,el,.37)+Z*.28,lerp(sh,el,.7),el]
    if deep:
        ctrl=ctrl[:3]+[lerp(sh,el,.297)]
        width=width[:3]+[5.31 if bare else 5.56]
    m.pipe(ctrl,np.array(width)*size,c,mat,24,27,depth=1.077,ripple=.0 if bare else .019,twist=.48,side=Z)
    if deep:
        m.partname('Folded_sleeve_'+str(s+1))
        folded_sleeve(m,s,sleeve,mode=='draped')
        return finish_cuff(m,wr,d,cuff,trim,size)
    if k in (36,33,25,35):
        # Match the upper sleeve to the shoulder wrap. Exposed cuffs keep
        # their own fabric colour below the lower edge of the mantle.
        part=m.groups[m.part]
        top={36:'4b5431',33:'662653' if s<0 else sleeve,25:'44434e',35:'28283f'}[k]
        for items in part.values():
            for p,_,colors,*_ in items:
                colors[p[:,1]>1.16]=col(top)
    m.ell(el-.25*Z,np.array([4.05,4.24,4.31])*size*(.95 if bare else 1.076),c,mat,16,11)
    m.partname('Forearm_'+str(s+1))
    if mode in ('bare','rolled'):
        fabric,mat=m.skin,'skin'
        r=[3.9,4.29,4.54,4.03,3.24,2.68,2.41]
    else:
        fabric,mat=sleeve,'cloth'
        r=[4.36,4.88,5.02,4.69,4.26,3.59,3.09]
    m.pipe([el-d*.67,lerp(el,wr,.33)+Z*.48,lerp(el,wr,.63),wr],np.array(r)*size,
           fabric,mat,22,20,depth=1.065,ripple=.02 if mat=='cloth' else 0,side=X)
    if mode in ('rolled','glove'):
        origin=el if mode=='rolled' else lerp(sh,el,.33)
        u=arm if mode=='glove' else d
        width=[5.8,6.71,6.1] if m.male else np.array([5.6,5.95,5.65])*size
        if k!=38:m.pipe([origin-2*u,origin,origin+2*u],width,cuff,'silk',24,6,ripple=.035)
        if not m.male and trim:
            for t in (-1.93,1.96):m.ring(origin+t*u,5.79*size,.23,trim,u)
            if k in (16,38):
                m.pipe([origin-2.3*u,origin+.73*u,origin+3.1*u],
                       np.array([5.71,6.01,5.67])*size,gold if k==38 else cuff,'metal' if k==38 else 'silk',28,9)
                m.ring(origin+u*3.06,5.73*size,.18,light,u)
                m.gem(origin+unit(Z-u*u[2])*(6.16*size),.94,1.56,'3363ab' if k==38 else gold,
                      R=frame(-u,Z))
    if mode not in ('bare','rolled'):finish_cuff(m,wr,d,cuff,trim,size)
    return wr

def finish_cuff(m,wr,d,cuff,trim,size):
    m.pipe([wr-4.78*d,wr-2.23*d,wr+.56*d],np.array([4.14,3.91,3.92])*size,cuff,'silk',24,6,ripple=.033)
    if trim:
        for t in (-4.45,.13):
            m.ring(wr+t*d,3.95*size,.24,trim,d,24,'edge')
    return wr

def hand(m,s,kind='relaxed',tone=None,axis=Y):
    sh,el,wr=m.arm[s]
    skin=tone or m.skin
    mat='skin' if not tone else 'leather'
    size=1.08 if m.male else .905
    d=unit(wr-el)
    m.partname('Hand_'+str(s+1))
    m.ell(wr,[2.58*size,2.75*size,2.59*size],skin,mat,14,10)
    if kind=='grip':
        center=wr+5.7*size*d
        # The fingers are built in a cylindrical grip frame around the actual shaft.
        f=unit(s*X-.12*Z)
        if abs(f@axis)>.9:f=Z
        R=frame(axis,f)@np.diag([s,1,1])
        if m.key==34:
            center=wr+size*unit(V(-.18,-1,.14))*6.35
            R=rot(Z,14)@R
        with m.at(center,R*size):
            m.ell([.42,0,2.16],[3.62,4.42,1.83],skin,mat,16,12)
            m.ell(R.T@(wr-center)/size*.51,[2.74,3.09,2.54],skin,mat,14,10)
            for j in range(4):
                y=3.08-2*j
                m.pipe([[.52,y,2.74],[-1.74,y,2.27],[-2.68,y,1.07],[-2.51,y,-1.66],[-.82,y,-2.17],[.37,y,-1.71]],
                       [1.18,1.1,1.035,.97,.92,.73],skin,mat,10,15)
            m.pipe([[2.45,.8,1.65],[2.93,3.1,.1],[1.66,3.27,-1.92],[-.54,2.66,-2.97]],
                 [1.76,1.51,1.21,.92],skin,mat,10,13)
        return center
    if not m.male and kind=='cup':
        d=unit(V(-.80,.17,.62))
    normal=Y if kind=='cup' else Z if kind=='wave' else s*X
    R=frame(-d,normal)
    with m.at(wr,R*size):
        m.loft([[-8.2,2.97,1.29],[-6,3.91,1.63],[-3.63,3.65,1.97],[0,2.57,2.04],[1,2.42,1.94]],skin,mat,18,12)
        for i,x in enumerate([2.77,.91,-.92,-2.67]):
            reach=[7.23,8.32,7.67,5.97][i if s>0 else 3-i]
            curl=1.4 if kind=='wave' else 2.1 if kind=='cup' and not m.male else -3.12 if kind=='cup' else -2.05
            spread=1.66 if kind=='wave' else 1.02
            end=[x*spread,-7.2-reach,curl]
            m.pipe([[x*.89,-6.66,.08],[x,-8.44,.31],[x*(spread*.5+.5),-7.22-reach*.56,curl*.21],end],
                   [1.05,.92,.81,.67],skin,mat,9,11)
            m.ell(end,[.67,.75,.65],skin,mat,9,6)
        m.pipe([[s*2.39,-2,0],[s*3.59,-4.54,-.51],[s*4.28,-6.95,-1.72],[s*4.11,-9,-2.74]],
            [1.58,1.44,1.01,.79],skin,mat,10,13)
    return wr+d*size*7

def coin_hand(m,s):
    """Precision grip. The index and thumb meet opposite sides of the rim."""
    _,el,wr=m.arm[s]
    m.partname('Hand_'+str(s+1))
    r=rot(Z,-14)@rot(Y,12)@rot(X,8)
    skin=m.skin
    with m.at(wr,r):
        m.loft([[-1.1,2.31,1.77,-.31],[.36,2.41,1.81],[2.98,3.11,1.76,.04],
                [5.76,3.52,1.33,.1],[6.76,3.27,1.05,-.24],[7.15,2.51,.74,-.43]],skin,'skin',22,17)
        def finger(points,w):
            m.pipe(points,np.array([1.12,1,.89,.82,.74])*w,skin,'skin',12,20,side=X)
            m.ell(points[-1],[.748*w]*3,skin,'skin',12,8)
        for i in range(3):
            x=-2.62+i*1.64
            finger([[x,5.88,.21],[x-.22,7.41+.38*i,.31],[x-.3,8.31+.48*i,-1.01],
                    [x,7.09+.29*i,-2.46],[x+.39,5.53+.24*i,-2.42]],.81+.026*i)
        finger([[2.31,6,.26],[2.13,8.4,-.57],[1.37,10.97,-1.44],
                [.32,12.47,-1.33],[-.45,12.88,-.89]],.907)
        m.ell([2.49,3.58,.48],[1.67,2.62,1.26],skin,'skin',16,11,rot(Z,-22))
        finger([[2.4,3.29,.32],[3.79,5.2,1.19],[4.31,7.41,1.46],
                [3.55,9.39,1.18],[2.84,10.02,.81]],1.09)
        m.ell([3.37,9.53,1.8],[.51,.73,.13],'f5b29f','silk',10,7,rot(Z,36))
    return wr+r@V(1.37,12.27,0),r

def folded_sleeve(m,s,color,puffed):
    """Round the outside of a deep elbow bend. Sweep about the normal of its
    flexion plane, including a small contraction of the inside folds."""
    sh,el,wr=m.arm[s]
    a=unit(el-sh); b=unit(wr-el)
    pivot=unit(np.cross(a,b))
    angle=np.arccos(np.clip(a@b,-1,1))
    lo=-np.linalg.norm(el-sh)*.719
    hi=np.linalg.norm(wr-el)
    radius=([4.68,5.85,5.62,4.42,3.96,3.79,3.74,3.97,4.18,3.52,3.08,2.68] if puffed
            else m.girth*np.array([5.64,5.86,5.52,5.08,4.92,4.72,4.67,4.88,5.06,4.24,3.77,3.03]))
    sizes=PchipInterpolator([lo,lo*.78,lo*.6,-6,-2,0,2,4,8,15,hi-5,hi],radius)
    t=np.r_[np.linspace(lo,-3,20),np.linspace(-2.8,2.8,25),np.linspace(3,hi,25)][:,None]
    centers=el+np.minimum(t,0)*a+np.maximum(t,0)*b
    centers+=np.maximum(0,3-abs(t))**2/12*(b-a)
    beta=angle*(np.clip(t,-3,3)/6+.5)
    outward=np.cross(a,pivot)*cos(beta)+a*sin(beta)
    theta=np.arange(36)[None,:]*tau/36
    waves=cos(7*theta+.091*t)*(.027+(.052 if puffed else 0)*np.exp(-((t+15)/6)**2))
    gather=np.exp(-(t/6.1)**2)*(.029*sin(t*2.36+.68*sin(theta))-.15*np.maximum(0,-cos(theta)))
    r=sizes(t)*(1+waves+gather)
    path=centers[:,None]+(r*cos(theta))[...,None]*outward[:,None]+(r*sin(theta))[...,None]*pivot
    m.grid(path,color,'silk' if puffed else 'cloth',True,True)
