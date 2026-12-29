"""Generate original, skinned fantasy cast. Run with python -B next/tools/field_models/cast.py."""
from math import cos,sin,pi,tau,exp
from cast_mesh import Model,lerp,add,sub,mul,unit,UP,X,Z

# Height scale, garment, accent, skin, hair and leather. Colours are sRGB.
CAST = {
    'warrior':(1.035,'3f547b','2c7477','e5ae87','2e2325','5e382b'),
    'mage':(.977,'374786','6077b0','f4c9b5','201c30','372538'),
    'io':(.940,'f5d9a4','b05a32','e8aa80','7c3c24','794536'),
    'guard':(1.018,'264668','b33f31','ba7e59','292127','703c2c'),
    'miller':(.928,'978054','ead6ad','daa078','804a35','65442d'),
    'keeper':(.968,'f0dab4','833932','c28564','41271e','543429'),
    'healer':(.968,'f7f2de','096f6d','e9b18f','35222a','594034'),
    'smith':(1.04,'883527','553327','b9764e','261a14','563628'),
    'mason':(.966,'c3b390','536a74','d49668','4b2f2b','6c4530'),
    'driver':(.976,'68818a','603d2a','ae7857','8c7d70','714e34')}
SIDE=(-1,1)
ROOT='Bip01'
HIP,SPINE,CHEST,NECK,HEAD,HAIR=[ROOT+' '+n for n in ['Pelvis','Spine','Spine1','Neck','Head','Ponytail1']]
CAPE='Bone02'
GOLD='gold:e6b96e'
BRASS='gold:bc9258'
PALE='gold:ffe5a9'
STEEL='steel:c5d5e5'
DARK='steel:425364'
GEM='gem:2793d7'
CREAM='linen:fff2cf'
INK='hair:271c24'

def side(s):
    return ROOT+(' R ' if s<0 else ' L ')


