"""Field creatures and craftspeople. Run with python -B next/tools/field_models/actors.py."""
from math import sin, cos, pi
from rig_mesh import Rig, add, sub, mul

GOLD = 'metal:e6ac58'
IRON = 'metal:8294aa'
EDGE = 'metal:e3eef3'
HIDE = '6b3928'
BOOT = '4a2a26'
RUSSET = 'aa6640'
BONE = 'ffe0ad'
BLACK = '231721'
RED = 'b33c2e'
HAIR = '392437'
IVORY = 'fff4d6'
BIP = 'Bip01'
HIPS = BIP+' Pelvis'
SPINE = BIP+' Spine'
CHEST = BIP+' Spine1'
NECK = BIP+' Neck'
HEAD = BIP+' Head'
LOCK = BIP+' Ponytail1'
SIDES = [-1,1]

def side(sign):
    return BIP+(' R ' if sign<0 else ' L ')


def biped(key):
    output=key
    lord=key=='maze_lord'
    if lord:
        key='lich'
    m = Rig()
    joint,oval,line,band,sweep = m.joint,m.oval,m.limb,m.band,m.sweep
    stone = key=='golem'
    green = key in ('goblin','hobgoblin','orc','orc_archer')
    orc = key in ('orc','orc_archer')
    fox = key=='kobold'
    dead = key in ('skeleton','lich')
    medic = key=='apothecary'
    smith = key=='armorer'
    human = medic or smith
    wide = stone or smith or orc or key=='hobgoblin'
    wizard = key=='lich'
    steel = 'metal:776776'
    skin = dict(goblin='afbe4d',hobgoblin='8d9945',orc='afb552',orc_archer='929645',
                golem='898783',kobold='b65939',apothecary='f0b486',armorer='cf8456').get(key,BONE)
    light = dict(goblin='e1d855',hobgoblin='c3c760',orc='d1c570',orc_archer='beb85c',
                 golem='aaa89c',kobold='ffce8d',apothecary='ffe5b5',armorer='e6a56a').get(key,IVORY)
    mantle = '683978' if wizard else ('246f78' if medic else HIDE)
    # The upper arms descend from neck-side clavicles as in the Bip01 reference.
    joint(BIP,None,(0,0,0))
    joint(HIPS,BIP,(0,.79,0))
    joint(SPINE,HIPS,(0,.9,0))
    joint(CHEST,SPINE,(0,1.13,.03))
    joint(NECK,CHEST,(0,1.405,.085))
    z = .07 if human else (.28 if stone else .19)
    y = 1.615 if human else 1.55
    joint(HEAD,NECK,(0,y-.105,z))
    joint(LOCK,HEAD,(0,y+.14,z-.15))
    thick = .33 if wide else (.19 if medic else .245)
    leg = .168 if wide else .103
    jaw = .155 if human else (.164 if dead else .225)
    if stone: thick = .405
    hands = {}
    for s in SIDES:
        J = side(s)
        clav,arm,elbow,hand = (J+r for r in ['Clavicle','UpperArm','Forearm','Hand'])
        thigh,knee,foot = (J+r for r in ['Thigh','Calf','Foot'])
        shoulder = ((thick+.03)*s,1.345,.02)
        bend = ((thick+.145)*s,1.06,.066)
        tip = ((thick+.175)*s,.826,.248)
        hip = (leg*s,.79,0)
        kneecap = ((leg+.067)*s,.455,.102)
        ankle = ((leg+.112)*s,.131,-.008)
        if medic:
            if s<0:
                bend,tip = (-.34,1.084,.18),(-.475,1.442,.306)
            else:
                tip = (.232,.885,.21)
        if smith and s<0:
            bend,tip = (-.52,1.064,.117),(-.46,1.324,.38)
        if stone:
            shoulder, bend, tip = (.454*s,1.39,.04),(.633*s,1.05,.163),(.65*s,.65,.303)
        if dead and s>0: tip = (.37,.985,.34)
        hands[s] = tip
        joint(clav,NECK,(.11*s,1.36,.05))
        joint(arm,clav,shoulder)
        joint(elbow,arm,bend)
        joint(hand,elbow,tip)
        joint(thigh,HIPS,hip)
        joint(knee,thigh,kneecap)
        joint(foot,knee,ankle)
        joint(J+'Toe0',foot,add(ankle,(.03*s,-.07,.176)))
        if stone:
            for j,(bone,a,b) in enumerate(((thigh,hip,kneecap),(knee,kneecap,ankle),
                                          (arm,shoulder,bend),(elbow,bend,tip))):
                radius = [.178,.17,.212,.22][j]
                line(bone,'384441',a,b,radius*.73,radius*.66,7)
                oval(bone,'575b49',a,radius*.92,7,4)
                for t,r in [(.16,.98),(.7,.81)]:
                    x,y0,z0=add(a,mul(sub(b,a),t))
                    # Split basalt along broad bevels rather than rounded joints.
                    band(bone,'646265' if t<.5 else '969183',
                         [(x+radius*dx*s,y0+radius*dy,z0,radius*w*r,radius*w)
                          for dx,dy,w in [(-.06,-.92,.54),(0,-.59,1.04),(.06,.58,1.09),
                                         (.14,.84,.73)]],6)
                oval(bone,'818c39',add(a,(0,.014,radius*.72)),(radius*.55,.054,.062),6,4)
            oval(foot,skin,add(ankle,(0,0,.073)),(.206,.137,.269),8,4)
            x=shoulder[0]+.044*s
            band(arm,'777365',[(x,1.30,.02,.243,.265),(x,1.55,0,.296,.323),
                               (x+s*.046,1.70,-.042,.162,.19)],6)
            band(arm,'metal:ad7e4b',[(x,1.384,.02,.271,.296),(x,1.427,.02,.284,.31)],6)
            oval(hand,'635f5d',tip,(.216,.174,.21),8,4)
            for i in range(-1,2):
                oval(hand,light,add(tip,(.113*i,-.051,.144)),(.071,.124,.102),6,4)
            continue
        # The garment and armour hide joints while retaining separate extremities.
        width = .035 if dead else .131 if wide else .067 if medic else .092
        line(thigh,skin if not human else '32495b',hip,kneecap,width*1.3,width)
        oval(knee,skin,kneecap,(width*1.13,.098,width*1.12))
        booted = key not in ('goblin','hobgoblin','skeleton','lich','kobold')
        line(knee,BOOT if booted else skin,kneecap,ankle,width*1.09,width*.74)
        if not dead:
            line(knee,RUSSET,add(ankle,(0,.025,0)),add(kneecap,(0,-.088,-.033)),width*.95,width*1.27)
            line(knee,GOLD if human else BOOT,add(kneecap,(0,-.088,-.03)),add(kneecap,(0,-.046,-.018)),width*1.27,width*1.31)
        r = .152 if wide else .111
        oval(foot,BOOT if booted else skin,add(ankle,(.026*s,-.044,.073)),(r,.089,.175))
        if not booted:
            for j in [-1,0,1]:
                oval(foot,light,add(ankle,(.028*s+r*.56*j,-.079,.218)),(r*.31,.049,.068),6,4)
        else:
            oval(foot,'30212b',add(ankle,(.026*s,-.103,.072)),(r*1.03,.03,.18))
        oval(arm,skin,shoulder,(width*1.25,width*1.18,width*1.27))
        line(arm,skin,shoulder,bend,width*1.1,width*.83)
        if not dead and not medic:
            oval(arm,skin,add(add(shoulder,mul(sub(bend,shoulder),.48)),(0,0,.029)),
                 (width*1.16,width*1.36,width*1.15))
        oval(elbow,skin,bend,width*.98)
        line(elbow,skin,bend,tip,width,width*.72)
        point = lambda q: add(bend,mul(sub(tip,bend),q))
        if not dead:
            if not medic or s>0:
                line(elbow,HIDE,point(.18),point(.86),width*1.16,width*.9)
                for t in [.23,.53,.79]:
                    line(elbow,IRON if wide else RUSSET,point(t-.035),point(t+.035),
                         width*(1.3-.36*t),width*(1.3-.36*t))
            else:
                line(elbow,GOLD,point(.635),point(.79),width*1.02,width*.95)
        palm = .116 if wide else (.057 if human else .079)
        oval(hand,skin,tip,(palm,.9*palm,palm*1.07))
        for t in [-.58,0,.58]:
            oval(hand,skin,add(tip,(0,palm*t,palm*.8)),(.8*palm,palm*.302,palm*.41),6,4)
        if (key in ('hobgoblin','skeleton','orc','kobold') and s<0) or wizard:
            center = add(shoulder,(s*.032,.04,0))
            ir = mantle if wizard else (HIDE if fox or key=='hobgoblin' else steel)
            band(arm,ir,[(center[0],1.29,0,.218,.227),(center[0],1.48,.008,.17,.213),
                         (center[0],1.55,.03,.076,.131)],9)
            band(arm,GOLD if wizard else IRON,[(center[0],1.29,0,.23,.235),
                                                (center[0],1.32,0,.225,.235)],9)
            if not wizard:
                for i in [-1,1]:
                    line(arm,IRON,add(center,(s*.114,.061,.113*i)),add(center,(s*.17,.188,.135*i)),.043,.005,6)

    # Trunk, straps and clothing.
    if stone:
        oval(HIPS,'625e58',(0,.787,0),(.339,.274,.176),8,4)
        oval(CHEST,'484744',(0,1.23,.015),(.508,.399,.306),8,6)
        for s in SIDES:
            for i in range(3):
                oval(CHEST,skin,(s*(.142+.04*i),.933+.162*i,.184),(.185,.133,.145),7,4)
            oval(CHEST,'b6ad92',(.33*s,1.414,.09),(.19,.21,.235),8,4)
            for i in [0,1]:
                base = (.299*s,1.48,-.148-i*.045)
                peak = ((.558-.252*i)*s,1.895+.185*i+.118*s,-.28)
                sweep(CHEST,'jade:2cf1b0', [(*base,.101,.105),(*add(base,mul(sub(peak,base),.66)),.105,.094),(*peak,.003,.003)],5)
        band(CHEST,'jade:61ffcf',[(0,1.015,.332,.002,.003),(0,1.239,.32,.154,.104),(0,1.411,.313,.002,.002)],5)
        band(HEAD,light,[(0,1.435,z,.128,.112),(0,1.656,z,.205,.196),(0,1.765,z,.14,.10)],8)
        for s in SIDES:
            oval(HEAD,'jade:7cfff2',(.075*s,1.573,z+.174),(.046,.025,.025),6,4)
            line(HEAD,'575952',(.01*s,1.60,z+.172),(.17*s,1.664,z+.139),.04,.045)
        for i in range(3):
            band(HIPS,'544f49',[(0,.594+.097*i,0,.313,.212),(0,.672+.097*i,0,.349,.225)],7)
        for s in SIDES:
            sweep(CHEST,'metal:be8d51',[(0,1.014,.337,.024,.027),
                  (s*.18,1.221,.337,.032,.025),(0,1.431,.32,.022,.022)],6)
        m.save(key,1.14)
        return

    line(NECK,skin,(0,1.313,.061),(0,y,z),.115 if wide else .083)
    if dead:
        line(SPINE,BONE,(0,.786,0),(0,1.357,.048),.044)
        for i in range(5):
            y0=1.054+i*.065
            oval(CHEST,BONE,(0,y0,.04),(.145+i*.021,.023,.105+i*.017),9,4)
        line(CHEST,IVORY,(0,1.06,.136),(0,1.36,.193),.025,.039)
        for s in SIDES:
            line(CHEST,BONE,(0,1.36,.132),(.29*s,1.345,.025),.035)
    else:
        band(CHEST,IVORY if human else skin,[(0,.77,0,thick*.7,.143,.74),(0,.934,0,thick*.67,.14,.48),
            (0,1.092,.026,thick*.77,.177,.17),(0,1.28,.055,thick*1.04,.214 if wide else .175),
            (0,1.384,.048,thick,.144),(0,1.44,.07,.12,.1)],14)
        if not medic:
            for s in SIDES:
                oval(CHEST,IVORY if smith else skin,(thick*.45*s,1.263,.167 if wide else .146),
                     (thick*.544,.111,.089 if wide else .061))
    rw = thick*.8
    band(HIPS,HIDE,[(0,.788,0,rw*.96,.153),(0,.909,0,rw,.164),(0,.93,0,rw,.159)])
    band(HIPS,BOOT,[(0,.898,0,rw+.016,.174),(0,.96,0,rw+.019,.179)])
    oval(HIPS,GOLD,(0,.926,.184),(.076,.063,.028))
    oval(HIPS,TEAL if medic else HIDE,(0,.926,.21),(.044,.037,.016))
    if not human:
        band(HIPS,HIDE,[(0,.651,0,rw+.066,.195),(0,.775,0,rw+.042,.178),(0,.887,0,rw,.159)])
        for i in range(11):
            angle = 2*pi*i/11
            x,d = sin(angle),cos(angle)
            band(HIPS,(RED if orc or dead else BOOT) if i%2==0 else RUSSET,
                 [(x*(rw+.124),.52+.12*(i%3)*.5,d*.233,.006,.006),
                  (x*(rw+.089),.697,d*.202,.079,.059),(x*(rw+.017),.874,d*.152,.069,.048)],6)
        if wide or fox:
            for s in ([1,-1] if key=='orc' else [1]):
                sweep(CHEST,BOOT,[(s*rw,.97,.105,.049,.035,.28),(s*.078,1.109,.23,.055,.023),
                                   (-s*.105,1.235,.265 if wide else .217,.056,.03),(-s*thick*.85,1.407,.137,.06,.04)],8)
        if key=='orc_archer':
            oval(NECK,RED,(0,1.413,.057),(.308,.105,.244))
            for s in SIDES:
                sweep(CHEST,RED,[(.07,1.427,-.08,.079,.05),(.188*s,1.232,-.238,.108,.042),(.39*s,1.125,-.361,.004,.003)],7)
    # Head profile. Brows angle inward on the hostile species.
    if not dead:
        oval(HEAD,skin,(0,y,z),(jaw,.17 if human else .195,jaw*.878),13,9)
    if dead:
        # Recessed temples, wedge-shaped brow, sunken jaw.
        band(HEAD,'d6c39d',[(0,y+dy,z+dz,rx,rz) for dy,dz,rx,rz in
             [(-.178,.094,.065,.067),(-.11,.076,.104,.094),(-.055,.037,.116,.132),
              (-.027,.034,.157,.123),(.056,.008,jaw,.167),(.142,-.017,.142,.141),
              (.183,-.025,.08,.096),(.196,-.023,.025,.023)]],12)
        band(HEAD,BLACK,[(0,y-.091,z+.166,.027,.014),(0,y-.016,z+.18,.005,.008)],5)
        for s in SIDES:
            oval(HEAD,BLACK,(.064*s,y+.009,z+.151),(.059,.043,.033),8,5)
            line(HEAD,BONE,(.012*s,y+.028,z+.181),(.133*s,y+.069,z+.105),.018,.028,6)
            oval(HEAD,'ember:ff4433',(.063*s,y+.008,z+.18),(.016,.009,.009),7,3)
            line(HEAD,'c9ae86',(.13*s,y-.024,z+.099),(.074*s,y-.093,z+.148),.027,.012)
        line(HEAD,BLACK,(-.071,y-.123,z+.159),(.071,y-.123,z+.159),.016)
        for j in range(-3,4):
            oval(HEAD,IVORY,(j*.019,y-.115,z+.17-.002*j*j),(.008,.017,.01),6,3)
        if not wizard:
            band(HEAD,'metal:495160',[(0,y+.052,z-.018,.194,.193),
                 (0,y+.089,z-.013,.19,.193),(0,y+.194,z-.021,.132,.14),
                 (0,y+.217,z-.027,.062,.082)],10)
            band(HEAD,'metal:b58350',[(0,y+.049,z-.018,.2,.199),(0,y+.076,z-.018,.199,.202)],10)
            sweep(HEAD,'8b3440',[(0,y+.183,z+.058,.027,.064),(0,y+.326,z+.068,.04,.084),
                  (0,y+.314,z-.121,.037,.103),(0,y+.082,z-.339,.019,.014)],7)
    elif human:
        oval(HEAD,skin,(0,y-.055,z+.021),(jaw*.79,.131,jaw*.815),11)
        oval(HEAD,skin,(0,y-.041,z+.147),(.027,.039,.029))
        line(HEAD,'883a3c',(-.036,y-.096,z+.137),(.036,y-.096,z+.137),.008)
        for s in SIDES:
            oval(HEAD,IVORY,(s*.055,y-.004,z+.14),(.031,.014,.008))
            oval(HEAD,BLACK,(s*.052,y-.002,z+.148),(.014,.015,.007))
            line(HEAD,HAIR,(s*.018,y+.028,z+.151),(s*.087,y+.037,z+.121),.009,.006)
            oval(HEAD,skin,(s*.141,y-.035,z),(.028,.054,.034))
            if medic: oval(HEAD,GOLD,(s*.154,y-.086,z+.018),.019)
        oval(HEAD,HAIR,(0,y+.067,z-.047),(.176,.165,.163),12)
        for i in range(-3,4):
            sweep(HEAD,'603330' if medic else HAIR,
                  [(i*.033,y+.19,z-.044,.051,.044),(i*.047,y+.132,z+.074,.051,.048),
                   (i*.041+.04,y+.051+abs(i)*.006,z+.13-abs(i)*.016,.006,.006)],7)
    elif green or fox:
        for s in SIDES:
            length = .53 if key=='goblin' else (.34 if fox else .377)
            peak = (.34 if fox else .18 if key=='goblin' else .078)
            sweep(HEAD,skin,[(s*.125,y-.033,z,.085,.102),(s*.244,y+.028,z-.021,.068,.117),
                             (s*length,y+peak,z-.154,.004,.004)],8)
            sweep(HEAD,'c67453',[(s*.194,y-.065,z+.059,.034,.047),(s*.243,y+.022,z+.042,.039,.067),
                                  (s*length*.876,y+peak*.83,z-.079,.003,.002)],7)
            oval(HEAD,BLACK,(s*.084,y+.022,z+.173),(.073,.044,.042))
            oval(HEAD,'amber:ffd649' if fox else 'ember:ff4b22',(s*.088,y+.021,z+.201),(.035,.024,.022),7,4)
            line(HEAD,skin,(.016*s,y+.03,z+.203),(.185*s,y+.101,z+.096),.044,.032)
        lip = .198 if fox else .116
        oval(HEAD,light if fox else skin,(0,y-.093,z+lip),(.141,.106,.133))
        oval(HEAD,BLACK,(0,y-.10,z+lip+.078),(.153,.035,.05))
        if fox:
            oval(HEAD,BLACK,(0,y-.043,z+.331),(.059,.044,.046))
            for s in SIDES:
                line(HEAD,skin,(s*.111,y-.043,z+.035),(s*.296,y-.056,z-.076),.095,.005)
            sweep(HIPS,skin,[(0,.773,-.099,.05,.064),(0,.744,-.277,.089,.097),(.063,.842,-.421,.091,.115),
                             (.148,.796,-.616,.056,.074),(.222,.678,-.668,.004,.004)])
        else:
            sweep(HEAD,light,[(0,y+.063,z+.158,.033,.041),(0,y-.021,z+.238,.075,.067),
                              (0,y-.083,z+.314,.01,.01)],8)
        for s in SIDES:
            line(HEAD,IVORY,(.113*s,y-.132,z+lip+.073),(.101*s,y-.013,z+lip+.122),.027,.003,7)
        if not fox:
            for i in range(3):
                shade = HAIR if orc else '79813d'
                line(HEAD,shade,(0,y+.105,z+.076-.082*i),(0,y+.251-.02*i,z-.164-.084*i),.101,.005)
            if orc:
                oval(LOCK,GOLD,(0,y+.186,z-.124),(.079,.067,.056))
                sweep(LOCK,HAIR,[(0,y+.191,z-.12,.04,.065),(0,y+.281,z-.203,.108,.092),
                                (0,y+.223,z-.349,.09,.083),(.019,y+.093,z-.42,.008,.008)])

    equipment(m,key,hands,thick)
    if lord:
        labyrinth_regalia(m)
        m.save(output,1.32)
        return
    m.save(key,dict(goblin=.772,hobgoblin=.987,orc=1.065,orc_archer=.966,kobold=.861,lich=1.084,
                    armorer=1.036,apothecary=.998).get(key,1.0))

