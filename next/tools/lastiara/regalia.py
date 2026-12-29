"""Goldsmithing, footwear, and the single-handed straight sword."""
from math import cos, sin, pi, tau
from mesh import X,Y,Z,add,mul,mix,rgb
from rig import side
from grip import GRIP, D, U, N


def stone(m,center,w,h,d,basis=(X,Y,Z)):
    x,y,z = basis
    def local(a,b,c):
        return add(center,add(mul(x,w*a),add(mul(y,h*b),mul(z,d*c))))
    def facet(a,t,c):
        return local(sin(a)*t,cos(a)*t,c)
    # A flat table surrounded by two rings of triangular facets and a raised bezel.
    for i in range(8):
        a,b=i*tau/8,(i+1)*tau/8
        for k,l,r,t in [(1.,.74,0,.84),(.74,.43,.84,1.16)]:
            m.patch('Ruby',1,1,lambda u,v:mix(facet(a,k,r),facet(b,k,r),u) if not v
                    else mix(facet(a,l,t),facet(b,l,t),u),reverse=True,
                    color=lambda u,v:mul((1.,1.,1.),.71+.23*sin(i*4.3)+.19*v))
        m.tube('Gold',[facet(a,1.06,-.07),facet(b,1.06,-.07)],w*.164,6,1)
        m.tube('Champagne',[facet(a,1.01,.17),facet(b,1.01,.17)],w*.068,5,1)
        if not i%2:
            m.oval('Gold',facet(a,1.,.15),(.143*w,.137*w,.123*w),7,5)
    m.oval('Ruby',local(0,0,1.15),(.45*w,.45*h,.055*d),8,4,basis)
    m.oval('Ivory',local(-.24,.3,1.2),(.061*w,.08*h,.035*d),6,4,basis)


def crown(m):
    m.part, m.bind = 'Diadem','Head'
    def circ(a,h,r=0):
        return (sin(a)*(.113+r),1.669+h-.021*(1-cos(a))-.01*cos(4*a),
                cos(a)*(.135+r)+.004)
    def wire(line,r=.0018,metal='Gold'):
        m.tube(metal,line,r,6,steps=(len(line)-1)*3,axis=Z)
    m.patch('Gold',96,3,lambda u,v:circ(tau*u,.012-.012*v,.0005*sin(pi*v)),close=True)
    for h in (.012,0):
        m.tube('Champagne',[circ(tau*i/88,h,.001) for i in range(89)],.0013,5,88,Y)
    for s in (-1,1):
        # Leaf-shaped openwork tapering to the sides of the diadem.
        for i in range(7):
            a=.26+i*.397
            ht=.018+.036/(1.+1.7*i)
            def p(t,y,r=.001):
                return circ(s*(a+.195*t),.009+y*ht,r)
            for k in (-1,1):
                wire([p(k,.0),p(k*.83,.38),p(k*.29,.72),p(0,1.)])
                wire([p(k*.7,.03),p(k*.51,.34),p(k*.16,.59),p(0,.86)],
                     .001,'Champagne')
                wire([p(0,.13),p(k*.48,.3),p(k*.57,.14),p(k*.42,.11)],
                     .0011,'Champagne')
            m.oval('Champagne',p(0,1.03),(.0029,.004,.0029),8,5)
            m.oval('Ruby',p(0,.29),(.003,.006,.003),8,5)
        for r,k in ((.0025,1.),(.00135,.83)):
            wire([circ(s*x*k,y*k,.003) for x,y in
                  [(0,-.015),(.16,.013),(.152,.036),(.038,.064),(0,.088)]],
                 r,'Gold' if k==1. else 'Champagne')
        wire([circ(s*a,h,r) for a,h,r in
              [(0,.067,.003),(.086,.054,.004),(.22,.034,.005),(.2,.02,.007),
               (.14,.023,.008),(.16,.032,.009)]],.0016,'Champagne')
        for i in range(23):
            m.oval('Champagne',circ(s*i*.081,.005,.002),(.0018,)*3,6,4)
        ear=(s*.086,1.56,.026)
        m.oval('Gold',ear,(.0045,.0045,.0045))
        wire([ear,(s*.096,1.54,.05),(s*.097,1.53,.058)],.001)
        stone(m,(s*.097,1.519,.059),.0046,.011,.0038)
        m.oval('Champagne',(s*.097,1.502,.059),(.0023,.003,.0023))
    stone(m,circ(0,.023,.006),.011,.023,.007)
    m.oval('Champagne',circ(0,-.019,.003),(.0034,.0045,.0034))
    m.oval('Ruby',circ(0,-.028,.004),(.0032,.005,.0032))


