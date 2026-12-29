"""Shared recipes for embossed emblems, covers, gem cuts, bottles and offerings."""
from math import pi,tau,sin,cos
from item_mesh import (X,Y,Z,G,L,B,S,D,DK,P,BL,TEAL,WOOD,R,IV,SIDE,add,mix)


def glyph(m,o,k,r=.1,c=L):
    """Relief stamps in the front plane used by books, seals and medals."""
    def at(x,y):return add(o,(x*r,y*r,0))
    def line(a,b,w=.095,end=None):
        m.tube(c,at(*a),at(*b),w*r,(end or w)*r)
    if k==1:
        line((0,-.84),(0,.94),.137,.014)
        line((-.506,-.323),(.506,-.323))
        m.oval(c,at(0,-.83),r*.137)
    elif k==2:
        m.curve(c,[at(.6*cos(a)-.16,sin(a)) for a in [(i/14-.5)*pi for i in range(15)]],r*.089)
        line((-.16,-1),(-.16,1),.034)
        line((-.77,0),(.77,0),.058)
        line((.59,0),(.966,0),.19,.009)
    elif k==3:
        m.curve(S,[at(.75*cos(a),.764*sin(a)) for a in [.862+i*.268 for i in range(18)]],
                [r*(.024+.194*sin(i*pi/17)) for i in range(18)])
        m.star(at(.398,.026),.361*r,4)
    elif k==4:
        m.star(o,r,12,c)
        m.jewel(o,r*.253,BL)
    elif k==5:
        for s in SIDE:
            m.curve(c,[at(.43*s,-.68),at(-s*.134,.12),at(-s*.314,.47),at(-s*.793,.838)],
                    [r*.074,r*.128,r*.126,r*.009])
            line((s*.072,-.612),(s*.531,-.326))
    elif k==6:
        m.curve(c,[at(.789*cos(a),.776*sin(a)) for a in [.25+.32*i for i in range(18)]],.088*r)
        m.oval(c,at(.774,.154),(.148*r,.189*r,.108*r))
        m.curve(c,[at(.27*sin(i*.53),.607-i*.081) for i in range(16)],r*.086)
    elif k==7:
        line((0,-.93),(0,.99))
        line((0,.712),(0,1.1),.185,.018)
        for s in SIDE:
            m.curve(c,[at(0,-.43),at(s*.517,-.039),at(s*.609,.586)],.085*r)
            line((s*.61,.469),(s*.67,.882),.157,.015)
    elif k==8:
        m.block(c,o,(r*1.42,r*.846,r*.119))
        for s in (-1,0,1):m.block(c,at(.56*s,.542),(.304*r,.31*r,.116*r))
        m.block(DK,add(at(0,-.186),(0,0,.09*r)),(.298*r,.469*r,.096*r))
    elif k==9:
        m.curve(c,[at(x,y) for x,y in [(0,-.976),(-.702,-.25),(-.703,.741),(.703,.741),
                    (.702,-.25),(0,-.976)]],r*.093)
        line((0,-.79),(0,.657),.052)
    elif k==10:
        for i in range(7):
            a=.312+i*.412
            line((0,-.561),(.936*cos(a),sin(a)),.047,.104)