TEAL = '228385'

def labyrinth_regalia(m):
    # Broken brass aureole, crown and hanging key teeth remain readable from behind.
    for i in range(12):
        a=i*pi/6
        def point(r):
            return (r*sin(a),1.468+r*cos(a),-.258)
        m.limb(CHEST,GOLD,point(.49),point(.84 if i%3==0 else .658),.061,.005,5)
        m.oval(CHEST,'jade:41ada5',point(.495),.036,6,3)
    for radius in [.478,.537]:
        m.sweep(CHEST,GOLD,[(radius*sin(i*pi/18),1.468+radius*cos(i*pi/18),-.256,.016,.016)
                            for i in range(37)],6)
    for s in SIDES:
        m.sweep(CHEST,'183848',[(s*.14,1.4,0,.246,.165),(s*.246,1.118,-.213,.226,.192),
                 (s*.393,.512,-.317,.236,.153),(s*.66,.163,-.311,.014,.014)],8)
        m.sweep(CHEST,GOLD,[(s*.206,1.425,.029,.133,.165),(s*.46,1.531,.012,.116,.11),
                            (s*.638,1.804,-.028,.004,.006)],6)
    m.band(HEAD,GOLD,[(0,1.721,.119,.245,.266),(0,1.824,.101,.248,.258)],12)
    for i in range(9):
        a=2*pi*i/9
        m.limb(HEAD,GOLD,(.212*sin(a),1.789,.11+.236*cos(a)),
               (.323*sin(a),2.14 if i%3==0 else 1.997,.11+.321*cos(a)),.058,.005,6)
    m.oval(HEAD,'jade:52efe9',(0,1.807,.366),(.051,.109,.038),6,4)


