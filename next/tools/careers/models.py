"""Create the 48 skinned GLB previews from the career catalog. Y up, right hand on -X."""
from math import cos, sin, pi, tau
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/field_models'))
import cast_mesh
from cast import (Person, side, add, mul, unit, HIP, HEAD, CHEST, SPINE, HAIR, CAPE,
                  SIDE, X, UP, Z, GOLD, PALE, STEEL, DARK, BRASS, CREAM)

DEST = ROOT / 'models/careers'
# Tunic, contrast, skin, hair, boot. Base clothes keep the silhouettes recognizable.
PALETTE = {
    'warrior': ('243961 912a28 e6b687 492b22 502b24', '862837 26385a efbc9b a94432 4d2222'),
    'mage': ('232453 415ba0 d4a276 bdb2a2 402537', '3a204f 7d376f f1c3ac 302037 3d2342'),
    'archer': ('1e4536 968039 e9be8c e3a849 57361f', '1a695a 418574 f3ccac f6c059 63432b'),
    'monk': ('f2ddad b54f21 c18055 502c22 673122', 'e1ecfa 374699 f5cdb7 dad6f8 37304a'),
    'assassin': ('292340 981f32 bb754b 271720 38232c', '113440 137d80 c68c66 241831 32212c'),
}
# Distinct material families for all forks, including the two faiths.
ACCENT = {
    'sword':('702238','d5362d','ff7446'), 'knight':('243564','3861b3','6fcfff'),
    'arcane':('342565','627ae1','79f7ff'), 'undead':('192333','1b625d','87ffbd'),
    'shot':('1a534e','c89b3e','ffffb0'), 'wind':('154467','249c98','b9fff1'),
    'priest':('e9d8b1','795981','fae6ac'), 'sun':('f8e7c9','ca5623','ffca3a'),
    'moon':('ccdafa','41469c','91eaff'), 'shadow':('231b37','813474','e79aff'),
    'poison':('193431','498345','c4f352'),
}