def footwear(m,s):
    b = side(s)
    m.part = 'Shoes'
    m.bind = 'Knee'+b
    x,z = s*.056,-s*.076
    if not m.festival:
        m.tube('Skin',[(x,.33,z,.054),(x,.21,z,.038),(x,.119,z,.029),(x,.07,z,.032)],sides=14)
    m.bind = 'Foot'+b
    m.tube('Onyx',[(x,.084,z-.017,.022),(x,.042,z-.022,.014),(x,.002,z-.028,.013)],sides=10)
    for mat, offset, k in [('Onyx',0,1.),('Gold',-.012,.48)]:
        m.tube(mat,[(x,.086+offset,z-.04,.004,.022*k),(x,.087+offset,z,.037,.042*k),
                    (x+s*.007,.054+offset,z+.08,.041,.026*k),
                    (x+s*.022,.033+offset,z+.141,.042,.03*k),
                    (x+s*.031,.028+offset,z+.185,.021,.019*k),
                    (x+s*.037,.033+offset,z+.2,.002,.004*k)],sides=14,steps=12)
    m.tube('Onyx',[(x,.075,z,.033),(x+s*.01,.047,z+.084,.039),
                   (x+s*.025,.027,z+.13,.021)],sides=12)
    stone(m,(x+s*.021,.068,z+.141),.013,.015,.005,(X,(0,0,-1),Y))


# U points left. The front side of the guard faces +Z.


def sword(m):
    m.part, m.bind = 'Longsword','Sword'
    def at(t,x=0,z=0):
        return add(GRIP,add(mul(D,t),add(mul(U,x),mul(N,z))))
    m.tube('Onyx',[at(-.094),at(.107)],.016,12,2)
    for i in range(9):
        a = -.083+i*.019
        m.tube('Gold',[at(a),at(a+.003)],.0167,10,1)
    for a in (-.092,-.078,.070,.084,.114,.132):
        m.tube('Champagne',[at(a),at(a+.009)],.021,12,1)
    m.oval('Gold',at(-.101),(.018,.025,.018),10,6,(U,D,N))
    m.oval('Ruby',at(-.113),(.012,.014,.012),10,6,(U,D,N))
    for s in (-1,1):
        m.tube('Gold',[(*at(t,s*x),r,r*.77) for t,x,r in
                       [(.096,0,.026),(.102,.038,.018),(.094,.079,.011),
                        (.077,.124,.014),(.078,.136,.017),(.094,.151,.001)]],sides=10,steps=12,axis=D)
        for d in (-1,1):
            m.tube('Champagne',[at(t,x*s,r*d) for t,x,r in
                               [(.102,.02,.014),(.109,.047,.011),(.098,.078,.008),(.077,.121,.01)]],.003,6,6,D)
    for d in (-1,1):
        stone(m,at(.104,0,.021*d),.032,.045,.009,(mul(U,d),D,mul(N,d)))
    def section(t,w,h):
        return [at(t,k*w,a*h) for k,a in [(-1,0),(-.73,1),(-.23,1.08),(0,.6),
                                            (.23,1.08),(.73,1),(1,0)]]
    for d in (-1,1):
        rings = [section(t,w,d*h) for t,w,h in [(.123,.032,.008),(.187,.032,.008),
                 (.209,.027,.007),(.833,.022,.004),(.94,.0001,.0001)]]
        for i in range(6):
            def facet(u,v):
                row = rings[round(v*4)]
                return mix(row[i],row[i+1],u)
            m.patch('Edge' if i in (0,5) else 'Steel',1,4,facet,reverse=d>0,
                    color=lambda u,v: rgb('8ba0be') if i in (2,3) else rgb('ffffff'))
        for s in (-1,1):
            m.tube('Gold',[at(.13,s*.026,d*.007),at(.172,s*.018,d*.01),
                           at(.209,s*.011,d*.009),at(.256,0,d*.006)],.0024,5,7)
        m.oval('Gold',at(.182,0,d*.009),(.006,.02,.002),6,4,(U,D,N))
