"""Original articulated field lords. Dimensions follow doc/art/monsters.csv.
Run python -B next/tools/field_models/bosses.py to refresh their shared GLBs.
"""
import csv
from math import cos, pi, sin, tau
from pathlib import Path

from cast import (Person, ROOT, HIP, SPINE, CHEST, HEAD, NECK, CAPE, SIDE, side,
                  X, Z, UP, add, mul, lerp, sub, unit, GOLD, BRASS, PALE, STEEL)

SPECS = Path(__file__).resolve().parents[2]/"doc/art/monsters.csv"
with SPECS.open(encoding="utf-8-sig",newline="") as fp:
    HEIGHT={row["名称"]:float(row["体长或身高m"]) for row in csv.DictReader(fp)}

ICE="gem:74ebff"
FROST="steel:d9f6fc"
NIGHT="steel:25335a"
TEAL="steel:4789bd"
INK="leather:181827"
HIDE="leather:58372f"
WHITE="linen:f0eeee"
BONE="pearl:dfcda4"
COAL="steel:271b2b"
BRONZE="gold:cc894a"
RUBY="ruby:ff5832"


def hand(s):
    return side(s)+"Hand"


class Lord(Person):
    """Shared humanoid action rig. Sockets are placed before generating each skin."""
    def __init__(self,name,code,base,trim,coat,armour,*,queen=False,span=.33,grip=.46):
        # Use the established adult facial template for the ice portrait.
        Person.__init__(self,"mage" if queen else "warrior",variant="moon" if queen else code)
        self.title,self.code=name,code
        self.base,self.trim,self.coat,self.armour=base,trim,coat,armour
        self.queen=queen
        self.span=span
        for s in SIDE:
            p=side(s)
            hip=.092 if queen else .154
            ankle=.112 if queen else .241
            self.hands[s]=(grip*s,1.03 if s<0 or not queen else .944,.235)
            for tag,point in [
                ("Thigh",(s*hip,.945,0)),("Calf",(s*(hip+ankle)*.5,.515,.042)),
                ("Foot",(s*ankle,.10,-.009)),("Toe0",(s*ankle,.035,.161)),
                ("UpperArm",(s*span,1.434,.008)),("Forearm",(s*(span+.084),1.155,.028)),
                ("Hand",self.hands[s])]:
                index,parent,_=self.joints[p+tag]
                self.joints[p+tag]=index,parent,point

    def gem(self,bone,color,p,r,h=None,d=None,n=6):
        h=h or r
        d=d or r*.77
        x,y,z=p
        self.band(bone,color,[(x,y-h,z,.04*r,.04*d),(x,y-h*.11,z,r,d),
                               (x,y+h*.28,z,r*.84,d*.84),(x,y+h,z,.04*r,.04*d)],n)

    def spur(self,bone,col,a,b,r,depth=.61,n=5):
        # Tapered cut crystals and ridges, with a short lower girdle.
        self.sweep(bone,col,[(*a,r*.51,r*depth*.47),(*lerp(a,b,.24),r,r*depth),
                            (*lerp(a,b,.67),r*.6,r*depth*.66),(*b,.002,.002)],n)

    def edge(self,bone,col,y,rx,depth,z=0,t=.009,n=26):
        self.tube(bone,col,[(rx*sin(tau*i/n),y,z+depth*cos(tau*i/n)) for i in range(n+1)],t,5)

    def drape(self,crest,rows,half_gap,folds,hem):
        from heraldry import embroidery
        begin=len(self.verts)
        self.cloth(CAPE,"brocade:ffffff",rows,(half_gap,tau-half_gap),folds,hem,[0,.19,.55,1.],48)
        self.textures["brocade"]=embroidery(crest)
        for i,(y,*_) in enumerate(rows):
            for j in range(49):
                self.uv[begin+i*49+j]=(j/48,(rows[-1][0]-y)/(rows[-1][0]-rows[0][0]))

    def frame(self):
        girl=self.queen
        waist=.127 if girl else .219
        shoulder=self.span*1.02
        depth=.135 if girl else .208
        self.band(HIP,self.coat,[(0,.805,0,waist+.058,depth),
             (0,.955,0,waist+.079,depth+.012),(0,1.04,0,waist+.021,depth)],20)
        self.band(SPINE,self.base,[(0,.98,0,waist+.04,depth,.7),
             (0,1.085,0,waist+.008,depth*.80,.22),(0,1.20,0,waist+.022,depth*.83),
             (0,1.32,.007,shoulder*.85,depth*.90)],24)
        self.band(CHEST,self.armour,[(0,1.166,0,waist+.035,depth*.86,.86),
            (0,1.252,0,waist+.057,depth*.92,.53),(0,1.344,.012,shoulder*.94,depth,.17),
            (0,1.404,.008,shoulder*1.04,depth*1.019),(0,1.467,0,shoulder,.875*depth),
            (0,1.517,0,shoulder*.65,depth*.65),(0,1.538,0,shoulder*.47,depth*.55)],26)
        for s in SIDE:
            self.tube(CHEST,self.trim,[(s*.061,1.538,depth*.48),(s*shoulder*.59,1.464,depth*.738),
                     (s*shoulder*.38,1.39,depth*1.034),(0,1.296,depth)],.008 if girl else .014)
        neck=.061 if girl else .104
        self.band(NECK,self.base,[(0,1.491,0,neck*1.44,neck*1.42,.72),
                  (0,1.561,0,neck,neck),(0,1.641,.016,neck*.94,neck)],18)
        self.band(SPINE,self.coat,[(0,1.015,0,waist+.048,depth*1.07),
               (0,1.102,0,waist+.025,depth*.948)],22)
        for y,r,d in [(1.019,waist+.05,depth*1.086),(1.1,waist+.031,depth*.96)]:
            self.edge(SPINE,self.trim,y,r,d)
        self.gem(SPINE,self.trim,(0,1.06,depth*1.04),.062,.087,.022)

    def limbs(self,s):
        girl=self.queen
        p=side(s)
        t,k,f,a,e,h=[p+v for v in ("Thigh","Calf","Foot","UpperArm","Forearm","Hand")]
        hip,knee,heel,upper,elbow,grip=[self.joints[b][2] for b in (t,k,f,a,e,h)]
        radius=.083 if girl else .144
        self.limb(t,self.base,hip,knee,radius*1.13,radius*.83,12)
        self.limb(k,self.base,knee,heel,radius*.82,radius*.63,12)
        self.oval(f,self.base,add(heel,(0,-.033,.077)),(radius*.82,.072,radius*.66+.096),12,6)
        self.sweep(k,self.armour,[(*knee,radius*.89,radius*.88),
            (*lerp(knee,heel,.29),radius,radius),(*lerp(knee,heel,.84),radius*.68,radius*.68),
            (*heel,radius*.89,radius*.86)],12)
        self.oval(k,self.trim,add(knee,(0,0,radius*.77)),(radius*.82,radius*1.07,radius*.41),10,5)
        self.spur(k,self.armour,add(knee,(0,.04,radius)),add(heel,(0,.03,radius)),radius*.68)
        r=.05 if girl else .11
        self.limb(a,self.base,upper,elbow,1.24*r,.88*r,12)
        self.oval(e,self.base,elbow,(r,r,r),10,5)
        self.limb(e,self.base,elbow,grip,r,.79*r,10)
        self.sweep(e,self.armour,[(*lerp(elbow,grip,.04),1.18*r,1.18*r),
                   (*lerp(elbow,grip,.28),1.33*r,1.27*r),(*lerp(elbow,grip,.87),.84*r,.84*r)],14)
        for start,size in [(.09,1.23),(.78,.964)]:
            self.limb(e,self.trim,lerp(elbow,grip,start),lerp(elbow,grip,start+.071),r*size,n=14)
        self.oval(h,self.base,grip,(r*.84,r*1.02,r*.85),10,6)
        for i in range(4):
            o=add(grip,(.17*s*r,(i-1.5)*r*.40,.48*r))
            self.oval(h,self.armour,o,(r*.67,r*.207,r*.54),8,5)
        self.oval(h,self.trim,add(grip,(-s*r*.68,.26*r,.06*r)),(r*.33,r*.55,r*.46),8,4)

    def make(self):
        self.frame()
        self.head()
        for s in SIDE:
            self.limbs(s)
            self.regalia(s)
        self.section("Body")
        # The catalogue height includes the crown. A raised weapon may exceed it.
        height=max(v[1] for v in self.verts)
        self.weapons()
        self.export(self.code,HEIGHT[self.title]/height)

