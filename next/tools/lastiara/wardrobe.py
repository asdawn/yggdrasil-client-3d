"""Cut the inner pleated gown, split outer coat and open bell sleeves in UV space."""
from math import sin,cos,tau,pi,exp
from mesh import X, Y, Z, mul, add, spline, mix
from rig import torso,side,wrist,between
from regalia import stone,footwear
from anatomy import anatomy


def seam(m,mat,f,r,n,axis=Y):
    m.tube(mat,[f(i/n) for i in range(n+1)],r,6,n,axis)


def folds(a,v):
    # Weight-bearing folds break over the front knee, and bunch above the low hem.
    ripple=a*19+sin(8*a+1.5*v)+3*v*v+.6*sin(a*3.+v*6)
    pleat=.57*sin(ripple)+.28*sin(2*ripple-.67)+.16*cos(a*56+v*5)
    crease=.005*cos(11*a+v*4)*sin(v*pi)
    return (.006+.024*v)*pleat + crease


def skirt(u,v):
    a=tau*u
    f=folds(a,v)
    rx=.122+.187*v+.021*sin(v*pi*1.9)+.033*v**5+f*.8
    rz=.095+.132*v+.011*sin(pi*v*1.8)+.053*v**4+f*.8
    knee=exp(-((v-.59)/.23)**2)*(max(0,cos(a+.29))**24)
    return (sin(a)*rx+.027*v*v-.017*v,
            1.088-.948*v+v**4*(.046*cos(a+.52)+.013*sin(12*a+v)),
            cos(a)*rz+.021*sin(pi*v)-.06*v*v+.068*knee)


def train(u,v):
    start=.682+.173*cos(v*pi)
    a=start+u*(tau-2*start)+.067*sin(4*v)
    fold=folds(a+.73,v)*1.55
    sweep=.035*sin(v*4.4)-.009
    w=.149+.28*v+.084*v**4+.032*sin(v*pi*2)+fold*.85
    d=.143+.263*v+.153*v**3+fold*.8
    return (sin(a)*w+.038*v**3+sweep*v,
            1.101-1.008*v+(.067*cos(a+.15)+.014*sin(a*9))*v**3,
            cos(a)*d+.018*sin(pi*v)-.059*v*v)


