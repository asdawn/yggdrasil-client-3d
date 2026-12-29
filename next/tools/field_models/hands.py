"""Hand poses for the original starter cast. All dimensions are in bind metres.

One small mesh carries a relaxed target for each hand that holds a grip. Its grip and relaxed
surfaces have identical vertex, joint and material ordering. Body LODs stay
independent of this shape key.
"""
from cast_mesh import Model, X, Z, UP, add, mul, unit, cross, lerp
from cast import side, SIDE


def grip_axis(role):
    if role=="wizard":
        return unit((-.088,.602,.086))
    if role=="moon":
        return unit((-.088,.662,.086))
    if role=="assassin":
        return unit((0,-.062,.09))
    return unit((-.42,-.57,.74))


def palm(actor,mesh,s,holding):
    bone=side(s)+"Hand"
    wrist=actor.joints[side(s)+"Forearm"][2]
    center=actor.hands[s]
    role=actor.output
    glove=actor.soldier or role=="assassin"
    leather="leather:775040" if actor.soldier else "leather:654645"
    surface=leather if glove else actor.skin
    leather_edge="leather:91613c" if actor.soldier else "leather:734744"
    narrow=.918 if actor.woman else 1.
    along=grip_axis(role) if holding else Z
    if holding and actor.soldier and s>0:
        along=UP
    tangent=unit(cross(X,along))
    across=unit(cross(along,tangent))
    # The index points along the shaft. For the free hand the same local
    # coordinate runs across the knuckles from the little finger to the index.
    def p(d,u,f):
        return add(center,add(mul(along,u*narrow),add(mul(across,s*d),mul(tangent,f))))

    def strip(col,points,width,n=7):
        mesh.tube(bone,col,[p(*point) for point in points],[r*narrow for r in width],n)

    radius=.021 if actor.soldier else .017 if role=="moon" else .018
    # Blend the bracer/glove to the palm, closing the round cut at the wrist.
    start=lerp(wrist,center,.79)
    end=p(.027,0,-.018) if holding else p(0,0,-.02)
    mesh.sweep(bone,surface,[(*start,.026,.027,.84),
              (*lerp(start,end,.52),.028,.029,.43),(*end,.033,.036)],10)
    # Taper the palm across the metacarpals. A closed hand sits alongside
    # the centreline, leaving the middle of the fist free for the shaft.
    if holding:
        rows=[(-.042,.001,.019),(-.034,.014,.033),(-.012,.019,.041),
              (.017,.021,.041),(.035,.018,.036),(.043,.009,.019)]
    else:
        rows=[(-.042,.002,.018),(-.034,.011,.034),(-.012,.018,.044),
              (.017,.019,.044),(.035,.015,.037),(.043,.004,.026)]
    first=len(mesh.verts)
    mesh.band(bone,surface,[(0,u*narrow,0,a*narrow,b*narrow) for u,a,b in rows],12)
    rest=p(radius+.012,0,-.009) if holding else p(0,0,-.002)
    def turn(v):
        return add(mul(across,v[0]),add(mul(along,v[1]),mul(tangent,v[2])))
    for j in range(first,len(mesh.verts)):
        mesh.verts[j]=add(rest,turn(mesh.verts[j]))
        mesh.norms[j]=turn(mesh.norms[j])
    for j,u in enumerate([.031,.011,-.009,-.028]):
        # Proximal, middle and terminal phalanges. The distal pads curl onto
        # the far side of the handle. Avoid flat cuts at the finger tips.
        length=[.99,1.08,.94,.78][j]
        r=[.0106,.0107,.010,.0089][j]
        if holding:
            a=radius+.009
            curve=(1.45-j)*.002
            tip=.010-.012*length
            points=[(a+.005,u,-.004),(a+.004,u,.011),(a,u+curve,.021),(.011,u+curve,a),
                    (-.004,u,a+.003),(-.016,u-curve,a),(-a,u-curve,.014),
                    (-a-.001,u,tip),(-a+.001,u,tip-.005)]
        else:
            q=(1.4-j)*.003
            curl=.021+.005*j
            points=[(.004,u,.021),(.005,u,.034),(.005,u,.048),
                    (.002,u+q*.42,.034+.032*length),(-.004,u+q*.55,.034+.043*length),
                    (-.012,u+q*.7,.034+.055*length),(-.018,u+q,.034+.062*length),
                    (-curl,u+q,.034+.069*length),(-curl-.004,u+q,.034+.07*length)]
        strip(surface,points,[r*v for v in [1.22,1.12,.99,1.01,.91,.94,.82,.74,.39]])
        if glove:
            strip(leather_edge,points[1:3],[r*1.14,r*1.02],6)
        else:
            # Low-contrast nail beds on the final segment, following its tangent.
            off=(-r*.63,0,0) if holding else (r*.44,0,r*.44)
            strip("skin:e8b5a2",[add(v,off) for v in points[6:]],[.002,.0035,.0017],6)
        # Knuckles continue each finger onto the back of the hand.
        d=radius+.026 if holding else .016
        top=points[1] if holding else points[0]
        if glove:
            strip(surface,[(d-.008,u*.73,-.021),(d-.004,u*.94,.002),top],
                  [r*.44,r*.94,r*.84],6)
    if holding:
        thumb=[(.031,.016,-.024),(.018,.034,-.028),(-.006,.042,-.027),
               (-.031,.043,-.009),(-.039,.036,.011),(-.033,.024,.027),(-.029,.018,.032)]
    else:
        thumb=[(-.006,.024,-.021),(-.008,.034,-.012),(-.016,.047,-.001),
               (-.026,.054,.012),(-.033,.057,.026),(-.037,.056,.039),(-.038,.056,.043)]
    strip(surface,thumb,[.023,.021,.016,.014,.012,.01,.005],9)
    if glove:
        strip(leather_edge,thumb[3:5],[.0146,.0125],7)
        # A turned seam and a raised leather welt run down the hand's back.
        d=radius+.03 if holding else .018
        strip(leather_edge,[(d-.005,-.032,-.008),(d,0,-.011),(d-.004,.034,-.008)],
              [.0025,.003,.0025],6)


def hands(actor):
    loose=Model()
    loose.joints=actor.joints
    start=len(actor.verts)
    dual=actor.soldier or actor.output=="assassin"
    targets={}
    for s in SIDE:
        begin=len(loose.verts)
        palm(actor,actor,s,s<0 or dual)
        palm(actor,loose,s,False)
        if s<0 or dual:
            targets["Relax" if s<0 else "RelaxLeft"]=slice(begin,len(loose.verts))
    assert actor.bones[start:]==loose.bones and actor.weights[start:]==loose.weights
    assert all([(a-start,b-start,c-start) for a,b,c in faces]==loose.parts[key]
               for key,faces in actor.parts.items())
    actor.section("Hands")
    # Disjoint target deltas keep the off hand independent of the main hand.
    actor.shapes["Hands"]={}
    for name,segment in targets.items():
        verts=actor.verts[start:]
        norms=actor.norms[start:]
        verts[segment],norms[segment]=loose.verts[segment],loose.norms[segment]
        actor.shapes["Hands"][name]=(verts,norms)