class IceQueen(Lord):
    def __init__(self):
        super().__init__("冰晶女王","ice_queen",NIGHT,FROST,"silk:153177",TEAL,
                         queen=True,span=.188,grip=.375)

    def head(self):
        from field_faces import face
        from field_hair import hair
        face(self)
        hair(self)
        # The three prominent prisms rise above a silver brow circlet.
        self.edge(HEAD,FROST,1.747,.119,.125,-.012,.013)
        self.edge(HEAD,TEAL,1.766,.128,.123,-.008,.016)
        for s in (-1,0,1):
            x=s*.099
            self.spur(HEAD,NIGHT,(x,1.744,.077),(s*.211,2.012-.088*abs(s),-.046),.044)
            self.spur(HEAD,ICE,(x,1.746,.103),(s*.199,2.03-.106*abs(s),-.021),.036,.53)
            self.spur(HEAD,FROST,(x,1.743,.099),(s*.141,1.874,.059),.018)
        self.gem(HEAD,ICE,(0,1.739,.121),.021,.036,.016)
        self.gem(CHEST,NIGHT,(0,1.395,.151),.064,.103,.028)
        self.gem(CHEST,ICE,(0,1.396,.173),.034,.069,.023)
        self.gem(SPINE,ICE,(0,1.061,.164),.032,.053,.017)
        rows=[(.066,.442,.373,-.105),(.29,.397,.325,-.08),(.599,.324,.27,-.04),
              (.832,.267,.203,-.014),(1.036,.193,.161,0)]
        self.cloth(HIP,self.coat,rows,(.53,tau-.53),16,.089,n=72)
        self.cloth(HIP,"silk:5eb6d4",[(.21,.298,.25,.004),(.54,.242,.224,.02),
                         (.913,.22,.172,.009),(1.034,.196,.156,.014)],(-.85,.85),9,.052,n=30)
        self.drape("ice_queen",[(.104,.565,.412,-.217),(.592,.467,.346,-.16),
                 (1.103,.302,.226,-.086),(1.509,.212,.15,-.019)],1.6,12,.073)
        for i in [0,1]:
            self.gem(HIP,FROST if not i else TEAL,(0,.622,.249+i*.018),
                     .058-i*.022,.139-i*.029,.017)
        self.tube(HIP,FROST,[(0,.618,.248),(0,.794,.221),(0,1.037,.165)],.009)
        self.gem(HIP,ICE,(0,.62,.283),.019,.061,.011)

    def regalia(self,s):
        self.tube(HIP,FROST,[(s*.014,.331,.264),(s*.138,.468,.221),(s*.112,.772,.197),(s*.031,1.024,.159)],.012)
        self.tube(HIP,TEAL,[(0,.246,.269),(s*.162,.419,.216),(s*.147,.747,.182)],.008)
        for i in range(3):
            a=.74+i*.76
            base=(s*.155*sin(a),1.05,.154*cos(a))
            tip=(s*.35*sin(a),.383-i*.078,.319*cos(a)-.04)
            mid=(s*.272*sin(a),.811,.236*cos(a)-.02)
            self.sweep(HIP,FROST,[(*base,.053,.029),(*mid,.084,.047),
                              (*lerp(mid,tip,.67),.035,.032),(*tip,.002,.002)],7)
            self.tube(HIP,TEAL,[add(q,(s*.03*sin(a),0,.04*cos(a))) for q in (base,mid,tip)],
                      [.012,.026,.002],5)
        # The high collar fans out above a dark mantle. Keep the arms free.
        for i in range(5):
            x=.181+.043*i
            base=(s*.181,1.355,-.101)
            tip=(s*(.282+i*.085),1.93-i*.127,-.204-.061*i)
            self.spur(CHEST,NIGHT,base,tip,.084)
            self.spur(CHEST,ICE,add(base,(0,0,-.053)),add(tip,(0,0,-.033)),.038)
            self.spur(CHEST,TEAL,add(base,(0,0,.036)),add(tip,(0,.012,.026)),.068)
            self.spur(CHEST,FROST,(s*x,1.426,-.057-i*.035),add(tip,(0,0,.046)),.034)
            if i%2==0:
                self.spur(CHEST,ICE,(s*x,1.443,-.034-i*.03),add(tip,(0,.035,.067)),.023)
        b=side(s)+"UpperArm"
        self.oval(b,NIGHT,(s*.206,1.439,.004),(.113,.083,.128),14,6)
        for i in range(3):
            self.spur(b,FROST,(s*.132,1.437-i*.025,.076),(s*(.354-i*.024),1.532-i*.067,.026),.047,.89)
        self.gem(b,ICE,(s*.237,1.449,.111),.033,.053,.019)
        self.tube(CHEST,FROST,[(s*.173,1.455,.064),(s*.13,1.385,.12),(0,1.266,.132)],.014)
        self.spur(SPINE,FROST,(s*.118,1.184,.086),(s*.032,1.086,.134),.031)
        self.spur(HEAD,FROST,(s*.091,1.714,.017),(s*.238,1.808,-.11),.032)

    def weapons(self):
        b=hand(-1)
        h=self.hands[-1]
        top=add(h,(0,.795,0))
        self.limb(b,NIGHT,add(h,(0,-.839,0)),top,.019,.024,10)
        self.spur(b,FROST,add(h,(0,-.728,0)),add(h,(0,-.958,0)),.041)
        for delta in (-.087,.086,.588,.621):
            self.limb(b,FROST,add(h,(0,delta,0)),add(h,(0,delta+.017,0)),.032,n=10)
        self.gem(b,ICE,top,.059,.127,.058)
        for s in SIDE:
            points=[(0,-.223,0),(.083,-.101,0),(.119,.004,0),(.067,.106,0),(.036,.178,0)]
            self.tube(b,FROST,[add(top,(s*x,y,z)) for x,y,z in points],[.043,.028,.019,.014,.002])
            self.spur(b,TEAL,add(top,(0,-.153,0)),add(top,(s*.185,.091,0)),.046)
        self.section("MainHand")



