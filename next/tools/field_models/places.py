"""Original, low-draw-call town and field scenery. All lengths are in grid units."""
from math import sin, cos, pi, sqrt
from random import Random
from rig_mesh import Rig, add, sub, mul, unit, cross

BRONZE='metal:ce8d43'
GOLD='metal:f4c365'
PALE='e6d7b9'
ROCK='9b9589'
SHADE='625855'
INK='232937'
WOOD='75412a'
COPPER='ae623a'
TEAL='206368'
BLUE='245681'
BROWN='432c23'
GREY='metal:767b80'
MINT='jade:6feaea'
AMBER='amber:ffa340'
FIRE='ember:fe6913'
S=(-1,1)


class Place(Rig):
    def face(self,col,pts):
        """Polygon with a hard face normal. Extra vertices keep the edges crisp."""
        mat,_,c=col.rpartition(':')
        normal=unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
        assert sum(k*k for k in normal)>.99,pts
        tone=.83+.12*normal[1]+.06*normal[2]
        rgb=tuple((v/255)**2.2*tone for v in bytes.fromhex(c))
        start=len(self.verts)
        self.verts.extend(pts)
        self.rgb.extend([rgb]*len(pts))
        self.norms.extend([normal]*len(pts))
        faces=self.parts.setdefault(mat or 'matte',[])
        for i in range(1,len(pts)-1):
            faces.append((start,start+i,start+i+1))

    def loft(self,col,rings):
        self.face(col,rings[0][::-1])
        self.face(col,rings[-1])
        for a,b in zip(rings,rings[1:]):
            for i in range(len(a)):
                self.face(col,[a[i-1],a[i],b[i],b[i-1]])

    def block(self,col,pos,size,bevel=.022,angle=0,roll=0):
        x,y,z=pos
        w,h,d=mul(size,.5)
        r=min(bevel,min(w,h,d)*.57)
        def p(u,v,s):
            u,v=u*cos(roll)-v*sin(roll),u*sin(roll)+v*cos(roll)
            return (x+u,y+v*cos(angle)-s*sin(angle),z+s*cos(angle)+v*sin(angle))
        self.loft(col,[[p(dx*(w-cut),k,dz*(d-cut)) for dx,dz in [(1,1),(1,-1),(-1,-1),(-1,1)]]
                       for k,cut in [(-h,r),(-h+r,0),(h-r,0),(h,r)]])

    def tube(self,col,a,b,r,top=None,n=9):
        if top is None: top=r
        normal=unit(sub(b,a))
        u=unit(cross(normal,(1,0,0) if abs(normal[0])<.85 else (0,1,0)))
        v=cross(normal,u)
        self.loft(col,[[add(p,add(mul(u,w*cos(2*pi*j/n)),mul(v,w*sin(2*pi*j/n))))
                      for j in range(n)] for p,w in [(a,r),(b,top)]])

    def disk(self,col,point,h,r,top=None,n=16):
        self.tube(col,point,add(point,(0,h,0)),r,top,n)

    def half_arch(self,col,x,y,z,r,w,d,qty=11):
        for i in range(qty):
            theta=(i+.5)*pi/qty
            self.block(col,(x+r*cos(theta),y+r*sin(theta),z),
                       (w,(r-w*.32)*pi/qty,d),.014,roll=theta)

    def flame(self,x,y,z,h):
        for shift,scale in [(-.19,.57),(.23,.65),(0,.94)]:
            base=(x+h*shift,y,z)
            top=(x+h*shift*.6,y+h*scale,z+h*.107)
            self.tube(FIRE,base,top,.204*h,.015,6)
            self.tube(AMBER,(base[0],y,z+h*.094),add(top,(0,-h*.232,.069)),.144*h,.008,5)


