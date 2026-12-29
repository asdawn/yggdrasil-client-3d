"""Generate editable item/treasure GLBs from item_art.csv. Examples from repository root:

python -B next/tools/field_models/items.py
python -B next/tools/field_models/items.py gear.1 item.1075135
godot --headless --path next/client/3d --script <absolute path to item_check.gd>

The CSV owns family keys, labels and accent colours. Recipes set profiles, finishes,
height in metres and local pivots. part(name, position, parent) uses design-space
positions; export translates them into parent-relative coordinates. Each model has
one root at ground level, +Y up and +Z front. No runtime textures are required.
"""
from pathlib import Path
import csv
import sys
from math import tau, sin, cos

from item_mesh import (Item, X, Z, G, L, B, S, D, DK, BL, TEAL, WOOD, R, IV,
                       SIDE, add, mul, unit)
from item_relics import relic

TABLE=Path(__file__).resolve().parents[2]/'doc'/'art'/'item_art.csv'


def sword(m,k):
    heavy,shade,hero=k==21,k==5,k==1090001
    m.height=1.64 if heavy else .54 if shade else 1.17
    w=.102 if heavy else .05 if shade else .039
    h=.42 if heavy else .31
    m.part('Grip',(0,h*.55,0))
    m.disk(m.c('leather') if shade else DK,(0,.028,0),h,.022,.023,14)
    for j in range(10):
        m.disk(B if j%3 else G,(0,.048+(h-.065)*j/10,0),.006,.024,n=12)
    m.part('Pommel',(0,.022,0),'Grip')
    m.oval(G,(0,.021,0),(.052,.059,.04),10)
    m.jewel((0,.02,.033),.022,TEAL if hero else BL)
    m.part('Guard',(0,h,0),'Grip')
    for s in SIDE:
        a=.25 if heavy else .134
        m.curve(G,[(0,h,0),(s*a*.43,h+.006,0),(s*a*.8,h-.011,0),
                          (s*a,h+.047*s if shade else h-.049,0)],[.033,.025,.017,.006],8)
        m.oval(B,(s*a*.46,h,.008),(.033,.025,.018))
    m.disk(B,(0,h-.025,0),.075,w*1.23,w*.92,10)
    if hero: m.star((0,h,.054),.106)
    m.jewel((0,h,w*.96),.028,TEAL if shade else BL)
    m.part('Blade',(0,h+.025,0),'Grip')
    # Faceted steel spine, stepped ricasso and recessed dark fuller.
    edge=[(h+.02,.97,0),(h+.11,1.2,.005),(h+.32,1.09,.039),
          (h+.68,.87,.168),(h+.79,.57,.234),(h+.93,.011,.34)]
    m.profile(D if shade else S,[(y,w*r,.017*min(r,1),dx if shade else 0) for y,r,dx in edge],4)
    m.curve(B if hero else D,[(dx if shade else 0,y,.017*min(r,1)) for y,r,dx in edge[:-1]],
            [.005,.008,.006,.004,.001])
    if heavy or shade:
        for s in SIDE:
            m.tube(B,(0,h+.078,0),(s*.115,h+.19,0),.032,.002,5)
    m.part('Tip',(.34 if shade else 0,h+.93,0),'Blade')