class HornWarden(Lord):
    """A bull's projecting muzzle, paired bronze ferrules and a chased labyrinth."""
    def __init__(self):
        super().__init__("牛首卫士","horn_warden","leather:a47052",GOLD,"leather:983718","steel:ae9981",span=.367)
        # Keep both points of contact in the haft's frame, even through the slam.
        self.joint("Haft",CHEST,(0,1.12,.456))
        for s in SIDE:
            p=side(s)
            self.hands[s]=(s*.158,1.12,.456)
            for tag,point in [("Hand",self.hands[s]),("Forearm",(s*.541,1.101,.114))]:
                i,parent,_=self.joints[p+tag]
                self.joints[p+tag]=i,parent,point

    def head(self):
        hide="hair:955538"
        fur="hair:341f22"
        self.band(HEAD,hide,[(0,1.506,.084,.095,.088),(0,1.601,.12,.142,.17),
                   (0,1.758,.082,.191,.177),(0,1.842,.042,.164,.154),(0,1.89,.03,.06,.07)],18)
        self.band(HEAD,"leather:c38f6e",[(0,1.496,.215,.079,.053),(0,1.56,.245,.122,.121),
                   (0,1.614,.247,.128,.115),(0,1.679,.195,.08,.085)],18)
        self.oval(HEAD,INK,(0,1.581,.329),(.111,.057,.041),16)
        self.ring(HEAD,GOLD,(0,1.521,.368),.052,.012)
        self.gem(HEAD,BRASS,(0,1.786,.241),.053,.091,.022)
        self.gem(HEAD,RUBY,(0,1.786,.264),.026,.055,.016)
        for i in range(-3,4):
            x=i*.044
            self.spur(HEAD,fur,(x*.77,1.848,-.023),(x,1.941-.016*abs(i),-.154),.054)
            self.spur(HEAD,hide,(x,1.88,.043),(x*.53,1.824,.177),.041)
        for s in SIDE:
            self.oval(HEAD,"pearl:ffc24a",(s*.106,1.71,.224),(.041,.019,.031),10)
            self.oval(HEAD,INK,(s*.052,1.587,.364),(.025,.013,.008),8)
            self.tube(HEAD,fur,[(s*.034,1.718,.248),(s*.107,1.757,.221),(s*.174,1.753,.131)],
                      [.018,.042,.023])
            self.sweep(HEAD,hide,[(s*.098,1.694,.006,.052,.043),
                       (s*.226,1.667,-.013,.055,.038),(s*.338,1.706,-.107,.004,.003)],9)
            self.ring(HEAD,BRONZE,(s*.254,1.636,-.05),.042,.007)
            for i in range(4):
                self.spur(HEAD,fur,(s*.143,1.778-i*.049,.084),
                          (s*(.258-i*.022),1.663-i*.055,.073+i*.036),.063)
            a=(s*.111,1.773,.057)
            b=(s*.317,1.82,.042)
            c=(s*.427,1.944,.067)
            self.sweep(HEAD,BONE,[(*a,.094,.093),(*b,.062,.072),(*c,.044,.054),
                       (s*.448,2.038,.128,.032,.036),(s*.414,2.126,.201,.002,.002)],12)
            self.limb(HEAD,BRONZE,a,b,.111,.081,12)
            for t in [.35,.74,.98]:
                self.limb(HEAD,PALE,lerp(a,b,t-.09),lerp(a,b,t),.119-.03*t,n=12)
            self.limb(HEAD,BRONZE,lerp(b,c,.26),lerp(b,c,.48),.074,.067,12)

    def regalia(self,s):
        if s<0:
            # Three nested rectangular spirals are raised metal, not a painted decal.
            self.band(CHEST,"steel:372d30",[(0,1.146,-.17,.225,.05),(0,1.49,-.17,.241,.06)],12)
            for ox,oy,sc in [(0,1.398,.091),(-.108,1.233,.065),(.108,1.233,.065)]:
                path=[(1,-1),(-1,-1),(-1,1),(1,1),(1,-.62),(-.58,-.62),
                      (-.58,.56),(.52,.56),(.52,-.23),(-.13,-.23),(-.13,.11)]
                track=[(ox+sc*x,oy+sc*y,-.234) for x,y in path]
                for a,b in zip(track,track[1:]):
                    self.tube(CHEST,GOLD,[a,b],.011)
            self.gem(CHEST,BRONZE,(0,1.294,.210),.117,.156,.032,8)
            self.gem(CHEST,"pearl:fff1af",(0,1.294,.248),.057,.082,.018)
        p=side(s)
        self.band(CHEST,"steel:a29488",[(s*.409,1.329,0,.211,.182),
                   (s*.408,1.41,0,.224,.212),(s*.392,1.515,0,.187,.186),
                   (s*.369,1.561,0,.094,.104)],14)
        for x,y,r in [(.372,1.528,.161),(.406,1.383,.226)]:
            self.ring(CHEST,BRONZE,(s*x,y,0),r,.018,X,Z,14)
        for j in range(3):
            z=(j-1)*.113
            self.spur(CHEST,PALE,(s*.484,1.464,z),(s*(.636-.025*abs(j-1)),1.603-.048*j,z*1.54),.069)
        self.spur(CHEST,BONE,(s*.399,1.477,.145),(s*.628,1.403,.191),.061)
        self.spur(CHEST,BONE,(s*.403,1.454,-.147),(s*.622,1.404,-.187),.054)
        self.tube(CHEST,GOLD,[(s*.302,1.419,.163),(s*.375,1.477,.19),
                      (s*.493,1.417,.20),(s*.56,1.426,.149)],.014)
        self.tube(CHEST,PALE,[(s*.102,1.309,.225),(s*.194,1.357,.209),(s*.258,1.342,.17)],.011)
        self.tube(CHEST,BRASS,[(s*.103,1.262,.214),(s*.196,1.308,.198),(s*.249,1.302,.149)],.013)
        self.spur(p+"Calf",BRONZE,(s*.192,.53,.175),(s*.232,.208,.118),.082)
        self.gem(p+"Calf",GOLD,(s*.196,.511,.216),.052,.082,.022)
        self.ring(p+"Calf",BRASS,(s*.203,.447,.045),.142,.012,X,Z,12)
        self.ring(p+"Calf",BRASS,(s*.224,.206,.009),.105,.009,X,Z,12)
        for j in SIDE:
            self.oval(p+"Foot",INK,(s*.244+j*.063,.068,.192),(.063,.066,.104),10)
        for j in range(3):
            x=.15+.056*j
            self.spur(p+"Thigh",self.coat,(s*x,.978,.167),(s*(x+.056),.591+j*.051,.217),.072)
            self.gem(p+"Thigh",GOLD,(s*x,.933,.211),.029,.04,.013)

    def weapons(self):
        bone="Haft"
        def point(x,y=0,z=0):
            return x,1.12+y,.456+z
        self.limb(bone,"leather:381c18",point(-1.02),point(.532),.047,.043,12)
        self.limb(bone,BRONZE,point(-.966),point(-.523),.067,.055,12)
        for x in [-1.049,-.615,-.513,-.257,.255,.476]:
            self.limb(bone,GOLD,point(x),point(x+.041),.064,n=12)
        self.oval(bone,BRASS,point(.521),(.079,.078,.078),10)
        self.spur(bone,STEEL,point(-1.008),point(-1.203),.061)
        for s in SIDE:
            self.sweep(bone,"steel:aac1d4",[(*point(x,y*s),r,t) for x,y,r,t in
                     [(-.906,.014,.111,.09),(-.897,.138,.126,.067),(-.876,.243,.194,.049),
                      (-.855,.332,.269,.027)]],12,(0,s,0))
            self.sweep(bone,"pearl:eff3fa",[(*point(x,y*s),r,t) for x,y,r,t in
                     [(-.855,.331,.27,.028),(-.8,.404,.304,.013),(-.771,.428,.291,.004)]],12,(0,s,0))
            for j in SIDE:
                self.tube(bone,GOLD,[point(-.982,s*.038,j*.06),point(-.89,s*.229,j*.057),
                        point(-.734,s*.312,j*.032),point(-.808,s*.191,j*.043)],.013)
            self.gem(bone,BRONZE,point(-.901,0,s*.069),.113,.135,.045)
            self.gem(bone,RUBY,point(-.901,0,s*.113),.051,.071,.018)
        self.section("MainHand")