def book(m,k):
    opened=k==14
    job,rank=(4,1) if opened else (k//10%10,k%10)
    m.height=.261+.019*rank
    c=m.c('leather')
    m.part('Spine',(-.281 if not opened else 0,0,0))
    spine=-.284 if not opened else 0
    m.disk(c,(spine,-.417,0),.834,.096,n=18)
    for j in range(5):
        m.disk(G,(spine,-.347+.17*j,0),.028,.102,n=16)
    if opened:
        for s in SIDE:
            m.part('PageL' if s<0 else 'PageR',(s*.038,0,0),'Spine')
            m.block(DK,(s*.297,0,-.043),(.591,.827,.098))
            m.block(P,(s*.288,0,.042),(.548,.784,.113))
            m.block(IV,(s*.285,0,.101),(.526,.752,.026))
            for i in range(11):
                if s>0 and i<7:continue
                m.block(B,(s*.287,.316-i*.059,.116),(.379-.053*(i%3),.009,.006))
        glyph(m,(.285,.151,.136),4,.151)
        m.block(R,(0,-.026,.131),(.062,.937,.025))
        return
    m.part('Pages',(-.282,0,.003),'Spine')
    m.block(P,(.026,0,0),(.568,.781,.142))
    for i in range(5):
        m.block(IV,(.028,.001,-.047+.024*i),(.57,.788,.009))
    m.part('Cover',(-.273,0,.086),'Spine')
    for z in (-.088,.088):
        if z<0: m.part('Back',(-.271,0,-.086),'Spine')
        else: m.part('Cover')
        m.block(c,(.014,0,z),(.653,.848,.051),.012)
    m.block(mix(c,.71),(.034,0,.112),(.532,.737,.008))
    for s in SIDE:
        m.block(G,(.034+s*.261,0,.121),(.008,.739,.012))
        m.block(G,(.034,.367*s,.121),(.531,.009,.012))
    for i,(x,y) in enumerate([(-.222,.357),(.289,-.357),(.289,.357),(-.222,-.357)]):
        if i>=rank:break
        m.block(B,(x,y,.127),(.094,.095,.021),.01,roll=.7854)
        m.stud((x,y,.14),.024)
    m.part('Lock',(.317,0,.093),'Cover')
    for t in ([0] if rank==2 else [-.214,.214]):
        m.block(G,(.295,t,.045),(.088,.085,.229))
        m.jewel((.295,t,.166),.023,TEAL)
    if rank==4:
        for s in SIDE:
            for j in range(8):
                m.ring(G,(.031+s*(.023+j*.03),s*(.339-.013*j),.156),.022,.007,
                       X,(0,.75,.53*(-1)**j),10)
    m.part('Insignia',(.035,0,.116),'Cover')
    m.ring(B,(.034,0,.12),.203,.014)
    m.ring(G,(.034,0,.128),.182,.006)
    glyph(m,(.034,0,.143),job,.155)
    m.block(R,(.075,-.417,.024),(.048,.137,.018))


def bottle(m,k):
    hp=2100001<=k<=2100003
    special=k in (2100021,2000050)
    rank=k%10 if not special else 2
    m.height=.116+rank*.032
    metal=G if hp or special else S
    bottle=m.c('glass')
    m.part('Bottle',(0,.227,0))
    width=.202+rank*.033
    if hp:
        rows=[(0,.132),(.028,.154),(.082,width*.87),(.181,width),(.261,width*.993),
              (.339,width*.813),(.417,.115),(.456,.083),(.499,.084)]
        n=24
    elif k==2000050:
        rows=[(0,.098),(.11,.226),(.237,.228),(.29,.228),(.37,.165),
              (.429,.1),(.492,.071),(.572,.079)]
        n=24
    elif special:
        rows=[(0,.098),(.107,.235),(.231,.243),(.298,.22),(.416,.104),(.492,.064),(.573,.074)]
        n=22
    else:
        rows=[(0,.063),(.078,.14),(.344,width),(.38,width*.946),(.44,.102),(.521,.082)]
        n=6 if rank<3 else 8
    m.profile(bottle,rows,n)
    m.part('Frame',(0,.024,0),'Bottle')
    m.profile(metal,[(-.017,.136),(.012,.139),(.035,.128),(.061,.151)],16)
    for i in range(rank):
        idx=(2+i) if hp else (2 if i==0 else 1 if i==1 else 3)
        y,r=rows[idx]
        if k==2000050:
            r=.246 if i==0 else .25
        m.ring(metal,(0,y,0),r,.012,X,Z,n)
    if special:
        m.profile('linen:b66b34' if hp or k==2100021 else 'enamel:326769',
                  [(.083,.235),(.11,.253),(.217,.25),(.272,.239)],20)
        m.jewel((0,.186,.246),.045,TEAL)
    if k==2000050:
        # A cuff and spreading branches cradle the central stone.
        m.ring(L,(0,.269,0),.24,.008,X,Z,n)
        m.ring(B,(0,.092,0),.244,.009,X,Z,n)
        for s in SIDE:
            branch=[(.033,.161),(.066,.141),(.10,.138),(.131,.144),
                    (.161,.164),(.185,.193),(.207,.232),(.214,.265)]
            m.curve(L,[(s*x,y,(.251**2-x*x)**.5) for x,y in branch],
                    [.013,.011,.01,.009,.008,.009,.009,.003],5)
        m.curve(G,[(-.1,.428,0),(-.14,.461,0),(-.246,.474,0),(-.301,.43,0),
                   (-.311,.355,0),(-.282,.284,0),(-.221,.23,0)],
                [.024,.014,.016,.019,.017,.014,.026])
    elif rank>1 or special:
        for s in (SIDE if rank==3 else [-1]):
            m.curve(metal,[(s*.116,.414,0),(s*.263,.482,0),(s*.335,.398,0),(s*width*.879,.273,0)],.018)
    y=rows[-1][0]
    m.part('Stopper',(0,y,0),'Bottle')
    m.disk(metal,(0,y-.045,0),.068,.118,.104)
    m.disk(WOOD if hp and rank<3 else metal,(0,y+.022,0),.081,.075,.082,12)
    m.ring(B,(0,y+.074,0),.082,.008,X,Z)
    if k==2000050:
        for s in SIDE:
            # Suspended glass drops fill the two linked rings of the stopper.
            x=s*.08
            m.ring(L,(x,y+.161,0),.083,.013,n=20)
            m.profile('gem:64f0d4' if s<0 else 'gem:99ddff',
                      [(y+dy,r,r,x,.0) for dy,r in
                       [(.11,.011),(.128,.043),(.162,.051),(.206,.016),(.24,.006)]],8)
    elif k==2100021:
        for s in SIDE:
            m.curve(IV,[(s*(.053+.018*sin(i*.732)),y+.09+.013*i,0) for i in range(15)],
                    [.011-i*.00063 for i in range(15)])
    elif not hp:
        m.profile(bottle,[(y+.091,.042),(y+.161,.063),(y+.226,.003)],6)
    if rank>=2 and not special:
        m.jewel((0,.253,width*.927),.04,bottle)


def ornament(m,k):
    m.height={61:.032,16:.15,1075135:.143,2000006:.108}.get(k,.093)
    if k==61:
        m.part('Band')
        m.ring(G,(0,0,0),.243,.032,n=40)
        for z in (-.028,.028):m.ring(L,(0,0,z),.245,.012,n=40)
        m.part('Setting',(0,.232,0),'Band')
        m.oval(G,(0,.244,.015),(.136,.073,.086))
        m.jewel((0,.261,.072),.079,TEAL)
        for s in SIDE:
            for j in SIDE:m.oval(G,(s*.071,.26+j*.042,.126),.016)
        return
    c=m.c('enamel')
    m.part('Seal')
    if k in (62,2000005):
        m.profile(c,[(-.33,.017,.044),(-.089,.208,.048),(.179,.241,.042),(.268,.061,.044)],8)
        for s in SIDE:
            if k==2000005 and s>0:continue
            m.curve(S,[ (0,-.33,0),(s*.208,-.089,0),(s*.241,.179,0),(s*.061,.268,0)],.016)
    else:
        m.tube(B,(0,0,-.043),(0,0,.023),.273,.272,32)
        m.tube(c,(0,0,.018),(0,0,.047),.241,.238,26)
        m.ring(S if k==1075135 else G,(0,0,.024),.255,.015,n=36)
    m.part('Relief',(0,0,.043),'Seal')
    if k==1075135:
        glyph(m,(0,.043,.065),7,.164)
        m.leaves((0,0,.064),.183,S)
        m.jewel((0,-.149,.062),.054)
    elif k==16:
        glyph(m,(0,0,.065),6,.191)
    elif k==62:
        m.leaves((0,.025,.057),.143)
        m.jewel((0,-.051,.063),.049,TEAL)
    elif k==2000005:
        m.curve(S,[(-.178,-.107,.042),(.014,-.008,.046),(-.022,.044,.046),(.182,.193,.02)],.018)
    else:
        glyph(m,(0,.001,.079),8,.217)
    m.part('Loop',(0,.238,0),'Seal')
    if k==16:
        for i in range(-4,5):
            m.ring(G,(i*.066,.464-.013*i*i,0),.055,.012,X,(0,.67,.55*(-1)**i),14)
    elif k==2000006:
        for s in SIDE:m.block(R,(s*.134,-.264,-.033),(.147,.437,.04),roll=s*.34)
    elif k==2300002:
        m.ring('linen:304674',(0,.336,0),.109,.021)
        m.block(G,(0,.233,.037),(.205,.041,.044))
    else:m.ring(G,(0,.313,0),.072,.014)

def crystal(m,k):
    c=m.c('gem')
    m.height=.097 if k!=2000007 else .187
    m.part('Core')
    if k==2000001:
        m.profile(c,[(-.214,.014,.012),(.049,.236,.147),(.129,.215,.129)],8)
        for s in SIDE:
            m.oval(c,(s*.114,.118,0),(.125,.149,.148),8)
        m.part('Spark',(0,.033,.141),'Core')
        m.profile('gem:ffd845',[(0,.041,.017,0,.117),(.077,.077,.023,0,.143),(.141,.009,.003,.022,.148)],6)
    elif k==2000002:
        m.profile(c,[(-.321,.003),(-.031,.154),(.192,.109),(.304,.004)],7)
        m.part('Glint',(0,.037,.148),'Core')
        m.curve(S,[(-.048,-.118,.087),(.055,.012,.15),(-.028,.071,.133),(.033,.206,.076)],.013)
    elif k==2000003:
        m.profile(c,[(-.19,.056),(-.112,.151),(.128,.134),(.244,.017,.021,-.094)],6)
        m.part('Seam',(0,.02,.14),'Core')
        m.curve(G,[(-.124,.024,.022),(-.072,.011,.124),(0,.074,.132),(.11,.031,.082)],.015)
    elif k==2000004:
        m.tube(c,(-.251,0,0),(.251,0,0),.129,.129,6)
        m.part('Caps')
        for s in SIDE:m.tube(S,(s*.222,0,0),(s*.394,0,0),.143,.002,6)
        m.ring(G,(0,0,0),.15,.026,Y,Z)
    else:
        m.profile(c,[(-.174,.002),(.067,.123),(.204,.001)],7)
        m.part('Frame',(0,-.138,0),'Core')
        m.block(G,(0,-.142,0),(.638,.046,.055))
        for s in SIDE:
            x=s*.282
            m.disk(G,(x,-.143,0),.252,.016)
            m.disk(G,(x,.092,0),.063,.039,.149,14)
            m.tube(L,(x,.103,0),(s*.079,-.146,0),.017,.003)


def rune(m,k):
    m.height=.078
    c=m.c('stone')
    m.part('Stone')
    widths=[(.22,.134,.036),(.139,.198,.051),(.191,.195,.048),
            (.274,.207,.078),(.237,.204,.069),(.069,.235,.041)][k-31]
    a,b,d=widths
    m.profile(c,[(-.268,a*.9,.044),(-.225,a,.053),(.064,b,.062),(.207,b*.71,.056),
                 (.281,d,.04,.044)],8)
    m.part('Inscription',(0,0,.055),'Stone')
    if k==31:
        for j in range(3):
            m.curve(IV,[(.107*cos(.31*i+j*tau/3)*i/16,.122*sin(.31*i+j*tau/3)*i/16,.063)
                        for i in range(1,19)],.009)
    elif k==32:
        m.oval('stone:142033',(0,0,.059),(.061,.16,.013))
        m.ring(S,(0,0,.069),.157,.011,(.43,0,0),Y)
    elif k==33:
        for s in SIDE:m.curve(G,[(s*.121,-.137,.047),(s*.062,.042,.068),(0,.19,.059)],.018)
        m.tube(L,(0,-.208,.057),(0,.23,.059),.022,.005)
    elif k==34:
        for i in range(3):
            m.curve(S,[((.079+.06*i)*cos(a),-.103+(.121+.08*i)*sin(a),.056)
                      for a in [.366+j*.152 for j in range(17)]],.012)
    elif k==35:
        m.curve(IV,[(.139*cos(i*.258)*i/25,.157*sin(i*.258)*i/25,.067)
                    for i in range(1,24)],.014)
        m.tube(IV,(-.138,-.166,.052),(.067,-.149,.068),.017,.005)
    else:
        for i in range(6):
            a=i*pi/3
            m.tube(S,(0,0,.072),(.161*sin(a),.182*cos(a),.068),.014,.009)
            for s in SIDE:
                m.tube(IV,(.096*sin(a),.106*cos(a),.068),
                       (.143*sin(a+.26*s),.147*cos(a+.26*s),.068),.009,.006)
        m.jewel((0,0,.066),.028)


def parchment(m,k):
    m.height=.246
    c=m.c('paper')
    m.part('Sheet')
    if k>=21:
        m.disk(P,(0,-.312,0),.631,.111,n=22)
        for i in range(3):
            m.disk(mix(P,.84+.045*i),(0,.31+i*.009,0),.013,.112-i*.026,n=20)
        m.block(mix(P,1.08),(.037,0,.093),(.139,.638,.018))
        m.part('Tie',(0,0,.103),'Sheet')
        m.disk(m.c('linen'),(0,-.067,0),.134,.127,n=18)
        for s in SIDE:
            m.block(m.c('linen'),(.078*s,-.103,.126),(.061,.213,.014),roll=s*.44)
        m.tube(c,(0,0,.118),(0,0,.157),.101,.108,12)
        glyph(m,(0,0,.164),{21:2,22:9,23:10}[k],.076)
        return
    m.block(c,(0,0,0),(.437,.611,.022),.008)
    m.part('Script',(0,0,.012),'Sheet')
    if k==11:
        glyph(m,(0,.048,.029),9,.172,IV)
        m.tube(P,(-.247,-.281,0),(.247,-.281,0),.044)
    elif k==13:
        m.curve(S,[(.152*(i/32)*cos(i*.37),.152*(i/32)*sin(i*.37),.023) for i in range(35)],.008)
        m.tube(c,(-.208,.277,.023),(.162,.277,.023),.048)
    elif k==14:
        for i in range(2):
            m.block(mix(c,.79+i*.08),(-.045*i,0,-.029-i*.022),(.431,.604,.021),roll=.14+i*.146)
            m.stud((-.17,.227-i*.069,.015),.016,D)
    else:
        m.ring(B,(0,.051,.021),.127,.007)
        m.tube(B,(-.145,.207,.022),(.127,-.096,.022),.007)
        m.tube(R,(.193,-.214,.009),(.193,-.214,.034),.064)
    for i in range(3):m.block(mix(c,.54),(-.024,-.137-.043*i,.018),(.24-.029*i,.014,.009))


def feather(m,k):
    m.height=.237
    c=m.c('linen')
    m.part('Clasp')
    m.ring(G,(0,-.091,0),.043,.014,X,Z)
    for s in SIDE if k==10 else [1]:
        m.part('QuillL' if s<0 else 'QuillR',(0,-.079,0),'Clasp')
        m.curve(G,[(-s*.039,-.198,0),(0,-.061,0),(s*.121,.266,0),(s*.241,.498,0)],
                [.013,.012,.008,.003])
        for i in range(14):
            a=(s*(i*.014),i*.036-.061,0)
            for j in SIDE:
                end=add(a,(s*.055+j*.086*sin((i+1)*pi/16),.119-i*.004,-.016))
                m.tube(c if j>0 else mix(c,.78),a,end,.022,.002,5)


def supply(m,k):
    m.height=.214 if k==41 else .49
    m.part('Base')
    if k==41:
        m.block('stone:7c745e',(0,.223,0),(.626,.095,.156))
        m.part('Bell',(0,.165,0),'Base')
        m.profile(G,[(-.22,.237),(-.16,.201),(-.03,.132),(.092,.111),(.127,.077)],24)
        m.ring(B,(0,-.194,0),.221,.017,X,Z)
        m.ring(WOOD,(0,.196,0),.101,.027,Y,Z)
        m.oval(B,(0,-.221,0),.052)
    elif k==42:
        m.block(WOOD,(0,-.305,0),(.627,.055,.372))
        m.part('Canvas',(0,-.291,0),'Base')
        for s in SIDE:
            m.block(m.c('linen'),(.141*s,-.039,0),(.053,.562,.446),roll=s*.55)
            m.tube(G,(s*.236,-.281,.219),(-s*.031,.298,.229),.018)
    else:
        m.block(WOOD,(0,0,0),(.631,.407,.488))
        for i in range(4):m.block(mix(WOOD,1+.08*i),(0,-.153+i*.101,.244),(.621,.088,.027))
        for s in SIDE:m.block(D,(s*.287,0,0),(.055,.408,.523))
        m.part('Lid',(0,.204,-.242),'Base')
        m.block(B,(0,.256,0),(.652,.121,.497))
        m.part('Seal',(0,.061,.261),'Base')
        m.block(R,(0,0,.277),(.079,.639,.021),roll=.96)
        m.stud((0,-.003,.277),.054)


def relic(m,k):
    if k==14 or 2200012<=k<=2200064:book(m,k)
    elif 2100001<=k<=2100021 or k==2000050:bottle(m,k)
    elif k in (16,61,62,1075135,2000005,2000006,2300002):ornament(m,k)
    elif 2000001<=k<=2000007:crystal(m,k)
    elif 2000031<=k<=2000036:rune(m,k-2000000)
    elif k in (2000010,2000012):feather(m,k-2000000)
    elif k in (2000009,2000011,2000013,2000014,2000021,2000022,2000023):parchment(m,k-2000000)
    elif 2000041<=k<=2000043:supply(m,k-2000000)
    elif k==2000051:
        m.height=.32
        m.part('Chart')
        m.block(P,(0,0,0),(.51,.618,.026))
        for s in SIDE:
            m.tube(mix(P,.86),(-.272,s*.303,0),(.272,s*.303,0),.036)
        m.part('Ink',(0,0,.014),'Chart')
        m.curve(B,[(-.245,.072,.014),(-.15,.054,.014),(-.019,.131,.014),
                   (.063,.08,.014),(.123,.157,.014),(.245,.174,.014)],.006)
        m.curve(DK,[(-.17,-.203,.014),(-.05,-.115,.014),(.061,-.14,.014),(.14,.006,.014)],.006)
        for s in SIDE:
            m.tube(R,(.14-.054,.006+s*.054,.023),(.14+.054,.006-s*.054,.023),.012)
        m.ring(B,(-.143,.165,.016),.059,.005)
        m.star((-.143,.165,.02),.078,4,D)
    elif k==2000052:
        m.height=.041
        m.part('Aqua')
        m.tube(G,(0,0,-.031),(0,0,.031),.36,.36,48)
        m.part('Die',(0,0,.031),'Aqua')
        for s in SIDE:
            m.ring(L,(0,0,.031*s),.345,.013,n=48)
            m.ring(B,(0,0,.032*s),.281,.009,n=40)
            m.star((0,0,.035*s),.238)
        for i in range(24):
            a=tau*i/24
            m.stud((.312*cos(a),.312*sin(a),.032),.012,L)
    elif k==2300001:
        m.height=.118
        m.part('Tooth')
        m.curve(m.c('enamel'),[(0,.196,0),(0,.104,0),(-.03,-.06,0),(-.109,-.21,0),(-.224,-.319,0)],
               [.11,.106,.081,.042,.003],16)
        m.part('Cord',(0,.146,0),'Tooth')
        for i in range(3):m.ring(R,(0,.113+.027*i,0),.109,.013,X,Z)
        m.ring(R,(0,.256,0),.086,.017)
    elif k==2000008:
        m.height=.146
        m.part('Pouch')
        m.profile(m.c('linen'),[(-.27,.128),(-.217,.186),(-.094,.212),(.009,.162),
                              (.102,.091),(.197,.163)],14)
        m.part('Powder',(0,.172,0),'Pouch')
        m.disk(B,(0,.195,0),.009,.134,n=14)
        for i in range(20):
            a=i*2.395
            r=.028*(i**.5)
            m.oval(S if i%2 else G,(r*cos(a),.206,r*sin(a)),.025,6)
        m.ring(WOOD,(0,.104,0),.103,.021,X,Z)
    else:raise KeyError(m.key)
