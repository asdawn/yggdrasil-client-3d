"""Casting implements for the two playable mage rigs, in bind metres."""
from math import sin, cos, tau, exp
from cast_mesh import X, UP, add, sub, mul, cross, unit
from cast import SIDE, PALE, GOLD, BRASS, STEEL


def crystal(m,bone,center):
    # Separate normals per facet retain the specular cuts at field distance.
    levels=[(-.105,0),(-.054,.041),(-.02,.056),(.036,.051),(.066,.038),(.105,0)]
    colours=("3277bb","a2e2f3","568cd0")
    joint=m.joints[bone][0]
    faces=m.parts.setdefault("gem",[])
    def facet(a,b,c,colour):
        i=len(m.verts)
        normal=unit(cross(sub(b,a),sub(c,a)))
        rgb=tuple((v/255)**2.2 for v in bytes.fromhex(colour))
        for p in (a,b,c):
            m.verts.append(add(center,p))
            m.norms.append(normal)
            fall=.38+.61*min(1.,abs(p[1])/.061)
            m.rgb.append(tuple(v*fall for v in rgb))
            m.bones.append((joint,0,0,0))
            m.weights.append((1.,0.,0.,0.))
        faces.append((i,i+1,i+2))

    for i,(y,r) in enumerate(levels):
        points=[(r*cos(a*tau/8.),y,-r*sin(a*tau/8.)) for a in range(8)]
        if i:
            for j in range(8):
                k=(j+1)%8
                if levels[i-1][1]:
                    facet(prev[j],prev[k],points[j],colours[(j+i)%3])
                if r:
                    facet(prev[k],points[k],points[j],colours[(j+i+1)%3])
        prev=points


def armillary(m,bone,top):
    m.ring(bone,GOLD,top,.161,.009,X,UP,36)
    m.ring(bone,STEEL,top,.143,.005,unit((.8,.52,0)),unit((-.1,.24,1)),28)
    m.ring(bone,PALE,top,.136,.005,unit((.74,-.62,0)),unit((.22,.29,1)),28)
    crystal(m,"SpellFocus",top)
    for s in SIDE:
        # Opposed bearings tie the rotating circles to the outer cage.
        m.sweep(bone,GOLD,[(*add(top,(s*x,0,0)),r,r) for x,r in [
            (.114,.003),(.145,.017),(.16,.019),(.185,.001)]],7)
        m.sweep(bone,PALE,[(*add(top,(0,s*y,0)),r,r) for y,r in [
            (.066,.002),(.101,.021),(.142,.008),(.16,.019),(.188,.001)]],7)
        for y in SIDE:
            m.tube(bone,BRASS,[add(top,(s*x,y*h,0)) for x,h in [
                (0,.154),(.042,.127),(.084,.125),(.132,.089)]],[.009,.005,.004,.002],5)


def crescent(m,bone,top):
    # The crescent and the raised inner edge follow the same continuous arc.
    arc=[tau*i/40. for i in range(17,44)]
    for r,material,z,w in [(.139,PALE,0,.022),(.124,STEEL,.008,.011)]:
        points=[add(top,(r*cos(a),r*sin(a),z)) for a in arc]
        m.tube(bone,material,points,[.001+w*sin(i*tau/52.) for i in range(27)],7)
    for s in SIDE:
        m.tube(bone,GOLD,[add(top,(s*x,y,0)) for x,y in [
            (.0,-.139),(.045,-.1),(.066,-.064),(.063,-.018),(.047,.012)]],
            [.018,.012,.007,.006,.001],6)
        m.sweep(bone,STEEL,[(*add(top,(s*x,y,0)),w,d) for x,y,w,d in [
            (.026,-.13,.012,.009),(.095,-.117,.021,.01),
            (.155,-.07,.013,.007),(.177,-.021,.001,.002)]],6)
    # The moon pearl has a broad luminous core, a shaded rim and a narrow
    # band of blue across the lower hemisphere. Keep its silhouette round.
    start=len(m.verts)
    m.oval("SpellFocus","gem:ffffff",top,.053,18,10)
    for i in range(start,len(m.verts)):
        x,y,z=mul(sub(m.verts[i],top),1/.053)
        core=abs(z)**1.75
        glint=exp(-((y+.37+.32*x)/.17)**2)
        m.rgb[i]=(.085+.56*core+.16*glint,.21+.52*core+.23*glint,.68+.3*core)
    m.band(bone,PALE,[(*add(top,(0,y,0)),w,w) for y,w in [
        (-.128,.019),(-.104,.009),(-.066,.018),(-.047,.013)]],7)


def staff(m,bone,h):
    moon=m.output=="moon"
    top=add(h,(-.083,.62,.08) if moon else (-.088,.602,.086))
    # The gem and the projectile origin share a single palm-relative joint.
    m.joint("SpellFocus",bone,top)
    axis=unit(sub(top,h))
    def shaft(tone,rows,sides=9):
        m.sweep(bone,tone,[(*add(h,mul(axis,t)),r,r) for t,r in rows],sides)
    metal=PALE if moon else GOLD
    end=-.67 if moon else -.29
    stem=STEEL if moon else "leather:422335"
    grip="steel:405688" if moon else "leather:633f48"
    shaft(stem,[(end,.014),(-.168,.015),(.11,.014),(.33,.015),(.451,.021),(.49,.011)],10)
    shaft(grip,[(-.113,.016),(-.089,.018),(0,.017 if moon else .019),(.09,.018),(.113,.016)])
    for s in SIDE:
        shaft(metal,[(s*t,w) for t,w in [(.088,.017),(.1,.022),(.112,.023),(.118,.015)]])
    shaft(metal,[(end-.033,.002),(end,.022),(end+.012,.019),(end+.042,.016)])
    shaft(metal,[(.284,.016),(.3,.022),(.327,.015)])
    shaft(metal,[(.372,.016),(.38,.026),(.399,.019),(.424,.031),(.452,.038),(.484,.017)])
    shaft("steel:385085",[(.413,.027),(.431,.034),(.446,.038)])
    # Bridge the tilt of the shaft to the vertical ornament.
    mount=.139 if moon else .161
    m.limb(bone,metal,add(h,mul(axis,.439)),add(top,(0,-mount,0)),.026,.02)
    across=unit(cross(axis,UP))
    for s in SIDE:
        m.tube(bone,metal,[add(add(h,mul(axis,t)),mul(across,s*w)) for t,w in [
               (.299,.017),(.338,.026),(.378,.022),(.432,.056),(.478,.079)]],
               [.001,.005,.009,.008,.001],6)
    if moon:
        crescent(m,bone,top)
    else:
        armillary(m,bone,top)
