"""The six creation cards use five new Bip01 skins and the existing elven archer."""
from math import cos, sin, pi, tau
from heraldry import embroidery
from hands import hands
from cast_mesh import lerp
from cast import Person, add, side, HIP, SPINE, GOLD, BRASS, STEEL, PALE, CHEST, CAPE, SIDE

SKINS = {
    "paladin": ("warrior", False, (1.01, "193972", "244ca1", "e7b088", "302422", "563120")),
    "swordswoman": ("warrior", True, (.98, "8c2730", "65182f", "e9b38d", "933921", "572c23")),
    "wizard": ("mage", False, (1, "223759", "405d98", "daab89", "bdb9ae", "372732")),
    "moon": ("mage", True, (.98, "222750", "989ed1", "efc4a8", "eeeafc", "454363")),
    "assassin": ("mason", False, (.99, "252031", "9a2835", "bf825a", "231c20", "492d23")),
}


class Starter(Person):
    # Stock guards are complete skinned sections. An equipped item replaces
    # only its own layer, preserving the sleeves, legs, cape and grip.
    separate_guards = True

    def __init__(self, name):
        base, female, palette = SKINS[name]
        grips = {1: (.276, .925, .144)} if name == "assassin" else {}
        super().__init__(base, variant=name, palette=palette, woman=female, grips=grips)

        if self.soldier:
            self.joint("Tabard",HIP,(0,1.029,.148))
            self.plate="steel:8fa3bf" if name=="paladin" else "steel:b8c4cc"
        else:
            for label,s in [("Apron_L",1),("Apron_R",-1)]:
                self.joint(label,HIP,(s*.095,1.007,.113))
            if self.robe:
                self.joint("Overskirt",HIP,(0,.997,-.125))
        if name=="moon":
            self.cloth1,self.cloth2="linen:54669c","silk:d7e5ff"
            for s,key in [(-1,"_R"),(1,"_L")]:
                self.joint("Sleeve"+key,side(s)+"UpperArm",(s*.208,1.348,-.021))
                self.joint("Fold"+key,"Sleeve"+key,(s*.293,1.135,-.098))

        self.lining=self.cloth1

    def belt(self,waist,k):
        start=len(self.verts)
        super().belt(waist,k)
        # The lower edge is cinched to the garment while the upper edge
        # responds to the spine. The buckle follows the same gradient.
        hip,spine=self.joints[HIP][0],self.joints[SPINE][0]
        for i in range(start,len(self.verts)):
            t=min(.66,max(.08,(self.verts[i][1]-1.023)*6.))
            self.bones[i]=(spine,hip,0,0)
            self.weights[i]=(t,1.-t,0,0)

    def overskirt(self,coat,cuff,low,slit,border):
        # Use contiguous rows for the woven hem and its piping, so they
        # cannot intersect or separate when the robe folds over the knee.
        bottom=(low,.382,.317,-.079)
        knee=(.45,.326,.281,-.046)
        rows=[lerp(bottom,knee,d/(knee[0]-low)) for d in (0.,.018,.038,.052,.155)]
        rows.extend([knee,(.74,.274,.231,-.025),(.953,.215,.176,-.015),(1.048,.178,.138,-.004)])
        edges=[[],[]]
        for material,a,b in [(cuff,0,1),(coat,1,2),(PALE,2,3),(coat,3,len(rows)-1)]:
            start=len(self.verts)
            portion=rows[a:b+1]
            progress=[(r[0]-low)/(rows[-1][0]-low) for r in portion]
            self.cloth(HIP,material,portion,border,18,.006,n=78,progress=progress)
            for j in range(b-a):
                for i in range(2):
                    edges[i].append(self.verts[start+79*j+78*i])
        for i in range(2):
            edges[i].append(self.verts[-79+78*i])
            self.tube(HIP,GOLD,edges[i],.005)

    def lower_coat(self,coat,cuff):
        start=len(self.verts)
        super().lower_coat(coat,cuff)
        if self.soldier:
            return
        # Apply one continuous weight field to the embroidered edges, main
        # fabric and lining. Leave the cape and the upper belt on their mounts.
        left,right=[self.joints["Apron_"+s][0] for s in ("L","R")]
        hip=self.joints[HIP][0]
        back=self.joints["Overskirt"][0] if self.robe else hip
        def clamp(x):
            return min(1.,max(0.,x))
        for i in range(start,len(self.verts)):
            if self.bones[i][0]!=hip:
                continue
            x,y,z=self.verts[i]
            free=clamp((1.028-y)*13.)
            # Below the knee the fabric drapes down toward the shin.
            if self.robe:
                free*=.55+.45*clamp((y-.185)*3.15)
            front=clamp((z+.022)*9.) if self.robe else 1.
            share=clamp(.5+x*4.)
            self.bones[i]=(left,right,back,hip)
            self.weights[i]=(free*front*share,free*front*(1.-share),free*(1.-front),1.-free)

    def mantle(self):
        kind=self.output
        if kind=="assassin":
            # Split scarf tails and sash, free of the off-hand blade.
            for s in SIDE:
                self.sweep(CAPE,"silk:b33036",[(s*.058,1.493,-.084,.064,.021),
                    (s*.096,1.30,-.166,.089,.024),(s*.142,1.082,-.187,.079,.022),
                    (s*.227,.88+.096*s,-.246,.003,.003)],7)
            self.band(SPINE,"silk:a42638",[(0,1.01,0,.193,.157),
                      (0,1.04,0,.197,.156),(0,1.074,0,.191,.148)],16)
            self.oval(SPINE,GOLD,(-.089,1.042,.132),(.051,.034,.024),8,4)
            self.embroider(HIP,[(.556,.31,.231,.008),(.882,.255,.186,.01),(1.027,.20,.157,0)],
                           (-.72,.72),6,.032,[0,0,0])
            return
        low={"paladin":.442,"swordswoman":.49,"moon":.255,"wizard":.283}[kind]
        wide=.43 if self.soldier else .466
        span=1.61 if self.soldier else 1.27
        rows=[(low,wide,.415,-.126),(.724,.36,.318,-.103),
              (1.004,.317,.275,-.046),(1.212,.273,.209,-.032),
              (1.419,.254,.152,-.02),(1.514,.181,.101,0)]
        if kind=="moon":
            rows[-2:]=[(1.419,.237,.138,-.066),(1.512,.131,.094,-.04)]
        if kind=="wizard":
            rows[-3:]=[(1.212,.247,.182,-.099),(1.419,.242,.141,-.078),(1.512,.143,.096,-.04)]
        self.embroider(CAPE,rows,(span,2*pi-span),10,.068 if kind=="moon" else .021,
                       [0,.12,.28,.53,.84,1])
        if kind=="moon":
            for s in SIDE:
                self.stole(s)

    def stole(self,s):
        suffix="_L" if s>0 else "_R"
        arm=side(s)+"UpperArm"
        shoulder=self.joints[arm][2]
        elbow=self.joints[side(s)+"Forearm"][2]
        # Close-fitting sleeve under the loose hanging cloth. Its hem follows
        # the upper arm while the streamers stay clear of the staff hand.
        self.sweep(arm,"silk:afc3e8",[(*lerp(shoulder,elbow,t),w,w*1.09)
                   for t,w in [(.09,.063),(.24,.068),(.475,.060),(.62,.061)]],12)
        self.sweep(arm,GOLD,[(*lerp(shoulder,elbow,t),.064,.068)
                   for t in [.56,.608]],12)
        bone="Sleeve"+suffix
        base=len(self.verts)
        panels=[(s*.208,1.35,-.022,.043,.039),(s*.244,1.297,-.051,.076,.037),
                (s*.287,1.202,-.079,.072,.028),(s*.301,1.112,-.111,.057,.023),
                (s*.306,1.004,-.166,.041,.023),(s*.332,.897,-.213,.051,.019),
                (s*.363,.832,-.269,.036,.013),(s*.407,.792,-.294,.003,.003)]
        self.sweep(bone,"silk:9fbbed",panels,12)
        for index in [1 if s>0 else 5,4 if s>0 else 2]:
            self.tube(bone,PALE if index in [1,5] else self.cloth2,
                      [self.verts[base+12*j+index] for j in range(len(panels))],
                      [.002,.004,.005,.005,.005,.004,.003,.001],5)
        for face in [3,9]:
            self.tube(bone,GOLD,[self.verts[base+12*j+face] for j in range(3,8)],
                      [.001,.003,.006,.003,.001],5)
        # Embroidery follows the same gradient as the cloth below it.
        fold=self.joints["Fold"+suffix][0]
        for i in range(base,len(self.verts)):
            w=min(1.,max(0.,(1.20-self.verts[i][1])*5.6))
            self.bones[i]=(self.joints[bone][0],fold,0,0)
            self.weights[i]=(1.-w,w,0,0)

    def embroider(self,bone,rows,span,pleats,hem,weight):
        start=len(self.verts)
        self.cloth(bone,"brocade:ffffff",rows,span,pleats,hem,weight,48)
        self.textures["brocade"]=embroidery(self.output)
        for row,(y,*_) in enumerate(rows):
            for j in range(49):
                self.uv[start+row*49+j]=(j/48,(rows[-1][0]-y)/(rows[-1][0]-rows[0][0]))

    def gemstone(self,bone,color,pos,r,h,d):
        x,y,z=pos
        self.band(bone,color,[(x,y-h,z,.001,.001),(x,y,z,r,d),
                  (x,y+h*.39,z,r*.77,d*.85),(x,y+h,z,.001,.001)],6)

    def shoulder_guard(self,s):
        from pauldrons import shoulder
        shoulder(self,s)

    def face(self):
        from field_faces import face
        face(self)
        self.haircut()

    def haircut(self):
        from field_hair import hair
        hair(self)
        if self.output == "wizard":
            from headwear import wizard_hat
            wizard_hat(self)
        elif self.output == "assassin":
            from headwear import head_wrap
            head_wrap(self)
            self.tube(CAPE,"silk:1d304c",[(0,1.53,-.113),(.095,1.364,-.202),
                (.18,1.083,-.238),(.253,.971,-.322)],[.049,.046,.033,.003])
        elif self.output == "moon":
            from headwear import moon_crown
            moon_crown(self)

    def staff(self,bone,h):
        from foci import staff
        staff(self,bone,h)

    def shield(self, bone, h):
        from kite_shield import shield
        first=len(self.verts)
        shield(self,bone,h)
        if self.woman:
            # Fit the grip to the narrower glove without moving the palm socket.
            self.verts[first:]=[lerp(h,v,.918) for v in self.verts[first:]]

    def body(self):
        super().body()
        if not self.soldier:
            return
        # A continuous, overlapping waist guard under the belt bridges the
        # gap between the pelvis and whichever thigh guards are equipped.
        for s in SIDE:
            joint=side(s)+"Thigh"
            span=(-pi,0.) if s<0 else (0.,pi)
            self.cloth(joint,self.cloth1,[(.882,.238,.195,0),(.94,.217,.173,0),
                       (.994,.203,.154,0),(1.041,self.waist+.025,.122,0)],span,
                       weight=[.63,.87,1.,1.],n=20)
            self.cloth(joint,GOLD,[(.881,.24,.197,0),(.893,.236,.193,0)],
                       span,weight=[.63,.68],n=20)
        # A narrow tabard hangs free of both legs and conceals the centre slit.
        self.embroider("Tabard",[(.777,.238,.212,0),(.878,.232,.203,0),
                       (.953,.218,.18,0),(1.029,.191,.148,0)],
                       (-.269,.269),0,.043,[0.,0.,0.,0.])
        for i in range(14):
            a=(i+.5)*pi/7
            self.oval(HIP,BRASS,(.207*sin(a),.992,.157*cos(a)),.01,6,4)

    def skirt(self):
        # Split along the centre line. Each strip moves with its own thigh at
        # the hem, while the top row remains under the belt on the pelvis.
        for i in range(14):
            a=(i+.5)*pi/7
            thigh=side(1 if i<7 else -1)+"Thigh"
            y=.734+.04*sin(a)**2
            span=(a-.203,a+.203)
            self.cloth(thigh,self.cloth1,[(y,.247,.184,-.004),(.84,.213,.162,-.002),
                       (.922,.203,.151,0),(.965,.194,.14,0)],span,weight=[.04,.28,.72,1],n=5)
            self.cloth(thigh,GOLD,[(y,.248,.185,-.004),(y+.014,.248,.185,-.004)],
                       span,weight=[.04,.07],n=5)

    def lapel(self,s):
        # Embroidered, continuous lapels follow the garment in the body mesh.
        x=.88 if self.woman else 1.
        path=[(s*.117*x,1.495,.071),(s*.131*x,1.445,.093),
              (s*.108*x,1.377,.144),(s*.093*x,1.319,.134),
              (s*.063*x,1.247,.124),(0,1.179,.129)]
        self.tube(CHEST,self.cloth2,path,[.012,.016,.015,.016,.012,.008],7)
        self.tube(CHEST,PALE,[add(p,(s*.009,0,.007)) for p in path],.004,5)
        self.tube(CHEST,GOLD,[add(p,(-s*.01,0,.009)) for p in path],.003,5)
        self.tube(SPINE,GOLD,[(0,1.108,.137),(s*.064,1.133,.121),
                   (s*.128*x,1.192,.094),(s*.151*x,1.222,.072)],.004)

    def sunplate(self):
        # Staggered lames around the waist; their leading edges form a chevron.
        scale=.91 if self.woman else 1.
        for j in range(3):
            y=1.159+.042*j
            span=(-1.18,1.18)
            width=(.174+.009*j)*scale
            for color,low,high,flange in [(self.plate,-.025,.043,0.),(GOLD,-.028,-.018,.004)]:
                start=len(self.verts)
                self.cloth(SPINE,color,[(y+low,width+flange,.134+.003*j+flange,.004),
                           (y+high,width-.004+flange,.13+.003*j+flange,.002)],span,n=16)
                for i in range(start,len(self.verts)):
                    x,yy,z=self.verts[i]
                    self.verts[i]=(x,yy+abs(x)*.398,z)
        self.gemstone(CHEST,GOLD,(0,1.361,.158),.046,.075,.022)
        self.gemstone(CHEST,"gem:174f8a",(0,1.363,.177),.025,.045,.012)
        for s in SIDE:
            self.tube(CHEST,BRASS,[(s*.016,1.404,.16),(s*.068,1.446,.126),
                      (s*.118,1.481,.084),(s*.162*scale,1.498,.048)],[.005,.011,.011,.002])
            for j in range(3):
                y=1.318+j*.029
                self.tube(CHEST,PALE,[(s*.017,y,.17),(s*.073*scale,y+.021,.146),
                          (s*.131*scale,y+.069,.114),(s*.174*scale,y+.076,.077)],
                          [.004,.008,.006,.0015],5)

    def items(self):
        hands(self)
        for s in SIDE:
            self.shoulder_guard(s)
        if self.output=="moon":
            self.cloth(CHEST,"silk:e1e0dc",[(1.364,.194,.149,.008),
                       (1.446,.194,.118,.008),(1.493,.181,.104,.004),(1.518,.144,.101,0),
                       (1.535,.102,.094,0),(1.542,.064,.065,0)],(.51,tau-.51),9,.011,n=32)
            for s in SIDE:
                self.tube(CHEST,PALE,[(s*.035,1.524,.094),(s*.074,1.445,.132),
                          (s*.099,1.371,.143)],.006)
        if self.soldier:
            self.sunplate()
        elif self.key=="mage":
            if self.output=="moon":
                from headwear import sun_clasp
                sun_clasp(self)
            else:
                self.gemstone(CHEST,GOLD,(0,1.435,.125),.028,.041,.015)
                self.gemstone(CHEST,"gem:2955a7",(0,1.436,.138),.016,.025,.01)
            for s in SIDE:
                self.tube(CHEST,GOLD,[(s*.096,1.408,.124),(s*.059,1.354,.146),
                          (0,1.325,.143)],[.003,.004,.003],6)
                self.tube(CHEST,PALE,[(s*.058,1.356,.146),(s*.037,1.32,.142),
                          (0,1.295,.14)],[.003,.004,.002],6)
            for s in SIDE:
                self.lapel(s)
        else:
            self.straps()
        self.section("StockTorso")
        if self.soldier:
            self.skirt()
            self.section("StockTassets")
            for s in SIDE:
                self.knee_guard(s)
            self.section("StockKnees")
            for s in SIDE:
                fore=side(s)+"Forearm"
                b,c=self.joints[fore][2],self.hands[s]
                self.sweep(fore,self.plate,[(*lerp(b,c,t),r,r*1.1)
                           for t,r in [(.22,.082),(.36,.073),(.746,.048),(.84,.048)]],10)
            self.section("StockBracers")
        if self.output != "assassin":
            super().items()
            if self.output in ("wizard","moon"):
                from palm_relics import relics
                relics(self,side(1)+"Hand")
            return
        for s in SIDE:
            bone,h = side(s)+"Hand",self.hands[s]
            self.limb(bone,self.hide,add(h,(0,.062,-.09)),add(h,(0,-.062,.09)),.018)
            self.limb(bone,GOLD,add(h,(-.064,-.062,.09)),add(h,(.064,-.062,.09)),.012)
            self.sweep(bone,STEEL,[(*add(h,(s*.16*t*t,-.062-.21*t,.09+.26*t)),w,.009)
                for t,w in [(0,.027),(.4,.042),(.72,.032),(1,.001)]],4)
            self.section("MainHand" if s<0 else "OffHand")


if __name__ == "__main__":
    for name in SKINS:
        Starter(name).make()
