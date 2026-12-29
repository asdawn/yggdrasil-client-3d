"""Sewn trims anchored to the garment surfaces, with hard fittings as separate volumes."""
from geometry import *

def flower(m,p,size,c,heart=gold,n=5,axis=Z):
    with m.at(p,frame(Y,axis)*size):
        for i in range(n):
            with m.at([0,0,0],rot(Z,i*360/n)):
                m.ell([0,.66,.13],[.414,.69,.223],c,'silk',9,7,rot(X,12))
                m.bar([0,.19,.33],[0,.78,.38],.055,heart,'edge',5)
        m.ell([0,0,.33],[.41,.41,.28],heart,'edge',10,7)

def ribbon(m,line,halfwidth,c,trim,across=Y):
    q=curve(line,28)
    tangent=unit(np.gradient(q,axis=0))
    thick=unit(np.cross(tangent,across))
    if thick[:,2].mean()<0:thick=-thick
    width=unit(np.cross(thick,tangent))
    a=np.linspace(-1,1,11)[None,:]
    f=PchipInterpolator(np.linspace(0,1,len(halfwidth)),halfwidth)(np.linspace(0,1,len(q)))[:,None]
    p=q[:,None]+width[:,None]*(f*a)[...,None]+thick[:,None]*(f*(.18-.17*a*a))[...,None]
    m.grid(p,c,'silk')
    for path in (p[:,0],p[:,-1]):m.pipe(path,.13,trim,'edge',6,side=Z)
    return p

def lace(m,path,r,base,edge,repeat=23,drop=-Y):
    q=curve(path,repeat*6+1)
    u=np.linspace(0,tau*repeat,len(q))[None,:]
    v=np.linspace(0,1,6)[:,None]
    normal=unit(np.cross(np.gradient(q,axis=0),drop))
    facing=unit(q*V(1,0,1))
    normal*=np.where(np.sum(normal*facing,axis=1)<0,-1,1)[:,None]
    flounce=q[None]+r*(v*(1+.19*sin(u)))[...,None]*drop+r*(v*(.41+.39*cos(u)))[...,None]*normal[None]
    m.grid(flounce,base,'silk')
    m.pipe(flounce[-1],r*.086,edge,'edge',6,side=Y)
    m.pipe(q,r*.16,edge,'edge',7,side=Y)
    return flounce

def heartline(m,base,edging,r):
    a=np.linspace(-pi,pi,97)
    path=m.body(m.neckline(a),a,.15)
    return lace(m,path,r,base,edging,43,Y)

def choker(m,c,trim,width,neck):
    m.partname('Choker')
    radii=V(5.42,0,5.84)*neck
    m.loft([[141.43-width,radii[0]+.57,radii[2]+.83,-.88],
            [141.43+width,radii[0],radii[2],-.57]],c,'silk',36)
    for s in signs:
        m.ring([0,141.43+s*width,-.62],(radii[0]+.24-s*.23,radii[2]+.46-s*.41),.16,trim)
    return V(0,141.43,radii[2]-.17)

def filigree(m,p,w):
    with m.at(p,np.eye(3)*w):
        for s in signs:
            for k in range(3):
                t=np.linspace(.1,pi*1.44,23)
                r=np.linspace(1,.165,len(t))*(1.09-.11*k)
                q=xyz(s*(k*1.69+.85+cos(t+pi)*r),k*.6+sin(t+pi)*r+.11*t,.03)
                m.pipe(q,.105,gold,'edge',6,side=Z)

def teardrop(m,p,w,c):
    with m.at(p,np.eye(3)*w):
        a=np.linspace(0,tau,30)
        path=xyz(.81*sin(a)*(1+.31*cos(a)),1.42*cos(a),0)
        m.pipe(path,.12,gold,'metal',7,side=Z)
        m.gem([0,.12,.03],.61,1.21,c)

def stitch(p,u,y):
    """Sample a seam directly on the two neighbouring fabric columns."""
    x=np.clip(u,0,1)*(p.shape[1]-1)
    j=min(int(x),p.shape[1]-2)
    q=lerp(p[:,j],p[:,j+1],x-j)
    return np.array([np.interp(y,q[:,1],axis) for axis in q.T])

