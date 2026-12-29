"""Shared animal families. All joints are authored in metres with Y up."""
from math import cos, sin, pi
from rig_mesh import Rig, add

GOLD='metal:d8a661'
BONE='ecd9ac'
DARK='251f30'
MOSS='719348'
WOOD='77462e'
JADE='jade:66ded0'


def wing(key):
    bird=key=='eagle'
    m=Rig()
    feather='895537' if bird else '645581'
    m.joint('Body',None,(0,1,0))
    m.joint('Head','Body',(0,1,.191))
    m.oval('Body',feather,(0,1,0),(.177,.17,.366))
    m.oval('Head',BONE if bird else DARK,(0,1.098,.252),(.152,.157,.17))
    m.limb('Head',GOLD if bird else '8f6078',(0,1.074,.341),(0,1.001,.521),.076,.015)
    for i in range(-2,3):
        m.limb('Body',BONE if bird else DARK,(0,.963,-.18),(i*.079,1,-.605+.035*abs(i)),.071,.021)
    for s,side in [(-1,'R'),(1,'L')]:
        m.oval('Head','amber:ee8822',(.1*s,1.13,.366),.024)
        if not bird:
            m.limb('Head',feather,(.084*s,1.19,.225),(.211*s,1.413,.201),.088,.007)
        arm='Wing'+side
        m.joint(arm,'Body',(.102*s,1,.046))
        m.joint('Tip'+side,arm,(.589*s,1.188,.16))
        m.limb(arm,DARK,(.079*s,.998,.021),(.631*s,1.197,.171),.109,.056)
        for j in range(11):
            x=.14+.078*j
            start=(x*s,1+.18*sin(pi*x),.195-.21*max(0,x-.58))
            end=((x+.055+.39*(j/10)**3)*s,start[1]-.14,.006-.345*sin(2.78*x))
            m.sweep(arm if j<6 else 'Tip'+side,feather if j%3 else DARK,
                    [(*start,.095,.07),(*tuple((a+b)/2 for a,b in zip(start,end)),.104,.038),(*end,.044,.007)])
    m.save(key)


def shell(key):
    crab=key=='crab'
    m=Rig()
    coat='9c4734' if crab else 'metal:33675e'
    m.joint('Body',None,(0,.33,0))
    m.oval('Body',DARK,(0,.318,-.045),(.4,.228,.286 if crab else .538))
    for s,side in [(-1,'R'),(1,'L')]:
        m.oval('Body',coat,(s*.149,.409,-.08),(.282,.19,.284 if crab else .499))
        m.oval('Body',GOLD,(s*.159,.497,.168),(.062,.056,.066))
        m.oval('Body','amber:ffba55',(s*.159,.502,.207),.034)
        for i in range(4 if crab else 3):
            j=f'Leg{i}'+side
            start=(s*.237,.321,.17-i*.119)
            mid=(s*(.63+.039*i),.39,.276-i*.223)
            m.joint(j,'Body',start)
            m.limb(j,coat,start,mid,.065,.043)
            m.limb(j,DARK,mid,(s*(.782+.039*i),.018,.261-i*.27),.056,.007)
        j='Claw'+side
        m.joint(j,'Body',(s*.221,.309,.136))
        m.limb(j,coat,(s*.221,.309,.136),(s*.511,.436,.481),.075,.096)
        m.oval(j,coat,(s*.507,.447,.563),(.132,.141,.178))
        for k in [-1,1]:
            m.limb(j,BONE,(s*(.567+k*.077),.44,.641),(s*(.44+k*.049),.55,.901),.059,.009)
    m.save(key,.77 if not crab else 1)