class Person(Model):
    separate_guards = False

    def __init__(self,key,*,variant=None,palette=None,woman=None,grips=None):
        super().__init__()
        self.key=key
        self.output=variant or key
        self.size,base,accent,skin,hair,boot=palette or CAST[key]
        self.cloth1,self.cloth2='linen:'+base,'silk:'+accent
        self.skin,self.hair,self.hide='skin:'+skin,'hair:'+hair,'leather:'+boot
        self.woman=key in ('mage','healer','io','mason','miller') if woman is None else woman
        self.soldier=key in ('guard','warrior')
        self.plate=BRASS
        self.robe=key in ('mage','healer','io','miller')
        self.wide=key in ('keeper','smith')
        self.shoulder=.18 if self.woman else .239 if self.wide else .214
        self.waist=.12 if self.woman else .197 if self.wide else .148
        self.lining=CREAM
        self.hands={}
        for name,parent,pos in [(ROOT,None,(0,0,0)),(HIP,ROOT,(0,.973,0)),(SPINE,HIP,(0,1.115,0)),
                    (CHEST,SPINE,(0,1.31,0)),(NECK,CHEST,(0,1.517,0)),(HEAD,NECK,(0,1.61,.008)),
                    (HAIR,HEAD,(0,1.745,-.071)),(CAPE,CHEST,(0,1.444,-.096))]:
            self.joint(name,parent,pos)
        for s in SIDE:
            p=side(s)
            shoulder=self.shoulder
            hand=(s*(shoulder+.068),.873,.043)
            if key=='mage' and s<0: hand=(-.32,1.021,.209)
            if key in ('healer','keeper','miller') and s<0: hand=(-.21,1.094,.239)
            if key in ('io','mason','driver') and s>0: hand=(.146,1.053,.19)
            if self.soldier and s>0: hand=(.30,1.053,.218)
            if grips and s in grips: hand=grips[s]
            self.hands[s]=hand
            joint=[('Clavicle',NECK,(s*.078,1.486,0)),
                   ('UpperArm',p+'Clavicle',(s*shoulder,1.466,0)),
                   ('Forearm',p+'UpperArm',(s*(shoulder+.057),1.167,-.019)),
                   ('Hand',p+'Forearm',hand),('Thigh',HIP,(s*.095,.949,0)),
                   ('Calf',p+'Thigh',(s*.104,.545,.023)),('Foot',p+'Calf',(s*.119,.095,-.021)),
                   ('Toe0',p+'Foot',(s*.126,.035,.155))]
            for j,parent,pos in joint:self.joint(p+j,parent,pos)

    def face(self):
        w=self.woman
        tone,h=self.skin,self.hair
        self.band(NECK,tone,[(0,1.48,0,.055,.056),(0,1.58,.003,.043,.041),(0,1.65,.001,.05,.047)],16)
        # Sculpt cheekbones, sockets and the nasal plane into an asymmetric jaw profile.
        profile=[(1.586,.016,.021,.067),(1.592,.033,.035,.053),(1.603,.048,.053,.039),
                 (1.618,.060,.071,.022),(1.631,.067,.083,.012),(1.645,.073,.092,.002),
                 (1.657,.078,.098,-.003),(1.668,.082,.099,-.003),(1.681,.083,.097,-.003),
                 (1.691,.083,.096,-.002),(1.7,.083,.098,-.002),(1.713,.084,.1,-.003),
                 (1.742,.087,.099,-.004),(1.771,.084,.095,-.006),(1.8,.065,.078,-.007),
                 (1.817,.037,.043,-.009),(1.821,.009,.01,-.008)]
        start=len(self.verts)
        self.band(HEAD,tone,[(0,y,z,a*(.96 if w else 1.04),b) for y,a,b,z in profile],40)
        for i in range(start,len(self.verts)):
            x,y,z=self.verts[i]
            if z<.046:continue
            socket=exp(-((abs(x)-.033)/.019)**2-((y-1.687)/.011)**2)
            bridge=exp(-(x/.011)**2-((y-1.68)/.023)**2)
            cheek=exp(-((abs(x)-.046)/.020)**2-((y-1.663)/.015)**2)
            self.verts[i]=(x,y,z+.009*bridge-.005*socket+.003*cheek)
            self.rgb[i]=mul(self.rgb[i],1-.26*socket)
        self.band(HEAD,tone,[(0,1.649,.095,.006,.006),(0,1.655,.1,.011,.013),
                 (0,1.662,.104,.008,.011),(0,1.684,.097,.006,.008),(0,1.701,.091,.007,.006)],12)
        for s in SIDE:
            self.oval(HEAD,tone,(s*.080,1.663,-.003),(.012,.026,.016),10,6)
            self.oval(HEAD,'skin:b67661',(s*.085,1.664,.007),(.005,.015,.008))
            if w:
                self.oval(HEAD,GOLD,(s*.086,1.637,.004),.006)
                self.oval(HEAD,GEM if self.key=='mage' else PALE,(s*.086,1.623,.004),(.004,.011,.004),6,3)
            # Almond-shaped eye with a precise outer corner and distinct lid line.
            self.sweep(HEAD,'iris:ede3cf',[(s*.014,1.683,.091,.001,.001),(s*.023,1.685,.09,.005,.004),
                         (s*.033,1.686,.0875,.006,.005),(s*.044,1.688,.081,.004,.004),
                         (s*.052,1.689,.074,.001,.001)],9)
            self.oval(HEAD,'iris:303140' if w else 'iris:452f21',(s*.034,1.687,.091),(.0056,.006,.0028),12,6)
            self.oval(HEAD,'iris:fff4df',(s*.033,1.689,.093),.0015,6,4)
            self.tube(HEAD,INK,[(s*.012,1.683,.092),(s*.024,1.691,.093),(s*.035,1.693,.089),
                     (s*.047,1.692,.082),(s*.055,1.693,.072)],[.0004,.0017,.002,.002,.0004])
            self.tube(HEAD,h,[(s*.014,1.706,.098),(s*.032,1.708,.092),(s*.048,1.711,.084),
                      (s*.063,1.706,.067)],[.0018,.0032 if w else .0048,.0027,.0006])
            self.tube(HEAD,'skin:a44d4a' if w else 'skin:94554d',[(0,1.63,.094),(s*.006,1.631,.095),
                     (s*.018,1.629,.092),(s*.025,1.630,.087)],[.002,.0029,.0015,.0004])
        self.oval(HEAD,'skin:d87570' if w else 'skin:b56e61',(0,1.625,.094),(.015,.0038,.0033))
        self.haircut()

    def haircut(self):
        k=self.key
        h=self.hair
        self.band(HEAD,h,[(0,1.605,-.066,.056,.032),(0,1.654,-.05,.084,.062),
               (0,1.708,-.028,.093,.085),(0,1.747,-.006,.094,.105),
               (0,1.800,-.013,.079,.092),(0,1.833,-.014,.045,.053),(0,1.839,-.012,.013,.017)],24)
        for s in SIDE:
            for j in range(0 if k in ("guard","miller") else 5):
                q=j*.014
                self.sweep(HEAD,h,[(s*.006,1.797+q*.35,.067-q,.018,.016),
                   (s*(.042+q*.34),1.782+q*.32,.092-q,.024,.018),
                   (s*(.067+q*.35),1.745+q*.3,.078-q,.019,.016),
                   (s*(.077+q*.32),1.71+q*.36,.053-q,.016,.017),
                   (s*(.078+q*.26),1.661+q,.04-q,.011,.011),
                   (s*(.067+q*.52),1.632+.024*sin(28*q+s),.046-q,.001,.001)],9)
        if k=='mage':
            self.oval(HAIR,h,(0,1.828,-.072),(.07,.071,.068),15,9)
            self.ring(HEAD,STEEL,(0,1.84,.003),.046,.008)
            self.oval(HEAD,GEM,(0,1.759,.104),(.014,.024,.01),7,4)
            for s in SIDE:
                self.tube(HEAD,PALE,[(s*.078,1.768,.058),(s*.052,1.752,.089),(0,1.759,.11)],.003)
                for n in range(4):
                    self.sweep(HAIR,h,[(s*.038,1.788,-.073,.034,.031),(s*(.038+n*.015),1.657,-.081,.038,.029),
                             (s*(.055+n*.015),1.51,-.18,.036,.022),(s*(.039+n*.027),1.327,-.252,.023,.018),
                             (s*(.07+n*.029),1.182+.043*n,-.314,.003,.003)],10)
        elif k=='miller':
            self.band(HEAD,CREAM,[(0,1.711,-.017,.097,.097),(0,1.736,0,.101,.104),
                                  (0,1.808,-.007,.091,.102),(0,1.862,-.039,.024,.05)],16)
            self.oval(HAIR,CREAM,(0,1.718,-.123),(.068,.041,.038))
        elif k in ('healer','io'):
            self.oval(HAIR,h,(0,1.827 if k=='healer' else 1.71,-.117),(.082,.076,.078),16,8)
            self.ring(HAIR,GOLD,(0,1.837 if k=='healer' else 1.72,-.117),.077,.005,X,Z)
        elif k=='guard':
            self.band(HEAD,BRASS,[(0,1.696,-.003,.104,.123),(0,1.724,0,.106,.123),
                              (0,1.802,-.012,.102,.109),(0,1.865,-.027,.022,.039)],22)
            self.ring(HEAD,GOLD,(0,1.717,0),.123,.009,(.88,0,0),Z)
            self.sweep(HEAD,self.cloth2,[(0,1.793,.105,.018,.028),(0,1.929,.057,.025,.055),
                          (0,1.936,-.046,.031,.058),(0,1.864,-.142,.034,.048),
                          (0,1.658,-.202,.017,.006)],18)
            for s in SIDE:self.limb(HEAD,BRASS,(s*.081,1.731,.048),(s*.051,1.593,.068),.032,.014)
        elif k in ('keeper','smith','driver'):
            self.band(HEAD,h,[(0,1.539 if k=='smith' else 1.571,.069,.017,.022),
                              (0,1.603,.056,.057,.044),(0,1.62,.047,.062,.045)],16)
            for s in SIDE:
                self.tube(HEAD,h,[(s*.075,1.664,.024),(s*.061,1.621,.054),(s*.036,1.599,.081)], [.009,.019,.02])
                self.tube(HEAD,h,[(0,1.642,.096),(s*.018,1.638,.095),(s*.052,1.61,.079)],[.004,.008,.012])
        elif k=='warrior':
            for i in range(-5,6):
                x=.014*i
                offset=.017*sin(i*1.6)
                peak=1.844-.00155*i*i+offset*.33
                self.sweep(HEAD,h,[(x*.89,1.733+offset,.087-.0013*i*i,.006,.006),
                    (x-.009,1.763+offset,.098-.0009*i*i,.017,.021),
                    (x+.009,peak-.029,.072-.0006*i*i,.025,.026),
                    (x+.027,peak,.031,.023,.023),
                    (x+.022,peak-.005,-.024,.025,.025),
                    (x+.007,peak-.029,-.078,.021,.016),
                    (x-.016,1.751+.033*cos(i),-.117+.0014*i*i,.001,.001)],10)
            self.sweep(HEAD,h,[(.013,1.788,.096,.015,.012),(-.029,1.747,.105,.011,.01),
                            (-.041,1.718,.099,.005,.006),(-.034,1.692,.096,.001,.001)],8)

    def body(self):
        k=self.key
        waist=self.waist
        coat,cuff=self.cloth1,self.cloth2
        outer=self.plate if self.soldier else cuff if self.wide or k=='driver' else coat
        upper=self.shoulder*1.05
        depth=.128 if self.woman else .154 if self.wide else .136
        # Parent blending softens the twist at the natural waist.
        self.band(HIP,self.lining if self.robe else coat,[(0,.843,-.005,.156,.112),(0,.941,0,.188,.133),
                    (0,1.033,0,.164,.114),(0,1.104,0,waist,.11)],24)
        self.band(SPINE,outer,[(0,.99,0,max(.165,waist),.123,.85),(0,1.088,0,waist+.008,.109,.45),
                    (0,1.17,0,waist+.005,.11),(0,1.245,0,waist+.018,.105),(0,1.32,0,upper*.75,.095)],24)
        self.band(CHEST,outer,[(0,1.19,0,waist+.025,.12,.85),(0,1.257,.003,waist+.038,.118,.62),
                      (0,1.318,.01,upper*.91,depth*.95,.21),(0,1.362,.013,upper*.96,depth),
                      (0,1.411,.007,upper,.118),(0,1.449,.004,upper,.106),
                      (0,1.494,0,upper*.92,.083),(0,1.52,0,.117,.076),(0,1.536,0,.072,.062)],28)
        self.band(CHEST,cuff,[(0,1.48,0,.139,.091),(0,1.515,0,.096,.084),
                              (0,1.536,0,.072,.074),(0,1.559,0,.065,.061)],24)
        self.ring(CHEST,GOLD,(0,1.556,0),.064,.003,X,Z)
        for s in SIDE:
            chain=[(s*.071,1.551,.037),(s*.046,1.505,.083),(s*.029,1.46,.107),(0,1.429,.125)]
            if self.output=="moon":
                # Anchor the chain to the collar inside the shawl opening.
                chain=[(s*.026,1.556,.058),(s*.026,1.536,.076),(s*.032,1.494,.097),
                       (s*.027,1.46,.112),(0,1.429,.125)]
            self.tube(CHEST,GOLD if k!='miller' else self.hide,chain,.0045)
        self.belt(waist,k)
        self.lower_coat(coat,cuff)

    def belt(self,waist,k):
        belt=waist+.026
        self.band(SPINE,self.hide,[(0,1.026,0,belt+.022,.132),(0,1.044,0,belt+.018,.136),
                         (0,1.115,0,belt,.124),(0,1.123,0,belt-.005,.122)],26)
        for y,r,d in [(1.045,belt+.017,.133),(1.11,belt+.001,.125)]:
            self.ring(SPINE,GOLD,(0,y,0),r,.004,X,(0,0,d/r),30)
        self.oval(SPINE,GOLD,(0,1.08,.136),(.045,.039,.015),12,5)
        self.oval(SPINE,GEM if k in ('mage','warrior') else BRASS,(0,1.08,.149),(.027,.026,.011),8,4)

    def overskirt(self,coat,cuff,low,slit,border):
        self.cloth(HIP,coat,[(low,.382,.317,-.079),(.45,.326,.281,-.046),(.74,.274,.231,-.025),
                          (.953,.215,.176,-.015),(1.048,.178,.138,-.004)],
                         border,18,.006,None,78)
        for j in range(2):
            y=low+.038*j
            self.cloth(HIP,PALE if j else cuff,[(y,.387-.006*j,.323,-.079),(y+.015,.385-.006*j,.321,-.079)],
                           border,18,0,n=78)
        for s in SIDE:
            self.tube(HIP,GOLD,[(s*.383*sin(slit),low+.014,.317*cos(slit)-.079),
               (s*.327*sin(slit),.458,.281*cos(slit)-.046),(s*.264*sin(slit),.765,.231*cos(slit)-.025),
               (s*.195*sin(slit),1.034,.162*cos(slit))],.006)

    def lower_coat(self,coat,cuff):
        k=self.key
        if self.soldier:
            if not self.separate_guards:
                self.sunplate()
                self.skirt()
        elif k in ('mage','healer','io','miller'):
            slit=.48 if k=='mage' else .24
            border=(slit,tau-slit)
            self.cloth(HIP,self.lining,[(.43,.25,.16,-.023),(.72,.208,.154,-.014),(.944,.186,.138,0),
                        (1.038,.175,.127,0)],(.32,tau-.32),16,.029,n=64)
            low=.185 if k=='mage' else .31
            self.overskirt(coat,cuff,low,slit,border)
            if k=='mage':
                self.cloth(HIP,CREAM,[(.449,.263,.198,0),(.677,.232,.181,.004),
                                  (.918,.192,.149,.012),(1.034,.168,.132,.006)],
                                 (-.53,.53),16,.005,n=28)
                self.cloth(HIP,GOLD,[(.451,.266,.199,.003),(.464,.263,.198,.003)],
                                 (-.53,.53),16,n=28)
                self.tube(HIP,GOLD,[(0,1.038,.154),(0,.819,.179),(0,.674,.197)],.003)
                self.oval(HIP,GOLD,(0,.67,.196),(.023,.037,.009),7,4)
                self.oval(HIP,GEM,(0,.671,.204),(.011,.025,.006),6,3)
            else:
                self.cloth(HIP,cuff,[(.56,.353,.217,.041),(.834,.289,.184,.036),(1.036,.213,.144,.022)],
                              (-.86,.86),12,.017,n=24)
            if not self.separate_guards:
                self.chain()
        else:
            self.cloth(HIP,cuff,[(.618,.283,.221,.003),(.914,.244,.18,.003),(1.04,.216,.144,0)],
                       (-1.18,1.18),6,.027,n=26)
            if not self.separate_guards:
                self.straps()
        self.mantle()
        if k=='mage':
            for s in SIDE:
                if not self.separate_guards:
                    self.lapel(s)
                for j in range(3):
                    self.tube(HIP,PALE,[(s*(.169-j*.004),.826,.128),(s*(.198-j*.005),.666,.148),
                                      (s*(.242-j*.008),.489,.166),(s*(.329-j*.01),.287,.112)],.0035)
        if k=='healer':
            for i,c in enumerate(['gem:bb3439',GEM]):
                self.oval(SPINE,c,(-.092-i*.04,1.004,.141-i*.025),(.027,.047,.026))
                self.oval(SPINE,GOLD,(-.092-i*.04,1.045,.141-i*.025),(.017,.015,.017))

    def skirt(self):
        for i in range(14):
            a=tau*i/14
            y=.734+.04*sin(a)**2
            self.cloth(HIP,self.cloth1,[(y,.247,.184,-.004),(.912,.214,.163,0),(1.039,.183,.131,0)],
                       (a-.199,a+.199),n=5)
            self.cloth(HIP,GOLD,[(y,.248,.185,-.004),(y+.014,.248,.185,-.004)],(a-.199,a+.199),n=5)
            self.oval(HIP,BRASS,(.197*sin(a),.992,.151*cos(a)),.01,6,4)

    def sunplate(self):
        for j in range(3):
            y=1.156+.049*j
            self.tube(SPINE,GOLD,[(-.145,y+.04,.064),(-.077,y,.107),(0,y-.018,.122),
                                     (.077,y,.107),(.145,y+.04,.064)],.007)
        self.ring(CHEST,GOLD,(0,1.365,.148),.048,.006)
        self.oval(CHEST,BRASS,(0,1.365,.152),(.034,.035,.016),10,6)
        for i in range(12):
            dx,dy=.072*sin(i*pi/6),.072*cos(i*pi/6)
            self.limb(CHEST,GOLD,(dx*.6,1.365+dy*.6,.152),(dx,1.365+dy,.139),.008,.001,5)

    def chain(self):
        k,cuff=self.key,self.cloth2
        t=GOLD if k=='mage' else cuff
        self.tube(CHEST,t,[(-.138,1.486,.07),(-.079,1.416,.123),(0,1.34,.151),
                         (.086,1.278,.108),(.132,1.231,.052)],.028 if k!='mage' else .005,10)
        self.oval(CHEST,GOLD,(0,1.449,.123),(.025,.031,.012))
        self.oval(CHEST,GEM if k=='mage' else BRASS,(0,1.45,.134),(.017,.023,.007))

    def straps(self):
        depth=.172 if self.wide else .149
        for s in SIDE:
            self.tube(CHEST,self.hide,[(s*.112,1.5,.075),(s*.089,1.382,depth),
                                   (s*.103,1.271,.114),(s*.139,1.194,.092)],.014)

    def lapel(self,s):
        self.tube(CHEST,PALE,[(s*.153,1.469,.068),(s*.116,1.423,.112),
                 (s*.096,1.365,.143),(s*.065,1.271,.136),(0,1.196,.126)],.004)
        for j in range(4):
            p=(s*(.116-.014*j),1.414-.038*j,.131)
            self.limb(CHEST,GOLD,p,add(p,(s*.029,.041,-.021)),.008,.001,6)
        self.tube(SPINE,GOLD,[(0,1.111,.131),(s*.081,1.151,.101),(s*.136,1.205,.041)],.005)

    def mantle(self):
        k,cuff=self.key,self.cloth2
        if k in ('warrior','mage','io','guard'):
            span=(1.22,5.04) if k!='mage' else (1.03,5.25)
            self.cloth(CAPE,cuff,[(.318,.392,.388,-.111),(.667,.336,.296,-.087),
                             (1.206,.255,.205,-.028),(1.458,.245,.146,-.012),(1.50,.192,.106,0)],
                             span,12,0,[0,.13,.44,.85,1],48)
            self.cloth(CAPE,GOLD,[(.321,.398,.394,-.113),(.335,.394,.393,-.112)],span,12,n=48)
            for s in SIDE:
                angle=span[0]
                self.tube(CAPE,GOLD,[(s*w*sin(angle),y,z+d*cos(angle)) for y,w,d,z in
                            [(.321,.392,.388,-.111),(.667,.336,.296,-.087),(1.206,.255,.205,-.028),(1.458,.245,.146,-.012)]],.006)
        if k in ('mage','warrior'):
            # Back insignia kept legible in the high follow camera.
            back=(0,1.137,-.286)
            self.ring(CAPE,PALE,back,.082,.005,X,(0,.98,.224),28)
            for i in range(8):
                a=tau*i/8
                r=.187 if i%2==0 else .118
                tip=(r*sin(a),1.137+r*cos(a),-.286+r*.23*cos(a))
                self.limb(CAPE,GOLD,lerp(back,tip,.21),tip,.014,.001,5)
            for s in SIDE:
                self.tube(CAPE,GOLD,[(0,.476,-.486),(s*.157,.716,-.359),
                                    (s*.195,.983,-.238),(s*.187,1.244,-.182)],.004)
            self.oval(CAPE,GEM,back,(.029,.041,.012),7,4)

    def leg(self,s):
        p=side(s)
        th,calf,foot=p+'Thigh',p+'Calf',p+'Foot'
        x=.105*s
        ma=self.lining if self.key=='mage' else 'linen:302e39'
        self.band(th,ma,[(x,.498,.025,.055,.061),(x,.56,.023,.063,.071),
                    (x,.64,.016,.072,.087),(x,.742,.005,.083,.095),
                    (x*.96,.865,0,.096,.111),(x*.92,.96,0,.092,.107,.58)],16)
        self.band(calf,'linen:302e39',[(x,.393,0,.048,.054),(x,.498,.021,.052,.059),(x,.565,.023,.059,.071,.75)],15)
        x=s*.117
        self.band(calf,self.hide,[(x,.075,-.018,.055,.063),(x,.125,-.013,.051,.063),
                 (x,.17,-.018,.046,.059),(x,.208,-.016,.049,.058),
                 (x,.324,-.01,.064,.077),(x,.387,-.01,.071,.082),
                 (x,.462,.012,.069,.075),(x,.486,.013,.076,.081)],16)
        self.band(foot,'leather:322727',[(x,.005,.048,.062,.136),(x,.035,.046,.064,.139)],16)
        self.band(foot,self.hide,[(x,.029,.049,.064,.137),(x,.053,.047,.065,.139),
                                 (x,.082,.031,.058,.106),(x,.126,-.015,.052,.066)],18)
        for a,y,z,r,d in [(x,.475,.012,.074,.083),(x,.151,-.012,.051,.066)]:
            self.ring(calf,GOLD,(a,y,z),r,.006,X,(0,0,d/r),16)
        if self.soldier or self.key=='mage':
            self.tube(calf,GOLD,[(x,.16,.053),(x,.316,.071),(x,.453,.092)],.004)
            for i in range(2):
                y=.393-.045*i
                self.tube(calf,BRASS,[(x-.058,y,.041),(x,y-.062,.071),(x+.058,y,.041)],.006)
            if self.soldier and not self.separate_guards:
                self.knee_guard(s)

    def knee_guard(self,s):
        calf=side(s)+'Calf'
        x=s*.117
        self.oval(calf,BRASS,(x,.498,.076),(.068,.084,.031),8,5)
        self.oval(calf,GOLD,(x,.498,.105),(.021,.047,.009),5,4)

    def shoulder_guard(self,s):
        arm=side(s)+'UpperArm'
        a=self.joints[arm][2]
        r=.054 if self.woman else .083 if self.wide else .069
        if self.soldier or self.key=='mage':
            for j in range(2):
                offset=(s*(.027+.014*j),.037-.045*j,0)
                x,y,z=add(a,offset)
                width=r*1.63-.014*j
                mat=BRASS if self.soldier else self.cloth2
                self.oval(arm,mat,(x,y,z),(width,.053,.108),19,8)
                self.ring(arm,PALE,(x,y-.013,z),width,.005,X,(0,0,.106/width),18)
            self.oval(arm,GOLD,add(a,(s*.061,.008,.104)),(.021,.031,.009),8,4)
        elif self.robe:
            self.oval(arm,self.cloth2,add(a,(0,.004,0)),(.084,.079,.088),12,6)

    def arm(self,s):
        p=side(s)
        arm,el,hand=p+'UpperArm',p+'Forearm',p+'Hand'
        a,b,c=[self.joints[j][2] for j in (arm,el,hand)]
        r=.054 if self.woman else .083 if self.wide else .069
        sleeve=self.cloth1
        short=self.key in ('smith','keeper','mason','driver')
        def cut(j,col,f,g,widths,weights=None):
            rows=[(*lerp(f,g,t),w,w*1.07,weights[i] if weights else 0) for i,(t,w) in enumerate(widths)]
            self.sweep(j,col,rows,13)
        # Tuck the sleeve cap inside the low priest, mage and knife guards.
        # Its lower edge still covers the elbow while swapping chest pieces.
        fitted=self.separate_guards and not self.soldier
        head=[(.005,.026),(.074,r*.87),(.225,r*1.1)] if fitted else [(-.08,.028),(.04,r*1.19),(.2,r*1.17)]
        cut(arm,self.skin if short else sleeve,a,b,head+[(.4,r),(.69,r*.95),(.9,r*.77),(1.08,r*.67)])
        if short:
            cap=[(-.008,.028),(.088,r*.95)] if fitted else [(-.18,.047),(.015,r*1.24)]
            cut(arm,sleeve,a,b,cap+[(.3,r*1.19),(.49,r*1.09)])
        cuff=.864 if self.separate_guards else 1.12
        cut(el,self.skin if short else sleeve,b,c,[(-.09,r*.62),(.03,r*.84),(.2,r*.94),(.46,r*.84),
                    (.74,r*.68),(.84 if self.separate_guards else .93,r*.55),(cuff,.028)],[.8,.4,.16,0,0,0,0])
        if not self.separate_guards:
            self.shoulder_guard(s)
        if self.separate_guards and self.key=='mage':
            # Draw in the sleeve above the wrist so the staff clears the cuff.
            cut(el,self.cloth2,b,c,[(.16,r*1.08),(.44,r*1.34),(.54,r*1.24),(.65,r*.91)])
            cut(el,GOLD,b,c,[(.51,r*1.31),(.535,r*1.28)])
            cut(el,GOLD,b,c,[(.627,r*1.03),(.661,r*.94)])
            cut(el,'velvet:342842',b,c,[(.66,r*.88),(.706,r*.79)])
            cut(el,GOLD,b,c,[(.789,r*.66),(.826,r*.647)])
        elif self.key in ('mage','healer'):
            cut(el,self.cloth2,b,c,[(.16,r*1.08),(.56,r*1.31),(.81,r*1.64)])
            cut(el,GOLD,b,c,[(.79,r*1.66),(.83,r*1.68)])
        else:
            cut(el,self.hide,b,c,[(.32,r*1.09),(.45,r),(.81,r*.71),(.92,r*.64)])
            for t,d in [(.32,1.1),(.89,.69)]:
                cut(el,GOLD,b,c,[(t,r*d),(t+.043,r*d)])
        if self.separate_guards:
            return  # Authored in a separate section to support a relaxed grip.
        glove=self.hide if self.soldier else self.skin
        self.oval(hand,glove,c,(.039,.052,.042),10,7)
        grip=self.soldier or (s<0 and self.key not in ('io','driver')) or s>0 and self.key in ('io','driver','mason')
        for j in range(4):
            z=(j-1.5)*.018
            u=.06-.006*abs(j-1.4)
            pts=[add(c,v) for v in [(s*.021,-.017,z),(s*.022,-u,z),(-s*(.016 if grip else -.017),-u-(.004 if grip else .045),z)]]
            self.tube(hand,glove,pts,[.012,.011,.008])
        self.limb(hand,glove,add(c,(-s*.017,.015,.027)),add(c,(-s*.035,-.034,.036)),.017,.011)

    def shield(self,j,h):
        normal=unit((.59,0,.8))
        u=(normal[2],0,-normal[0])
        o=add(h,mul(normal,.142))
        self.limb(j,self.hide,h,o,.026)
        self.sweep(j,self.cloth1,[(*add(o,mul(normal,t)),r,r) for t,r in
                                   [(-.04,.337),(-.005,.357),(.01,.357),(.034,.28),(.056,.1)]],44)
        for r,t,w in [(.353,.007,.013),(.32,.022,.004),(.289,.036,.005),(.13,.058,.007)]:
            self.ring(j,GOLD,add(o,mul(normal,t)),r,w,u,UP,40)
        self.limb(j,BRASS,add(o,mul(normal,.036)),add(o,mul(normal,.099)),.122,.068,18)
        self.oval(j,GOLD,add(o,mul(normal,.097)),.046)
        for i in range(16):
            radial=add(mul(u,sin(i*pi/8)),mul(UP,cos(i*pi/8)))
            self.oval(j,PALE,add(add(o,mul(radial,.332)),mul(normal,.024)),.009,6,3)
            if i%2==0:
                self.limb(j,GOLD,add(add(o,mul(radial,.13)),mul(normal,.06)),
                          add(add(o,mul(radial,.261)),mul(normal,.046)),.025,.001,5)

    def blade(self,j,h):
        axis=unit((-.42,-.57,.74))
        def at(t):return add(h,mul(axis,t))
        self.limb(j,self.hide,at(-.134),at(.148),.022,.021,10)
        self.oval(j,BRASS,at(-.128),.034)
        for t in [-.092,.078,.105,.151]:self.limb(j,GOLD,at(t),at(t+.015),.026,.026)
        self.sweep(j,STEEL,[(*at(t),w,d) for t,w,d in [(.158,.04,.012),(.212,.051,.013),
                               (.448,.049,.012),(.663,.041,.01),(.799,.024,.006),(.892,.001,.001)]],4)
        u=unit(sub(X,mul(axis,axis[0])))
        for s in SIDE:
            self.tube(j,GOLD,[at(.124),add(at(.115),mul(u,.058*s)),add(at(.146),mul(u,.137*s))],
                       [.023,.018,.009])
            self.tube(j,PALE,[add(at(.161),mul(u,.04*s)),add(at(.212),mul(u,.051*s)),
                       add(at(.448),mul(u,.049*s)),add(at(.663),mul(u,.041*s))],.0025)
        self.oval(j,GOLD,at(.129),(.043,.039,.04),8,5)
        self.oval(j,GEM,add(at(.135),(0,0,.034)),.018)

    def staff(self,j,h):
        o=add(h,(-.088,.602,.086))
        down=unit(sub(h,o))
        self.limb(j,'leather:352339',add(h,mul(down,.277)),add(o,mul(down,.149)),.019,.014,12)
        for t in [.91,.72,.53,.32,.226,.177]:
            self.limb(j,GOLD,add(o,mul(down,t)),add(o,mul(down,t-.031)),.017,.021)
        self.oval(j,BRASS,add(o,mul(down,.187)),(.036,.069,.032))
        self.ring(j,GOLD,o,.165,.009,X,UP,40)
        self.ring(j,STEEL,o,.151,.006,unit((.8,.52,0)),unit((-.1,.24,1)),36)
        self.ring(j,PALE,o,.142,.005,unit((.74,-.62,0)),unit((.22,.29,1)),36)
        self.oval(j,GEM,o,(.054,.086,.054),8,4)
        for s in SIDE:
            self.oval(j,PALE,add(o,(.165*s,0,0)),.016,8,4)
            self.limb(j,GOLD,add(o,(0,.17*s,0)),add(o,(0,.085*s,0)),.012,.004,7)

    def items(self):
        key=self.key
        j=side(-1)+'Hand'
        h=self.hands[-1]
        if key=='warrior':
            self.blade(j,h)
        elif key=='mage':
            self.staff(j,h)
        elif key=='guard':
            self.limb(j,self.hide,add(h,(0,-.82,-.257)),add(h,(0,1.093,.346)),.018,.024)
            self.limb(j,STEEL,add(h,(0,1.036,.33)),add(h,(0,1.307,.414)),.048,.002,5)
        elif key in ('smith','mason'):
            a=add(h,(-.06,.262,.251))
            self.limb(j,self.hide,add(h,(.03,-.154,-.149)),a,.019,.024)
            w=.136 if key=='smith' else .079
            self.limb(j,DARK,add(a,(-w,0,0)),add(a,(w,0,0)),w*.61,w*.49,4)
            self.limb(j,STEEL,add(a,(-w,0,0)),add(a,(-w-.018,0,0)),w*.61,w*.63,4)
        elif key=='healer':
            a=add(h,(0,.106,.045))
            self.oval(j,'gem:22d69e',a,.066,14,8)
            self.limb(j,GOLD,add(a,(0,.052,0)),add(a,(0,.111,0)),.028,.019)
        elif key=='keeper':
            a=add(h,(0,.042,.055))
            self.limb(j,BRASS,add(a,(0,-.074,0)),add(a,(0,.089,0)),.056,.079,14)
            self.ring(j,GOLD,add(a,(0,.089,0)),.079,.006,X,Z)
        elif key=='miller':
            self.oval(j,'linen:ce863f',add(h,(0,.041,.052)),(.165,.073,.083),15,8)
        self.section('MainHand')
        j=side(1)+'Hand'
        h=self.hands[1]
        if self.soldier:
            self.shield(j,h)
        elif key=='io':
            self.band(j,CREAM,[(*add(h,(0,t,.027)),.132,.025) for t in [-.04,.12]],8)
            self.oval(j,'leather:9b2e26',add(h,(0,.045,.052)),.022)
        elif key=='driver':
            self.ring(j,self.hide,add(h,(0,-.083,0)),.108,.012)
            self.ring(j,self.hide,add(h,(0,-.116,0)),.133,.009)
        elif key=='mason':
            self.limb(j,DARK,add(h,(0,-.145,0)),add(h,(0,.164,0)),.017,.01)
        self.section('OffHand')

    def make(self):
        self.face()
        self.body()
        for s in SIDE:
            self.arm(s)
            self.leg(s)
        self.section('Body')
        self.items()
        self.export(self.output,self.size)


if __name__=='__main__':
    for key in CAST:
        Person(key).make()
