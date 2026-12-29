"""An alternative formal sword dress with a chrysanthemum comb and scalloped silk."""
from math import pi,sin,cos,tau,exp
from mesh import X, Y, Z, add, mul, cross, unit, mix, spline
from rig import torso,side,between
from regalia import stone,footwear
from anatomy import anatomy
from mane import card
from wardrobe import folds,seam,sleeve


def bloom(m,center,r,normal=Z,material='Petal',tiers=2):
    x=unit(cross(Y,normal))
    y=unit(cross(normal,x))
    def local(a,b,c):
        return add(center,add(mul(x,a*r),add(mul(y,b*r),mul(normal,c*r))))
    for layer in range(tiers):
        n=8-layer
        for i in range(n):
            a=tau*i/n+.39*layer
            reach=(1-.26*layer)*(.9+.115*sin(8*i+layer))
            def petal(u,v):
                t=1.-v
                along=(.071+.94*t)*reach
                w=(.05+.38*sin(pi*(.003+.988*t))**.54)*reach
                offset=(u*2-1)*w
                h=.12+.28*layer+.45*t-(.38-.04*layer)*t*t+.47*abs(offset)+.079*cos(7*a)*t
                return local(along*sin(a)+offset*cos(a),along*cos(a)-offset*sin(a),h)
            m.patch(material,11,12,petal,color=lambda u,v:mix((1.,1.,1.),(.76,.43,.45),v**1.7))
    m.oval('Gold',local(0,0,.55),(.2*r,)*3,10,7)
    for i in range(9 if not m.field else 5):
        a=tau*i/(9 if not m.field else 5)
        m.oval('Champagne',local(.16*cos(a),.16*sin(a),.71),(.054*r,)*3,6,4)
    m.oval('Pearl',local(0,0,.76),(.116*r,)*3,8,5)


def comb(m):
    # An arched fringe and a light off-centre part soften the hairline.
    m.part,m.bind='Hair','Head'
    for i in range(12):
        a=i/11
        x=(a-.48)*.13
        length=.022*(1-abs(2*a-1))+.005*cos(i*4)
        profile=[(-.024+x*.27,1.728,.056,.005),
                 (-.018+x*.64,1.702,.10-.23*abs(x),.012),
                 (-.006+x*.91,1.675,.119-.23*abs(x),.013),
                 (x,1.655,.126-.25*abs(x),.012),
                 (x+.006,1.64-.48*length,.126-.28*abs(x),.008),
                 (x+.016,1.632-length,.122-.32*abs(x),.0001)]
        card(m,profile,i,1.01+.104*cos(i*2),lambda v:unit((x*6,1.3*(1-v),1)),True,24)
    # Narrow gold band threaded through the flowers, recessed into the crown.
    m.part='Hairpin'
    for s in (-1,1):
        m.tube('Gold',[(s*.109*sin(t*pi/2),1.744-.128*(1-cos(t*pi/2)),.01+.05*t)
                       for t in [j/14 for j in range(15)]],.0022,6,28,Z)
    p=(-.099,1.649,.082)
    for i,(x,y,z) in enumerate([(-.07,.072,-.046),(-.121,.032,-.056),(-.097,-.026,-.056),(-.047,-.062,-.025)]):
        def loop(u,v):
            w=sin(pi*v)*.022+.003
            return add(p,(x*sin(v*2.52)+(u-.5)*w,y*v+.7*(u-.5)*w,z*v+.026*sin(v*tau)))
        m.patch('Satin',5,16,loop)
        seam(m,'Champagne',lambda v:loop(1,v),.0013,16,X)
    normal=unit((-.63,.18,.89))
    for a in (0.,.28,.56):
        m.tube('Gold',[p,(-.157-a*.044,1.694+.083*a,.038)],.0014,6,3)
        m.oval('Pearl',(-.157-a*.044,1.694+.083*a,.038),(.0043,)*3,8,6)
    bloom(m,p,.047,normal)
    bloom(m,(-.068,1.69,.085),.025,normal,'Rose')
    bloom(m,(-.122,1.611,.067),.025,normal)
    for i in range(3):
        x=-.111-.014*i
        end=1.483-.02*sin(2*i)
        m.tube('Champagne',[p,(x,1.6,.088),(x-.003,end,.098)],.0009,5,11)
        for j in range(4):
            m.oval('Pearl',(x-.003*j/4,1.588-.021*j,.09+.002*j),(.0028,)*3,6,5)
        stone(m,(x-.003,end,.098),.004,.011,.003)
    for s in (-1,1):
        m.tube('Gold',[(s*.084,1.56,.027),(s*.096,1.537,.043),(s*.097,1.514,.046)],.0011,6,6)
        stone(m,(s*.097,1.514,.046),.0045,.009,.003)