def treasure():
    p=Place()
    # Nested plinth, wood panels and the curved brass-edged lid.
    p.block('514138',(0,.046,0),(1.78,.092,1.057))
    p.block('9f9180',(0,.102,0),(1.72,.069,1))
    p.block(BROWN,(0,.49,0),(1.495,.703,.847))
    for i in range(3):
        p.block(['1f4e57','2c6470','295561'][i],(0,.299+.161*i,0),(1.503,.151,.876))
    for y in [.171,.711,.82]:
        p.block(BRONZE,(0,y,0),(1.556,.078,.913))
        p.block(GOLD,(0,y+.027,0),(1.566,.019,.923))
    for s in S:
        for dz in S:
            p.block(BRONZE,(s*.722,.449,dz*.398),(.118,.592,.138))
        p.block(INK,(s*.466,.455,0),(.19,.596,.906))
        p.block(BRONZE,(s*.466,.455,0),(.115,.623,.923))
        for y in [.292,.608]:
            p.tube(GOLD,(s*.466,y,.448),(s*.466,y,.481),.032,n=8)
        p.tube(BRONZE,(s*.74,.467,0),(s*.81,.467,0),.106,n=8)
    # Hinged lid, coffered slats, iron bands and studs.
    for i in range(11):
        theta=(i+.5)*pi/11
        p.block(['275763','1d4858','225260'][i%3],(0,.83+.4*sin(theta),.407*cos(theta)),
                (1.48,.121,.088),.008,angle=-theta)
        for x in [-.711,-.466,.466,.711]:
            p.block(BRONZE,(x,.83+.432*sin(theta),.435*cos(theta)),(.096,.131,.071),.008,angle=-theta)
            if i in (1,4,7,9):
                p.tube(GOLD,(x,.83+.455*sin(theta),.455*cos(theta)),
                       (x,.83+.477*sin(theta),.477*cos(theta)),.024,n=6)
    p.block(BROWN,(0,.735,.469),(.373,.373,.09),roll=pi/4)
    p.block(GOLD,(0,.735,.524),(.321,.321,.07),roll=pi/4)
    p.block(TEAL,(0,.735,.559),(.234,.234,.034),roll=pi/4)
    p.tube(MINT,(0,.737,.57),(0,.737,.652),.117,.019,4)
    p.block(GOLD,(0,1.245,0),(.362,.04,.362))
    p.disk(MINT,(0,1.263,0),.08,.157,.081,4)
    p.save('treasure')


def cliffs(crystal):
    p=Place()
    rng=Random(182)
    def rock(x,z,h,w,d,slope,colors):
        # A stratified split along a common diagonal rather than upright cones.
        qty=7
        shape=[(.83+.23*rng.random(),.84+.232*rng.random()) for i in range(qty)]
        rows=[]
        for k,a in [(0,.94),(.204,1),(.77,.724),(1,.46)]:
            pts=[]
            for i in range(qty):
                t=(i+.177)*2*pi/qty
                u=x+shape[i][0]*cos(t)*w*a+k*slope
                v=z-shape[i][1]*sin(t)*d*a
                y=h*k*(.917+.102*cos(t)+.06*rng.random())
                pts.append((u,y,v))
            rows.append(pts)
        p.face(colors[0],rows[0][::-1])
        center=(x+slope,h*.937,z)
        for i in range(qty):
            p.face(colors[-1],[rows[-1][i-1],rows[-1][i],center])
            for j,(a,b) in enumerate(zip(rows,rows[1:])):
                p.face(colors[j],[a[i-1],a[i],b[i-1]])
                p.face(colors[j+int(rng.random()<.42)],[a[i],b[i],b[i-1]])
    palette=['464a53','606673','777e8c','a2a6ab'] if not crystal else ['283244','3e4860','515776','71769b']
    for values in [(-.119,-.23,1.359,.43,.29,.248),(-.363,.057,.889,.287,.39,.214),
                   (.227,-.013,.766,.287,.319,.217),(-.079,.193,.584,.381,.278,.233)]:
        rock(*values,palette)
    for i in range(7):
        t=.237+i*.926
        rock(.572*cos(t),.494*sin(t),rng.uniform(.109,.391),.147,.163,.09,palette)
    if crystal:
        for x,y,z,w,lean,h in [(-.19,.554,.201,.101,-.274,.537),(.043,1.012,-.144,.157,.104,.884),
                                (.173,.844,-.132,.126,.294,.659),(.31,.261,.31,.111,.131,.573),
                                (-.306,.319,.316,.106,.028,.33),(-.112,.448,.212,.113,.018,.734)]:
            top=(x+lean,y+h,z)
            mid=add((x,y,z),mul((lean,h,0),.76))
            p.tube('2199cb',(x,y,z),mid,w*.72,w,5)
            p.tube(MINT,mid,top,w,.006,5)
            p.tube('97def9',(x,y,z+w*.68),add(mid,(0,0,w*.89)),w*.16,w*.079,4)
    else:
        for x,z in [(-.24,-.184),(-.457,.21),(.283,.327),(.544,-.173),(-.17,.472)]:
            rock(x,z,.22,.146,.147,.04,['324331','546236','778450','8d914e'])
            for i in [-1,0,1]:
                p.tube('919f51',(x,.17,z),(x+i*.139,.411-.042*abs(i),z-.065),.043,.002,4)
    p.save('quartz' if crystal else 'outcrop')