def bow(m,k):
    short,ivory,long=k==22,k==1074040,k==23
    m.height=1.18 if short else 1.83 if long or ivory else 1.52
    m.part('Grip')
    m.disk(DK,(0,-.102,0),.204,.025,n=10)
    for j in range(6):m.disk(G,(0,-.079+.031*j,0),.007,.026,n=12)
    wood=IV if ivory else m.c('wood')
    x,tip=(.352,.63) if short else (.23,.97) if long else (.348,.84)
    for s in SIDE:
        m.part('UpperLimb' if s>0 else 'LowerLimb',(0,s*.082,0),'Grip')
        a=[(0,s*.078,0),(-.022,s*.216,0),(x*.13,s*tip*.48,0),(x*.5,s*tip*.72,0),
           (x*.89,s*tip*.87,0),(x,s*tip,0)]
        if not long:a.append((x-.044,s*(tip+.072),0))
        m.curve(wood,a,[.033,.044,.039,.027,.016,.012,.004][:len(a)],10)
        m.curve(G,[(p[0]-.01,p[1],r) for p,r in zip(a,[.024,.042,.038,.025,.014,.012,.004])],.006)
        m.disk(G,(0,.102*s,0),.027*s,.041,.036)
        for j in range(3):
            o=(.002+j*.012,s*(.123+j*.061),.017)
            m.tube(L,o,add(o,(-.093,s*.145,.016)),.023,.002,5)
        m.jewel((-.018,s*.206,.036),.027,DK if ivory else TEAL)
    m.part('String',(x,0,0),'Grip')
    m.tube(IV,(x,-tip,0),(x,tip,0),.0035,n=6)


def staff(m,k):
    book=k==13
    m.height={3:.91,4:1.76,6:1.54,13:.31}[k]
    h={3:.85,4:1.51,6:1.32,13:0}[k]
    accent=m.c('gem')
    if not book:
        m.part('Grip',(0,h*.46,0))
        m.disk(IV if k==4 else WOOD,(0,0,0),h-.17,.021,.033,14)
        m.disk(DK,(0,h*.23,0),h*.31,.029,n=14)
        for y in [0,.055,h*.22,h*.54,h-.313,h-.277]:
            m.disk(G,(0,y,0),.028,.035,.041,12)
        m.oval(B,(0,.002,0),(.042,.06,.042))
        m.profile(G,[(h-.29,.034),(h-.236,.064),(h-.19,.042),(h-.157,.026)])
    m.part('Orbit',(0,h,0),'Root' if book else 'Grip')
    c=(0,h,0)
    if k in (3,13):
        m.ring(G,c,.222,.014,n=36)
        for s in SIDE:
            m.ring(S,c,.195,.009,unit((1,s*.72,0)),unit((-.23,s*.34,1)),32)
            m.oval(G,(s*.224,h,0),.022)
            m.tube(G,(0,h+s*.224,0),(0,h+s*.089,0),.021,.003)
    elif k==4:
        m.ring(G,c,.196,.023,n=36)
        m.star(c,.232,14)
        for s in (-1,0,1):
            m.tube(G,(s*.116,h+.152,0),(s*.191,h+.327-.07*abs(s),0),.024,.002,5)
    else:
        for s in SIDE:
            m.curve(G,[(s*.22*cos(i*.262),h+.205*sin(i*.262),.025*sin(i*.52))
                         for i in range(-6,6)],.024,10)
            m.oval(B,(s*.063,h+.197,0),(.058,.029,.039))
            m.oval(TEAL,(s*.056,h+.205,.034),.011)
            m.curve(B,[(s*.038*cos(j*.44),h-.68+j*.022,.042*sin(j*.44))
                         for j in range(23)],.009)
    m.part('Gem',c,'Orbit')
    m.profile(BL if k==3 else accent,[(h-.151,.004),(h-.02,.101),(h+.052,.093),(h+.148,.004)],8)


def shield(m):
    m.height=.78
    m.part('Grip',(0,0,-.095))
    m.curve(DK,[(0,-.124,0),(0,-.106,-.092),(0,.106,-.092),(0,.124,0)],.022)
    m.part('Buckler',(0,0,0),'Grip')
    m.tube('enamel:27585a',(0,0,-.02),(0,0,.037),.47,.43,40)
    m.tube(B,(0,0,.035),(0,0,.076),.344,.262,32)
    m.tube('enamel:282d39',(0,0,.074),(0,0,.099),.266,.221,32)
    for r,w in [(.453,.027),(.407,.009),(.352,.017),(.274,.009)]:
        m.ring(G,(0,0,.029 if r>.4 else .054),r,w,n=44)
    for i in range(20):
        a=tau*i/20
        m.stud((.383*cos(a),.383*sin(a),.044),.012)
        m.stud((.306*cos(a+.07),.306*sin(a+.07),.062),.01,L)
    m.part('Lion',(0,0,.092),'Buckler')
    lion(m,(0,0,.099),1)