def swimmer(key):
    m=Rig()
    snake=key in ('serpent','lizard')
    long=key=='serpent'
    ray=key=='ray'
    seal=key=='manatee'
    c='65945b' if snake else '53748c' if seal else '2288a2'
    h=.316 if key=='lizard' else .535 if long else .86
    w=.143 if snake else .375 if seal else .185
    m.joint('Body',None,(0,h,0))
    m.joint('Head','Body',(0,h,.317))
    m.oval('Body',c,(0,h,0),(w,.147 if ray or snake else .287,.579),15,9)
    m.oval('Head',c,(0,h,.489),(w*.96,w*.757,.241))
    m.oval('Head',BONE,(0,h-w*.42,.548),(w*.89,w*.36,.219))
    m.oval('Body','569c99',(0,h-.066,0),(w*.98,.113 if snake or ray else .239,.484))
    for i in range(5):
        m.limb('Body',GOLD if i==0 else DARK,(0,h+.09,.256-.147*i),
               (0,h+(.28 if snake or ray else .407),.134-.147*i),.063,.005)
    for s,side in [(-1,'R'),(1,'L')]:
        m.oval('Head',DARK,(s*w*.775,h+.042,.588),.053)
        m.oval('Head','amber:ffbb55',(s*w*.853,h+.046,.616),.029)
        if key=='lizard':
            for i in range(2):
                j='Leg'+str(i)+side
                z=.29-.59*i
                m.joint(j,'Body',(s*.094,h,z))
                m.limb(j,c,(s*.094,h,z),(s*.296,h*.64,z-.127),.067,.05)
                m.limb(j,c,(s*.296,h*.64,z-.127),(s*.336,.029,z+.02),.052,.035)
        elif not long:
            j='Wing'+side
            m.joint(j,'Body',(s*w*.66,h,.109))
            m.sweep(j,c,[(s*w*.66,h,.109,.379,.084),(s*(.56 if ray else .346),h+.028,-.01,.239,.054),
                       (s*(1.021 if ray else .538),h-.12,-.23,.042,.009)],12)
    a=(0,h,-.358)
    parent='Body'
    for i in range(5):
        j='Tail'+str(i)
        m.joint(j,parent,a)
        b=(.187*sin(i*1.53) if long else 0,h-.186*sin(i*.58) if snake else h,-.524-i*(.322 if long else .112))
        m.limb(j,c,a,b,w*(.79-.131*i),w*(.66-.131*i))
        a,parent=b,j
    if not snake:
        for i in [-1,1]:
            m.limb(parent,DARK,a,add(a,(.275*i if seal else 0,.028 if seal else .266*i,-.229)),.073,.013)
    m.save(key)


def spirit(key):
    jelly=key=='jelly'
    m=Rig()
    m.joint('Body',None,(0,1,0))
    m.oval('Body',JADE,(0,.998,0),(.222,.258,.222))
    m.oval('Body','9dcfe2' if jelly else '5c6d8e',(0,1.189,0),(.375,.253,.375))
    for i in range(8):
        a=pi*i/4
        x,z=.268*sin(a),.268*cos(a)
        j='Ray'+str(i)
        m.joint(j,'Body',(x,1.136,z))
        if jelly:
            m.sweep(j,'5779a1' if i%2 else JADE,[(x,1.1,z,.058,.052),(x*1.09,.755,z*1.25,.038,.031),
                    (x*.72,.452,z-.051,.019,.019),(x+.078,.21+.109*(i%2),z,.005,.005)])
        else:
            m.limb(j,GOLD,(x,1.136,z),(x*1.921,.757,z*1.921),.076,.004,5)
            m.limb(j,'6482ae',(x,1.064,z),(x*.433,.518,z*.433),.094,.011,5)
    m.save(key)


def forest():
    m=Rig()
    m.joint('Body',None,(0,1,0))
    m.band('Body',WOOD,[(0,.38,0,.252,.216),(0,.86,0,.23,.213),(0,1.44,0,.368,.354),(0,1.813,0,.236,.247)])
    for s,side in [(-1,'R'),(1,'L')]:
        m.oval('Body',JADE,(s*.095,1.456,.333),(.048,.024,.023))
        for arm in [True,False]:
            j=('Wing' if arm else 'Leg')+side
            a=(s*.203,1.24 if arm else .61,0)
            b=(s*(.62 if arm else .296),1.071 if arm else .022,.12)
            m.joint(j,'Body',a)
            m.limb(j,WOOD,a,b,.178,.126)
            for i in range(4):
                m.limb(j,WOOD,b,add(b,(s*(.11+.047*i),.3-.13*i if arm else .014,.36-.159*i)),.052,.008)
        for i in range(5):
            b=(s*(.23+.13*i),2.08-.091*i,.24*sin(i*1.47))
            m.limb('Body',WOOD,(s*.119,1.353,0),b,.121,.041)
            m.oval('Body',MOSS if i%2 else '426950',b,(.32,.26,.31),7,4)
    m.save('treant')


if __name__=='__main__':
    from elder import elder_tree
    from fungus import fungus_king
    for name in ['bat','eagle']: wing(name)
    for name in ['crab','beetle']: shell(name)
    for name in ['fish','ray','serpent','lizard','manatee']: swimmer(name)
    for name in ['wisp','jelly']: spirit(name)
    forest()
    elder_tree()
    fungus_king()
