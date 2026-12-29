"""Alternate costume and NPC studies. Keep gameplay IDs independent of art studies."""
from math import sin, cos, pi
from cast import (Person, side, HEAD, HAIR, CAPE, CHEST, SPINE, PALE, BRASS,
                  STEEL, GOLD, GEM, CREAM, SIDE, add, mul, unit, X, Z)
from places import Place, BRONZE, TEAL, MINT, ROCK, SHADE, WOOD, BROWN, PALE as STONE

# Start with the regular character's skeleton, layered clothing and material family.
VARIANTS = {
    'vanguard': ('warrior',True,(.992,'244246','9d302b','e7b18c','803e29','673326')),
    'windbow': ('mason',True,(.986,'458688','acd6c5','f4ceb3','ffe197','534435')),
    'astrologer': ('mage',False,(1.021,'29415f','476796','dbac88','151d2a','283142')),
    'priest': ('mage',True,(.979,'eee2cd','c49854','e6ad83','e2e2d7','825937')),
    'nightblade': ('mason',True,(.981,'222130','5e324e','dc9971','1e1722','342837')),
    'warlock': ('mage',False,(1.005,'6f2737','24192f','cb9474','1c151c','33192b')),
    'scout': ('warrior',False,(.963,'534741','a6533d','c08967','492d29','472a23')),
    'ranger': ('mason',True,(1.003,'385845','84934a','e1a880','cfd6cc','623723')),
    'oracle': ('io',False,(1.018,'335d97','6789a9','b47c52','ddd6be','46383a'))
}


class Study(Person):
    def __init__(self,name):
        key,woman,tones=VARIANTS[name]
        grips={}
        if name in ('windbow','ranger'): grips[1]=(.321,1.01,.205)
        if name=='nightblade': grips[1]=(.276,.925,.144)
        if name in ('priest','oracle','ranger'): grips[1 if name!='ranger' else -1]=(
            -.204 if name=='ranger' else .204,1.09,.228)
        if name=='oracle': grips[-1]=(-.167,1.078,.244)
        super().__init__(key,variant=name,palette=tones,woman=woman,grips=grips)

    def haircut(self):
        style=self.key
        if self.output in ('astrologer','warlock','vanguard'): self.key='healer' if self.output!='astrologer' else 'mason'
        super().haircut()
        self.key=style
        if self.output in ('windbow','ranger'):
            for s in SIDE:
                self.limb(HEAD,self.skin,(s*.077,1.67,.002),(s*.181,1.761,-.046),.029,.001,9)
                self.limb(HEAD,PALE,(s*.103,1.662,.005),(s*.109,1.606,.013),.007,.003)
            self.oval(HAIR,self.hair,(0,1.811,-.088),(.066,.076,.073))
            for i in range(-3,4):
                x=i*.016
                self.tube(HAIR,self.hair,[(x,1.836,-.105),(x,1.77,-.171),
                     (x+.03,1.609,-.192),(x-.023,1.416,-.218),(x-.037,1.287+x,-.266)],
                     [.024,.023,.026,.018,.001],9)
            self.ring(HAIR,GOLD,(0,1.765,-.168),.061,.008,X,Z)
        if self.output=='priest':
            self.ring(HEAD,GOLD,(0,1.789,-.168),.19,.007)
            for k in range(17):
                a=pi*k/16
                self.limb(HEAD,GOLD,(.176*cos(a),1.789+.176*sin(a),-.167),
                          (.22*cos(a),1.789+.22*sin(a),-.167),.009,.001)

    def body(self):
        super().body()
        if self.output in ('nightblade','ranger','windbow'):
            self.cloth(CAPE,self.cloth2,[(.83,.325,.255,-.054),(1.182,.266,.181,-.033),
                       (1.47,.248,.156,0),(1.528,.146,.079,0)],(1.29,4.99),9,.057)
            for s in SIDE:
                for i in range(3):
                    start=(s*(.059+.036*i),1.51-.018*i,.089)
                    self.limb(CHEST,STEEL if self.output=='windbow' else GOLD,
                              start,add(start,(s*.075,.021,.012)),.019,.001,7)
        if self.output=='scout':
            self.tube(CHEST,CREAM,[(-.17,1.475,.072),(-.073,1.356,.149),(.078,1.203,.129),
                                   (.157,1.124,.064)],.033,11)
            self.oval(CHEST,'linen:883931',(-.07,1.35,.18),(.026,.015,.008))
        if self.output=='oracle':
            for i in range(-5,6):
                self.oval(CHEST,CREAM,(i*.029,1.422+i*i*.003,.139-i*i*.0029),(.018,.036,.011),8,5)
            for i in range(-1,2):
                self.limb(CHEST,GOLD,(i*.029,1.378,.159),(i*.029,1.287,.159),.012,.004)

    def tome(self,j,h):
        if self.output=='oracle': h=(0,1.094,.259)
        width=.186 if self.output=='oracle' else .094
        for z,col in ((.017,self.hide),(.033,CREAM),(.044,self.cloth1)):
            self.band(j,col,[(*add(h,(0,y,z)),width,.009) for y in [-.037,.169]],10)
        for s in SIDE:
            self.limb(j,GOLD,add(h,(s*width,-.041,.04)),add(h,(s*width,.175,.04)),.009)
        self.oval(j,GOLD,add(h,(0,.072,.058)),(.028,.038,.009))

    def bow(self,j,h):
        for s in SIDE:
            pts=[add(h,(dx,s*dy,dz)) for dx,dy,dz in
                 [(0,0,0),(.069,.194,.036),(.062,.381,.017),(.012,.536,-.081),(-.016,.638,-.122),(.021,.721,-.121)]]
            self.tube(j,self.hide,pts,[.022,.036,.023,.018,.012,.005],10)
            self.tube(j,GOLD,[add(p,(.012,0,.014)) for p in pts],[.009,.014,.011,.01,.009,.003])
            self.oval(j,STEEL,pts[1],(.032,.05,.042))
            if self.output=='windbow':
                self.limb(j,PALE,pts[-1],add(h,(-.016,0,-.122)),.0025)
        for i in range(6):
            x=-.239+i*.024
            self.limb(CHEST,self.hide,(0,1.172,-.202),(x,1.67,-.244),.006)
            self.limb(CHEST,CREAM,(x*.87,1.613,-.24),(x,1.714,-.246),.011,.017,5)
        self.limb(CHEST,self.hide,(.088,1.012,-.212),(-.119,1.517,-.229),.058,.087,16)
        self.limb(CHEST,GOLD,(-.102,1.482,-.226),(-.119,1.517,-.229),.088,.09,16)

    def items(self):
        name=self.output
        for s in SIDE:
            j,h=side(s)+'Hand',self.hands[s]
            if name=='nightblade' or (name=='vanguard' and s<0):
                length=.82 if name=='vanguard' else .352
                v=unit((s*.41,-.54,.78))
                def at(d): return add(h,mul(v,d))
                self.limb(j,self.hide,at(-.146),at(.117),.019)
                self.limb(j,BRASS,add(at(.105),(-.117,0,0)),add(at(.105),(.117,0,0)),.019)
                self.sweep(j,STEEL,[(*at(.11+length*t),w,.011) for t,w in
                           [(0,.041),(.27,.066),(.76,.044),(1,.001)]],4)
                self.oval(j,'gem:b54363',add(at(.11),(0,0,.023)),.017)
            if name in ('windbow','ranger') and s>0: self.bow(j,h)
            if (name in ('priest','oracle') and s>0) or (name=='ranger' and s<0): self.tome(j,h)
            if name in ('astrologer','priest','warlock') and s<0:
                if name=='astrologer': self.staff(j,h)
                else:
                    o=add(h,(-.091,.668,.018))
                    self.limb(j,self.hide,add(h,(.126,-.974,-.024)),o,.018,.024)
                    self.ring(j,GOLD,o,.133,.014)
                    self.oval(j,'gem:bb60e7' if name=='warlock' else PALE,o,(.063,.108,.063),8,4)
                    if name=='warlock':
                        self.tube(j,BRASS,[add(o,(.038*sin(.46*i)+.074-.003*i,-.52+.021*i,
                                  .038*cos(.46*i))) for i in range(26)],.013)
                    else: self.ring(j,GOLD,o,.156,.006)
            self.section('MainHand' if s<0 else 'OffHand')


