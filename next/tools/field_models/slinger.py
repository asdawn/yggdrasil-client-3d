"""Quarry slinger. Run with python -B next/tools/field_models/slinger.py."""
from cast import Person, HIP, HEAD, CHEST, CAPE, SIDE, side, add

DUST='linen:e9dbbf'
FOLD='linen:bda88c'
CORD='linen:e5c08a'
PATCH='leather:9a4729'
SHALE='stone:727989'
IRON='gold:ba8d53'


class Slinger(Person):
    def __init__(self):
        super().__init__('driver',variant='slinger',
                        palette=(1.,'49535b','82412a','ac704c','281f22','4e322c'))
        # The same pivot binds both cords, the pouch and the stone.
        knot=add(self.hands[-1],(-.012,-.033,0))
        end=add(knot,(0,-.508,0))
        self.joint('Sling',side(-1)+'Hand',knot)
        self.joint('LooseEnd','Sling',add(end,(.078,.003,0)))
        self.joint('Shot','Sling',end)

    def face(self):
        # Sun-bleached hood, leather brow and a wrapped dust veil.
        self.band(HEAD,'skin:6b402f',[(0,1.57,0,.052,.069),
                  (0,1.676,.006,.091,.102),(0,1.799,-.013,.078,.081)],18)
        self.band(HEAD,DUST,[(0,1.69,-.024,.122,.115),(0,1.728,.002,.138,.164),
                  (0,1.798,-.022,.129,.152),(0,1.843,-.051,.083,.103),
                  (0,1.864,-.061,.023,.031)],24)
        self.band(HEAD,FOLD,[(0,1.709,-.007,.133,.144),(0,1.742,-.003,.144,.168)],24)
        self.band(HEAD,PATCH,[(0,1.738,-.006,.144,.169),(0,1.755,-.009,.142,.164)],24)
        for s in SIDE:
            self.tube(HEAD,self.hide,[(s*.013,1.693,.113),(s*.054,1.697,.101),
                       (s*.079,1.682,.074)],.009)
            self.oval(HEAD,'linen:ffd390',(s*.038,1.682,.111),(.015,.004,.003),7,3)
            self.tube(HEAD,DUST,[(s*.075,1.718,.109),(s*.096,1.642,.057),
                       (s*.116,1.564,.018)],[.03,.044,.065],9)
        self.band(HEAD,DUST,[(0,1.527,-.031,.142,.131),(0,1.58,-.006,.127,.14),
                   (0,1.642,.027,.104,.12),(0,1.671,.033,.082,.094)],18)
        self.band(HEAD,FOLD,[(0,1.616,.013,.119,.13),(0,1.63,.023,.113,.128)],18)
        self.band(CHEST,DUST,[(0,1.402,-.012,.193,.141),(0,1.451,-.01,.242,.155),
                  (0,1.537,-.016,.219,.169),(0,1.603,-.024,.178,.147)],20)
        self.band(CHEST,FOLD,[(0,1.427,-.01,.224,.16),(0,1.462,-.01,.246,.16)],20)
        self.tube(CHEST,PATCH,[(.154,1.531,-.096),(.19,1.485,.091),
                  (.135,1.429,.136),(.09,1.328,.153),(.033,1.188,.127)],[.022,.027,.033,.022,.006])
        self.oval(CHEST,IRON,(.145,1.456,.145),(.037,.038,.018),8,4)
        # Overlapping folds mark the knot and its two windblown tails.
        self.tube(CHEST,FOLD,[(-.196,1.5,.078),(-.08,1.47,.15),
                  (.021,1.466,.16),(.141,1.514,.119)],.012)
        for slit,low in [((2.48,3.13),1.032),((3.14,3.73),.862)]:
            self.cloth(CAPE,DUST,[(low,.212,.147,-.09),(1.211,.186,.139,-.062),
                  (1.422,.16,.146,-.051),(1.567,.145,.142,-.032)],slit,17,.027,[0,.18,.74,1.],12)

    def lower_coat(self,coat,cuff):
        for s in SIDE:
            bone=side(s)+'Thigh'
            self.band(bone,coat,[(s*.132,.674,.01,.123,.137),(s*.121,.801,.013,.121,.146),
                      (s*.088,1.022,.004,.11,.134)],12)
            self.band(bone,FOLD,[(s*.132,.68,.01,.126,.14),(s*.13,.703,.011,.126,.141)],12)
        # An open, pleated stone bag rides behind the left hip.
        self.band(HIP,'leather:99633a',[(.221,.711,-.109,.064,.058),
                  (.242,.778,-.105,.128,.11),(.239,.904,-.101,.117,.096),
                  (.236,.945,-.09,.09,.082),(.236,.985,-.09,.113,.091)],14)
        for y in (.924,.947):
            self.ring(HIP,CORD,(.236,y,-.09),.101,.009,v=(0,0,.85),n=14)
        self.tube(HIP,self.hide,[(.216,.939,-.025),(.166,1.076,.033),
                  (.149,1.078,-.093),(.21,.949,-.158)],.025)
        for x,y,z in [(.209,.965,-.047),(.273,.988,-.112),(.193,1.016,-.116)]:
            self.oval(HIP,SHALE,(x,y,z),(.056,.061,.054),7,4)

    def items(self):
        def p(x,y,z=0):
            return add(self.joints['Sling'][2],(x,y,z))
        for s in SIDE:
            bone='Sling' if s<0 else 'LooseEnd'
            self.tube(bone,CORD,[p(s*.012,0),p(s*.03,-.205),
                      p(s*.061,-.412),p(s*.078,-.505)],[.012,.011,.012,.016],6)
            self.tube(bone,PATCH,[p(s*.056,-.387),p(s*.073,-.489)],.018)
        self.band('Sling',self.hide,[(*p(0,-.601),.036,.03),(*p(0,-.576),.084,.071),
                  (*p(0,-.503),.101,.086)],10)
        self.band('Sling',CORD,[(*p(0,-.522),.106,.092),(*p(0,-.504),.105,.093)],10)
        self.oval('Shot',SHALE,p(0,-.509),(.088,.085,.079),8,5)
        self.section('MainHand')

    def make(self):
        self.face()
        self.body()
        for s in SIDE:
            self.arm(s)
            self.leg(s)
        self.section('Body')
        self.items()
        self.export(self.output,1.78/max(p[1] for p in self.verts))


if __name__=='__main__':
    Slinger().make()
