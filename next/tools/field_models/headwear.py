"""Starter headwear and jewellery, fitted around the shared circlet anchors."""
from math import sin, cos, pi
from cast import HEAD, CHEST, GOLD, BRASS, PALE, SIDE


def moon_crown(m):
    # Keep the centre stone behind the equipped circlet's replaceable stone.
    enamel="gold:6684b7"
    m.gemstone(HEAD,GOLD,(0,1.790,.111),.022,.035,.011)
    m.gemstone(HEAD,"gem:357cb8",(0,1.790,.121),.014,.024,.008)
    m.tube(HEAD,GOLD,[(0,1.777,.114),(0,1.747,.122),(0,1.724,.122)],
           [.006,.004,.002])
    for s in SIDE:
        # Two arches meet above the brow and pass over the swept locks.
        m.tube(HEAD,GOLD,[(0,1.724,.123),(s*.033,1.738,.116),
               (s*.062,1.76,.095),(s*.086,1.781,.069)],[.003,.006,.007,.003])
        m.tube(HEAD,PALE,[(0,1.776,.122),(s*.024,1.757,.121),
               (s*.047,1.754,.107),(s*.072,1.768,.09)],[.003,.003,.004,.003],5)
        m.tube(HEAD,BRASS,[(s*.066,1.759,.09),(s*.102,1.751,.037),
               (s*.1,1.737,-.009),(s*.079,1.728,-.054)],.004)
        # A hollow sickle with overlapping, enamelled vanes. The long edge
        # rolls back into the hair rather than projecting over the face.
        root=(s*.065,1.756,.093)
        peak=(s*.121,1.898,-.037)
        m.sweep(HEAD,GOLD,[(*root,.008,.006),
                (s*.098,1.781,.074,.015,.008),(s*.123,1.819,.035,.012,.007),
                (s*.129,1.859,-.004,.007,.004),(*peak,.0006,.001)],6)
        m.tube(HEAD,PALE,[root,(s*.084,1.787,.081),(s*.096,1.822,.05),
               (s*.109,1.859,.014),peak],[.006,.007,.006,.004,.0007],5)
        for i in (0,1):
            q=(s*(.141+.008*i),1.844-.037*i,-.067+.006*i)
            bend=(s*(.128-.009*i),1.8-.024*i,.006)
            m.sweep(HEAD,GOLD,[(*root,.005,.005),(*bend,.013,.012),(*q,.0008,.001)],5)
            m.sweep(HEAD,enamel,[(s*.089,1.77,.078,.003,.003),
                    (bend[0]+s*.008,bend[1],.007,.009,.008),(*q,.0006,.0007)],5)
        m.gemstone(HEAD,BRASS,(s*.081,1.768,.09),.014,.022,.009)
        m.gemstone(HEAD,"gem:5989cd",(s*.084,1.77,.097),.009,.014,.006)


def sun_clasp(m):
    # The entire brooch belongs to the removable mantle, behind the staff.
    m.ring(CHEST,BRASS,(0,1.431,.134),.036,.005,n=12)
    for i in range(8):
        x,y=cos(i*pi/4),sin(i*pi/4)
        r=.067 if i%2==0 else .046
        m.tube(CHEST,PALE,[(.013*x,1.431+.013*y,.139),(.035*x,1.431+.035*y,.142),
               (r*x,1.431+r*y,.143-.012*y)],[.003,.009 if i%2==0 else .006,.0008],4)
    m.gemstone(CHEST,GOLD,(0,1.431,.144),.023,.036,.012)
    m.gemstone(CHEST,"gem:407ec5",(0,1.431,.156),.015,.023,.008)