def eris_costume(m,outer,blue):
    m.partname('Dress_lace')
    heartline(m,'fff6ee','e8d9cb',2.57)
    a=np.linspace(-pi,pi,147)
    line=m.body(m.neckline(a)-.23,a,.47)
    m.pipe(line,.47,'8f75ce','silk',8,side=Y)
    m.pipe(line-Y*.45,.19,gold,'edge',6,side=Y)
    for s in signs:
        q=m.body(np.linspace(106,124,26),s*np.linspace(.53,.68,26),.25)
        m.pipe(q,.15,'ac8cbf','silk',6,side=Z)
    m.partname('Ruby_pendant')
    a=np.linspace(-pi,pi,127)
    path=m.body(139.56-6.95*np.maximum(cos(a),0)**4,a,.46)
    m.pipe(path,.183,gold,'metal',7,side=Y)
    peak=path[len(path)//2]
    m.ring(peak-Y*.35,.58,.165,light,Z,18)
    teardrop(m,peak-2.88*Y+1.09*Z,1.52,ruby)
    m.gem(m.body(124.32,0,1.13),1.77,2.51,gold,'metal')
    m.gem(m.body(124.32,0,1.72),1.09,1.82,'5454be')
    m.partname('Gold_chain')
    for j in range(3):
        a=np.linspace(-1.57,1.57,71)
        v=104.91-(5.11+2.63*j)*cos(a)
        q=np.array([stitch(outer,.5+b/tau,y) for b,y in zip(a,v)])+xyz(.55*sin(a),0,.8*cos(a))
        m.pipe(q,.207,gold,'edge',7)
        for p in q[::5]:m.ell(p,[.356]*3,light,'metal',8,6)
    teardrop(m,q[35]+V(0,-1.58,.77),.93,ruby)
    # Repeated hem stones rest on the outer layer.
    for i,p in enumerate(outer[1,2::7]):
        a=unit(p*V(1,0,1))
        with m.at(p+a*.24,frame(Y,a)):
            m.gem([0,0,0],.63,1.07,light,'edge')

def eris_sleeve(m,s):
    sh,el,wr=m.arm[s]
    t=unit(el-sh)
    origin=lerp(sh,el,.281)
    m.partname('Puffed_sleeve_'+str(s+1))
    a=np.linspace(0,tau,65)
    u=unit(np.cross(t,Z))
    v=unit(np.cross(u,t))
    q=origin+(4.86*cos(a))[:,None]*u+(4.86*sin(a))[:,None]*v
    lace(m,q,1.94,ivory,pearl,17,-t)
    m.ring(origin+t*.46,5.16,.23,gold,t,34)
    d=unit(wr-el)
    q=wr+(3.56*cos(a))[:,None]*u+(3.56*sin(a))[:,None]*unit(np.cross(u,d))
    lace(m,q,1.86,pearl,ivory,14,d)

def shoulder_strap(m,s,y0,a0,y1,a1,half,c,trim):
    """Fitted straps go from the front, over the trapezius and down the back."""
    edge=np.linspace(-1,1,11)[None,:]
    def surface(lo,hi,angle,end):
        h=np.linspace(lo,hi,30)[:,None]
        theta=np.linspace(angle,end,30)[:,None]
        return m.body(h,s*(theta+edge*half*np.sign(cos(theta))/13.4),.68+.14*(1-edge**2))
    front=surface(y0,136.35,a0,.677)
    back=surface(136.35,y1,pi-.677,a1)
    u=np.linspace(0,pi,14)[1:-1,None]
    x=8.5+edge*half
    bridge=xyz(x*s,136.35+(3.12-.37*edge)*sin(u),-1.18+4.25*cos(u))
    path=np.vstack((front,bridge,back))
    m.grid(path,c,'silk',flip=s<0)
    for q in (path[:,0],path[:,-1]):m.pipe(q,.155,trim,'edge',6,side=X)
    return path

def fluted_cuff(m,s,base,edge,r=1.65):
    _,el,wr=m.arm[s]
    d=unit(wr-el)
    with m.at(wr,frame(d,Z)):
        a=np.linspace(0,tau,60)
        q=xyz(4*m.girth*cos(a),.36,4*m.girth*sin(a))
        lace(m,q,r,base,edge,15,Y)

def silk_vine(m,points,c,center):
    path=np.asarray(points)
    m.pipe(path,.136,light,'edge',6,side=X)
    for i,p in enumerate(path[3:-2:4]):
        direction=1 if i%2 else -1
        if i%3==0:
            flower(m,p,1.39 if i%2 else 1.01,c,center)
        else:
            d=V(1.71*direction,1.29,-.73*direction)
            m.lock([p,p+.57*d+Z*.32,p+d],[.12,.51,.053],light,.29,X,8,'edge')

def silk_wrap(m,wrap,pale,blue,red,neck):
    choker(m,pale,gold,1.83,neck)
    m.partname('Silk_trim')
    a=np.linspace(-1.29,1.33,70)
    q=m.body(132.87+4.87*(1-cos(a)),a,.66)
    m.pipe(q,.26,gold,'edge',7,side=Y)
    # The crossover ends at the waist on the far side.
    for s in signs:
        h=np.linspace(140.5,104 if s<0 else 126,42)
        angle=np.interp(h,[104,126,133,140.5],[1.12,.0,.66,1.38])
        a=s*angle[:,None]+np.linspace(-.083,.083,8)
        panel=m.body(h[:,None],a,.97 if s<0 else .72)
        m.grid(panel,pale,'silk',flip=True)
        for edge in (panel[:,0],panel[:,-1]):m.pipe(edge,.138,gold,'edge',6,side=Z)
    pin=m.body(126.05,.0,1.45)
    flower(m,pin,1.67,pearl,bronze,7)
    t=np.linspace(0,1,40)
    q=m.body(112.8+17*t,.69-.62*t+.095*sin(tau*t),.65)
    silk_vine(m,q,pearl,'d3a9c4')
    m.partname('Blossom_embroidery')
    path=[stitch(wrap,.594+.021*sin(t*8.21),94-46*t)+.42*Z for t in np.linspace(0,1,57)]
    silk_vine(m,path,'ffdee7',gold)
    m.partname('Tassels')
    p=m.body(104,-.45,2.67)
    flower(m,p,2.12,'f6bfcb',light)
    for i in range(2):
        end=65.3+i*7
        path=[p]+[stitch(wrap,.432+.03*i+.008*sin(y*.22),y)+Z*.91 for y in np.linspace(101,end,26)]
        m.pipe(path,.31,red,'silk',7)
        q=path[-1]
        m.ell(q,[.96]*3,light,'metal')
        m.pipe([q,q-Y*2+Z*.5,q-Y*7+Z*1.72],[.56,1.08,1.4],'b35b74','silk',20,9,ripple=.128)
        m.ring(q-Y*1.63+Z*.43,1.05,.17,gold)
