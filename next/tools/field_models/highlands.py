"""Species-specific silhouettes on the common 16-joint quadruped rig."""
from math import cos, sin, pi, hypot
from rig_mesh import Rig, add, mul

# Hip height, half length/width, shoulder rise, coat, saddle, undercoat, scale
HERD = {
    'wolf':      (.66,.47,.185,.18,'81858a','414854','e2caa6',1),
    'alpha_wolf':(.7,.54,.224,.226,'955c40','492d29','f1e2c5',1.16),
    'snow_wolf': (.68,.48,.196,.21,'e3eff4','798fa9','fff7e7',1.08),
    'war_dog':   (.59,.395,.20,.151,'594031','2e2329','d08c4b',1.06),
    'leopard':   (.56,.55,.199,.105,'c9c9bf','777d89','fff0d8',1.07),
    'ram':       (.64,.407,.222,.226,'b28761','564338','f5dbaa',1.12),
    'rhino':     (.73,.61,.343,.024,'738eac','34455e','a8d8e2',1.33),
}


def rosettes(m,rings,h,l,w,coat):
    # Paint directly on the skin so the spots cannot separate from the flank.
    rows=[]
    for a,b in zip(rings,rings[1:]):
        for j in range(8):
            z,y,rx,ry=(u+(v-u)*j/8 for u,v in zip(a,b))
            rows.append((0,h+y*w,z*l,w*rx,w*ry))
    rows.append((0,h+.02*w,.95*l,w*.82,w*1.12))
    m.sweep('Body',coat,rows,36)
    for i,(_,y,_,_,_) in enumerate(rows):
        for j in range(36):
            vert=i*36+j
            flank=m.verts[vert][1]-y
            u=i/4.8+.3*cos(j*1.32)+.13*sin(i)
            v=j/4.5+.42*sin(.48*i)
            r=hypot(u-round(u),v-round(v))
            k=.09 if .15<r<.365 else .58 if r<.2 else 1.
            m.rgb[vert]=mul(m.rgb[vert],k if flank>-.104 else 1.12)


def winter_ruff(m,h,l,w,rise,dark,bib):
    # Ivory guard hairs point down towards the forelegs. The inner row
    # shares shoulder weights so the ruff stays closed as the head turns.
    m.sweep('Neck',bib,[(0,h+.022,.48*l,w*.89,w*1.08,.64),
        (0,h+rise*.35,.74*l,w*1.21,w*1.37,.4),
        (0,h+rise*.62,1.02*l,w*1.12,w*1.32,.13),
        (0,h+rise*.89,1.21*l,w*.77,w*.84)],14)
    for side in (-1,1):
        for j in range(5):
            t=j/4
            z=l*(1.05-.39*t)
            y=h+rise*(.98-.79*t)
            x=(.14+.055*t)*side
            tone=('f6e7cf','d6c9ba','eaddcf','c7b9ad','f0dac0')[j]
            m.sweep('Neck',tone,[(x*.82,y+.084,z,.084,.073,.11),
                (x*1.32,y-.012,z-.068,.077,.1,.22),
                (x*1.51,y-.093,z-.113,.055,.061,.34),
                (x*1.62,y-.17-.055*t,z-.246,.007,.004,.56)],7)
    # Raised brown saddle, with the longest tufts just behind the neck.
    for i in range(7):
        t=i/6
        z=l*(.79-1.12*t)
        y=h+w*(.95-.18*t)
        width=.131-.053*t
        height=.148-.061*t+.02*sin(i*1.83)
        x=.048*sin(i*1.08)
        m.sweep('Body',('683326','80452e',dark)[i%3],
            [(0,y-.023,z,width*1.13,.091),(x*.24,y+.078,z-.051,width,.066),
             (x,y+height,z-.183,width*.58,.038),(x*1.34,y+height+.028,z-.261,.006,.004)],8)


def split_ear(m,face,dark,notch):
    # Eroded edge on the left, whole ear on the right. Separate inner fold.
    rows=[(.073,.056,.071),(.111,.105,.071),(.126,.149,.059)]
    if notch:
        rows += [(.107,.179,.026),(.16,.208,.048)]
    rows += [(.183,.24,.032),(.209,.284,.003)]
    m.sweep('Skull',dark,[(*face(dx,dy,-.04-.32*dy),r,r*.64) for dx,dy,r in rows],9)
    m.sweep('Skull','c08b70',[(*face(.104,.079,-.019),.035,.017),
        (*face(.132,.145,-.053),.031,.013),(*face(.173,.244,-.091),.004,.003)],7)