def equipment(m,key,hands,thick):
    oval,line,band,sweep = m.oval,m.limb,m.band,m.sweep
    right,left = 'Bip01 R Hand','Bip01 L Hand'
    r,l = hands[-1],hands[1]
    def bar(offset): return add(r,(-.498*offset,.816*offset,.34*offset))
    if key in ('goblin','skeleton'):
        line(right,BOOT,bar(-.171),bar(.106),.032)
        line(right,GOLD,add(bar(.069),(-.096,0,0)),add(bar(.069),(.096,0,0)),.025)
        sweep(right,EDGE,[(*bar(.082),.045,.024),(*bar(.158),.079,.019),
                          (*bar(.397),.065,.013),(*bar(.547 if key=='skeleton' else .464),.003,.003)],4)
        if key=='skeleton':
            line(left,BOOT,l,add(l,(0,.01,.124)),.266,.242,12)
            line(left,IRON,add(l,(0,.01,.096)),add(l,(0,.01,.144)),.26,.26,12)
            line(left,HIDE,add(l,(0,.01,.149)),add(l,(0,.01,.16)),.22,.22,12)
            oval(left,IRON,add(l,(0,.01,.159)),(.121,.129,.078))
            for i in range(8):
                oval(left,GOLD,add(l,(.179*cos(i*pi/4),.179*sin(i*pi/4),.163)),.018,6,4)
    elif key=='hobgoblin':
        line(right,BOOT,bar(-.215),bar(.267),.042)
        line(right,RUSSET,bar(.095),bar(.635),.059,.144)
        line(right,HIDE,bar(.458),bar(.53),.128,.146)
        for s in SIDES:
            for shift in [.345,.504]:
                line(right,IRON,add(bar(shift),(s*.081,0,0)),add(bar(shift),(s*.207,0,0)),.034,.006,6)
    elif key in ('orc','kobold'):
        line(right,RUSSET,bar(-.367),bar(.676),.038)
        line(right,IRON,bar(.464),bar(.659),.059)
        for s in SIDES:
            sweep(right,IRON,[(*bar(.543),.056,.044),
                              (*add(bar(.556),(.149*s,.083*s,.006)),.107 if key=='orc' else .053,.05),
                              (*add(bar(.472),(.241*s,.142*s,.004)),.196 if key=='orc' else .009,.022)],7)
    elif key=='orc_archer':
        bow = [(0,-.782,.015,.008,.008),(0,-.564,.193,.038,.038),(0,-.23,.14,.026,.039),
               (0,0,0,.035,.04),(0,.23,.14,.026,.039),(0,.564,.193,.038,.038),(0,.782,.015,.008,.008)]
        sweep(left,GOLD,[(*add(l,b[:3]),*b[3:]) for b in bow])
        line(left,BONE,add(l,(0,-.782,.015)),add(l,(0,.782,.015)),.005)
        line(CHEST,HIDE,(.087,.827,-.144),(-.283,1.47,-.263),.089,.116)
        for j in range(4):
            p=(-.245-.041*j,1.396,-.272)
            tip=add(p,(-.149,.287-.031*(j%2),0))
            line(CHEST,RUSSET,p,tip,.011)
            line(CHEST,IVORY,add(tip,(.062,-.109,0)),tip,.026,.012)
    elif key=='lich':
        line(left,HIDE,add(l,(0,-.819,0)),add(l,(0,.767,0)),.026,.041)
        oval(left,'amber:ffd342',add(l,(0,.846,0)),.095)
        for s in SIDES:
            sweep(left,GOLD,[(*add(l,(0,.613,0)),.04,.043),(*add(l,(s*.122,.779,0)),.039,.039),
                             (*add(l,(s*.125,.864,0)),.029,.029),(*add(l,(s*.075,.958,0)),.005,.005)])
        band(HEAD,'543363',[(0,1.33,.072,.305,.207),(0,1.518,.152,.271,.19),
                            (0,1.731,.119,.216,.246),(0,1.829,.063,.145,.122),
                            (0,1.763,-.167,.015,.009)])
        for s in SIDES:
            sweep(HEAD,GOLD,[(0,1.783,.234,.024,.024),(.167*s,1.706,.296,.022,.022),
                             (.232*s,1.529,.285,.019,.019),(.196*s,1.341,.181,.029,.026)])
            sweep(CHEST,'683978',[(s*.164,1.341,-.02,.17,.149),(s*.169,.951,-.244,.21,.16),
                                   (.336*s,.548,-.371,.174,.074),(.561*s,.28,-.469,.007,.005)])
            sweep(HIPS,'653467',[(s*.143,.94,.102,.079,.064),(s*.221,.589,.11,.137,.126),
                                  (s*.317,.288,.151,.13,.079),(s*.296,.127,.116,.005,.009)])
        oval(CHEST,GOLD,(0,1.348,.217),.062)
        oval(CHEST,'amber:f6be55',(0,1.354,.266),.032)
    elif key=='apothecary':
        # Draped white linen, turquoise sash, braided bun, herb satchel and green elixir.
        band(HIPS,IVORY,[(0,.07,-.03,.438,.311),(0,.138,-.035,.437,.308),
                         (0,.43,0,.354,.299),(0,.797,0,.247,.193),(0,.931,0,.144,.164)],18)
        for h in [.093,.142]:
            band(HIPS,GOLD,[(0,h,-.033,.447,.315),(0,h+.023,-.033,.445,.314)],18)
        band(CHEST,TEAL,[(0,.921,.035,.151,.167,.51),(0,1.041,.052,.191,.166),
                         (0,1.133,.056,.188,.171)],12)
        sweep(CHEST,TEAL,[(.191,1.412,.124,.072,.036),(.114,1.308,.218,.081,.034),
                          (.014,1.166,.241,.099,.036),(-.131,1.04,.184,.067,.029)])
        sweep(HIPS,TEAL,[(.102,.994,.181,.073,.029),(.166,.624,.247,.074,.036),
                         (.219,.273,.267,.083,.034),(.294,.189,.241,.081,.031)])
        for s in SIDES:
            band(side(s)+'UpperArm',IVORY,[(.329*s,.886,.113,.137,.099),
                 (.322*s,1.064,.097,.119,.152),(.234*s,1.337,.012,.104,.107)])
            band(side(s)+'UpperArm',GOLD,[(.329*s,.899,.114,.147,.101),(.328*s,.938,.114,.148,.107)])
        oval(HIPS,HIDE,(-.256,.797,.14),(.122,.142,.101))
        oval(HIPS,GOLD,(-.253,.824,.222),(.104,.054,.015))
        for i in range(3):
            oval(HIPS,['4fbbb1','cb7344','b585c4'][i],(-.312+i*.057,.894,.186),.032)
        oval(LOCK,'613030',(.132,1.721,-.087),(.146,.148,.116))
        for i in range(5):
            oval(HEAD,GOLD,(.065+.024*i,1.811-i*.028,.141),(.033,.039,.022),6,4)
        pos = add(r,(0,-.133,.061))
        oval(right,'jade:449958',pos,.095)
        line(right,TEAL,pos,add(pos,(0,.159,0)),.027)
        line(right,GOLD,add(pos,(0,.142,0)),add(pos,(0,.168,0)),.035)
        oval(right,IVORY,add(pos,(.024,.038,.083)),.014)
    elif key=='armorer':
        oval(HEAD,'43282a',(0,1.49,.154),(.137,.121,.121))
        for s in SIDES:
            line(HEAD,'43282a',(0,1.56,.228),(.103*s,1.513,.238),.021,.029)
        oval(HEAD,'43282a',(0,1.772,.015),(.195,.113,.178))
        band(HEAD,RUSSET,[(0,1.688,.036,.185,.174),(0,1.747,.033,.191,.174)],12)
        band(HIPS,'f0dab6',[(0,.307,0,.448,.264),(0,.617,0,.372,.233),(0,.867,0,.291,.172)])
        band(HIPS,HIDE,[(0,.34,.115,.368,.231),(0,.594,.092,.366,.216),(0,.876,.084,.265,.166)])
        band(CHEST,RUSSET,[(0,.892,.129,.257,.141,.554),(0,1.152,.176,.301,.141),
                           (0,1.326,.165,.274,.104)],12)
        for s in SIDES:
            line(CHEST,HIDE,(s*.206,1.239,.237),(s*.252,1.432,.022),.046)
            oval(CHEST,GOLD,(s*.209,1.281,.256),.022)
        line(HIPS,BOOT,(-.27,.93,.19),(.27,.93,.19),.051)
        oval(HIPS,GOLD,(0,.924,.263),(.088,.065,.025))
        line(right,RUSSET,add(r,(.054,-.258,.244)),add(r,(-.128,.393,-.367)),.051)
        middle = add(r,(-.116,.334,-.313))
        line(right,'metal:727387',add(middle,(-.227,0,0)),add(middle,(.181,0,0)),.168,.169,5)
        line(right,IRON,add(middle,(-.24,0,0)),add(middle,(-.194,0,0)),.176,.177,5)


