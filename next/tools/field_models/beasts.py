"""Native quadrupeds. Coordinates use +Z forward, +Y up. No external mesh input."""
from rig_mesh import Rig, add
from highlands import HERD, animal

CREATURES = {
    # back height, half body width, half trunk length, coat, mantle, bib, scale
    'pup':  (.68, .194, .38, 'ad825a', '714f41', 'ebd7af', 1),
    'rat':  (.36, .182, .31, '72574e', '503c39', 'c9a189', 1),
    'bull': (.89, .345, .55, '654035', '382932', '996746', 1),
    'quarry_bull': (.89, .355, .598, '675044', '39313a', 'a28869', 1.68),
}


def build(key, spec):
    h,w,l,coat,mane,cream,scale=spec
    rat=key=='rat'
    bull=key in ('bull','quarry_bull')
    wolf=not rat and not bull
    m=Rig()
    m.joint('Body',None,(0,h,0))
    m.joint('Neck','Body',(0,h,l*.66))
    sy=h+(.085 if bull else -.065 if rat else .205)
    z=l+(.26 if bull else .186)
    m.joint('Skull','Neck',(0,sy,z-.09))
    m.joint('Tail','Body',(0,h,-l*.74))
    m.sweep('Body',coat,[(0,h*.96,-l*1.14,.42*w,.55*w),(0,h,-l*.81,w,w*1.14),
        (0,h*.98,-l*.29,w*.86,w),(0,h*.94,l*.31,w,w*1.31),(0,h,l*.75,w,w*1.25),
        (0,h*1.02,l*1.12,w*.56,.69*w)],16)
    m.sweep('Body',mane,[(0,h+w*.64,-l,.34*w,.26*w),(0,h+w*.78,0,.66*w,.32*w),
        (0,h+w*.78,l*.79,.81*w,.57*w),(0,h+w*.62,l,.38*w,.38*w)],11)
    m.sweep('Neck',mane,[(0,h,l*.46,w*.86,w,.42),(0,(h+sy)/2,l,w*1.09,w*1.12),
        (0,sy,z,w*.68,w*.79)],13)
    if wolf or bull:
        for j in range(6):
            t=j/5
            y=h+w+.049+t*(sy-h)*.86
            m.sweep('Neck',mane if j%2 else coat,[(0,y-.09,l*(.43+t*.61),.118,.074),
                   (0,y+.047,l*(.43+t*.61)-.145,.033,.006)])
        m.limb('Neck',cream,(0,h-w*.81,l*.78),(0,sy-.04,z),w*.55,w*.24)
    size=.192 if bull else .127 if rat else .151
    m.oval('Skull',coat,(0,sy,z),(size,size*1.04,size*1.12),14,9)
    m.sweep('Skull',cream if not bull else coat,[(0,sy-.024,z,size*.91,size*.81),
        (0,sy-.036,z+size*.93,size*.65,size*.56),(0,sy-.07,z+size*1.96,size*(.674 if bull else .38),size*.37)],12)
    m.oval('Skull','e49186' if rat else '241e23',(0,sy-.045,z+size*1.95),(size*(.64 if bull else .31),.041,.045))
    for side,x in [('L',1),('R',-1)]:
        ex=x*size*.77
        m.oval('Skull','201921',(ex,sy+.018,z+size*.696),(.035,.026,.032))
        m.oval('Skull','amber:e8be5b' if wolf else 'ember:e65624' if bull else 'ffdfbc',
               (ex+x*.011,sy+.019,z+size*.696+.021),.011 if rat else .015)
        if rat:
            m.oval('Skull',coat,(ex,sy+.12,z-.042),(.074,.081,.034))
            m.oval('Skull','cb8177',(ex,sy+.12,z-.02),(.055,.061,.024))
            for j in range(3):
                m.limb('Skull','eac9a3',(.03*x,sy-.067,z+.189),(.17*x,sy-.088+j*.023,z+.154+j*.04),.003,.001,5)
        elif key=='quarry_bull':
            m.limb('Skull',mane,(ex,sy+.013,z-.03),(x*.337,sy-.051,z-.105),.071,.017)
        elif bull:
            m.sweep('Skull','d9b786',[(x*.137,sy+.076,z,.089,.094),(x*.293,sy+.139,z-.038,.084,.083),
                (x*.412,sy+.24,z-.029,.064,.061),(x*.449,sy+.342,z+.075,.039,.042),
                (x*.41,sy+.424,z+.182,.004,.004)],12)
            m.limb('Skull',mane,(ex,sy+.013,z-.03),(x*.321,sy-.061,z-.073),.071,.017)
            m.limb('Skull','metal:997253',(x*.068,sy+.108,z+.187),(x*.213,sy+.174,z-.035),.031,.041)
            for j in range(4):
                t=j*.131
                m.limb('Body','5b5553' if j%2 else '847569',(x*w*.64,h+w*.79,l*.67-t),
                       (x*(w+.05),h+w*1.58-t*.38,l*.46-t),.116,.028,5)
        else:
            m.sweep('Skull',mane,[(ex*.76,sy+.07,z-.029,.067,.066),(ex,sy+.15,z-.062,.048,.04),
                                  (ex*1.36,sy+.262,z-.081,.005,.006)])
            m.limb('Skull','bc8771',(ex,sy+.127,z-.002),(ex*1.25,sy+.216,z-.04),.023,.003)
            m.limb('Skull',cream,(x*.13,sy-.028,z+.05),(x*.191,sy-.109,z-.102),.061,.003)
            m.limb('Skull',mane,(ex*.52,sy+.043,z+.152),(ex*1.11,sy+.073,z+.031),.025,.022)
        for end,sign in [('Front',1),('Hind',-1)]:
            leg=end+side
            lower='Shin'+leg
            foot='Paw'+leg
            cx=x*w*.677
            hip=(cx,h,sign*l*.697)
            knee=(cx,h*.535,hip[2]-sign*h*.11)
            heel=(cx,h*.148,hip[2]-.017)
            m.joint(leg,'Body',hip)
            m.joint(lower,leg,knee)
            m.joint(foot,lower,heel)
            r=.099 if bull else .047 if rat else .064
            m.sweep(leg,coat,[(*hip,r*1.24,r*1.43,.29),(cx,h*.818,hip[2],r*1.41,r*1.57),
                              (*knee,r*.82,r*.87)],10)
            m.oval(lower,mane,knee,(r*.84,r*.92,r*.84))
            m.sweep(lower,mane,[(*knee,r*.76,r*.84,.26),(cx,h*.31,heel[2]-.039,r*.56,r*.6),
                                (*heel,r*.51,r*.59)])
            m.band(foot,'251e22' if bull else 'c78775' if rat else cream,
                   [(cx,.007,heel[2]+.03,r*.85,r*1.21),(cx,h*.074,heel[2]+.023,r*.91,r*1.26),
                    (*heel,r*.59,r*.73)])
    if bull:
        m.limb('Tail',mane,(0,h,-l*.91),(0,.32,-l-.232),.039,.024)
        m.oval('Tail',mane,(0,.29,-l-.24),(.07,.12,.064))
    elif rat:
        m.sweep('Tail','b67665',[(0,h,-l*.89,.037,.038),(.05,.157,-l-.18,.027,.027),
               (.19,.072,-l-.37,.021,.019),(.24,.085,-l-.58,.017,.014),
               (.139,.111,-l-.742,.006,.006)])
    else:
        m.sweep('Tail',mane,[(0,h,-l*.76,.069,.071),(0,h-.015,-l-.165,.113,.118),
            (.023,h-.138,-l-.346,.104,.121),(.071,h-.299,-l-.462,.046,.052)])
        m.limb('Tail',cream,(.049,h-.208,-l-.4),(.139,h-.403,-l-.52),.085,.004)
    if key=='quarry_bull':
        from quarry import tack
        tack(m,h,w,l,sy,z)
    m.save(key,scale)


if __name__=='__main__':
    for name in HERD:
        animal(name)
    for name,params in CREATURES.items():
        build(name,params)
