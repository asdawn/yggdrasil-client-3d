"""Interleaved starter pauldrons. A plate follows the collar and falls onto the
outside of the moving arm. Overlapping rims share a profile with the shell.
"""
from math import cos, sin, tau
from cast_mesh import add, mul, sub, unit, cross, lerp
from cast import side, GOLD, PALE, BRASS


def shell(model,s,tint,trim,rows,*,fall,tip,ripple=0,n=16):
    # Cross sections are [edge colour, rise, offset, width, depth]. The inner
    # collar does not move as far as the outside when the upper arm rises.
    bone=side(s)+"UpperArm"
    joint,parent,origin=model.joints[bone]
    link=model.joints[parent][0]
    base=len(model.verts)
    indices=[]
    for i,(rim,y,offset,width,depth) in enumerate(rows):
        finish=rim if isinstance(rim,str) else trim if rim else tint
        kind,_,tone=finish.partition(":")
        color=tuple((x/255)**2.2 for x in bytes.fromhex(tone))
        faces=model.parts.setdefault(kind,[])
        fraction=i/(len(rows)-1)
        for j in range(n):
            a=tau*j/n
            outward=cos(a)*s
            lip=max(0,outward)**6
            pointed=max(0,sin(a))**6
            flute=cos(6*a)
            radius=1+ripple*flute*(1-.62*fraction)
            height=y-fall*outward*(1.-fraction*.52)
            height-=(.56*pointed+lip)*tip*(1.-fraction)
            height+=ripple*.11*flute
            p=(s*offset+width*radius*cos(a),height,-depth*radius*sin(a))
            model.verts.append(add(origin,p))
            model.norms.append((0.,0.,0.))
            model.rgb.append(mul(color,.78+.18*fraction+.04*flute))
            model.bones.append((joint,link,0,0))
            weight=max(0.,-outward)*.14*fraction
            model.weights.append((1.-weight,weight,0,0))
            if i:
                u,v=base+n*(i-1)+j,base+n*(i-1)+(j+1)%n
                triangles=[(u,v,u+n),(v,v+n,u+n)]
                faces.extend(triangles)
                indices.extend(triangles)
    for j in range(1,n-1):
        u=base+n*(len(rows)-1)
        triangles=[(base,base+j+1,base+j),(u,u+j,u+j+1)]
        faces.extend(triangles)
        indices.extend(triangles)
    for a,b,c in indices:
        normal=unit(cross(sub(model.verts[b],model.verts[a]),sub(model.verts[c],model.verts[a])))
        for i in [a,b,c]:
            model.norms[i]=add(model.norms[i],normal)
    for i in range(base,len(model.verts)):
        model.norms[i]=unit(model.norms[i])


