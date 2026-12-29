"""Original town props. Model origin = the front interaction cell, +Z faces the player."""
from places import (Place, S, WOOD, BROWN, PALE, SHADE, ROCK, BRONZE, GOLD, MINT,
                    TEAL, INK, sin, cos, pi, Random)

CLOTH='a23d38'
BONE='f4e1b7'


def timber(p,x,z,h):
    p.disk(BROWN,(x,0,z),h,.073,.054)
    for y in [.08,h*.74,h-.10]:
        p.disk(BRONZE,(x,y,z),.056,.085,.082)
    p.disk(GOLD,(x,h,z),.12,.076,.009)


def board():
    p=Place()
    for s in S:
        timber(p,.52*s,0,1.62)
        p.block(SHADE,(s*.52,.096,0),(.26,.19,.29))
    for i in range(6):
        p.block(WOOD if i%2 else '844929',(0,.68+i*.148,0),(1.15,.147,.126))
    for x,y,w,h in [(-.29,1.13,.27,.4),(.051,1.04,.29,.52),(.33,1.2,.174,.29),(-.28,.786,.26,.17)]:
        p.block(BONE,(x,y,.078),(w,h,.026),.006)
        for j in range(3):
            p.block('997255',(x,y+.16*h-j*.124*h,.095),(w*(.78-.12*j),.012,.009))
        p.block(CLOTH,(x+.05,y-.28*h,.103),(.047,.047,.018),roll=.3)
    for s in S:
        p.block(TEAL,(0,1.58,.143*s),(1.53,.08,.403),angle=s*.59)
        p.block(BRONZE,(0,1.47,.31*s),(1.54,.06,.046))
    p.block(GOLD,(0,1.694,0),(1.54,.056,.091))
    p.block(BRONZE,(0,1.548,.32),(.209,.209,.052),roll=pi/4)
    p.block(MINT,(0,1.548,.349),(.095,.095,.03),roll=pi/4)
    p.save('board')