def overskirt(m):
    m.part = 'Petticoat'
    m.bind=between('Spine','Hem',1.091,.932)
    def panel(u,t,layer=0):
        a=tau*u
        scallop=.016*cos(15*a+layer*.3)
        # Shorter in front and to her left, with a little twist from the back foot.
        front=(.5+.5*cos(a-.28))**3
        height=.952-.28*front-.078*layer
        v=height*t
        r=.129+.236*v+.064*v*v+(layer*.026+scallop+.011*sin(31*a+v))*t**5+.6*folds(a,v)
        return (sin(a)*r+.027*v*v,1.086-v+scallop*t**6,.91*cos(a)*r-.072*v*v)
    m.patch('dress',174,25,panel,close=True,uv=lambda u,t:(2*u,t))
    for layer in (1,2):
        def tier(u,v):
            return panel(u,.88+.12*v,layer)
        m.patch('Petal' if layer==1 else 'dress',160,10,tier,close=True,
                uv=lambda u,t:(2*u,.64+.36*t),color=lambda u,t:mix((.53,.47,.56),(1.,1.,1.),t))
        seam(m,'Champagne',lambda u:tier(u,1.),.003,154)
    m.part = 'EveningSilk'
    m.bind=between('Spine','Train',1.09,.93)
    def silk(u,t):
        turn=1.04+.19*sin(4*t)
        a=turn+u*(tau-2*turn)+.205*cos(t*pi)
        length=.969-.064*cos(a)-.021*(u-.5)
        v=t*length
        r=.164+.318*v+.077*v**3+folds(a,t)*1.065
        return (r*sin(a)+.037*v*v,1.099-v-.012*sin(9*a+3*t)*t**3,
                r*cos(a)-.118*v*v)
    m.patch('coat',145,38,silk,color=lambda u,t:mix((.7,.55,.71),(1.,1.,1.),t))
    for edge in (0.,1.):
        seam(m,'Champagne',lambda t:silk(edge,t),.004,38,X)
    seam(m,'Gold',lambda u:silk(u,1.),.004,145)
    # Broad hanging bow of the sash at the back.
    for s in (-1,1):
        def sash(u,t):
            return (s*(.051+.177*t+.066*sin(pi*t*1.5))+(u-.5)*.15,1.068-t*.78+.069*u*t**3,
                    -.196-.536*t-.022*sin(6*t+u*3))
        m.patch('sleeve',12,21,sash)
        for q in (0.,1.):
            seam(m,'Champagne',lambda t:sash(q,t),.003,22,X)