def forge():
    p=Place()
    p.block(SHADE,(0,.092,-.48),(2.783,.17,1.788))
    p.block(BROWN,(0,1.041,-1.25),(2.472,1.788,.139))
    for i in range(11):
        p.block([WOOD,COPPER][i%2],(-1.119+.223*i,1.084,-1.17),(.209,1.724,.067))
    for s in S:
        for z in [-1.254,.102]:
            p.block(WOOD,(1.183*s,1.024,z),(.218,1.922,.225))
            for y in [.249,1.77]:
                p.block(ROCK,(1.183*s,y,z),(.271,.163,.271))
        p.block(BROWN,(1.056*s,1.699,.043),(.139,.809,.177),roll=-s*.73)
        for row in range(4):
            x=s*(.207+.367*row)
            y=2.449-abs(x)*.382
            for i in range(10):
                p.block(['89482b','9c5934','ab653e','96512f'][(i+row*3)%4],(x,y,.427-i*.21),
                        (.443,.122,.202),.013,roll=-s*.363)
        p.block('673d27',(.736*s,2.146,.508),(1.635,.181,.151),roll=-s*.363)
    p.block(BROWN,(0,2.512,-.518),(.18,.198,2.141))
    p.block(WOOD,(0,1.857,.123),(2.667,.177,.229))
    # A squared chimney with projecting stone cap and visible open flue.
    for j in range(7):
        p.block([ROCK,'836d5d','947967'][j%3],(.614,2.176+j*.147,-.709),(.477,.144,.54))
    p.block('af9d86',(.614,3.166,-.709),(.617,.169,.617))
    p.block(INK,(.614,3.259,-.709),(.439,.026,.439))
    p.block('524238',(.419,.858,-.722),(1.209,1.456,.929))
    p.block(INK,(.419,.954,-.223),(.778,.731,.131))
    for y in [.267,.521]:
        p.block(ROCK,(.419,y,-.622),(1.381,.226,1.198))
    for s in S:
        for y in [.762,.994]:
            p.block(ROCK,(.419+s*.49,y,-.391),(.239,.221,.766))
    p.half_arch('a99887',.419,1.117,-.377,.498,.233,.747,9)
    p.block(SHADE,(.419,.663,-.177),(1.337,.101,.582))
    p.flame(.419,.731,-.085,.675)
    p.flame(.252,.711,.005,.427)
    p.block(BLUE,(-.643,1.466,-.738),(.63,.734,.048))
    p.block(GOLD,(-.643,1.102,-.704),(.62,.048,.036))
    p.block(GOLD,(-.643,1.403,-.701),(.226,.226,.037),roll=pi/4)
    p.disk(WOOD,(-.619,.188,.186),.375,.302,.234,10)
    p.disk(GREY,(-.619,.238,.186),.048,.301,n=10)
    p.block(GREY,(-.619,.58,.186),(.497,.089,.283))
    p.block(GREY,(-.619,.711,.186),(.264,.266,.18))
    p.block(GREY,(-.647,.819,.186),(.621,.116,.245))
    p.tube(GREY,(-.369,.819,.186),(-.104,.819,.186),.079,.018,7)
    p.save('smithy')


