"""Reduce the catalogue props for the caster's articulated left palm."""
import csv
from item_mesh import Item, X, Y, add, mul, G, B, L
from item_relics import book, ornament
from items import TABLE, staff
from rig_mesh import sub, unit


class WornItem(Item):
    # Preserve the silhouette and use fewer sides on the fine inner links.
    def ring(self,c,o,r,w=.008,u=X,v=Y,n=28):
        if self.key=="gear.16" and r==.055:
            # Orient each link along the tangent of the hanging chain.
            i=round(o[0]/.066)
            u=unit((1.,-.394*i,0.))
            v=unit((-.71*u[1],.71*u[0],.7 if i%2 else -.7))
        super().ring(c,o,r,w,u,v,10 if r<.09 else min(n,24))

    def curve(self,c,points,r,n=6,loop=False):
        super().curve(c,points,r,min(5,n),loop)

    def polish(self,key):
        if key==13:
            # Vary the crystal cuts and keep the low facets cooler than the tip.
            for face in self.sections["Gem"][2]["gem"]:
                for i in face:
                    y=self.verts[i][1]
                    nx,ny,nz=self.norms[i]
                    sun=max(0.,.73*nz-.48*nx+.46*ny)
                    edge=.92*min(1.,abs(y)/.15)
                    self.rgb[i]=(.011+.11*edge+.52*sun**9,
                                 .12+.31*edge+.46*sun**3,.33+.35*edge+.32*sun)
            return
        self.part("Binding")
        for s in (-1,1):
            if key==16:
                # The links end in two cast eyes on the rim.
                self.tube(G,(s*.16,.15,.039),(s*.235,.216,.017),.028,.015,8)
                self.ring(G,(s*.235,.22,.017),.029,.011,X,(0,.58,.82),9)
                self.tube(L,(s*.16,.15,.047),(s*.16,.15,.071),.026,.013,6)
                self.tube(L,(s*.203,-.006,.047),(s*.203,-.006,.069),.019,.009,5)
                continue
            # Gilt corners follow the two open leaves. The inner trim leaves
            # a clear margin around both the ink and the sun engraving.
            self.tube(B,(s*.508,-.329,.115),(s*.508,.329,.115),.005,n=5)
            for t in (-1,1):
                self.tube(B,(s*.508,t*.332,.115),(s*.066,t*.332,.115),.005,n=5)
                self.curve(G,[(s*.43,t*.366,.111),(s*.547,t*.366,.111),
                              (s*.547,t*.257,.111)],[.006,.015,.006],5)
                self.tube(L,(s*.5,t*.322,.115),(s*.5,t*.322,.128),.026,.012,4)
        if key==16:
            self.ring(L,(0,0,.047),.216,.007,n=28)
            self.tube(G,(0,-.22,.038),(0,-.22,.068),.048,.025,6)
        else:
            for y in (-.352,.368):
                self.tube(G,(-.04,y,.143),(.04,y,.143),.017,n=6)


def relics(actor,palm):
    with TABLE.open(encoding="utf-8-sig",newline="") as source:
        guide={row["美术键"]:row for row in csv.DictReader(source)}
    if actor.output=="wizard":
        props=[(13,staff,"HandRelic","OffHand",.223,(.046,-.019,.142)),
               (16,ornament,"ArcaneSeal","OffSeal",.217,(-.162,.052,.12))]
    else:
        props=[(14,book,"HandRelic","OffHand",.22,(.076,-.019,.112))]
    for key,recipe,bone,mesh,height,offset in props:
        item=WornItem(guide[f"gear.{key}"])
        recipe(item,key)
        item.polish(key)
        anchor=add(actor.hands[1],offset)
        actor.joint(bone,palm,anchor)
        index=actor.joints[bone][0]
        low=list(map(min,zip(*item.verts)))
        high=list(map(max,zip(*item.verts)))
        center=mul(add(low,high),.5)
        scale=height/(high[1]-low[1])
        start=len(actor.verts)
        actor.verts.extend(add(anchor,mul(sub(v,center),scale)) for v in item.verts)
        actor.norms.extend(item.norms)
        actor.rgb.extend(item.rgb)
        actor.bones.extend([(index,0,0,0)]*len(item.verts))
        actor.weights.extend([(1.,0.,0.,0.)]*len(item.verts))
        for _,_,materials in item.sections.values():
            for finish,faces in materials.items():
                # Share the cast's metal and cloth surfaces. The seal's enamel
                # and the pages take their colour directly from vertex paint.
                family={"paper":"folio","linen":"folio","leather":"folio",
                        "enamel":"folio","steel":"gold"}.get(finish,finish)
                target=actor.parts.setdefault(family,[])
                target.extend((a+start,b+start,c+start) for a,b,c in faces)
        actor.section(mesh)
