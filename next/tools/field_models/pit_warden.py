"""Armoured pillar guard of the old well. Run with python -B next/tools/field_models/pit_warden.py."""
from math import sin, cos, tau
from bosses import Lord
from cast import HEAD, CHEST, SIDE, side, X, add, sub

BRIM = 'gold:c78954'
RIM = 'gold:f2c587'
OXIDE = 'steel:449287'
SCALE = 'steel:526475'
COAL = 'leather:25202a'
SCARF = 'leather:38766e'
GRANITE = 'stone:839299'
HONED = 'steel:d2e0e1'
RIFT = 'stone:a1e0cf'


class PitWarden(Lord):
    def __init__(self):
        super().__init__('穴卫','pit_warden',COAL,BRIM,SCARF,SCALE,span=.289)
        # Right glove encloses the grip. The other braces the unsharpened spine.
        self.joint('Cleaver',CHEST,(0,1.195,.427))
        for s in SIDE:
            p=side(s)
            self.hands[s]=(-.174,1.195,.427) if s<0 else (.173,1.266,.427)
            for tag,point in [('Hand',self.hands[s]),('Forearm',(s*.412,1.13,.107))]:
                i,parent,_=self.joints[p+tag]
                self.joints[p+tag]=i,parent,point

    def head(self):
        # Recess the visor behind the copper rim. A raised vein on each
        # hammer-beaten panel carries through to the top-down view.
        self.band(HEAD,COAL,[(0,1.545,.033,.088,.082),(0,1.62,.023,.128,.129),
             (0,1.712,.018,.145,.15),(0,1.778,.011,.135,.123)],14)
        self.band(HEAD,BRIM,[(0,1.712,.014,.251,.264),(0,1.73,.014,.247,.257),
             (0,1.776,.003,.171,.179),(0,1.848,0,.136,.14),
             (0,1.903,0,.06,.061),(0,1.907,0,.032,.033)],20)
        self.edge(HEAD,RIM,1.722,.253,.264,.014,.011,20)
        self.band(HEAD,OXIDE,[(0,1.774,.003,.177,.184),(0,1.796,0,.167,.176)],20)
        for j in range(8):
            a=j*tau/8
            self.tube(HEAD,RIM if j%2==0 else OXIDE,[
                (r*sin(a),h,d+r*cos(a)) for r,h,d in [
                (.052,1.903,.0),(.14,1.85,.0),(.169,1.78,.006),(.245,1.731,.014)]],.007,5)
        self.gem(HEAD,BRIM,(0,1.904,0),.057,.042,.057)
        self.band(HEAD,SCALE,[(0,1.534,.083,.056,.066),(0,1.602,.075,.111,.107),
                   (0,1.669,.064,.121,.127)],12)
        for i in range(-2,3):
            x=i*.031
            z=.189-.003*i*i
            self.limb(HEAD,BRIM,(x*.72,1.565,z-.022),(x,1.668,z),.009,.012,6)
        self.band(CHEST,SCARF,[(0,1.445,0,.233,.184),(0,1.543,-.02,.199,.169),
                    (0,1.588,-.046,.162,.134)],16)
        for s in SIDE:
            self.tube(HEAD,'gold:eeba69',[(.017*s,1.682,.166),(.081*s,1.69,.135)],.009)
            self.gem(HEAD,BRIM,(.129*s,1.632,.024),.039,.094,.079)

    def limbs(self,s):
        start=len(self.verts)
        super().limbs(s)
        # Turn the stock vertical grip and its normals onto the crosswise haft.
        glove=self.joints[side(s)+'Hand'][0]
        def across(v):
            return s*v[1],-s*v[0],v[2]
        for i in range(start,len(self.verts)):
            if self.bones[i][0]==glove:
                self.verts[i]=add(self.hands[s],across(sub(self.verts[i],self.hands[s])))
                self.norms[i]=across(self.norms[i])

    def regalia(self,s):
        # A deeper pauldron guards the exposed elbow of the gripping arm.
        rx=.197 if s<0 else .146
        x=.326*s
        for j in range(2 if s>0 else 3):
            y=1.454-.079*j
            r=rx-.018*j
            self.band(CHEST,BRIM if not j else SCALE,[(x,y,.001,r,.19),
                (x,y+.036,.001,r,.194),(x,y+.097,.001,r*.69,.145),
                (x,y+.113,.001,.046,.061)],12)
            self.band(CHEST,OXIDE if not j else BRIM,[(x,y,.001,r+.004,.193),
                (x,y+.014,.001,r+.004,.194)],12)
        if s<0:
            for z in (-.102,0,.102):
                self.oval(CHEST,RIM,(x-.069,1.56-abs(z)*.27,z),(.025,.014,.025),8,4)
        # Hinged tassets travel with the thigh, clear of the knees.
        thigh=side(s)+'Thigh'
        for j in range(3):
            y=.931-.094*j
            x=s*(.194+.013*j)
            self.band(thigh,SCALE,[(x,y-.119,.008,.17,.197),(x,y-.069,.002,.166,.196),
                         (x,y+.044,0,.138,.185)],12)
            self.band(thigh,BRIM,[(x,y-.12,.008,.174,.203),(x,y-.102,.008,.172,.201)],12)
            self.gem(thigh,OXIDE,(x,y-.046,.196),.036,.049,.013)
        # Overlapping, split apron ends tied to the two front tassets.
        self.band(thigh,SCARF,[(s*.137,.524-(.076 if s<0 else 0),.189,.014,.011),
                  (s*.123,.608,.221,.08,.017),(s*.099,.824,.214,.088,.016),
                  (s*.101,1.027,.202,.074,.021)],10)
        self.tube(thigh,BRIM,[(s*.059,.693,.234),(s*.121,.633,.238),
                  (s*.171,.716,.227)],.009)
        self.gem(thigh,RIM,(s*.116,.751,.234),.024,.058,.009)
        calf=side(s)+'Calf'
        self.band(calf,BRIM,[(s*.237,.129,-.007,.113,.111),(s*.233,.154,.0,.115,.113)],12)
        self.tube(CHEST,BRIM,[(s*.25,1.415,-.124),(s*.153,1.343,-.183),
                   (0,1.205,-.185)],.017)
        self.gem(CHEST,OXIDE,(s*.083,1.304,-.188),.034,.067,.027)

    def weapons(self):
        bone='Cleaver'
        def p(x,y=0,z=0):
            return add(self.joints[bone][2],(x,y,z))
        self.limb(bone,COAL,p(-.376),p(.09),.04,n=10)
        for x in (-.369,-.313,-.063):
            self.limb(bone,BRIM,p(x),p(x+.026),.052,n=9)
        self.gem(bone,OXIDE,p(-.377),.058,.061,.058)
        self.limb(bone,BRIM,p(.021,-.115),p(.021,.101),.045,.033,8)
        # One flaked slab, broadest near the nose, and a separate ground bevel.
        rows=[(.051,.041,-.047,.036),(.263,.068,-.102,.049),
              (.387,.094,-.174,.064),(.797,.137,-.202,.069),
              (.877,.111,-.215,.069),(.908,.151,-.218,.072),
              (1.147,.17,-.23,.062),(1.234,-.123,-.231,.042)]
        self.sweep(bone,GRANITE,[(*p(x,(top+bottom)*.5),r,(top-bottom)*.5)
                   for x,top,bottom,r in rows],8,X)
        self.sweep(bone,HONED,[(*p(x,bottom+.015),r*.87,.064 if i>1 else .03)
                   for i,(x,_,bottom,r) in enumerate(rows)],6,X)
        self.limb(bone,BRIM,p(.066,.044),p(.308,.054),.033,n=8)
        for s in SIDE:
            self.tube(bone,RIFT,[p(.906,.124,s*.047),p(.876,.041,s*.069),
                 p(.81,.027,s*.069),p(.833,-.089,s*.065),
                 p(.775,-.179,s*.04)],[.021,.017,.013,.01,.004],5)
            self.gem(bone,BRIM,p(.413,-.034,s*.061),.104,.106,.024,4)
            self.gem(bone,OXIDE,p(.413,-.034,s*.083),.061,.064,.018,4)
        self.section('MainHand')


if __name__=='__main__':
    PitWarden().make()