def shoulder(model,s):
    bone=side(s)+"UpperArm"
    origin=model.joints[bone][2]
    def at(x,y,z):
        return add(origin,(s*x,y,z))

    if model.soldier:
        # Keep the sword arm light. The taller left cap overlaps the deflecting
        # lames; the free space under the armpit is deliberately left empty.
        tall=s>0
        wide=.119 if model.woman else .136
        metal=model.plate
        for i in range(2 if tall else 1):
            y=-.06+.044*i
            w=wide-.03+.012*i
            shell(model,s,metal,BRASS,
                  [(0,y-.017,.041,w*.84,.09),(1,y-.015,.041,w,.107),
                   (1,y-.005,.04,w,.108),(0,y-.004,.04,w*.99,.108),
                   (0,y+.059,.035,w*.91,.098)],
                  fall=.024,tip=.019,n=12)
        lift=.027 if tall else .002
        shell(model,s,metal,GOLD,
              [(0,-.04,.021,wide*.91,.113),(1,-.036,.022,wide,.125),
               (1,-.026,.022,wide+.004,.129),(0,-.021,.021,wide,.128),
               (0,.019+lift,.009,wide-.01,.112),(0,.049+lift,-.012,wide*.71,.079),
               (0,.069+lift,-.039,.048,.046),(0,.071+lift,-.046,.021,.027)],
              fall=.035,tip=.029,ripple=.028,n=18)
        model.tube(bone,PALE,[at(-.064,.073+lift,0),at(-.018,.061+lift,.065),
                   at(.022,.027+lift,.113),at(.021,-.031,.131)],[.003,.008,.007,.002],6)
        model.gemstone(bone,GOLD,at(.021,.003,.122),.029,.042,.013)
        model.gemstone(bone,"gem:177ac4",at(.021,.003,.134),.014,.025,.008)
        if tall:
            model.tube(bone,GOLD,[at(-.035,.088,-.052),at(.045,.076,-.057),
                       at(.105,.044,-.049),at(.147,-.032,-.018)],.006,6)
            model.sweep(bone,metal,[(*at(.019,.019,-.019),.049,.047),
                        (*at(.101,.052,-.03),.028,.053),(*at(.151,.073,-.051),.002,.005)],7)
            model.tube(bone,PALE,[at(.029,.057,.018),at(.101,.073,.017),
                       at(.151,.074,-.05)],[.007,.004,.001])
        return

    if model.output=="assassin":
        # Match the sleeve opening to its 13-sided section, below the guard.
        joint=model.joints[side(s)+"Forearm"][2]
        model.sweep(bone,"silk:752135",[(*lerp(origin,joint,t),.078,.083) for t in [.42,.475]],13)
        model.sweep(bone,BRASS,[(*lerp(origin,joint,t),.077,.083) for t in [.472,.49]],13)
        if s<0:
            shell(model,s,"leather:583d38",BRASS,
                  [(0,-.054,.018,.079,.086),(1,-.046,.018,.092,.103),
                   (1,-.04,.018,.092,.104),(0,-.037,.018,.091,.103),
                   (0,.018,0,.09,.088),(0,.049,-.024,.055,.061)],
                  fall=.028,tip=.019,n=12)
            model.tube(bone,"silk:a42638",[at(-.044,.052,.048),at(.011,.037,.081),
                       at(.058,-.023,.083),at(.067,-.076,.071)],[.012,.022,.017,.007],6)
            return
        for i in range(3):
            y=-.085+.052*i
            shell(model,s,"steel:756379" if i==2 else "leather:60414a",BRASS,
                  [(0,y-.014,.032,.089,.091),(1,y-.012,.033,.108,.105),
                   (1,y-.006,.031,.109,.105),(0,y,.028,.105,.104),
                   (0,y+.046,-.008,.087,.091),(0,y+.052,-.015,.046,.048)],
                  fall=.039,tip=.031,n=12)
            model.oval(bone,GOLD,at(.016,y+.006,.106),.009,6,3)
        return

    moon=model.output=="moon"
    high=(s<0) if moon else (s>0)
    drop=.018 if high else .051
    color="silk:e1e0dc" if moon else "silk:455991"
    border=GOLD if moon else BRASS
    # Pleat, lining and fine edging occupy a single cloth shell.
    edge=[(0,-drop-.029,.021,.099,.098)]
    if moon:
        # The blue lining and the outer stole share both sides of the seam.
        # A separate inner cap would emerge through the fabric at the back.
        edge=[(0,-drop-.062,.018,.091,.098),(1,-drop-.058,.022,.102,.108),
              ("silk:465f90",-drop-.032,.023,.104,.109)]
    shell(model,s,color,border,edge+
          [(1,-drop-.027,.022,.108,.113),
           (1,-drop-.019,.021,.108,.114),(0,-drop-.017,.02,.107,.114),
           (0,.017,-.004,.104,.098),(0,.054,-.044,.094,.089),
           (0,.075,-.078,.056,.049),(0,.081,-.091,.026,.029)],
          fall=.031,tip=.034,ripple=.045,n=18)
    model.tube(bone,border,[at(-.087,.086,.028),at(-.048,.066,.08),
               at(.016,.015,.102),at(.069,-drop-.025,.091)],[.003,.006,.005,.002])
    if high:
        model.gemstone(bone,GOLD,at(-.017,.013,.103),.026,.038,.014)
        model.gemstone(bone,"gem:8acbfa",at(-.017,.015,.117),.013,.024,.008)