def corsage(m):
    m.part='Corsage'
    m.bind=torso
    def bust(u,t):
        a=tau*u
        y,w,d=spline([(1.33,.163,.125),(1.276,.168,.141),(1.195,.134,.119),(1.105,.126,.101),(1.03,.154,.138)],t)
        d+=.017*exp(-((t-.26)/.19)**2)*cos(a)**2
        return ((w+.003*sin(a*25+3*t))*sin(a),y-.019*cos(5*a)*(1.-t)**4,
                (d+.004*sin(4*a+18*t))*cos(a)+.006)
    m.patch('dress',100,26,bust,close=True,uv=lambda u,v:(2*u,v))
    for i in range(2):
        seam(m,'Satin' if not i else 'Champagne',lambda u:add(bust(u,0.),(0,.006*i,0)),.008 if not i else .003,100)
    def panel(u,t):
        a=.064+.046*(1.-t)
        x,y,z=bust((2*u-1)*a,t)
        return x,y,z+.008
    m.patch('sleeve',38,24,panel,uv=lambda u,t:(.756+.246*u,t))
    for e in (0,1):
        seam(m,'Gold',lambda t:panel(e,t),.0031,26,X)
    for i in range(6):
        p=add(panel(.5,.31+.087*i),(0,0,.005))
        m.oval('Pearl',p,(.004,)*3,9,6)
    def belt(u,t):
        a=tau*u
        return ((.148+.024*t)*sin(a),1.133-.073*t-.029*cos(a)**7,(.136+.026*t)*cos(a))
    m.patch('sash',70,8,belt,close=True)
    for t in (0.,1.):
        seam(m,'Gold',lambda u:belt(u,t),.0036,70)
    bloom(m,(-.098,1.071,.154),.052)
    bloom(m,(-.139,1.046,.127),.032,material='Rose')
    for i in range(3):
        def chain(v):
            return (.238*v-.097,1.077-(.076+.031*i)*sin(pi*v),.131+.067*sin(pi*v))
        seam(m,'Champagne',chain,.0018,25)
        if not m.field:
            for j in range(14):
                m.oval('Pearl',chain(j/14),(.0032,)*3,6,5)
    m.bind='Chest'
    def collar(u,t):
        a=tau*u
        return (.057*sin(a),1.453-.021*t-.007*cos(3*a),.059*cos(a)-.004)
    m.patch('Satin',54,4,collar,close=True)
    for t in (0.,1.):
        seam(m,'Champagne',lambda u:collar(u,t),.0015,54)
    for s in (-1,1):
        for n in range(2):
            p=[(s*.048,1.438,.033),(s*.053,1.402-.01*n,.065),(s*.032,1.367-.01*n,.096),
               (0,1.332,.148)]
            m.tube('Gold',p,.0016,6,16)
            for j in range(9):
                m.oval('Pearl',spline(p,j/9),(.003,)*3,7,4)
    stone(m,(0,1.33,.154),.015,.025,.009)
    m.oval('Pearl',(0,1.297,.171),(.004,.009,.004),10,6)


def ceremony(m):
    anatomy(m, hand=True)
    anatomy(m, hand=True, gripping=True)
    overskirt(m)
    corsage(m)
    for s in (-1,1):
        footwear(m,s)
        sleeve(m,s)
        m.bind='Knee'+side(s)
        x,z=s*.056,-s*.076
        m.tube('Satin',[(x,.625,z,.061),(x,.402,z,.052),(x,.271,z,.045),
                        (x,.151,z,.034),(x,.084,z,.037)],sides=22)
        for h in (.109,.144,.345):
            r=.04 if h<.2 else .054
            m.tube('Gold',[(x,h,z,r),(x,h+.007,z,r)],sides=18,steps=1)
        m.part='Sleeves'
        m.bind=between('Arm'+side(s),'Elbow'+side(s),1.20,1.09)
        def glove(u,t):
            a=tau*u
            radius=.058-.019*t+.009*sin(t*pi)
            return (s*(.195+.079*t)+sin(a)*radius,1.301-.254*t,.018+t*t*(.082-.03*s)+cos(a)*radius)
        m.patch('sleeve',34,15,glove,close=True)
        for j in (0,1):
            def ruche(u,t):
                a=tau*u
                r=.064+.033*sin(t*pi*.95)+.009*sin(a*13+3*t)+.026*j*t
                return (s*(.176+.046*t)+sin(a)*r,1.359-.112*t-.026*j-.021*s*sin(a)+.008*sin(8*a),.009+.027*t+cos(a)*(r+.012))
            m.patch('Petal',68,10,ruche,close=True,color=lambda u,v:mix((.56,.53,.66),(1.,1.,1.),v))
            seam(m,'Gold',lambda u:ruche(u,1.),.0022,68)
        bloom(m,(s*.197,1.301,.145),.039,material='Rose')