def lion(m,o,r):
    def pt(x,y,z): return add(o,(x*r,y*r,z*r))
    for i in range(15):
        a=tau*i/15
        m.tube(B if i%2 else G,pt(.119*cos(a),.123*sin(a),.021),
                   pt(.254*cos(a+.13),.241*sin(a+.13),.008),r*.061,r*.002,5)
    m.oval(G,pt(0,0,.052),mul((.132,.17,.087),r))
    for s in SIDE:
        m.oval(B,pt(.124*s,.136,.023),.039*r)
        m.oval(DK,pt(s*.063,.048,.128),mul((.025,.013,.006),r))
        m.tube(L,pt(s*.027,.049,.137),pt(s*.124,.109,.092),.027*r,.008*r,6)
        m.oval(L,pt(.043*s,-.038,.133),mul((.047,.033,.042),r))
    m.oval(DK,pt(0,-.01,.173),mul((.039,.024,.01),r))


def quiver(m):
    m.height=.92
    m.part('Case')
    m.profile(m.c('leather'),[(0,.131),(.041,.136),(.546,.163),(.657,.166)],18)
    for y,r in [(.024,.14),(.092,.144),(.57,.171),(.622,.172)]:
        m.disk(G,(0,y,0),.018,r,n=18)
    m.leaves((0,.316,.159),.105)
    m.curve(DK,[(-.027,.039,-.126),(-.063,.195,-.25),(-.04,.331,-.29),
                (-.012,.528,-.277),(0,.612,-.127)],.023)
    for i,s in enumerate((-1,0,1)):
        base=(s*.065,.616,0)
        tip=(s*.177,.968+.065*(1-abs(s)),.023)
        m.part('Arrow'+str(i+1),base,'Case')
        m.tube(WOOD,base,tip,.01)
        for j in SIDE:
            m.tube(IV,add(tip,(-s*.022,-.121,0)),add(tip,(j*.037,.013,.007)),.021,.009,5)


def helmet(m,k):
    heavy,light=k==41,k==51
    m.height=.44 if heavy else .32
    c=m.c('leather' if light else 'steel')
    m.part('Crown')
    m.profile(c,[(.22,.253,.261),(.251,.268,.273),(.367,.248,.26),
                 (.448,.174,.181),(.488,.079,.082),(.498,.016,.019)],24)
    m.profile(DK,[(.059,.18,.159,0,-.094),(.221,.237,.223,0,-.025)],20)
    m.ring(G,(0,.245,0),.267,.013,X,Z)
    for s in SIDE:
        m.part('CheekL' if s<0 else 'CheekR',(s*.216,.237,.143),'Crown')
        m.profile(c,[(.018,.047,.071,s*.157,.14),(.101,.097,.122,s*.161,.099),
                    (.226,.089,.119,s*.167,.105)],10)
        m.stud((s*.199,.194,.222),.027)
        if light:
            m.tube(G,(s*.182,.143,.205),(s*.297,.37,.129),.052,.002,6)
    m.part('Visor',(0,.254,.263),'Crown')
    m.tube(G,(0,.343,.244),(0,.114 if light else .038,.286),.035,.014,5)
    for s in SIDE:
        m.tube(B if heavy else L,(0,.222,.266),(s*.219,.282,.15),.019,.013)
        if heavy:m.block(D,(s*.116,.127,.224),(.171,.135,.043),roll=-.16*s)
    if heavy:
        m.part('Crest',(0,.492,0),'Crown')
        for i in range(14):
            a=.65+i*.205
            m.tube(R,(0,.267+.194*sin(a),.196*cos(a)),(0,.263+.391*sin(a),.363*cos(a)),.026,.038,7)
        m.curve(G,[(0,.277+.225*sin(a*.14),.24*cos(a*.14)) for a in range(4,22)],.03)
    if light:
        m.part('Hood',(0,.415,-.106),'Crown')
        m.curve(c,[(0,.41,-.048),(.034,.453,-.142),(.088,.385,-.23),(.092,.24,-.325)],
                [.145,.138,.114,.026],16)