def gown(m):
    m.part = 'Gown'
    m.bind = between('Spine','Hem',1.09,.91)
    m.patch('dress',196,38,skirt,close=True,uv=lambda u,v:(2*u,v),
            color=lambda u,v:mul((1.,.985,1.),(.6+.25*sin(v*pi))*(.93+.08*sin(tau*22*u+.6*v))))
    seam(m,'Champagne',lambda u:skirt(u,1.),.0024,196)
    m.bind = torso
    body = [(1.329,.152,.105,.012),(1.302,.161,.117,.013),(1.257,.16,.126,.014),
            (1.197,.134,.109,.006),(1.13,.118,.095,.004),(1.044,.133,.107,0)]
    def bodice(u,v):
        a=tau*u
        y,w,d,z=spline(body,v)
        pull=.004*sin(19*v+abs(sin(a))*11.)*(1-v)*max(0,cos(a))
        folds=.0019*sin(26*a+v*2)+.002*sin(41*a-v)+pull
        form=.019*max(0,cos(a))**2*exp(-((v-.362)/.26)**2)*(1.-.6*exp(-(sin(a)/.13)**2))
        return (sin(a)*(w+folds),y+(.019*cos(4*a-.02)*-1+.013*cos(a))*(1-v)**3,
                z+cos(a)*(d+folds)+form)
    m.patch('dress',105,25,bodice,close=True,uv=lambda u,v:(u,.001+v*.69))
    seam(m,'Velvet',lambda u:bodice(u,0),.009,98)
    seam(m,'Gold',lambda u:add(bodice(u,0),(0,.005,0)),.002,98)
    for s in (-1,1):
        for idx in (0,1):
            def piping(t):
                p=bodice(s*(.066+.007*idx-.018*t),t*.95)
                return add(p,(0,0,.002))
            seam(m,'Gold' if idx==1 else 'Champagne',piping,.0016,22,X)
    m.part = 'Mantle'
    m.bind=between('Spine','Train',1.094,.97)
    m.patch('coat',178,40,train,color=lambda u,v:mul((1.,1.,1.),.58+.26*v+.1*sin(u*65+v)))
    for u in (0,1):
        seam(m,'Gold',lambda v:train(u,v),.0038,44,X)
        seam(m,'Champagne',lambda v:train(.99 if u else .01,v),.0017,43,X)
    seam(m,'Gold',lambda u:train(u,1),.003,175)
    m.bind=torso
    def sides(u,v):
        a=.628+(tau-1.256)*u
        y,w,d,z=spline(body,.04+.93*v)
        return (sin(a)*(w+.017),y+.04*cos(a)*(1-v)-.017*v,z+cos(a)*(d+.021))
    m.patch('coat',75,18,sides,color=lambda u,v:(.64,.64,.64))
    for u in (0,1):
        seam(m,'Gold',lambda v:sides(u,v),.003,19)
    def belt(u,v):
        a=tau*u
        return ((.149+.024*v*v)*sin(a),1.13-.069*v-.035*max(0,cos(a))**6,
                (.134+.016*v)*cos(a)+.004)
    m.patch('sash',74,6,belt,close=True,uv=lambda u,v:(u*1.5,v))
    for h in (0,1):
        seam(m,'Gold',lambda u:belt(u,h),.0038,66)
    stone(m,(0,1.06,.154),.022,.032,.009)
    for s in (-1,1):
        for row in range(2):
            def link(v):
                a=v*1.35
                return (s*sin(a)*.182,1.05+.043*v-(.045+.028*row)*sin(pi*v),.161*cos(a)+.029*sin(pi*v))
            seam(m,'Gold',link,.0017,24)
            if not m.field:
                for i in range(19):
                    m.oval('Champagne',link(i/19),(.0026,)*3,5,4)
        m.tube('Champagne',[(s*.002,1.027,.163),(s*.003,.992,.162),(s*.002,.952,.165)],.0022,6,5)
    stone(m,(0,.938,.166),.008,.02,.006)
    # Small standing collar and embroidered shoulder yoke, over the bodice.
    m.bind=between('Neck','Chest',1.465,1.407)
    def yoke(u,v):
        a=tau*u
        y,w,d,z=spline([(1.459,.059,.058,.001),(1.439,.064,.068,.0),
                        (1.423,.143,.087,.005),(1.398,.190,.109,.012),
                        (1.339,.17,.125,.008),(1.315,.152,.111,.009)],v)
        gather=.0024*sin(37*a)*sin(v*pi)
        return (sin(a)*(w+gather),y-.009*cos(2*a)*v,z+cos(a)*(d+gather))
    m.patch('Velvet',120,24,yoke,close=True)
    for v in (.0,.16,.22,.78):
        seam(m,'Champagne' if v in (.0,.22) else 'Gold',lambda u:yoke(u,v),.0016,120)
    for s in (-1,1):
        for i in range(2):
            seam(m,'Gold',lambda t:yoke(s*(.012+i*.022+.268*t),.78-.42*t),.0014,48)
        for i in range(11):
            t=.035+i/11.
            m.oval('Champagne',yoke(s*(.021+.268*t),.78-.42*t),(.0021,)*3,7,4)
    stone(m,(0.,1.413,.085),.006,.012,.004)
    m.part='Ribbon'
    m.bind='Chest'
    for s in (-1,1):
        m.tube('Onyx',[(0,1.353,.148),(s*.029,1.388,.079),(s*.051,1.416,.046),
                       (s*.064,1.43,.016),(s*.051,1.422,-.036),(s*.042,1.434,-.057),
                       (0,1.425,-.064)],.0028,7,20)
        m.tube('Onyx',[(0,1.355,.144),(s*.021,1.372,.143),(s*.038,1.363,.138),
                      (s*.032,1.348,.145),(0,1.35,.15)],.006,7,12,Z)
        m.tube('Onyx',[(0,1.35,.147),(s*.028,1.306,.17),(s*.02,1.293,.177),
                      (s*.011,1.309,.168),(0,1.35,.147)],.005,7,12,Z)
    stone(m,(0,1.351,.155),.012,.014,.006)
    for s in (-1,1):
        for i in range(8):
            t=i/8.
            m.oval('Champagne',(s*(.027+.03*t),1.386+.034*t,.083-.039*t),(.0019,)*3,7,4)
    m.bind='Ties'
    for s in (-1,1):
        m.tube('Ribbon',[(s*.004,1.346,.153,.006,.004),(s*.005,1.26,.169,.009,.004),
                        (s*.011,1.196,.148,.008,.003),(s*.014,1.171+s*.009,.155,.009,.003)],sides=8)
        m.tube('Gold',[(s*.014,1.175+s*.009,.155),(s*.014,1.171+s*.009,.155)],.0085,7,1)