def landmarks():
    p=Place()
    for s in SIDE:
        p.tube(WOOD,(s*1.24,.388,-.34),(s*1.24,.388,.34),.042)
        p.tube(WOOD,(-1.24,.39,s*.329),(1.24,.39,s*.329),.036)
        for t in SIDE:
            p.block(BROWN,(s*.839,.19,t*.285),(.094,.38,.081))
            p.tube(BRONZE,(s*.99,.39,t*.329),(s*1.056,.39,t*.329),.044)
    for i in range(15):
        p.block('linen:dec999',(0,.32+.00125*(i-7)**2,(i-7)*.042),(2.01,.051,.044),.007)
    p.block('linen:f1e2be',(-.709,.412,0),(.382,.111,.509))
    p.disk(BRONZE,(-.94,.39,-.335),.88,.024)
    p.tube(BRONZE,(-.94,1.27,-.335),(-.638,1.27,-.335),.023)
    p.disk(TEAL,(-.644,.92,-.335),.065,.088,.124,8)
    p.disk(MINT,(-.644,.985,-.335),.163,.091,.091,8)
    p.disk(TEAL,(-.644,1.148,-.335),.117,.135,.019,8)
    p.save('stretcher')
    p=Place()
    for i in range(3): p.block(SHADE,(0,.064+i*.124,0),(2.15-i*.25,.129,1.34-i*.26))
    p.block(SHADE,(0,1.121,-.143),(1.32,1.492,.294))
    for s in SIDE:
        for k in range(4):
            p.block(ROCK if k%2 else STONE,(s*.722,.513+.269*k,0),(.309,.258,.594))
        for y in [.426,1.383]:p.disk(BRONZE,(s*.722,y,0),.05,.231,.206,8)
    p.half_arch(ROCK,0,1.484,0,.726,.345,.639,13)
    p.half_arch(BRONZE,0,1.484,.321,.685,.076,.055,19)
    p.block(TEAL,(0,1.072,.044),(.822,1.23,.229))
    p.block(BRONZE,(0,1.183,.196),(.449,.449,.08),roll=pi/4)
    p.block(MINT,(0,1.183,.239),(.242,.242,.049),roll=pi/4)
    p.save('alcove')


if __name__=='__main__':
    for name in VARIANTS: Study(name).make()
    landmarks()