def cuirass(m,k):
    heavy,light,robe=k==42,k==52,k in (1090002,1090003)
    m.height=1.39 if robe else .66
    c=m.c('linen' if robe else 'leather' if light else 'steel')
    m.part('Torso',(0,.35,0))
    m.profile(c,[(0,.215,.147),(.116,.175,.138),(.249,.217,.141),(.361,.263,.183),
                 (.443,.288,.162),(.529,.247,.128),(.561,.092,.081)],24)
    m.disk(DK,(0,.532,0),.042,.097,.103)
    m.ring(G,(0,.575,0),.103,.009,X,Z)
    for s in SIDE:
        m.curve(G,[(s*.214,.498,.089),(s*.133,.429,.152),(0,.364,.194)],.009)
    m.part('Belt',(0,.09,0),'Torso')
    m.block(DK,(0,.091,0),(.39,.066,.302),.024)
    m.jewel((0,.092,.16),.047)
    for i in range(3):
        y=.165+i*.051
        for s in SIDE:
            m.tube(G if not light else IV,(0,y,.159),(s*.168,y+.061,.089),.013,.007,7)
    if heavy:m.tube(G,(0,.105,.171),(0,.444,.19),.024,.009,5)
    if k==32:
        for s in SIDE:
            for i in range(3):
                for j in range(4):
                    m.oval(G if i%2 else B,(s*(.062+j*.044),.301+i*.047,.177-j*.018),(.025,.034,.013),8)
    if k==77:lion(m,(0,.353,.169),.42)
    for s in SIDE:
        m.part('ShoulderL' if s<0 else 'ShoulderR',(s*.215,.477,0),'Torso')
        for j in range(3 if heavy else 1):
            m.oval(c,(s*(.273+j*.026),.486-j*.061,0),(.131,.076,.156))
            m.ring(G,(s*(.273+j*.026),.471-j*.061,0),.149,.008,(.88,0,0),Z,18)
        if k==1090003:
            m.tube(c,(s*.276,.457,0),(s*.621,-.21,0),.089,.163,16)
            m.tube(G,(s*.611,-.195,0),(s*.627,-.222,0),.171,.166,16)
    if robe:
        m.part('Pleats',(0,0,0),'Torso')
        for i in range(22):
            a=i*tau/22
            m.tube(c,(.181*cos(a),.071,.13*sin(a)),(.446*cos(a),-.843,.339*sin(a)),.049,.082,9)
        m.ring(G,(0,-.819,0),.517,.015,X,(0,0,.8),42)