def sanctum():
    p=Place()
    for i,(y,r,hue) in enumerate([(0,.409,ROCK),(.092,.371,PALE),(.181,.323,BRONZE)]):
        p.disk(hue,(0,y,0),.109,r)
    p.disk('c7baa4',(0,.276,0),1.231,.284,.246,14)
    for i in range(12):
        t=i*pi/6
        p.tube(PALE,(.28*cos(t),.276,.28*sin(t)),(.242*cos(t),1.516,.242*sin(t)),.044,.035,6)
    p.disk(BRONZE,(0,1.513,0),.075,.305)
    p.disk(PALE,(0,1.59,0),.136,.352)
    p.block(ROCK,(0,1.767,0),(.713,.132,.713))
    p.save('fluted_column')

    p=Place()
    for i in range(3):
        t=i*pi/1.5
        p.tube(BRONZE,(.366*cos(t),.021,.366*sin(t)),(.144*cos(t),.603,.144*sin(t)),.082,.054,7)
    p.disk(BRONZE,(0,.34,0),.311,.168,.42)
    p.disk(GOLD,(0,.648,0),.068,.449)
    p.disk(INK,(0,.712,0),.042,.37)
    p.flame(0,.721,0,.681)
    p.save('firebowl')

    p=Place()
    for s in S:
        for j in range(6):
            p.block('b7a389' if j%2 else 'd5c6a9',(s*1.069,.198+j*.381,0),(.818-.037*j,.386,.831),.034)
        for y in [.217,2.051,2.237]:
            p.block(BRONZE,(s*1.069,y,0),(.809,.078,.888))
        p.block(BLUE,(s*1.094,1.53,.465),(.44,1.191,.054))
        p.block(GOLD,(s*1.094,1.648,.505),(.216,.216,.036),roll=pi/4)
        p.block(GOLD,(s*1.094,1.005,.505),(.441,.04,.036))
    p.block(ROCK,(0,2.438,0),(3.027,.326,.791))
    p.block(PALE,(0,2.66,0),(3.178,.174,.913))
    for s in S:
        p.block(ROCK,(s*.702,2.964,0),(1.761,.295,.708),roll=-.337*s)
        p.tube(BRONZE,(s*.952,2.727,0),(s*.352,3.051,0),.187,.116,8)
    p.block(BRONZE,(0,2.897,.348),(.435,.435,.227),roll=pi/4)
    p.block(MINT,(0,2.897,.486),(.273,.273,.067),roll=pi/4)
    p.save('lion_pass')
    p=Place()
    for s in S:
        p.block(ROCK,(s*.794,.716,-.42),(.496,1.41,.565))
        for y in [.131,1.387]:
            p.block(BRONZE,(s*.794,y,-.42),(.623,.17,.707))
    p.half_arch(PALE,0,1.48,-.42,.794,.512,.632,11)
    p.tube('194961',(0,1.171,-.545),(0,1.171,-.314),.761,.761,20)
    for i in range(30):
        angle = i*.334
        r = .069+.015*i
        p.tube(MINT,(r*cos(angle),1.171+r*sin(angle),-.28),
               ((r+.017)*cos(angle+.351),1.171+(r+.017)*sin(angle+.351),-.28),.029,.032,6)
    p.save('whorl')


if __name__=='__main__':
    treasure()
    cliffs(False)
    cliffs(True)
    forge()
    sanctum()