class Adventurer(Person):
    def __init__(self, job, sex, rank, route, key):
        f = sex == 2
        cloth, bright, skin, hair, leather = PALETTE[job][sex-1].split()
        jewel = ['e44b36','96bcff','a4e473','f6b943' if not f else 'b6ceff','77e4eb'][list(PALETTE).index(job)]
        if rank:
            cloth, bright, jewel = ACCENT[route]
        base = dict(warrior='warrior', mage='mage', archer='driver', monk='mage', assassin='mason')[job]
        grips = {1:(.264,.933,.115), -1:(-.264,.938,.105)}
        if job in ('mage','monk'):
            grips[-1] = (-.324,1.02,.208)
        if job == 'archer':
            grips[-1] = (-.302,1.007,.18)
        if route=='knight' or (job=='warrior' and not f and rank==0):
            grips[1] = (.30,1.065,.218)
        scale = [1.016,1.0,.979,.995,.982][list(PALETTE).index(job)] * (.959 if f else 1)
        super().__init__(base, variant=key, palette=(scale,cloth,bright,skin,hair,leather), woman=f, grips=grips)
        self.job, self.rank, self.route = job, rank, route
        self.stone = 'gem:'+jewel
        self.metal = STEEL if route in ('moon','shadow','undead','wind') else GOLD

    def crest(self, bone, center, size, moon=False, rays=0):
        if moon:
            self.tube(bone,PALE,[add(center,(size*cos(a*pi/16),size*sin(a*pi/16),0))
                                for a in range(12,37)],
                      [size*(.014+.174*sin(a*pi/24)) for a in range(25)])
        else:
            self.ring(bone,self.metal,center,size,size*.064)
        self.oval(bone,self.stone,center,(size*.36,size*.52,size*.30),8,4)
        for i in range(rays):
            d=(cos(tau*i/rays),sin(tau*i/rays),0)
            self.limb(bone,PALE,add(center,mul(d,size*.92)),
                      add(center,mul(d,size*(1.24 if i%2 else 1.59))),size*.093,.001,5)

    def haircut(self):
        job, r, tier = self.job, self.route, self.rank
        key=self.key
        self.key='warrior'
        super().haircut()
        self.key=key
        if self.woman or job=='archer' or r=='undead':
            for n in range(-4,5):
                x=.019*n
                end=1.18 if self.woman and job!='assassin' else 1.46
                self.tube(HAIR,self.hair,[(x*.64,1.795,-.067),(x,1.689,-.112),
                    (x*1.32,1.527,-.167),(x*1.5+.029,end+.026*abs(n),-.265 if end<1.4 else -.208)],
                    [.029,.037,.031,.004],8)
        if self.woman:
            # Narrow tapered face-framing strands, with the free ends on the chest.
            for s in SIDE:
                if job=='assassin' and s>0:
                    continue
                path=[(s*.076,1.726,.052),(s*.091,1.613,.058),(s*.113,1.514,.101),
                      (s*.129,1.405,.132),(s*.113,1.309,.156)]
                self.tube(HEAD,self.hair,path,[.019,.026,.022,.015,.002],9)
                if job in ('archer','warrior','monk'):
                    for i in range(8):
                        t=i/8
                        self.oval(CHEST,self.hair,(s*(.108+.017*sin(t*4)),1.546-.218*t,
                            .092+.067*t),(.022-.009*t,.025,.018),7,4)
                    self.oval(CHEST,GOLD,(s*.122,1.341,.146),(.017,.011,.018))
        if job=='mage' and r!='undead':
            # Broad brim and an uneven folded crown.
            self.band(HEAD,self.cloth1,[(0,1.75,0,.122,.122),(0,1.76,0,.248,.218),
                 (0,1.775,0,.24,.209),(0,1.79,0,.135,.129),(.014,1.943,-.02,.078,.081),
                 (.072,2.067,-.067,.034,.04),(.155,2.09,-.058,.004,.004)],24)
            self.band(HEAD,self.cloth2,[(0,1.784,0,.142,.14),(.004,1.832,-.002,.127,.121)],24)
            self.ring(HEAD,GOLD,(0,1.764,0),.246,.005,X,(0,0,.878))
            self.crest(HEAD,(0,1.811,.144),.034)
        if job=='mage' and not self.woman:
            for i in range(-3,4):
                self.tube(HEAD,self.hair,[(i*.019,1.636,.096-.005*i*i),
                    (i*.018,1.587,.092),(i*.009,1.49+.024*abs(i),.124)],[.012,.022,.001])
        if job=='archer':
            self.crest(HEAD,(0,1.742,.098),.022)
            for s in SIDE:
                self.sweep(HEAD,self.skin,[(s*.074,1.664,0,.024,.013),
                    (s*.128,1.691,-.02,.024,.009),(s*.20,1.762,-.057,.002,.002)],9)
                self.oval(HEAD,GOLD,(s*.12,1.669,-.009),.01)
        if job=='assassin':
            for i in range(4):
                t=.026*i
                self.oval(HEAD,self.cloth2 if i==1 else self.cloth1,
                        (0,1.75+t,-.022),(.115-.004*i,.047,.131-.004*i),16,5)
            self.crest(HEAD,(0,1.776,.115),.033)
            self.band(HEAD,self.cloth1,[(0,1.554,.018,.076,.08),(0,1.61,0,.092,.117),
                       (0,1.657,.01,.096,.108)],22)
            self.tube(HAIR,self.cloth2,[(.069,1.778,-.072),(.158,1.607,-.142),
                       (.292,1.52,-.238),(.363,1.461,-.212)],[.034,.027,.022,.001])
        if job=='monk' or tier and job in ('warrior','archer') or r=='undead':
            self.ring(HEAD,self.metal,(0,1.752,0),.108,.007,X,Z)
            self.oval(HEAD,self.stone,(0,1.751,.109),(.014,.026,.011))
            if tier:
                for i in range(-2,3):
                    x=i*.047
                    self.limb(HEAD,self.metal,(x,1.756,.108-5*x*x),
                         (x*1.36,1.834+.032*tier-.018*abs(i),.072-5*x*x),.024,.001,5)
        if r in ('sun','moon'):
            self.crest(HEAD,(0,1.81,-.238),.242,r=='moon',18 if r=='sun' else 0)

    def cloth(self,bone,col,rows,*args,**kwargs):
        # Replace the field worker's apron with a split riding coat.
        if getattr(self,'tailoring',False) and bone==HIP:
            return
        super().cloth(bone,col,rows,*args,**kwargs)

    def arm(self,s):
        key=self.key
        if self.job=='archer' and s<0:
            self.key='mason'
        super().arm(s)
        self.key=key

    def body(self):
        self.tailoring=self.job in ('assassin','archer')
        super().body()
        self.tailoring=False
        job, r, tier=self.job, self.route, self.rank
        if job in ('assassin','archer'):
            self.band(SPINE,self.cloth2,[(0,1.11,.004,.176,.128),(0,1.155,0,.174,.124)],24)
            self.oval(CHEST,self.cloth2,(0,1.49,.004),(.183,.071,.137),20,7)
            self.cloth(HIP,self.cloth1,[(.55,.323,.275,-.044),(.815,.268,.198,-.025),
                (1.039,.194,.155,0)],(.68,5.6),12,.034,n=48)
            for s in SIDE:
                self.tube(HIP,GOLD,[(s*.126,1.024,.125),(s*.18,.818,.151),
                                  (s*.216,.612,.189)],.007)
                self.sweep(HIP,self.cloth2,[(s*.082,1.038,.156,.062,.018),
                            (s*.113,.91,.171,.056,.016),(s*.139,.772,.176,.034,.013)],10)
                self.oval(HIP,self.metal,(s*.141,.756,.176),(.026,.041,.012),5,4)
                self.tube(CHEST,self.metal,[(s*.122,1.48,.116),(s*.073,1.401,.153),
                                         (0,1.35,.166)],.006)
                arm=side(s)+'Forearm'
                elbow=self.joints[arm][2]
                delta=tuple(b-a for a,b in zip(elbow,self.hands[s]))
                def at(t):
                    return add(elbow,mul(delta,t))
                self.limb(arm,self.hide,at(.16),at(.82),.061,.044,10)
                for t in [.18,.31,.77]:
                    self.limb(arm,self.metal,at(t),at(t+.044),.064-t*.019)
            self.crest(CHEST,(0,1.398,.17),.041)
            if job=='assassin':
                self.tube(SPINE,self.cloth2,[(-.143,1.15,.082),(0,1.12,.137),
                             (.118,1.096,.121),(.18,1.072,.026)],[.024,.039,.033,.021])
                self.tube(HIP,self.cloth2,[(.153,1.065,.086),(.211,.922,.15),
                           (.232,.71,.171),(.188,.563,.19)],[.037,.05,.029,.002])
        if job=='archer':
            self.limb(CHEST,self.hide,(.13,1.03,-.193),(.245,1.551,-.227),.066,.077)
            for i in range(5):
                x=.19+i*.023
                self.limb(CHEST,BRASS,(x,1.515,-.227),(x+.06,1.737,-.239),.005)
                self.limb(CHEST,CREAM,(x+.047,1.671,-.24),(x+.072,1.752,-.24),.014,.002)
        if r=='poison':
            for i in range(3):
                x=-.047-.056*i
                self.oval(HIP,self.stone,(x,.994,.191+x*.11),(.026,.044,.028))
                self.oval(HIP,GOLD,(x,1.034,.191+x*.11),.018)
        if job=='monk':
            self.crest(CHEST,(0,1.369,.171),.061,
                       r=='moon' or (tier<2 and self.woman), 10 if r=='sun' or tier<2 and not self.woman else 0)
        if tier:
            for s in SIDE:
                joint=side(s)+'UpperArm'
                x=s*self.shoulder
                self.oval(joint,self.metal,(x,1.484,0),(.108,.064,.127),12,5)
                self.oval(joint,self.cloth2,(x,1.502,0),(.104,.06,.119),12,5)
                self.oval(joint,self.stone,(x,1.492,.117),(.018,.03,.014),7,4)
                if tier==2:
                    for i in range(3):
                        a=(x+s*.036,1.515,-.06+i*.045)
                        length=.12 if r not in ('shot','wind','shadow') else .185
                        self.limb(joint,PALE if i==1 else self.metal,a,
                            add(a,(s*(length-.03*i),.158-.038*i,-.124)),.034,.001,5)
        if tier==2:
            self.cloth(CAPE,self.cloth1,[(.224,.502,.442,-.20),(.707,.396,.335,-.17),
                (1.45,.225,.208,-.014)],(1.78,4.50),12,.047,[0,.26,.91],44)
            self.cloth(CAPE,self.metal,[(.222,.505,.445,-.20),(.246,.497,.44,-.20)],
                       (1.78,4.50),12,.047,n=44)
            self.crest(CAPE,(0,1.001,-.452),.118,r=='moon',8 if r in ('arcane','shot','sun') else 0)

    def sword(self,b,h,s,short):
        # Outward cant keeps the grip in front of the hip and the edge away from the arm.
        direction=unit((s*(.54 if short else .38),.81,.55))
        def at(u): return add(h,mul(direction,u))
        width=.033 if short else .048
        length=(.49 if short else .91)+.062*self.rank
        self.limb(b,self.hide,at(-.136),at(.131),.019)
        self.oval(b,self.metal,at(-.14),.029)
        self.limb(b,self.metal,add(at(.114),(-.121,-s*.055,0)),add(at(.114),(.121,s*.055,0)),.016)
        self.oval(b,self.stone,at(.114),.034)
        pts=[]
        for t,f in [(0,.82),(.12,1.12),(.55,.84),(.81,1.06 if short else .60),(1,.009)]:
            p=add(at(.123+(length-.123)*t),(s*.19*t*t if short else 0,0,0))
            pts.append((*p,width*f,.012))
        self.sweep(b,STEEL,pts,4)
        self.tube(b,self.stone,[add(p[:3],(0,0,.014)) for p in pts],.0035)

    def bow(self,b,h):
        w= .69 + .054*self.rank
        self.limb(b,self.hide,add(h,(0,-.14,0)),add(h,(0,.14,0)),.021)
        for s in SIDE:
            pts=[add(h,(-x,s*t*w,z)) for t,x,z in
                 [(.12,0,0),(.38,.044,.081),(.62,.128,.102),(.94,.203,-.062),(1,.264,.017)]]
            self.tube(b,self.metal,pts,[.024,.019,.016,.013,.003],8)
            self.tube(b,self.cloth2,[add(p,(-.015,0,.006)) for p in pts],[.014,.026,.022,.008,.002])
            self.limb(b,CREAM,pts[-1],add(h,(-.248,0,-.128)),.0024)
            self.oval(b,self.stone,pts[1],.028)

    def items(self):
        r,job=self.route,self.job
        for s in SIDE:
            b,h=side(s)+'Hand',self.hands[s]
            if job=='assassin' or job=='warrior' and (s<0 or r=='sword' and self.rank==2):
                self.sword(b,h,s,job=='assassin')
            elif s<0 and job=='archer':
                self.bow(b,h)
            elif s<0 and job in ('mage','monk'):
                top=add(h,(-.113,.656,.068))
                bottom=add(h,(.125,-.938,-.084))
                self.limb(b,self.hide,bottom,add(top,(.022,-.123,0)),.018)
                self.limb(b,self.metal,add(top,(.041,-.242,0)),add(top,(.02,-.108,0)),.026,.016)
                moon=r=='moon' or job=='monk' and self.woman and self.rank<2
                self.crest(b,top,.138,moon,14 if job=='monk' and not moon else 0)
                if r=='undead':
                    for i in (-1,1):
                        self.limb(b,CREAM,add(top,(.105*i,-.074,0)),add(top,(.184*i,.223,0)),.028,.002)
                if job=='mage':
                    self.ring(b,STEEL,top,.153,.006,unit((.76,.6,0)),unit((-.27,.21,1)))
                    if self.rank==2:
                        self.ring(b,GOLD,top,.192,.005,unit((-.69,.68,0)),unit((.26,.24,1)))
            elif s>0 and (r=='knight' or job=='warrior' and not self.rank and not self.woman):
                o=add(h,(.063,0,.126))
                self.limb(b,self.hide,h,o,.022)
                for dz,k,mat in [(0,1,GOLD),(.02,.911,self.cloth1)]:
                    self.band(b,mat,[(*add(o,(0,y*k,dz)),w*k,.03) for y,w in
                        [(-.407,.01),(-.245,.181),(-.06,.237),(.244,.237),(.32,.098)]],12)
                self.crest(b,add(o,(0,.013,.063)),.128,False,8)
            self.section('MainHand' if s<0 else 'OffHand')


def build(catalog):
    cast_mesh.FOLDER=DEST
    for model in catalog['Models']:
        for sex in (1,2):
            name=model['Key']+('_m' if sex==1 else '_f')
            Adventurer(model['Base'],sex,model['Tier'],model['Style'],name).make()


if __name__=='__main__':
    build(json.loads((ROOT/'doc/careers/atlas.json').read_text(encoding='utf8')))