def gloves(m,k):
    heavy,blade,short=k==43,k==15,k==53
    m.height=.45 if blade else .285
    c=m.c('steel' if heavy or blade else 'leather')
    m.part('Cuff',(0,.117,0))
    m.profile(c,[(0,.201,.128),(.045,.192,.121),(.213,.139,.106),(.311,.146,.113)],14)
    for y,r in [(.025,.197),(.234,.143)]:
        m.ring(G,(0,y,0),r,.012,X,(0,0,.72),18)
    for s in SIDE:m.stud((s*.116,.085,.097),.024)
    m.part('Palm',(0,.29,0),'Cuff')
    m.profile(c,[(.261,.128,.086),(.364,.155,.1),(.483,.157,.089),(.54,.128,.073)],14)
    for i in range(3 if heavy else 1):
        m.block(D if heavy else DK,(0,.329+i*.056,.086),(.272,.066,.05))
        m.stud((0,.33+i*.056,.119),.02)
    m.curve(c,[(.128,.334,0),(.198,.42,0),(.206,.474,-.02),(.191,.527,-.044)],
                   [.063,.053,.041,.032],10)
    for i in range(4):
        x=(i-1.5)*.074
        y=.604 if short else (.701-.046*abs(i-1.72))
        m.part('Digit'+str(i+1),(x,.48,0),'Palm')
        m.curve(c,[(x,.479,0),(x,.533,0),(x*(1.3 if short else 1),y,-.078 if heavy else -.028)],
                     [.043,.04,.033],9)
        if heavy:m.block(G,(x,.537,.042),(.061,.046,.017))
    if blade:
        m.part('Edges',(0,.158,.121),'Cuff')
        m.ring(G,(0,.286,.115),.095,.019)
        for s in SIDE:
            m.tube(S,(s*.129,.088,.115),(s*.159,1.029,.16),.052,.003,4)
    else:
        m.curve(IV,[(.096,.357,.079),(.14,.409,.059),(.158,.471,.042)],.006)


def legs(m,k):
    heavy=k==44
    c=m.c('steel' if k!=54 else 'leather')
    m.height=.87
    for s in SIDE:
        x=.148*s
        m.part('ShinL' if s<0 else 'ShinR',(x,.489,0))
        m.profile(c,[(.021,.084,.095,x,0),(.142,.071,.083,x,0),(.309,.104,.119,x,-.021),
                     (.444,.093,.114,x,0),(.53,.097,.101,x,.018)],14)
        m.profile(DK,[(.514,.085,.101,x,.018),(.716,.127,.149,x,.015),(.923,.131,.164,x,0)],14)
        for y,r in [(.046,.086),(.365,.104),(.741,.134),(.9,.134)]:
            m.ring(G if k!=54 else WOOD,(x,y,0),r,.012,X,(0,0,1.23),18)
        if k!=54:
            for i in range(3):
                m.oval(c,(x,.674+i*.062,.131),(.139,.068,.047))
        m.tube(G,(x,.064,.091),(x,.469,.119),.009,.018)
        m.oval(c,(x,.511,.107),(.123,.123,.065),12)
        m.jewel((x,.506,.175),.042,TEAL if k==54 else BL)
        if heavy:
            m.tube(S,(x,.478,.091),(s*.336,.694,.098),.066,.002,5)
            m.tube(G,(x,.835,.13),(s*.252,1.04,.091),.059,.003,5)


def boot(m,k):
    heavy=k==45
    special=k>1000
    c=m.c('steel' if heavy else 'leather') if not special else WOOD
    high=.481 if special else .682 if k==55 else .601
    m.height=high*.71
    m.part('Sole',(0,.072,.108))
    m.profile(DK,[(0,.13,.278,0,.117),(.026,.134,.281,0,.117),(.068,.132,.282,0,.117)],22)
    m.part('Uppers',(0,.074,0),'Sole')
    m.profile(c,[(.05,.133,.276,0,.122),(.111,.13,.269,0,.12),
                  (.154,.124,.213,0,.066),(.201,.103,.143,0,.002),
                  (.297,.104,.143),(.409,.121,.143),(high,.151,.17)],20)
    m.ring(B,(0,.072,.119),.134,.006,X,(0,0,2.09))
    for y,r in [(.204,.112),(high-.056,.145),(high,.153)]:
        m.ring(G,(0,y,0),r,.015,X,(0,0,1.18),20)
    if k==55:
        m.profile(IV,[(high-.129,.161,.178),(high+.01,.172,.175)],16)
    if k==35 or heavy:
        for j in range(3 if heavy else 1):
            m.oval(S if heavy else B,(0,.103+j*.038,.296-.081*j),(.134,.055,.094))
    m.part('Buckle',(0,.299,.137),'Uppers')
    m.jewel((0,.299,.137),.047,m.c('gem') if special else TEAL)
    for s in SIDE:
        m.stud((s*.114,.308,.031),.056)
        if k==1073022:
            for i in range(5):
                m.tube(L,(s*.116,.305,.033),(s*(.149+.013*i),.563-.038*i,-.128-i*.036),
                       .033,.004,6)
        if k==1071001:
            for z in (.117,.211):m.block(B,(s*.122,.066,z),(.036,.057,.06))
        if k==1072001:
            for j in range(3):m.tube(G,(s*.098,.251+j*.043,-.111),(s*.174,.327+j*.046,-.192),.018,.004)