def alpha_head(m,y,z,coat,dark,bib):
    # Build one narrowing muzzle from the brow down to the leather nose.
    # The dark bridge and pale chin wrap the same rings as the russet mask.
    first=len(m.verts)
    rings=[(-.17,.005,.054,.085),(-.118,.022,.153,.15),(-.031,.014,.182,.168),
        (.04,.011,.167,.16),(.094,.007,.149,.136),(.128,.0,.12,.11),
        (.155,-.027,.103,.082),(.202,-.048,.089,.065),(.265,-.057,.07,.049),(.308,-.058,.043,.032)]
    m.sweep('Skull',coat,[(0,y+yc,z+zc,w,h) for zc,yc,w,h in rings],18,axis=(0,0,1))
    for i in range(len(rings)):
        for j in range(18):
            p=first+i*18+j
            u=sin(j*pi/9)
            if u<-.24 or i>=6 and u<.37:
                m.rgb[p]=mul((.97,.81,.59),.83+.17*u)
            elif i>5:
                m.rgb[p]=mul((.31,.103,.038),.68+.21*u)
            elif i in (4,5) and u<.29:
                m.rgb[p]=(.052,.022,.016)
    m.sweep('Skull','36262a',[(0,y-.098,z+.108,.093,.025),(0,y-.1,z+.212,.084,.014),
        (0,y-.086,z+.302,.052,.009)],10)
    m.sweep('Skull',bib,[(0,y-.116,z+.095,.089,.042),(0,y-.13,z+.184,.075,.03),
        (0,y-.115,z+.264,.059,.022),(0,y-.102,z+.291,.048,.013)],10)
    m.oval('Skull','29252c',(0,y-.046,z+.304),(.058,.036,.041),10,5)
    m.sweep('Skull','c28a5b',[(0,y+.173,z-.024,.004,.002),
        (0,y+.169,z+.033,.018,.008),(0,y+.138,z+.093,.013,.008),
        (0,y+.109,z+.127,.009,.009),(0,y+.045,z+.152,.002,.002)],8)
    for side in (-1,1):
        def face(dx,dy,dz):
            return dx*side,y+dy,z+dz
        split_ear(m,face,dark,side==1)
        m.oval('Skull','18151b',face(.033,-.052,.332),(.016,.011,.011),6,3)
        # A softly edged eye socket, a small amber iris and a swept lid.
        m.sweep('Skull','302429',[(*face(.075,.001,.157),.002,.002),
            (*face(.1,.014,.145),.02,.024),(*face(.136,.025,.107),.016,.024),
            (*face(.161,.042,.066),.002,.003)],8)
        m.oval('Skull','amber:ffa73e',face(.111,.017,.153),(.014,.011,.012),8,4)
        m.sweep('Skull','d19357',[(*face(.067,.034,.143),.003,.004),
            (*face(.107,.05,.12),.016,.017),(*face(.135,.073,.033),.003,.003)],7)
        m.sweep('Skull','e9d5b7',[(*face(.092,-.019,.128),.014,.026),
            (*face(.146,-.046,.043),.036,.066),(*face(.193,-.068,-.036),.029,.059),
            (*face(.249,-.112,-.171),.006,.004)],8)
        m.sweep('Skull',dark,[(*face(.132,.005,.096),.016,.018),
            (*face(.174,-.008,.031),.025,.031),(*face(.222,-.014,-.113),.003,.003)],7)