class AbyssWarden(Lord):
    """A sealed bell helm under a living coral crown. Each tine has its own pivot."""
    SEA="steel:288c8f"
    VERDIGRIS="steel:42605e"
    COPPER="gold:e59c56"
    CORAL="ruby:ff463a"
    SHELL="pearl:f3d7b0"

    def __init__(self):
        super().__init__("深海守卫","abyss_warden","leather:173738",self.COPPER,
                         self.VERDIGRIS,self.SEA,span=.318,grip=.489)
        for i in [-1,0,1]:
            self.joint("Tine"+str(i+1),hand(-1),add(self.hands[-1],(.165*i,.632,0)))

    def coral(self,bone,p,s,h):
        def point(x,y,z):
            return add(p,(s*h*x,h*y,h*z))
        def branch(parts,sizes):
            self.tube(bone,self.CORAL,[point(*part) for part in parts],[h*r for r in sizes],7)
            self.oval(bone,"ruby:ffac77",point(*parts[-1]),h*sizes[-1]*1.43,7,4)
        branch([(0,0,0),(.32,.27,.05),(.49,.58,-.03),(.37,.79,.07),(.42,1,.09)],
               [.145,.109,.088,.069,.047])
        branch([(.48,.57,-.03),(.79,.71,-.11),(.83,.919,-.1)],[.075,.056,.041])
        branch([(.33,.27,.05),(.71,.28,.09),(.981,.451,.03),(.969,.662,.09)],
               [.075,.064,.051,.034])
        branch([(.36,.744,.06),(.147,.76,.024),(.094,.941,.07)],[.048,.042,.031])

        if h>.25:
            branch([(.74,.737,-.07),(.68,.93,.03),(.727,1.122,.09)],[.051,.037,.025])
            branch([(.729,.304,.084),(.766,.473,.086),(.674,.611,.175)],[.051,.045,.032])
            branch([(.401,.48,.009),(.338,.477,.181),(.271,.598,.224)],[.063,.052,.039])
            branch([(.963,.465,.03),(1.126,.536,.013),(1.11,.705,.073)],[.042,.034,.022])

    def head(self):
        self.band(HEAD,self.COPPER,[(0,1.528,0,.16,.161),(0,1.595,.02,.191,.19),
                  (0,1.759,.02,.187,.189),(0,1.859,.02,.147,.142),
                  (0,1.918,.025,.062,.058)],18)
        for y,r in [(1.605,.193),(1.787,.19),(1.855,.152)]:
            self.edge(HEAD,PALE,y,r,r,.020,.011)
        self.oval(HEAD,INK,(0,1.693,.172),(.157,.081,.055),16)
        self.oval(HEAD,"gem:82fff4",(0,1.694,.197),(.142,.031,.041),16)
        for j in range(-2,3):
            x=.046*j
            self.tube(HEAD,BRONZE,[(x,1.602,.201),(x,1.692,.246-.007*j*j),(x,1.803,.201)],.009)
        for s in SIDE:
            p=(s*.184,1.695,.008)
            self.oval(HEAD,self.VERDIGRIS,p,(.034,.089,.086),12)
            self.ring(HEAD,GOLD,add(p,(s*.022,0,0)),.065,.012,Z,UP)
            self.coral(HEAD,(s*.106,1.81,.018),s,.294 if s>0 else .337)
        self.coral(HEAD,(0,1.878,-.067),-1,.253)
        self.coral(HEAD,(.069,1.844,-.032),1,.172)

    def regalia(self,s):
        if s<0:
            for y,r in [(1.173,.259),(1.223,.276),(1.267,.293)]:
                self.edge(CHEST,BRONZE,y,r,.195+(y-1.17)*.20,0,.012)
            for d in SIDE:
                self.oval(CHEST,self.VERDIGRIS,(0,1.375,d*.204),(.115,.123,.044),12)
                self.ring(CHEST,GOLD,(0,1.375,d*.227),.104,.011)
                self.gem(CHEST,ICE,(0,1.375,d*.245),.061,.089,.026)
        self.band(CHEST,self.COPPER,[(s*.389,1.342,0,.167,.181),
                   (s*.383,1.441,0,.202,.201),(s*.33,1.538,0,.15,.125)],16)
        for j in range(5):
            z=(j-2)*.078
            y=1.505-abs(j-2)*.023
            self.spur(CHEST,self.SHELL,(s*.324,y,z*.63),(s*(.651-.026*abs(j-2)),y+.046,z*1.27),.078)
        self.gem(CHEST,self.SEA,(s*.354,1.428,.197),.081,.104,.044)
        self.oval(CHEST,self.SHELL,(s*.36,1.433,.232),.041,8)
        self.coral(CHEST,(s*.419,1.481,-.074),s,.156)
        for j in range(3):
            x=.117+.068*j
            self.spur(side(s)+"Thigh",self.COPPER,(s*x,.982,.159),
                      (s*(x+.079),.581+.055*j,.179),.077)
            self.gem(side(s)+"Thigh",self.SEA,(s*(x+.033),.891,.208),.042,.077,.021)
        self.gem(side(s)+"Calf",self.SHELL,(s*.201,.51,.182),.065,.11,.045)
        self.gem(side(s)+"Calf",self.COPPER,(s*.201,.499,.223),.043,.064,.019)
        self.ring(side(s)+"Calf",self.COPPER,(s*.225,.217,.022),.115,.012,X,Z,12)
        self.spur(side(s)+"Foot",self.COPPER,(s*.235,.104,.045),(s*.235,.079,.302),.069)
        for j in [0,1]:
            self.spur(side(s)+"Calf",self.SHELL,(s*.285,.318+j*.109,.033),
                         (s*(.419+.018*j),.433+j*.112,-.079),.061)

    def weapons(self):
        h=hand(-1)
        def point(y,x=0,z=0):
            return add(self.hands[-1],(x,y,z))
        self.limb(h,self.VERDIGRIS,point(-.82),point(.692),.037,.039,12)
        self.spur(h,self.COPPER,point(-.781),point(-.951),.051)
        for y in [-.78,-.144,.135,.493,.57]:
            self.limb(h,GOLD,point(y),point(y+.043),.054,n=10)
        for s in SIDE:
            self.tube(h,self.COPPER,[point(.496),point(.58,s*.14),point(.632,s*.165)],
                      [.046,.044,.035],10)
        self.gem(h,ICE,point(.592,0,.031),.059,.084,.036)
        for i in [-1,0,1]:
            bone="Tine"+str(i+1)
            x=i*.165
            tip=1.046-.085*abs(i)
            self.limb(h,self.VERDIGRIS,point(.628,x),point(.754,x),.023,n=8)
            self.limb(bone,self.COPPER,point(.624,x),point(.77,x),.032,.036,8)
            self.spur(bone,STEEL,point(.706,x),point(tip,x),.059)
            self.spur(bone,ICE,point(.741,x,.033),point(tip-.055,x,.018),.021)
        self.section("MainHand")
        h=hand(1)
        # Convex fan of ribbed shell plates with an umbo at the hinge.
        def fan(a,t,z=0):
            return add(self.hands[1],(t*sin(a),t*cos(a)-.229,.124+.091*sin(t*4.7)+z))
        self.oval(h,self.VERDIGRIS,fan(0,.284,-.095),(.296,.298,.063),14)
        for i in range(-4,5):
            a=i*.252
            reach=.679-.0127*i*i
            self.sweep(h,self.SHELL if i%2==0 else "pearl:d6ac86",[
                (*fan(a,t*reach),w,d) for t,w,d in [(0.,.049,.038),(.28,.054,.055),
                  (.68,.092,.046),(.92,.097,.041),(1.,.043,.017)]],10)
            self.tube(h,GOLD,[fan(a,t*reach,z) for t,z in [(.13,.045),(.33,.06),(.72,.049),(.96,.031)]],
                      [.008,.013,.009,.005])
            self.oval(h,self.SEA,fan(a,.846*reach,.047),(.02,.024,.018),7,4)
        self.ring(h,self.COPPER,fan(0,.122,.08),.119,.023)
        self.oval(h,ICE,fan(0,.124,.087),(.083,.087,.054),14)
        self.section("OffHand")