def drape(m,k):
    m.height=1.49 if k==65 else 1.28
    c=m.c('enamel' if k==65 else 'linen')
    m.part('Clasp',(0,.892,0))
    m.jewel((0,.892,.114),.076,BL)
    for s in SIDE:
        m.part('WingL' if s<0 else 'WingR',(s*.069,.871,0),'Clasp')
        if k==65:
            m.curve(G,[(s*.057,.89,0),(s*.289,1.006,0),(s*.618,1.463,-.089)],.042)
            for j in range(14):
                x=s*(.156+.034*j)
                dest=(s*(.527+.067*j),.132+j*.132,-.185)
                a=(x,.845+.034*j,0)
                b=(s*(.532+.025*j),.737+.039*j,-.083)
                m.curve(c if j%2==0 else IV,[a,b,dest],[.036,.089,.004],9)
                m.tube(G,add(a,(0,0,.054)),add(b,(0,0,.086)),.009,.002)
            continue
        for i in range(7):
            f=i/6
            tip=(s*(.024+f*.435),.025+(.128*f if k==63 else .157*(1-f)),-.121)
            m.curve(c,[(s*(.016+f*.241),.91-f*.034,.016),
                      (s*(.029+f*.29),.739,-.017),(s*(.027+f*.33),.479,-.061),
                      tip],[.039,.043,.051,.058],10)
            if i==6:m.curve(G,[(s*.255,.884,.048),(s*.326,.689,.013),(s*.382,.446,-.021),
                                 add(tip,(0,0,.05))],.009)
        if k==64:
            for i in range(7):
                m.oval(IV,(s*(.064+i*.037),.927-i*.014,.072),(.059,.076,.048))
        else:
            m.curve(G,[(s*.042,.895,.056),(s*.16,.889,.053),(s*.277,.826,.051)],.014)
    if k==76:
        m.part('Lion',(0,.57,0),'Clasp')
        lion(m,(0,.57,.029),.89)


def generate(requested):
    with TABLE.open(encoding='utf-8-sig',newline='') as stream:
        rows={row['美术键']:row for row in csv.DictReader(stream)}
    totals=[0,0,0]
    keys=requested or list(rows)
    for key in keys:
        m=Item(rows[key])
        k=int(key.split('.')[1])
        if k in (1,5,21,1090001):sword(m,k)
        elif k in (2,22,23,1074040):bow(m,k)
        elif k in (3,4,6,13):staff(m,k)
        elif k==11:shield(m)
        elif k==12:quiver(m)
        elif k in (31,41,51):helmet(m,k)
        elif k in (32,42,52,77,1090002,1090003):cuirass(m,k)
        elif k in (33,43,53,78,15):gloves(m,k)
        elif k in (34,44,54):legs(m,k)
        elif k in (35,45,55,1071001,1072001,1073022):boot(m,k)
        elif k in (63,64,76,65):drape(m,k)
        else:relic(m,k)
        totals=list(map(sum,zip(totals,m.save_item())))
    print(f'{len(keys)} GLBs, {totals[0]} parts, {totals[1]} triangles, {totals[2]/1048576:.2f} MiB')


if __name__=='__main__':
    generate(sys.argv[1:])
