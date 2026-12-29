"""A crowned kite shield with a raised winged blade and a leather-lined reverse."""
from cast_mesh import add, sub, unit, cross
from cast import BRASS, GOLD, PALE, SIDE
from heraldry import embroidery


# Half-profile of the existing guard, from the foot to the central ridge.
PROFILE=[(0,-.405),(.072,-.346),(.188,-.232),(.237,-.141),(.269,-.041),
         (.288,.074),(.296,.208),(.289,.237),(.22,.245),
         (.145,.268),(.083,.298),(0,.331)]
OUTLINE=PROFILE+[(-x,y) for x,y in PROFILE[-2:0:-1]]


def depth(x,y):
    return -.053*(x/.296)**2-.022*(y/.405)**2


def plate(m,bone,center):
    # Each row is a concentric ring. Roll the rim around the edge, then
    # inset a second gilded line between the shadow groove and the face.
    rows=[(.29,.017,"leather:503733"),(.61,.017,"leather:553932"),
          (.85,.017,"leather:412e2a"),(.877,.012,BRASS),(.904,.012,GOLD),
          (.914,.018,BRASS),(.964,.018,"gold:966a3c"),(.994,.026,GOLD),
          (1.,.044,BRASS),(1.,.061,"gold:674a31"),(.99,.071,BRASS),
          (.971,.078,PALE),(.918,.078,GOLD),(.906,.072,BRASS),
          (.897,.065,"gold:79511f"),(.869,.072,PALE),(.855,.067,BRASS),
          (.644,.066,"escutcheon:ffffff"),(.376,.066,"escutcheon:ffffff")]
    start=len(m.verts)
    joint=m.joints[bone][0]
    def vertex(x,y,z,tint):
        i=len(m.verts)
        m.verts.append(add(center,(x,y,depth(x,y)+z)))
        m.norms.append((0.,0.,0.))
        m.rgb.append(tuple((c/255)**2.2 for c in bytes.fromhex(tint)))
        m.bones.append((joint,0,0,0))
        m.weights.append((1.,0.,0.,0.))
        m.uv[i]=(.5+x/.594,(.323-y)/.709)
        return i

    def triangle(material,a,b,c):
        m.parts.setdefault(material,[]).append((a,b,c))
        n=unit(cross(sub(m.verts[b],m.verts[a]),sub(m.verts[c],m.verts[a])))
        for i in (a,b,c):
            m.norms[i]=add(m.norms[i],n)

    back=vertex(0,0,.017,"513931")
    front=vertex(0,0,.066,"ffffff")
    n=len(OUTLINE)
    for i,(radius,z,tone) in enumerate(rows):
        material,tint=tone.split(":")
        row=[vertex(x*radius,y*radius,z,tint) for x,y in OUTLINE]
        for j in range(n):
            k=(j+1)%n
            if i==0:
                triangle(material,back,row[k],row[j])
            else:
                triangle(material,prev[j],prev[k],row[j])
                triangle(material,prev[k],row[k],row[j])
        prev=row
    for j in range(n):
        triangle("escutcheon",front,prev[j],prev[(j+1)%n])
    for i in range(start,len(m.verts)):
        m.norms[i]=unit(m.norms[i])
    m.textures["escutcheon"]=embroidery("shield","swordswoman" if m.woman else "shield")


def shield(m,bone,h):
    center=add(h,(.046,0,.131))
    plate(m,bone,center)
    def at(x,y,z):
        return add(center,(x,y,z+depth(x,y)))

    # Brass flanges meet the same vertical grip used by the gloved fingers.
    m.limb(bone,m.hide,add(h,(0,-.083,0)),add(h,(0,.083,0)),.021)
    for s in SIDE:
        y=s*.079
        m.limb(bone,BRASS,add(h,(0,y,0)),at(0,y,.023),.016)
        m.oval(bone,GOLD,add(h,(0,y,0)),(.025,.017,.025),8,4)
        m.oval(bone,BRASS,at(0,y,.009),(.047,.037,.016),10,4)
        m.tube(bone,"leather:794730",[at(x,y,.016) for x in [-.217,-.12,0,.12,.217]],.018,6)
        for sign in SIDE:
            m.oval(bone,GOLD,at(sign*.185,y,-.001),(.011,.011,.007),7,3)
        for x,v in [(.078,-.317),(.229,-.105),(.272,.191)]:
            m.oval(bone,PALE,at(s*x,v,.079),(.009,.009,.007),7,3)
        for i in range(3):
            y=.028-.057*i
            end=.224-.032*i
            m.sweep(bone,GOLD if i!=1 else PALE,
                    [(*at(s*x,y+rise,.065+thick*.44),thick,w) for x,rise,thick,w in [
                        (.014,0,.008,.012),(.088,.025,.013,.026),
                        (end*.73,.064,.01,.021),(end,.115,.001,.001)]],6)
    m.band(bone,PALE,[(*at(0,v,.065+d*.44),w,d) for v,w,d in [
           (-.287,.002,.002),(-.081,.028,.012),(.056,.036,.018),
           (.167,.028,.014),(.248,.002,.002)]],6)
    m.oval(bone,BRASS,at(0,-.006,.09),(.053,.062,.019),8,5)
    m.oval(bone,"gold:e44966" if m.woman else "gold:559ddc",at(0,-.006,.104),(.034,.044,.018),6,4)