EMBER="ember:ffad27"
MAGMA="ember:ff5421"
GLASS="steel:493e64"
ASH="steel:b8cad3"


class ChaosLord(Lord):
    """A mineral gauntlet on one side and salvaged silver plate on the other."""
    def __init__(self):
        super().__init__("混沌领主","chaos_lord",COAL,BRONZE,"leather:652634",
                         GLASS,span=.364,grip=.508)

    def head(self):
        self.band(HEAD,COAL,[(0,1.496,.114,.073,.087),(0,1.584,.064,.114,.164),
                  (0,1.717,.058,.168,.161),(0,1.799,.024,.14,.138),
                  (0,1.839,.016,.064,.083)],9)
        self.spur(HEAD,GLASS,(0,1.616,.187),(0,1.425,.239),.088)
        for s in SIDE:
            glass=s<0
            plate=GLASS if glass else ASH
            self.spur(HEAD,plate,(s*.094,1.672,.176),(s*.239,1.776,.068),.067)
            self.spur(HEAD,plate,(s*.14,1.739,.038),(s*.127,1.502,.134),.088)
            self.tube(HEAD,EMBER,[(s*.024,1.681,.223),(s*.081,1.697,.203),
                      (s*.133,1.727,.168)],[.012,.028,.003])
            self.tube(HEAD,MAGMA,[(s*.016,1.627,.227),(s*.052,1.64,.223),
                      (s*.106,1.626,.204),(s*.142,1.692,.162)],.009)
            # The glass side ends in a splintered stump, the other horn is intact.
            a=(s*.077,1.755,.031)
            b=(s*.224,1.893,-.043)
            c=(s*.214,2.049,-.069)
            self.limb(HEAD,plate,a,b,.103,.079,8)
            self.limb(HEAD,BRONZE,lerp(a,b,.26),lerp(a,b,.52),.108,.102,8)
            if glass:
                self.limb(HEAD,EMBER,b,lerp(b,c,.111),.074,.065,7)
                for i in range(3):
                    self.spur(HEAD,GLASS,add(b,(.041*(i-1),-.026,0)),
                              add(b,(.038*(i-1),.048+i*.022,-.025*i)),.042)
            else:
                self.sweep(HEAD,BONE,[(*b,.08,.08),(*c,.055,.063),
                          (s*.105,2.147,.025,.003,.004)],8)
        self.spur(HEAD,GLASS,(0,1.743,.149),(0,1.944,-.031),.087)
        self.gem(HEAD,MAGMA,(0,1.772,.195),.026,.051,.021)

    def regalia(self,s):
        if s<0:
            # Obsidian fractures catch light over the dominant arm and pauldron.
            self.gem(CHEST,COAL,(-.038,1.38,.182),.164,.208,.069)
            self.gem(CHEST,MAGMA,(-.038,1.38,.242),.076,.126,.026)
            self.gem(CHEST,EMBER,(-.038,1.38,.272),.041,.084,.014)
            for j in range(6):
                x=-.24-.055*j
                self.spur(CHEST,GLASS,(x,1.387,-.014),(x-.083*j,
                          1.885-.062*j,-.175+.041*j),.123,.86,5)
                self.tube(CHEST,MAGMA,[(x,1.441,.11),(x-.034*j,1.58-.021*j,.108),
                          (x-.051*j,1.683-.038*j,.061)],[.021,.013,.003])
                self.spur(CHEST,GLASS,(x,1.396,.034),(x-.037*j,1.32,.192),.119)
            self.tube(CHEST,EMBER,[(-.067,1.327,.241),(-.157,1.358,.219),
                      (-.238,1.295,.181),(-.28,1.365,.176)],.011)
            for i in range(4):
                z=.034-.061*i
                self.spur(side(s)+"Forearm",GLASS,(-.456,1.197,z),
                          (-.725+.036*i,1.279+.037*i,z),.088)
        else:
            for i in range(3):
                center=(.366+.051*i,1.474-.083*i,0)
                self.oval(CHEST,ASH,center,(.195,.122,.249),14,7)
                self.ring(CHEST,GOLD,center,.201,.014,X,mul(Z,1.25),16)
                self.gem(CHEST,BRONZE,add(center,(.024,.018,.247)),.042,.052,.019)
                self.spur(CHEST,ASH,(.045,1.434-.056*i,.215),
                          (.332,1.524-.087*i,.155),.073)
            self.limb(side(s)+"Forearm",ASH,(.455,1.17,.026),(.497,1.073,.186),.161,.137)
            self.ring(side(s)+"Forearm",GOLD,(.472,1.092,.124),.145,.013,X,UP,14)
        for i in range(3):
            x=.134+.049*i
            self.spur(side(s)+"Thigh",ASH if s>0 else GLASS,(s*x,.978,.15),
                      (s*(x+.063),.581+.051*i,.213),.097)
            self.gem(side(s)+"Thigh",BRONZE if s>0 else MAGMA,(s*x,.884,.22),.026,.068,.018)
        k=side(s)+"Calf"
        self.spur(k,ASH if s>0 else GLASS,(s*.209,.583,.118),(s*.252,.091,.135),.119)
        self.spur(k,ASH if s>0 else GLASS,(s*.249,.507,.108),(s*.354,.712,.079),.071)
        self.gem(k,BRONZE if s>0 else EMBER,(s*.217,.447,.209),.043,.103,.023)
        for j in range(3):
            x=s*(.15+.082*j)
            self.spur(side(s)+"Foot",ASH if s>0 else GLASS,(x,.115,.117),(x,.033,.318),.059)
        self.chain(s)

    def chain(self,s):
        from rig_mesh import cross
        start=(.154*s,1.353,.247)
        end=add(self.hands[s],(0,.06,.102))
        along=unit(sub(end,start))
        up=unit(cross(along,Z))
        across=cross(along,up)
        self.gem(CHEST,BRONZE,start,.066,.073,.039)
        self.gem(hand(s),BRONZE,end,.069,.068,.048)
        for i in range(9):
            key="Link"+str(i)+("_L" if s>0 else "_R")
            center=lerp(start,end,(i+.5)/9)
            self.joint(key,hand(s),center)
            self.ring(key,EMBER if i in (2,6) else BRONZE,center,.042,.015,
                      mul(along,1.53),up if i%2 else across,12)

    def weapons(self):
        for s in SIDE:
            h=hand(s)
            grip=self.hands[s]
            self.oval(h,ASH if s>0 else GLASS,grip,(.148,.155,.149),10,5)
            for i in range(4):
                y=(i-1.5)*.063
                self.spur(h,ASH if s>0 else GLASS,add(grip,(s*.076,y,.035)),
                          add(grip,(-s*.029,y-.016,.276)),.059)
                self.gem(h,BRONZE if s>0 else MAGMA,add(grip,(s*.122,y,.062)),.031,.022,.026)
            self.section("MainHand" if s<0 else "OffHand")