def animal(name):
    h,l,w,rise,coat,dark,bib,scale=HERD[name]
    cat,ram,rhino,dog=(name==k for k in ('leopard','ram','rhino','war_dog'))
    alpha=name=="alpha_wolf"
    hoof=ram or rhino
    m=Rig()
    y,z=h+rise,l+(.316 if rhino else .197)
    m.joint('Body',None,(0,h,0))
    m.joint('Neck','Body',(0,h,.66*l))
    m.joint('Skull','Neck',(0,y,z-.09))
    m.joint('Tail','Body',(0,h,-l*.74))
    # Haunches, tucked flank, deep rib cage and raised withers.
    rings=[(-1.09,.01,.36,.48),(-.82,0,.87,.97),(-.38,.11,.81,.86),
           (.11,.03,.98,1.16),(.58,-.035,1.08,1.36),(.95,.02,.82,1.12)]
    if cat:
        rosettes(m,rings,h,l,w,coat)
    else:
        m.sweep('Body',coat,[(0,h+dy*w,a*l,w*rx,w*ry) for a,dy,rx,ry in rings],14)
        m.sweep('Body',dark,[(0,h+w*.67,-l,.056,.062),(0,h+w*.856,-l*.48,w*.54,.046),
                             (0,h+w*.97,.21*l,w*.68,.067),(0,h+w*1.1,l*.78,w*.73,.076)],9)
    m.sweep('Neck',coat,[(0,h,.48*l,w*.94,w*1.12,.48),(0,h+rise*.62,l,w,w*1.22),
                         (0,y,z,w*.69,w*.79)],12)
    m.sweep('Neck',bib,[(0,h-w*1.31,.73*l,.035,.026),(0,h-w*.58,l+.049,w*.76,w*.54),
                        (0,y-.046,z,w*.63,w*.47)],9)
    if alpha:
        winter_ruff(m,h,l,w,rise,dark,bib)
        alpha_head(m,y,z,coat,dark,bib)
    else:
        radius=.23 if rhino else .152 if cat else .146
        length=.396 if rhino else .182 if cat else .274
        m.oval('Skull',coat,(0,y,z),(radius,radius*1.02,radius*1.18),12,7)
        m.sweep('Skull',bib if not hoof else coat,[(0,y-.007,z+.028,radius*.9,radius*.82),
                (0,y-.034,z+length*.69,radius*.63,radius*.56),
                (0,y-.064,z+length,radius*(.61 if hoof else .42),radius*.33)],10)
        if not hoof:
            m.sweep('Skull',dark,[(0,y-.087,z+.063,.093,.052),
                    (0,y-.11,z+length*.78,.069,.039),(0,y-.098,z+length,.047,.026)],8)
        m.oval('Skull','2d2831',(0,y-.048,z+length),(.112 if rhino else .054,.036,.037),8,4)
    if dog:
        m.sweep('Neck','66282c',[(0,h+.068,l-.033,.232,.283),(0,h+.097,l+.044,.219,.254)],14)
        for i in range(9):
            a=(i-4)*.362
            m.oval('Neck','metal:ebb667',(.228*sin(a),h+.088+.265*cos(a),l+.009),.023,6,3)
    if rhino:
        for i in range(2):
            m.sweep('Skull','bee8f5',[(0,y+.052,z+.33-i*.156,.084,.096),
                    (0,y+.21-i*.014,z+.337-i*.16,.067,.065),
                    (0,y+.488-.155*i,z+.447-i*.198,.003,.003)],7)
        for j in range(3):
            t=l*(.59-.52*j)
            m.sweep('Body','8da9c6' if j!=1 else '627f9f',
                    [(0,h+.089,t-.18,.342,.221),(0,h+.119,t,.4,.366),
                     (0,h+.106,t+.081,.374,.308)],9)
    if ram:
        m.limb('Skull',bib,(0,y-.07,z+.168),(0,y-.361,z+.146),.075,.006,7)
    for s,side in [(-1,'R'),(1,'L')]:
        def face(dx,dy,dz):
            return (dx*s,y+dy,z+dz)
        if not alpha:
            m.oval('Skull','221d27',face(radius*.74,.016,radius*.83),(.035,.026,.026),8,4)
            m.oval('Skull','amber:ffd671',face(radius*.74+.007,.017,radius*.83+.016),.013,6,3)
            m.limb('Skull',dark,face(.043,.032,.151),face(.142,.073,.026),.016,.024,6)
            if ram:
                horn=[]
                for i in range(17):
                    t=i/16
                    a=.96+t*1.79*pi
                    r=.179-.086*t
                    horn.append((s*(.115+.238*t),y+.051+r*sin(a),z+r*cos(a),.079-.071*t,.083-.073*t))
                m.sweep('Skull','daba8c',horn,9)
                for i in (4,7,10,13):
                    m.limb('Skull',dark,horn[i][:3],horn[i+1][:3],horn[i][3]*1.06,horn[i+1][3],8)
            elif cat:
                m.oval('Skull',dark,face(.117,.109,-.051),(.052,.063,.035),8,5)
                m.oval('Skull',bib,face(.125,.119,-.026),(.032,.036,.019),7,4)
                m.oval('Skull',bib,face(.043,-.062,.153),(.059,.046,.047),8,5)
                m.limb('Skull',dark,face(.072,-.004,.14),face(.081,-.073,.149),.009,.004,5)
            else:
                tip=face(.196,.139 if dog else .251,-.124)
                m.sweep('Skull',dark,[(*face(.074,.059,-.044),.066,.061),
                        (*face(.123,.119,-.069),.056,.037),(*tip,.004,.004)],8)
                m.limb('Skull','b58266',face(.115,.104,-.016),add(tip,(-s*.027,-.029,.023)),.026,.002,5)
                if not (rhino or dog):
                    for i in range(3):
                        m.sweep('Neck',bib if i==0 else dark,
                            [(*face(.067,-.024,.018),.09,.082),(*face(.15,-.031,-.081-i*.073),.063,.094),
                             (*face(.244,-.162+.097*i,-.167-i*.077),.003,.003)],7)
        for sign,end in [(1,'Front'),(-1,'Hind')]:
            leg=end+side
            shin,paw='Shin'+leg,'Paw'+leg
            x=s*w*.68
            d=sign*l*.693
            hip=(x,h,d)
            knee=(x,h*.521,d-sign*h*.106)
            ankle=(x,h*.146,d+.021)
            m.joint(leg,'Body',hip)
            m.joint(shin,leg,knee)
            m.joint(paw,shin,ankle)
            r=.13 if rhino else .084 if alpha else .076 if hoof or dog else .068
            m.sweep(leg,coat,[(*hip,r*1.43,r*1.68,.29),
                (x,h*.815,d,r*1.56,r*(1.57 if sign>0 else 2.06)),(*knee,r*.84,r)],9)
            m.sweep(shin,dark if hoof or alpha else coat,[(*knee,r*.81,r*.99,.31),
                (x,h*.354,d-.063,r*.67,r*.78),(*ankle,r*.57,r*.64)],8)
            m.oval(paw,dark if hoof else bib,(x,h*.089,d+.058),(r*.93,h*.086,r*1.44),9,5)
            for toe in (-1,1):
                if alpha:
                    offset=x+toe*r*.438
                    m.limb(paw,'433533',(offset,.031,d+r*2.01),(offset,.003,d+r*2.48),.012,.002,5)
                m.oval(paw,'322d34' if hoof else bib,(x+toe*r*.408,r*.468,d+r*1.72),
                       (r*.454,r*.441,r*.667),6,4)
    if cat:
        m.sweep('Tail',coat,[(0,h,-l*.84,.081,.081),(.044,h-.055,-l-.187,.079,.078),
                (.135,h-.282,-l-.433,.066,.069),(.285,.195,-l-.632,.058,.058),
                (.436,.241,-l-.664,.061,.059),(.495,.367,-l-.587,.052,.051)],9)
        for j in range(1,5):
            t=j/5
            m.oval('Tail','464453',(.044+.091*t,h-.055-.227*t,-l-.187-.246*t),(.074,.077,.072),8,4)
        m.limb('Tail',dark,(.495,.367,-l-.587),(.46,.409,-l-.485),.056,.026)
    elif alpha:
        m.sweep('Tail',coat,[(0,h,-l*.79,.076,.083),(.01,h-.021,-l-.09,.099,.123),
            (.032,h-.063,-l-.211,.116,.144),(.078,h-.139,-l-.361,.099,.113),
            (.119,h-.231,-l-.493,.066,.073),(.15,h-.285,-l-.553,.012,.008)],11)
        m.sweep('Tail',dark,[(0,h+.064,-l*.84,.047,.058),(.028,h+.029,-l-.211,.092,.072),
            (.082,h-.053,-l-.341,.061,.058),(.161,h-.261,-l-.55,.004,.004)],8)
        m.limb('Tail',bib,(.101,h-.212,-l-.439),(.16,h-.367,-l-.63),.084,.004)
    elif hoof:
        m.limb('Tail',dark,(0,h,-l*.83),(.064,h-.344,-l-.15),.056,.018)
    else:
        m.sweep('Tail',dark,[(0,h,-l*.79,.066,.074),(.01,h-.026,-l-.139,.1,.118),
                (.084,h-.122,-l-.328,.121,.122),(.14,h-.212,-l-.476,.062,.06)],10)
        m.limb('Tail',bib,(.115,h-.18,-l-.406),(.185,h-.263,-l-.603),.085,.004)
    m.save(name,scale)
