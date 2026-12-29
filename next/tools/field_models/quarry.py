"""Broken cart shafts, dusted withers and a black iron face guard."""
from math import sin, cos

IRON = 'metal:464858'
BRASS = 'metal:c48944'
WOOD = '885631'


def face_guard(m,y,z):
    # Squared corners at the brow, narrowing to clear the nostrils.
    def plate(tone,rows):
        def bevel(i,a,p):
            x,yy,zz = p
            return x/max(abs(cos(a)),.67), yy, zz-.071*cos(a)**2
        m.sweep('Skull',tone,[(0,y+rise,z+offset,w,r) for offset,rise,w,r in rows],12,
                (0,1,0),deform=bevel)
    plate(IRON,[(.343,-.013,.079,.018),(.294,.048,.092,.04),(.224,.102,.127,.054),
                (.163,.128,.199,.073),(.108,.218,.207,.089),(.05,.244,.195,.043)])
    plate(BRASS,[(.123,.192,.21,.097),(.107,.225,.211,.095)])
    plate('metal:866538',[(.261,.079,.116,.047),(.238,.094,.127,.054)])
    for s in [-1,1]:
        m.limb('Skull',BRASS,(0,y+.113,z+.274),(s*.086,y+.186,z+.218),.018,.009,5)
        m.oval('Skull','metal:d1a156',(s*.166,y+.167,z+.172),.023,7,3)
        m.oval('Skull','100f16',(s*.07,y-.043,z+.408),(.034,.021,.017),7,3)
        m.limb('Skull','ac8461',(s*.113,y-.035,z+.142),(s*.101,y-.086,z+.337),.021,.016,6)
        # Chipped grey tips and a pair of worn brass horn sockets.
        m.sweep('Skull','ceb387',[(s*.166,y+.116,z,.111,.11),
                (s*.323,y+.112,z-.046,.095,.09),(s*.486,y+.178,z-.061,.078,.073),
                (s*.593,y+.254,z+.024,.058,.052),(s*.648,y+.317,z+.156,.036,.03),
                (s*.628,y+.333,z+.243,.009,.006)],12)
        for i in [0,1]:
            a = .177+i*.12
            m.limb('Skull',IRON if not i else BRASS,(s*a,y+.111,z-.032*i),
                   (s*(a+.122-i*.082),y+.118,z-.043),.117-i*.015,.102-i*.004,12)


def shafts(m,h,l):
    m.joint('Yoke','Body',(0,h+.39,l*.37))
    z = l*.37
    y = h+.424
    # The crossbar and fractured staves move as one rigid piece.
    m.sweep('Yoke',WOOD,[(-.583,y-.037,z,.077,.084),(-.421,y+.041,z,.077,.085),
            (0,y+.054,z,.08,.079),(.421,y+.038,z,.079,.083),(.58,y-.034,z,.077,.075)],8)
    for i in range(3):
        m.limb('Yoke',('583625','b37b47','624433')[i],
               (-.383,y+.032+i*.038,z+.053),(.396,y+.028+i*.038,z+.057),.012,.01,5)
    m.limb('Yoke',IRON,(-.098,y+.053,z),(.095,y+.053,z),.091,.091,8)
    m.limb('Yoke',BRASS,(-.036,y+.053,z),(.036,y+.053,z),.095,.095,8)
    for s in [-1,1]:
        end = -.46 if s<0 else -.69
        x = s*.495
        m.sweep('Yoke','9e683d',[(x,y,z+.097,.071,.063),(x,y-.023,z-.088,.07,.077),
                (x*1.114,y-.228,end+.087,.066,.061),(x*1.14,y-.238,end,.056,.024)],7)
        for i in range(3):
            m.limb('Yoke',('b88b54','965f38','d1a067')[i],
                   (x*1.114+.021*(i-1),y-.221,end+.037),
                   (x*1.158+.034*(i-1),y-.245+.025*i,end-.128+.05*i),.033,.006,5)
        m.limb('Yoke',IRON,(s*.39,y+.047,z),(s*.464,y+.007,z),.098,.099,8)
        m.limb('Yoke',BRASS,(s*.405,y+.041,z),(s*.432,y+.025,z),.103,.105,8)
        m.oval('Yoke','metal:d09f62',(x,y+.06,z),.037,6,3)
        m.limb('Yoke',IRON,(x*1.062,y-.125,(z+end)*.5+.057),
               (x*1.095,y-.151,(z+end)*.5-.038),.088,.085,8)
        m.sweep('Body','5b3726',[(s*.243,h+.38,z,.077,.064),(s*.382,h+.14,z,.091,.048),
                (s*.358,h-.107,z,.089,.048),(s*.258,h-.268,z,.075,.041)],8)
        m.oval('Body',BRASS,(s*.405,h+.08,z),(.034,.082,.059),8,4)


def tack(m,h,w,l,y,z):
    # Fade the dust into existing vertices instead of a solid blanket.
    for i,(x,yy,zz) in enumerate(m.verts):
        if m.bones[i][0]!=0 or yy<h+.119 or zz>.315:
            continue
        ash = min(.48,(yy-h-.119)*(.88+.36*cos(i*15.21)))
        m.rgb[i] = tuple(a*(1-ash)+b*ash for a,b in zip(m.rgb[i],(.375,.339,.28)))
    face_guard(m,y,z)
    shafts(m,h,l)
    # Chalk caught in the guard hairs, trailing down from the withers.
    for i in range(7):
        a = (i-3)*.318
        for j in range(3):
            x = w*sin(a)
            yy = h+w*(cos(a)+.07)
            zz = .168-.166*j+.058*sin(i*5.38)
            tone = ['a19482','736b67','aba69d','8b8277'][(i*3+j)%4]
            m.sweep('Body',tone,[(x*.81,yy-.066,zz,.092,.04),(x,yy-.009,zz-.085,.079,.032),
                    (x*1.121,yy-.053*j,zz-.255,.006,.008)],6)
    for s in (-1,1):
        for end,sign in [('Front',1),('Hind',-1)]:
            leg=end+('L' if s>0 else 'R')
            cx=s*w*.677
            hz=sign*l*.697
            m.sweep(leg,'675044',[(cx,h*.572,hz-sign*.066,.093,.092),
                    (cx*1.018,h*.754,hz,.154,.163,.1),(cx,h*.987,hz,.146,.219,.25),
                    (cx*.891,h*1.171,hz,.114,.143,.51)],11)
        for j in range(5):
            y0=h+.146-.082*j
            m.sweep('Neck','84705b' if j%2 else '41343a',
                    [(s*.247,y0,l-.035,.057,.071,.17),(s*.296,y0-.035,l+.072,.079,.077),
                     (s*.291,y0-.222,l+.119,.012,.009)],7)