def wizard_hat(m):
    def brim(i,a,p):
        x,y,z=p
        edge=fold[i]
        curl=.022*cos(2*a+.5)+.007*sin(3*a-.6)-.006*cos(a)
        return x,y+edge*curl,z

    fold=[0.,.29,.96,1.,1.,.91,.29,0.]
    rows=[(1.762,.115,.13),(1.768,.177,.168),(1.771,.229,.219),
          (1.776,.237,.222),(1.784,.236,.221),(1.786,.222,.218),
          (1.789,.166,.161),(1.804,.137,.14)]
    rim=len(m.verts)
    m.sweep(HEAD,m.cloth1,[(0,y,0,w,d) for y,w,d in rows],40,(0,1,0),deform=brim)
    # The braid takes its points directly from the upturned edge.
    path=m.verts[rim+5*40:rim+6*40]
    m.tube(HEAD,BRASS,path+[path[0]],.0023,5)
    m.band(HEAD,m.cloth2,[(0,1.785,0,.136,.14),(0,1.799,0,.145,.147),
                      (-.007,1.835,0,.133,.137),(-.009,1.846,0,.125,.127)],28)
    m.band(HEAD,GOLD,[(0,1.795,0,.143,.145),(0,1.799,0,.147,.15),
                      (-.001,1.805,0,.145,.148),(-.002,1.808,0,.14,.143)],28)

    # Roll the cloth over a bent spine. The sections turn with the tangent,
    # retaining thickness at the tip from above and below the brim.
    def pinch(i,a,p):
        x,y,z=p
        t=i/11
        roll=sin(3*a+t*.7)*.004+cos(6*a-3*t)*.003
        shear=.014*sin(2*a)*sin(t*pi)*min(1.,max(0.,(i-2)*.66))
        return x+(1.-t)*roll*cos(a),y+shear,z-(1.-t)*roll*sin(a)

    m.sweep(HEAD,m.cloth1,[(-.007,1.793,0,.109,.119),(-.007,1.812,0,.127,.129),
            (-.008,1.853,-.002,.116,.122),(-.014,1.891,-.008,.107,.109),(-.019,1.906,-.011,.11,.112),
            (-.025,1.921,-.013,.096,.096),(-.039,1.962,-.015,.081,.082),
            (-.06,2.001,-.02,.06,.061),(-.087,2.029,-.037,.039,.04),
            (-.129,2.043,-.05,.026,.03),(-.171,2.033,-.061,.011,.015),
            (-.207,1.99,-.067,.001,.001)],24,deform=pinch)


def head_wrap(m):
    m.band(HEAD,"silk:293c58",[(0,1.724,-.014,.096,.124),
            (0,1.761,-.018,.125,.143),(0,1.801,-.019,.117,.137),
            (-.011,1.847,-.02,.101,.119),(-.022,1.861,-.017,.072,.085),
            (-.027,1.868,-.014,.044,.06),(-.036,1.871,-.015,.009,.012)],28)
    for j in range(4):
        def wrap(i,a,p):
            x,y,z=p
            drift=(.16,-.13,.21,-.08)[j]*x+.0028*sin(4*a+2*j)
            drift+=.016*sin(a)*cos(a+.64*j)+.006*sin(5*a+.13*i)
            if j==0:
                drift+=.009*max(0.,-sin(a))
            return x,y+drift,z

        tone=("24324b","404b62","2b405d","354961")[j]
        height=1.739+.029*j
        radius=(.126,.13,.124,.11)[j]
        m.sweep(HEAD,"silk:"+tone,[(-.003*j,height+y,-.018,radius+dr,radius+.021+dr)
                for y,dr in [(-.03,-.018),(-.022,.001),(-.015,.004),
                             (.013,0.),(.021,.002),(.032,-.018)]],32,(0,1,0),deform=wrap)
    m.oval(HEAD,GOLD,(.066,1.789,.122),(.025,.034,.014),10,6)
    m.oval(HEAD,"gem:b34545",(.065,1.79,.133),(.017,.022,.009),9,5)
    for j in range(2):
        def drape(i,a,p):
            x,y,z=p
            fall=max(0.,-sin(a-.43))*max(0.,-sin(a))
            fold=.005*cos(5*a+.43*i)+.003*cos(7*a)
            y+=.115*x*(1-2*j)-fall*(.026-.005*i)+fold
            if i==5 and j==1:
                y+=.012
            return x,y,z+.007*fall
        m.sweep(CHEST,"silk:3c4c63" if j else "silk:803346",
                [(0,1.476+.034*j,-.009,.108,.102),(0,1.491+.034*j,-.006,.138,.12),
                 (0,1.511+.034*j,-.006,.134,.118),(0,1.519+.034*j,-.006,.138,.125),
                 (0,1.536+.031*j,-.007,.112,.108),(0,1.545+.028*j,-.011,.088,.081)],
                24,(0,1,0),deform=drape)