def arachnid(scorpion):
    m = Rig()
    oval,band,line,joint,sweep=m.oval,m.band,m.limb,m.joint,m.sweep
    joint('Root',None,(0,0,0))
    joint('Thorax','Root',(0,.38,0))
    joint('Skull','Thorax',(0,.414,.259))
    joint('Abdomen','Thorax',(0,.434,-.211))
    shell,light,tip = ('ba622f','e59542','772932') if scorpion else ('553054','9b4979','2c1b3c')
    oval('Thorax',shell,(0,.431,.04),(.32,.211,.334),10,7)
    oval('Skull',shell,(0,.426,.321),(.265,.185,.213),10,6)
    oval('Skull',tip,(0,.383,.397),(.198,.13,.174),9,5)
    if scorpion:
        for i in range(4):
            oval('Abdomen',light if i%2 else shell,(0,.418,-.069-i*.13),(.339-i*.023,.223,.194),10,5)
        for i in range(3):
            oval('Thorax',light,(0,.573,.319-.142*i),(.186+i*.017,.052,.082),8,4)
        path = [(0,.41,-.476),(0,.53,-.683),(.02,.711,-.799),(.046,.929,-.794),
                (.083,1.084,-.627),(.113,1.125,-.419),(.117,1.082,-.231)]
        for i in range(6):
            p,q = path[i:i+2]
            k = 'Tail'+str(i)
            joint(k,'Abdomen' if i==0 else 'Tail'+str(i-1),p)
            oval(k,'854029',p,.086)
            v=sub(q,p)
            hue = 'db9639' if i%2 else 'f4ac43'
            sweep(k,hue,[(*p,.073,.065),(*add(p,mul(v,.22)),.106,.113),
                         (*add(p,mul(v,.84)),.112,.123),(*q,.071,.067)],8)
        sweep('Tail5','9e3424',[(*path[-1],.092,.091),(.116,1.055,-.106,.122,.129),
                                  (.112,.936,.016,.091,.093),(.091,.839,-.035,.033,.034),
                                  (.078,.833,-.123,.004,.004)],9)
    else:
        oval('Abdomen',tip,(0,.519,-.358),(.435,.356,.461),12,8)
        for i in range(4):
            for s in SIDES:
                x = (.155+.024*sin(i))*s
                z = -.164-.124*i
                y = .739+.06*sin(i*1.047)
                sweep('Abdomen',light if i==1 else shell,[(0,y-.044,z,.045,.042),(x,y,z-.018,.082,.092),
                                 (x*1.81,y-.037,z-.036,.055,.062),(x*2.14,y-.049,z-.186,.003,.003)],7)
    for s in SIDES:
        flag = 'R' if s<0 else 'L'
        for i in range(4):
            tag = flag+str(i)
            hip = (.211*s,.419,.307-i*.169)
            knee = ((.60+.119*sin(i*1.047))*s,.586,.56-i*.329)
            ankle = ((.752+.136*sin(i*1.047))*s,.355,.707-i*.433)
            toe = ((.849+.186*sin(i*1.047))*s,.012,.895-i*.565)
            if scorpion:
                knee = (knee[0],.42,knee[2]-.193)
                ankle = (ankle[0],.315,ankle[2]-.221)
                toe = (toe[0],.011,toe[2]-.272)
            joint('Hip'+tag,'Thorax',hip)
            joint('Shin'+tag,'Hip'+tag,knee)
            sweep('Hip'+tag,shell,[(*hip,.079,.078),(*add(hip,mul(sub(knee,hip),.18)),.098,.096),
                                    (*add(hip,mul(sub(knee,hip),.91)),.074,.069),(*knee,.066,.065)],7)
            oval('Shin'+tag,tip,knee,.071,7,4)
            line('Shin'+tag,light if scorpion else shell,knee,ankle,.072,.061,7)
            line('Shin'+tag,tip if not scorpion else shell,ankle,toe,.078,.005,7)
            line('Shin'+tag,light,add(knee,(0,.007,0)),add(knee,(.062*s,.067,-.046)),.043,.004,6)
        for i in range(2 if scorpion else 3):
            oval('Skull','ember:ff582d',((.051+i*.057)*s,.494+i*.016,.519-i*.043),.035-.005*i,7,4)
        sweep('Skull',tip if scorpion else IVORY,[(s*.1,.408,.5,.042,.05),(s*.099,.333,.583,.054,.053),
                                                    (s*.043,.216,.56,.004,.005)],8)
        if scorpion:
            k='Claw'+flag
            p = (.26*s,.402,.255)
            joint(k,'Thorax',p)
            line(k,shell,p,(.591*s,.354,.525),.093,.11)
            oval(k,shell,(.574*s,.312,.657),(.19,.178,.251))
            for a in SIDES:
                sweep(k,shell if a>0 else light,[((.571+.079*a)*s,.31,.747,.078,.094),
                      ((.537+.11*a)*s,.282,.849,.066,.085),((.484+.028*a)*s,.227,1.067,.005,.005)])
    m.save('scorpion' if scorpion else 'spider',1.18 if scorpion else .93)


if __name__=='__main__':
    from pit_warden import PitWarden
    from sentries import Sentry
    from silk import well_spider
    from slinger import Slinger
    for key in ('goblin','hobgoblin','orc','orc_archer','kobold','golem','lich','skeleton','maze_lord','apothecary','armorer'):
        biped(key)
    arachnid(False)
    arachnid(True)
    well_spider(True)
    well_spider(False)
    PitWarden().make()
    Slinger().make()
    Sentry(True).make()
    Sentry(False).make()