def stall():
    p=Place()
    for x in [-1.22,1.22]:
        for z,h in [(-1.21,2.36),(.23,1.99)]:
            timber(p,x,z,h)
    p.block(BROWN,(0,.387,-.018),(2.64,.776,.89))
    for i in range(13):
        p.block(WOOD,((i-6)*.199,.392,.434),(.193,.631,.066))
    for h in [.104,.701]:
        p.block(BRONZE,(0,h,.477),(2.57,.06,.044))
    p.block('ba7951',(0,.8,.01),(2.77,.102,.975))
    for i in range(11):
        c=CLOTH if i%2 else BONE
        x=(i-5)*.259
        p.block(c,(x,2.19,-.51),(.261,.058,2.02),.007,.246)
        p.block(c,(x,1.889,.461),(.26,.165,.044))
        p.block(c,(x,1.82,.463),(.18,.18,.034),roll=.785)
    for i,c in enumerate(['b53824','d8aa49','77813b']):
        x=(i-1)*.75
        p.block(BROWN,(x,.9,.07),(.689,.114,.527))
        for j in range(12):
            p.disk(c,(x+(j%4-1.5)*.143,.95,.068+(j//4-1)*.146),.117,.072,.052,7)
    p.save('stall')


def table():
    p=Place()
    for h,r,r2 in [(0,.385,.264),(.13,.19,.103),(.53,.103,.19),(.71,.24,.49)]:
        p.disk(WOOD,(0,h,0),.18 if h!=.13 else .41,r,r2)
    p.disk(BRONZE,(0,.81,0),.064,.528)
    p.disk(WOOD,(0,.875,0),.078,.535)
    p.disk(PALE,(.197,.961,.12),.025,.159)
    for x,z in [(-.24,.18),(.087,-.27)]:
        p.disk(TEAL,(x,.95,z),.164,.058,.085)
        p.disk(GOLD,(x,1.114,z),.018,.089)
        p.disk(BROWN,(x,1.132,z),.003,.068)
    p.save('table')


def fountain():
    p=Place()
    for i in range(18):
        a=i*pi/9
        p.disk(SHADE,(.914*cos(a),0,-.5+.914*sin(a)),.339,.209,.184,8)
    for h,w,hue in [(0,1.12,SHADE),(.34,1.11,PALE),(.401,.974,BRONZE),(.423,.924,'347484')]:
        p.disk(hue,(0,h,-.5),.084,w,None,24)
    p.disk(ROCK,(0,.478,-.5),.72,.27,.126)
    p.disk(PALE,(0,1.04,-.5),.202,.193,.54)
    p.disk(GOLD,(0,1.231,-.5),.052,.548)
    p.disk('59bdc7',(0,1.281,-.5),.024,.534)
    p.disk(BRONZE,(0,1.31,-.5),.271,.201,.045)
    p.disk(MINT,(0,1.562,-.5),.216,.116,.012,5)
    for i in range(7):
        x,z=cos(i*2*pi/7),sin(i*2*pi/7)
        last=(.51*x,1.29,-.5+.51*z)
        for j in range(1,6):
            end=((.51+j*.053)*x,1.29-.031*j*j,-.5+(.51+j*.053)*z)
            p.tube('83d6db',last,end,.017,.022,5)
            last=end
    p.save('fountain')


def wagon():
    p=Place()
    p.block(BROWN,(0,.571,-.51),(2.39,.23,1.225))
    for s in S:
        x=s*.779
        p.tube(INK,(x,.465,-1.31),(x,.465,.33),.078)
        for z in [-1.246,.241]:
            for i in range(12):
                a=i*pi/6
                p.block(WOOD,(x+.441*cos(a),.465+.441*sin(a),z),(.081,.242,.091),roll=a)
                if i%2==0:
                    p.tube('af7244',(x,.465,z),(x+.425*cos(a),.465+.425*sin(a),z),.032)
            p.tube(BRONZE,(x,.465,z-.073),(x,.465,z+.083),.114)
        for j in range(3):
            p.block('925534',(0,.796+.153*j,-.51+.599*s),(2.22,.143,.089))
        for i in [-.951,0,.951]:
            p.block(BRONZE,(i,.953,-.51+.655*s),(.084,.55,.06))
    for i in range(11):
        a=(i-5)*pi/11
        p.block('b9a27b' if i%4 else TEAL,(0,1.205+.73*cos(a),-.51+.66*sin(a)),(2.26,.065,.22),.012,a)
    for x in [-1.144,1.144]:
        for n in range(11):
            a=(n-5)*pi/11
            p.block(BRONZE,(x,1.205+.73*cos(a),-.51+.66*sin(a)),(.052,.07,.219),.008,a)
    p.save('wagon')


def leaf(p,base,a,length,lift,width,c):
    """A keel divides each bent leaf into a light and dark plane."""
    dx,dz=cos(a),sin(a)
    x,y,z=base
    tip=(x+length*dx,y+lift,z+length*dz)
    ctr=(x+length*dx*.48,y+lift*.61+width*.64,z+length*dz*.48)
    left=(ctr[0]+dz*width,ctr[1]-width*.71,ctr[2]-dx*width)
    right=(ctr[0]-dz*width,ctr[1]-width*.71,ctr[2]+dx*width)
    for pts in [[base,left,ctr],[left,tip,ctr],[tip,right,ctr],[right,base,ctr]]:
        p.face(c,pts[::-1])
        p.face(c,pts)


def meadow():
    p=Place()
    rand=Random(5791)
    for j in range(6):
        x,z=rand.uniform(-.32,.32),rand.uniform(-.29,.29)
        for i in range(9):
            leaf(p,(x,.001,z),rand.uniform(0,2*pi),rand.uniform(.027,.15),rand.uniform(.065,.216),
                 .014 if i%2 else .027,rand.choice(['526738','849542','b5bc69','929953','48713b']))
        if j in (1,3):
            p.tube('54683a',(x,.0,z),(x+.03,.228,z),.011,.005,4)
            for k in range(5):
                leaf(p,(x+.03,.229,z),k*2*pi/5,.051,.014,.025,'ffedb7' if j==1 else 'ad99ce')
            p.disk('e3a73c',(x+.03,.228,z),.019,.023,.012,5)
    p.save('meadow')


def tree(tall):
    p=Place()
    rand=Random(912+int(tall))
    for i in range(7):
        a=i*2*pi/7
        p.tube('47342a',(0,.395,0),(.369*sin(a),.028,.369*cos(a)),.112,.026,7)
    p.tube('604536',(0,0,0),(-.058,.738,.059),.174,.123,10)
    p.tube('58432f',(-.058,.689,.059),(.058,1.216,-.041),.129,.112,10)
    p.tube('534439',(.058,1.147,-.041),(0,2.83 if tall else 2.11,0),.108,.024,8)
    palette=['183e37','224c3c','345e47','4e7753','799960'] if tall else ['354934','51663b','798347','899f56','a8b764']
    for i in range(27 if tall else 14):
        a=i*2.4
        t=i/(27 if tall else 14)
        r=(.38-.31*t) if tall else .66*(1-t*t)
        x,z=r*cos(a),r*sin(a)
        y=.92+t*2.05 if tall else 1.48+1.01*t
        knot=(.47*x+.035,y-.326,.47*z)
        p.tube('67503c',(-.047,y*.64,.04),knot,.067,.046,7)
        p.tube('694834',knot,(x,y,z),.046,.021,6)
        for j in range(3 if tall else 6):
            w=(.193-.11*t if tall else .245)*rand.uniform(.78,1.08)
            h=w*(2.01 if tall else .781)
            cx,cz=x+.86*w*cos(a+2.3*j),z+.86*w*sin(a+2.3*j)
            cy=y+rand.uniform(-.155,.164)
            shade=min(3,int(t*2)+j%2)
            def ring(at,k):
                return [(cx+k*w*cos(b),at,cz-k*w*sin(b)) for b in [l*pi/3 for l in range(6)]]
            p.loft(palette[shade],[ring(cy-h*.58,.58),ring(cy,.84),ring(cy+h,.061)])
            for k in range(12):
                b=rand.uniform(0,pi*2)
                o=rand.uniform(0,.79)
                start=(cx+w*o*cos(b),cy+h*(.74-o*.83),cz+w*o*sin(b))
                leaf(p,start,b,rand.uniform(.66,1.08)*w,rand.uniform(.45,1.24)*h if tall else rand.uniform(-.05,.17),
                     .058 if tall else .072,palette[min(4,shade+rand.randint(0,2))])
    p.save('cypress' if tall else 'olive')


if __name__=='__main__':
    for build in (board,stall,table,fountain,wagon,meadow): build()
    tree(False)
    tree(True)