def sleeve(m,s):
    b = side(s)
    m.part='Body'
    m.bind=between('Arm'+b,'Elbow'+b,1.19,1.08)
    x,y,z=wrist(s)
    if not m.festival:
        m.tube('Velvet',[(s*.147,1.343,0,.017),(s*.181,1.304,.005,.038),
                       (s*.238,1.134,.03,.032),(s*.277,1.074,.055,.034),
                       (x,y+.035,z-.024,.019),(x,y,z,.017)],sides=18,steps=15)
    # Fitted leather bracers bridge the cuffs to the hand pivots.
    m.bind='Elbow'+b
    top=(s*.271,1.063,z-.071)
    base=(x+.003*s,y-.01,z+.007)
    def cuff(u,v):
        a=u*tau
        q=mix(top,base,v)
        w=.049-.022*v+.003*v**6
        return add(q,(sin(a)*w,cos(a)*w*.45,cos(a)*w*.98))
    m.patch('Onyx',28,9,cuff,close=True)
    for v in (0.,.16,.78,.95,1.):
        seam(m,'Gold',lambda u:cuff(u,v),.0023,24)
    if m.festival:
        return
    m.oval('Onyx',base,(.028,.012,.026) if getattr(m,'mature',False) else (.029,.027,.028),22,12)
    m.bind=between('Arm'+b,'Elbow'+b,1.19,1.08)
    m.part='Mantle'
    def flare(u,v):
        a=tau*u
        h=.845+.154*cos(a)-.014*sin(a)*s
        if s < 0 and getattr(m,"carry",False):
            h += .062*max(0,cos(a+.55))**5
        gather=.005*sin(27*v+3*sin(a)+.8*cos(9*a))*max(0,1-v)
        pleat=.011*sin(7*a+v*3)+.005*cos(11*a-v*2)+gather
        cx=s*(.187+.137*v)
        cz=.005+(z-.111)*v
        rx=.068+.036*v+.01*v**3+pleat
        rz=.077+.078*v+.038*v**3+pleat
        return (cx+sin(a)*rx,1.327+v*(h-1.327)-.011*sin(a)*s*(1-v),cz+cos(a)*rz)
    m.patch('sleeve',72,26,flare,close=True,
            color=lambda u,v: mul((1.,1.,1.),.6+.26*v+.13*cos(7*tau*u+v*3)))
    seam(m,'Gold',lambda u:flare(u,1.),.0036,72)
    # A folded-back, dark inner facing inside the bell.
    def lining(u,v):
        x1,y1,z1=flare(u,1.-v*.52)
        return (x1-.006*sin(tau*u),y1+.003,z1-.006*cos(tau*u))
    m.patch('Velvet',72,15,lining,reverse=True,close=True)
    m.bind='Arm'+b
    def collar(u,v):
        a=tau*u
        f=.083+.014*sin(pi*v)+.002*sin(a*14+v*4)
        return (s*(.18+.033*v)+sin(a)*f,1.365-.09*v-.043*s*sin(a)+.016*cos(a)+.004*sin(a*4+v*3),
                .012+cos(a)*(f+.011))
    m.patch('sleeve',60,12,collar,close=True,uv=lambda u,v:(u,.72+v*.28))
    for h in (0.,1.):
        seam(m,'Gold',lambda u:collar(u,h),.0035,32)
    stone(m,(s*.231,1.284,.123),.018,.027,.005)
    m.tube('Gold',[(s*.231,1.277,.119),(s*.237,1.249,.123),(s*.244,1.226,.128)],.0018,5,6)
    m.oval('Gold',(s*.244,1.226,.128),(.004,.008,.004),6,5)


def dress(m):
    anatomy(m, hand=True)
    anatomy(m, hand=True, gripping=True)
    gown(m)
    for s in (-1,1):
        footwear(m,s)
        sleeve(m,s)