ROYAL="steel:8983a9"


class DemonKing(Lord):
    """The paired wing bones open against a gold vein running through black armour."""
    def __init__(self):
        super().__init__("魔王","demon_king",COAL,GOLD,"silk:682145",
                         "steel:7c7796",span=.354,grip=.492)
        self.joint("Seal",CHEST,(0,1.373,.267))
        for s in SIDE:
            self.joint("Wing_R" if s<0 else "Wing_L",CHEST,(s*.162,1.412,-.138))

    def head(self):
        self.band(HEAD,INK,[(0,1.512,.041,.078,.119),(0,1.646,.039,.139,.142),
                  (0,1.777,.014,.15,.129),(0,1.823,.013,.109,.091)],13)
        for i in range(10):
            a=tau*i/10
            x,z=sin(a),cos(a)
            h=2.122-.149*(i%2)+.028*cos(a)
            self.sweep(HEAD,ROYAL,[(.125*x,1.739,.012+.116*z,.069,.047),
                   (.174*x,1.849,.018+.163*z,.068,.049),
                   (.212*x,h-.081,.018+.196*z,.033,.027),
                   (.221*x,h,.011+.207*z,.003,.003)],6)
            self.tube(HEAD,GOLD,[(.155*x,1.765,.02+.159*z),(.202*x,1.852,.021+.202*z),
                       (.221*x,h-.041,.018+.219*z)],[.009,.013,.004])
        self.edge(HEAD,GOLD,1.823,.194,.175,.019,.016)
        self.gem(HEAD,EMBER,(0,1.856,.228),.044,.095,.018)
        for i in range(-2,3):
            a=tau*i/10
            x,z=sin(a),cos(a)
            h=2.122-.149*(i%2)+.028*cos(a)
            self.spur(HEAD,PALE,(.202*x,1.847,.021+.225*z),(.231*x,h-.018,.021+.238*z),.021,.75)
        self.spur(HEAD,ROYAL,(0,1.771,.137),(0,1.535,.233),.069)
        for s in SIDE:
            self.spur(HEAD,ROYAL,(s*.108,1.704,.126),(s*.145,1.432,.143),.077)
            self.spur(HEAD,GOLD,(s*.13,1.666,.157),(s*.149,1.452,.156),.028)
            self.tube(HEAD,EMBER,[(s*.034,1.68,.182),(s*.094,1.709,.175),
                      (s*.147,1.743,.135)],[.017,.024,.004])
            self.spur(HEAD,ROYAL,(s*.075,1.748,.159),(s*.274,1.844,.032),.064)
            self.tube(HEAD,GOLD,[(s*.042,1.731,.193),(s*.127,1.771,.182),
                      (s*.231,1.808,.069)],[.008,.016,.003])

    def membrane(self,bone,s,top,end,point,tail,index):
        # Each bay is bowed between two battens. The torn hems, not alpha maps,
        # break up the silhouette at the real camera's shallow viewing angle.
        from rig_mesh import cross
        b=self.joints[bone][0]
        faces=self.parts.setdefault("silk",[])
        n=9
        base=len(self.verts)
        for j in range(n+1):
            u=j/n
            edge=lerp(top,end,u)
            fringe=lerp(point,tail,u)
            cut=sin(pi*u)*(.113+.041*sin(4*tau*u+index))
            if abs(j-5-index%3)<1:
                cut+=.107 if (s+index)%3==0 else .081
            for i in range(n+1):
                t=i/n
                arch=sin(pi*u)*sin(pi*t)
                ripple=.028*sin(u*pi*3)*t
                pos=add(lerp(edge,fringe,t),(0,cut*t**4,-.056*arch+ripple))
                self.verts.append(pos)
                self.rgb.append(mul((.403,.023,.089),.23+.32*arch+.55*t))
                self.norms.append((0,0,0))
                self.bones.append((b,0,0,0))
                self.weights.append((1,0,0,0))
                if i and j:
                    k=len(self.verts)-1
                    a,b1,c=k-n-2,k-n-1,k-1
                    for p,q,r in ((a,b1,c),(c,b1,k)):
                        if s>0: q,r=r,q
                        faces.append((p,q,r))
                        normal=unit(cross(sub(self.verts[q],self.verts[p]),sub(self.verts[r],self.verts[p])))
                        for v in (p,q,r):
                            self.norms[v]=add(self.norms[v],normal)
        for v in range(base,len(self.norms)):
            self.norms[v]=unit(self.norms[v])

    def wing(self,s):
        bone="Wing_R" if s<0 else "Wing_L"
        root=self.joints[bone][2]
        hinge=(s*.559,2.014,-.344)
        outer=(s*1.032,1.786,-.319)
        self.tube(bone,ROYAL,[root,(s*.236,1.669,-.246),hinge,outer],[.091,.092,.082,.019],9)
        self.tube(bone,GOLD,[add(root,(0,0,.051)),(s*.298,1.741,-.164),
                  (s*.546,2.031,-.286),add(outer,(0,0,.027))],[.019,.022,.021,.003])
        self.tube(bone,BRONZE,[add(root,(0,0,-.044)),(s*.298,1.741,-.337),
                  (s*.546,2.031,-.41),add(outer,(0,0,-.02))],[.019,.021,.019,.004])
        self.spur(bone,BRONZE,hinge,(s*.521,2.137,-.224),.058)
        self.spur(bone,ROYAL,(s*.573,1.991,-.355),(s*.766,2.198,-.444),.066)
        tips=[(.191,1.278,-.206),(.462,.92,-.332),(.735,1.191,-.313),
              (.981,1.32,-.327),(1.098,1.534,-.371)]
        ends=[(x*s,y,z) for x,y,z in tips]
        anchors=[lerp(root,hinge,.33),lerp(root,hinge,.69),hinge,lerp(hinge,outer,.48),outer]
        for j,(a,b) in enumerate(zip(anchors,ends)):
            if j:
                self.membrane(bone,s,anchors[j-1],a,ends[j-1],b,j)
            mid=add(lerp(a,b,.63),(s*.018,0,-.035))
            self.tube(bone,ROYAL,[a,mid,b],[.041,.032,.006],7)
            self.tube(bone,BRONZE,[add(a,(0,0,.036)),add(mid,(0,0,.028)),b],[.01,.008,.002])
            self.tube(bone,GOLD,[add(a,(0,0,-.036)),add(mid,(0,0,-.028)),b],[.012,.009,.002])
            self.spur(bone,GOLD,mid,add(b,(s*.036,-.066,.023)),.026)

    def regalia(self,s):
        self.wing(s)
        if s<0:
            self.gem(CHEST,GOLD,(0,1.368,.202),.133,.169,.06)
            self.gem(CHEST,INK,(0,1.369,.245),.095,.129,.037)
            self.gem("Seal",EMBER,(0,1.373,.304),.063,.106,.021,8)
            self.ring("Seal",EMBER,(0,1.373,.303),.109,.008,X,UP,16)
            self.gem(SPINE,EMBER,(0,1.062,.246),.038,.066,.024)
            self.gem(CHEST,BRONZE,(0,1.371,-.214),.131,.194,.056)
            self.gem(CHEST,ROYAL,(0,1.371,-.243),.085,.149,.052)
            self.gem(CHEST,EMBER,(0,1.371,-.294),.042,.091,.021)
        for depth in SIDE:
            z=.206*depth
            self.tube(CHEST,GOLD,[(s*.065,1.311,z*1.21),(s*.139,1.381,z*1.06),
                      (s*.202,1.354,z*.963),(s*.221,1.425,z*.911),
                      (s*.31,1.475,z*.64)],[.012,.021,.013,.017,.005])
            self.tube(CHEST,EMBER,[(s*.071,1.357,z*1.24),(s*.154,1.408,z*1.019),
                      (s*.174,1.39,z*.997),(s*.227,1.439,z*.925)],.007)
        self.band(CHEST,ROYAL,[(s*.372,1.338,0,.221,.174),(s*.396,1.428,0,.227,.208),
                   (s*.345,1.524,0,.183,.159),(s*.33,1.58,0,.071,.135)],12)
        self.ring(CHEST,GOLD,(s*.397,1.425,0),.224,.017,X,Z,12)
        self.spur(CHEST,ASH,(s*.364,1.48,.14),(s*.612,1.49,.096),.074)
        for j in range(3):
            x=.345+j*.068
            a=(s*x,1.458,.086)
            b=(s*(x+.127),1.746-.057*j,.026)
            self.spur(CHEST,ROYAL,a,b,.073)
            self.spur(CHEST,GOLD,add(a,(0,.03,.059)),b,.023)
            self.spur(side(s)+"Thigh",ROYAL,(s*(x-.2),.956,.172),
                      (s*(x-.128),.557+.062*j,.194),.089)
            self.tube(side(s)+"Thigh",GOLD,[(s*(x-.2),.94,.201),
                      (s*(x-.189),.832,.239),(s*(x-.13),.559+.061*j,.194)],.012)
        k=side(s)+"Calf"
        self.ring(k,GOLD,(s*.222,.24,.026),.117,.011,X,Z,12)
        self.spur(k,ROYAL,(s*.212,.556,.134),(s*.253,.137,.134),.119)
        self.spur(k,GOLD,(s*.224,.531,.199),(s*.251,.221,.152),.037)
        self.spur(k,GOLD,(s*.245,.477,.158),(s*.342,.648,.049),.035)
        self.gem(k,EMBER,(s*.214,.493,.214),.034,.077,.017)
        self.spur(side(s)+"Foot",ROYAL,(s*.225,.107,.089),(s*.276,.064,.353),.104)
        self.spur(side(s)+"Foot",GOLD,(s*.229,.144,.13),(s*.279,.065,.354),.031)

    def weapons(self):
        h=hand(-1)
        def p(y,x=0,z=0):
            return add(self.hands[-1],(x,y,z))
        self.limb(h,INK,p(-.296),p(.174),.046,n=12)
        self.gem(h,GOLD,p(-.277),.088,.112,.071)
        for y in [-.197,-.122,.101,.145]:
            self.limb(h,GOLD,p(y),p(y+.031),.056,n=10)
        self.band(h,"steel:87799b",[(*p(.137),.119,.061),(*p(.283),.137,.065),
                  (*p(.412),.085,.044),(*p(1.206),.121,.043),(*p(1.423),.002,.003)],8)
        for s in SIDE:
            self.tube(h,"pearl:ffe8bb",[p(y,s*x) for y,x in [(.218,.123),(.421,.089),
                      (1.213,.123),(1.42,0)]],[.016,.021,.019,.002])
            self.tube(h,ROYAL,[p(.216),p(.201,s*.124),p(.302,s*.205),p(.457,s*.258)],
                      [.074,.068,.049,.003],8)
            self.tube(h,GOLD,[p(.219,0,.068),p(.215,s*.119,.061),
                      p(.314,s*.217,.036),p(.416,s*.242,.014)],.017)
            self.gem(h,GOLD,p(.223,0,s*.059),.097,.143,.052)
            self.gem(h,EMBER,p(.226,0,s*.105),.052,.079,.027)
            self.tube(h,EMBER,[p(.335,0,s*.052),p(.538,0,s*.046),
                      p(1.132,0,s*.044),p(1.307,0,s*.022)],[.018,.012,.007,.003])
        self.section("MainHand")

if __name__=="__main__":
    for maker in [IceQueen,HornWarden,AbyssWarden,ChaosLord,DemonKing]:
        maker().make()
