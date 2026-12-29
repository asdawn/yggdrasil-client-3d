"""Three Arcadian bow hunters. Run with Python, NumPy and SciPy."""
from mesh import *

OUT=Path(__file__).resolve().parents[2]/'models'/'elf_archers'
names=['01_Astral_Warden','02_Wildwood_Ranger','03_Sylvan_Gale']
origin=(np.eye(3),V(0,0,0))
signs=(-1,1)

def choose(a,b,c):return (a,b,c)[style]
def mixed(a,b,t):return lerp(col(a),col(b),t)
def grad(a,b,n):return mixed(a,b,np.linspace(0,1,n)[:,None,None])
def blend(a,b,y1,y2):
    def weights(p):
        t=np.clip((p[:,1]-y1)/(y2-y1),0,1)
        return {a:1-t,b:t}
    return weights

def palette(i):
    global style,royal,wood,toon,gold,trim,skin,rose,ink,base,mid,green,pale,gem,glint,hair,low,hi,brown,boot
    style=i
    royal,wood,toon=(style==j for j in range(3))
    gold=choose('d8993e','b28243','f1b34e')
    trim=choose('fff1a2','f4cf86','fff2b2')
    skin=choose('fbd0ba','ecb18a','ffe2cc')
    rose=choose('df786a','bd5c51','fa9281')
    ink=choose('24162d','291820','381227')
    base=choose('131939','23252a','172448')
    mid=choose('154569','3d4931','0c5471')
    green=choose('058a84','5b7646','0ab899')
    pale=choose('87fcf4','dae0ad','fff8dd')
    gem=choose('68cdf9','56b693','ff5253')
    glint='jewel' if wood or toon else 'frost'
    hair=choose('ffde85','ca8438','ffbe35')
    low=choose('a45422','733b1a','d8651b')
    hi=choose('fff4bb','ffca68','fff393')
    brown=choose('542541','7c4124','913533')
    boot=choose('20385d','4a2519','26496b')

def setting(p,w,h,c=None,R=None):
    R=np.eye(3) if R is None else R
    m.gem(p,w,h,gold,'metal',R,sides=4)
    m.gem(p+R@Z*(w*.19),w*.81,h*.82,trim,'edge',R,sides=4)
    m.gem(p+R@Z*(w*.36),w*.65,h*.65,c or gem,glint,R,sides=6)
def leaf(pts,w,c,vein=None,mat='metal',d=.26,steps=11,side=Z):
    line=curve(pts,steps)
    t=np.linspace(0,1,steps)
    a=(.025+.975*sin(t*np.pi)**.75)*(1.22-.5*t)*w
    m.pipe(line,a*d,c,mat,n=8,side=side,depth=1/d)
    if vein is not None:m.pipe(line+side[:,None].T*a[:,None]*d,[.1,max(.11,w*.09),.018],vein,'edge',6)
def flower(p,r,c):
    for j in range(5):
        v=rot(Z,j*72)@Y
        m.ell(p+v*r*.57,[r*.30,r*.52,r*.2],c,'silk',10,6,rot(Z,j*72))
    m.ell(p+Z*.22*r,[.32*r]*3,trim,'edge',12,7)
def head():
    global H,hh
    s=choose(.90,.985,1.19)
    H=rot(Y,choose(-3,6,-10))@rot(Z,choose(-1,-3,4))*s
    hh=V(0,150,1.9)
    m.transform=(H,hh)
    m.group('Portrait','Head')
    # Cheek, jaw and orbital profiles in chin-relative space.
    prof=[[0,.52,1.2,6.05],[.55,2.52,3.1,4.6],[2.1,4.64,5.5,2.65],[4.6,6.62,7.25,1.0],
          [7.6,7.97,8.91,0],[10.1,8.29,9.38,-.41],[13,8.4,9.81,-.46],[16.1,8.45,9.77,-.77],
          [19,7.8,8.94,-.91],[21,6.4,7.19,-1.1],[22.6,4.23,4.9,-1.3],[23.6,.37,.51,-1.3]]
    if wood:
        for row,dx,dz in zip(prof,[0,.39,.89,.68,.48,.17,-.04,0,0,0,0,0],
                             [-.47,-.4,-.22,0,0,.15,.56,0,0,0,0,0]):
            row[1]+=dx
            row[3]+=dz
    face=PchipInterpolator([q[0] for q in prof],[q[1:] for q in prof])
    def bump(x,y,xc,yc,dx,dy):return np.exp(-(((abs(x)-xc)/dx)**2+((y-yc)/dy)**2))
    def detail(x,y):
        return (choose(1,1.23,.47)*(1.25*bump(x,y,0,8.7,.88,3.6)+1.62*bump(x,y,0,6.62,1.04,.92)+
                  .68*bump(x,y,1.04,6.33,.64,.64))+.38*bump(x,y,0,4.12,2.25,1.12)+
                  .35*bump(x,y,4.36,8,2.23,1.62)-.28*bump(x,y,3.35,10.4,2.2,1.2)+.24*bump(x,y,3.7,12.3,2.8,.83)+
                  wood*(.38*bump(x,y,4.81,8.25,2.36,1.53)-.43*bump(x,y,3.42,10.57,2.36,1.27)
                  +.42*bump(x,y,3.45,12.14,2.67,1.32)+.28*bump(x,y,0,1.1,2.56,.93)))
    def sculpt(p,a,y):
        x=p[:,:,0]
        p[:,:,2]+=detail(x,y)*np.maximum(0,cos(a))**.25
        tint=.37*bump(x,y,5,7.85,2.4,1.51)+.31*bump(x,y,0,6.6,1.16,.72)+.45*bump(x,y,3.53,11.57,2.3,1.19)
        return mixed(skin,rose,(tint*np.maximum(0,cos(a)))[:,:,None])
    def surface(x,y,extra=0):
        rx,rz,off=np.moveaxis(face(y),-1,0)
        return off+rz*np.sqrt(np.maximum(.0,1-(x/rx)**2))+detail(x,y)+extra
    def onface(x,y,e):return np.stack(np.broadcast_arrays(x,y,surface(x,y,e)),-1)
    m.loft(prof,skin,'skin',96,85,sculpt)
    for side in signs:
        m.transform=(H@np.diag([side,1,1]),hh)
        # Separate concha, helix and lobule.
        outer=choose(19,17.4,18.8)
        ear=curve([[7.13,8.8,-.12],[9.45,9.92,.02],[12.48,11.64,-.23],[outer,15.8,-2.7]],15)
        m.pipe(ear,[2.28,2.82,1.82,.86,.04],skin,'skin',14,side=Y,depth=.4)
        m.pipe(ear[3:-1]+V(0,0,.6),[.57,1.59,.93,.04],mixed(skin,rose,.6),'skin',10,side=Y,depth=.31)
        m.pipe([V(8,10,1),V(9.68,12.16,1.18),V(13.38,13.42,.46),ear[-1]],[.21,.46,.28,.01],skin,'skin',8,12)
        m.pipe([[8.4,7.12,.17],[9.4,8.6,1],[11.44,10.42,.81],[13,11.6,.52]],[.49,.36,.28,.05],skin,'skin',8,10)
        m.ell([9.71,7.89,.94],[.48,.48,.38],trim,'edge')
        m.bar([9.71,7.8,.94],[9.71,5.84,1],.086,gold)
        setting(V(9.71,5.24,1),.61,1.41)
        # Almond-shaped sclera and iris conform to the surface, including the eyelid tilt.
        ex=3.52 if toon else 3.34;ey=choose(10.14,10.45,9.99)
        ew=choose(1.88,1.73,2.47);eh=choose(.82,.71,1.72)
        def eye(u,v,extra):
            x=ex+ew*u
            y=ey+(.13 if wood else .28)*u+eh*v
            return onface(x,y,extra+.54*(1.-.72*u**2-.45*v**2))
        def top(u):return np.maximum(0,1-u**2)**.81
        def bottom(u):return -.7*top(u)
        u=np.linspace(-1,1,25)
        v=np.linspace(0,1,10)[:,None]
        m.grid(eye(u,lerp(bottom(u),top(u),v),.07),grad('ffe8d5','fcfaf5',10),'eye')
        # Restrict the iris to the eye opening.
        radius=choose(.76,.68,1.46)
        ix=np.linspace(-.999,.999,26)
        iu=(radius*ix-.14)/ew
        h=radius*np.sqrt(1-ix**2)/eh
        iz=lerp(np.maximum(.11-h,bottom(iu)),np.minimum(.11+h,top(iu)),np.linspace(0,1,27)[:,None])
        d=np.sqrt(ix**2+((iz-.11)*eh/radius)**2)
        iris=mixed('053441',choose('5797da','7cba92','00e6dc'),np.clip(.49-.78*iz,0,1)[:,:,None])
        iris=lerp(iris,rgb('172234'),np.clip((d-.76)*4.9,0,1)[:,:,None])
        iris=lerp(iris,rgb('10112a'),np.clip((.54-d)*13,0,1)[:,:,None])
        m.grid(eye(iu,iz,.122),iris,'eye')
        for q,b,r in [(-.28,.48,.22),(.5,-.3,.096)]:
            m.ell(eye((q*side*radius-.14)/ew,b,.185),[r*radius,r*radius,.071],'ffffff','light',10,8)
        upper=eye(u,top(u),.14)
        upper=np.vstack([upper,onface(ex+ew+(.32 if wood else .72),ey+(.38 if wood else .9),.18)])
        m.pipe(upper,choose([.035,.14,.165,.21,.025],[.025,.067,.095,.128,.018],[.05,.22,.30,.36,.025]),ink,'ink',7,side=Y,depth=.63)
        m.pipe(eye(u,bottom(u),.135),[.01,.052,.065,.097,.12],ink,'ink',6)
        m.pipe(eye(u*.87,top(u*.87)+.4,-.025),[.02,.086,.015],mixed(rose,ink,.37),'skin',6)
        for j in range(3):
            p=upper[-j-3]
            m.pipe([p,p+V(.43,.19,.05),p+V(.68,.54+j*.08,.02)],[.106,.068,.007],ink,'ink',5)
        xx=np.linspace(1.16,6.33 if wood else 6.67,16)
        yy=ey+eh+1.32+.55*sin(np.linspace(-.7,2.82,len(xx)))
        if wood:
            yy=ey+1.76+.33*sin(np.linspace(-.43,3.52,len(xx)))
            for j in range(18):
                x=1.31+j*.23
                y=np.interp(x,xx,yy)
                m.bar(onface(x,y-.3,.18),onface(x+.39,y+.24,.2),.052,low,'hair',5)
        m.pipe(onface(xx,yy,.095),[.05,.29,.26,.15,.015],mixed(low,'311524',.46),'hair',8,side=Y,depth=.48)
        if not toon:
            xx=np.linspace(.5,1.28,8)
            m.pipe(onface(xx,6.08+.12*sin(np.linspace(0,3.1,8)),.034),[.013,.073,.01],'8b4132','skin',6)
            if wood:
                rng=np.random.default_rng(24+side)
                for k in range(19):
                    x=rng.uniform(1.04,6.2);y=rng.normal(8,.41)
                    m.ell(onface(x,y,.012),[rng.uniform(.04,.103)]*3,'b76844','skin',6,4)
    m.transform=H,hh
    u=np.linspace(-1,1,31)
    x=u*choose(2.3,2.59,1.81)
    y=3.87+(.1 if wood else .27)*u**2-.045*cos(2*np.pi*u)
    for s in signs:
        lip=y+s*(1-u*u)*(.385 if s<0 else .312-.11*cos(2.41*np.pi*u))*(.54 if toon else 1.16)
        yy=lerp(y,lip,np.linspace(0,1,6)[:,None])
        m.grid(onface(x,yy,.049+.16*(1-u*u)*sin(np.linspace(.3,3.04,6)[:,None])),
               choose('c04f50','b75a50','ee826e') if s==1 else rose,'skin',flip=s==-1)
    m.pipe(onface(x,y,.171-.055*u*u),[.006,.048,.063,.05,.008],'742c36','ink',6)
    m.transform=origin

def hairdo():
    m.group('Golden_Hair','Head')
    m.transform=H,hh
    def lock(path,r,c=hair,depth=.56,detail=1,n=14):
        path=curve(path,n)
        w=PchipInterpolator(np.linspace(0,1,len(r)),r)(np.linspace(0,1,n))
        m.pipe(path,w,c,'hair',10,side=Z,depth=1/depth,ripple=.041)
        if detail:
            tangent=unit(np.gradient(path,axis=0))
            side=unit(np.cross(Z,tangent))
            normal=np.cross(tangent,side)
            for j in ([-.67,-.16,.24,.6] if wood else ([.25] if detail==1 else [-.49,.34,.71])):
                line=path+(normal*np.sqrt(1-j*j)+side*j/depth)*w[:,None]
                m.pipe(line,np.maximum(.008,w*(.032 if wood else (.069 if j<.4 else .028))),mixed(c,low,.5) if j<0 else hi,'hair',5)
    # Scalp follows a lower hairline behind the ears.
    def scalp(p,a,y):
        t=(y-11)/14
        p[:,:,1]+=np.clip(cos(a)*5.6-2,-6.6,4)*(1-t)
        p[:,:,0]*=1+.024*sin(17*a+t*2)
        p[:,:,2]+=.21*cos(18*a+3*t)
        return mixed(low,hair,(.59+.25*t+.08*sin(18*a+t*3))[:,:,None])
    m.loft([(11,9.13,10.5,-1),(15,9.65,11.2,-1),(19.5,8.73,9.82,-.9),(23,5.8,6.63,-1),(25,.62,.89,-1)],
           hair,'hair',52,16,scalp)
    for s in signs:
        m.transform=H@np.diag([s,1,1]),hh
        for j in range(6):
            x=j/5
            a=1.01*x+.55
            lock([[.73,24.3,1.25],[6*sin(a),23.1,6.38*cos(a)-.7],[9.18*sin(a),18.21,10.93*cos(a)-.18],
                  [9.22*sin(a+.19),14.36-4*x,10.31*cos(a+.19)-.31],[9.67,11.35-x*3,-2.42]],
                  [.46,1.25,1.65,1.22,.07],mixed(hair,low,.04+j*.065),.93)
        for j in range(4):
            k=j/3
            lock([[s*-1.9,22.54,4.8],[.73+k*5.61,19.21+k,9.79-3.25*k],[4.32+3.3*k,15.34,8.72-3.12*k],
                  [7.52+k*1.22,12.04-k*.33,5.75-k*2.48],[9.42,9.9-k,-.13]],
                  [.43,1.52,1.25,.79,.03],mixed(hair,low,.16*k),.7,2)
        for j in range(3):
            xo=j*.72
            lock([[7.68,14,4.1],[8.13+xo,7.15,5-j*.88],[8.88+xo,1.08,5.85-j],
                  [10+xo,-5-2*j,7.11],[9+s*2,-10-2*j,9.5-j],[7+s*2,-12.7-2*j,10.6-j]],
                 [.65,1.03,.89,.81,.57,.025],mixed(hair,low,j*.21),.78,1)
        for j in range(4):
            x=3+j*1.82
            lock([[1,22,-5],[x,16,-9+.82*j],[x+.92,6.78,-10+j],[x+1,-3,-11+j*1.24],
                 [x+3,-13,-10+j*1.16],[x+1,-18-4*j,-11.2+j*2.17]],
                 [.71,1.49,1.79,1.73,.93,.02],mixed(hair,low,.51-j*.09),.58)
    m.transform=H,hh
    if toon:
        for j in range(6):
            x=j*2.33-5.88
            lock([[x*.35,23.61,3],[x*.82,19.36,9.5-x*x*.038],[x,15.56,10.16-x*x*.046],
                 [x+1.17,12.66+(j%2)*1.3,9.96-(x+1)**2*.061]],[.38,1.36,1.26,.016],mixed(hair,hi,.075*(j%3)),.74)
        for i in range(9):
            d=i-4
            lock([[0,21,-8],[-6,26+d*.64,-12],[-14,23+d,-13+d*.62],[-20-d,14+d,-12+d*.7],
                  [-25-d,6+d*.39,-12],[-32-d,1+d*.9,-11+d*.75],[-32-d*1.3,-4+d,-10]],
                 [1.26,1.51,1.84,1.66,1.23,.97,.04],mixed(hair,low,.18-.038*d),.58,1,22)
        for s in signs:
            p=V(-4,23,-7.4)
            leaf([p,p+V(5*s,5,0),p+V(11*s,9,-1)],4.35,green,trim,'silk',.47)
            leaf([p,p+V(8*s,2,-1),p+V(14*s,3,-1)],2.38,'ff6450',None,'silk')
        flower(V(-7.94,16,9.25),3.36,'ff6355')
        flower(V(-10.5,13.6,6.42),1.8,'fffce1')
        leaf([[.2,23,2],[3,27,2],[8.2,25.7,3]],.58,hair,None,'hair',.8)
    else:
        # Interlaced plait, bound with metal cords near the tip.
        pts=curve([[0,19,-8],[3,22,-14],[9,13,-15],[14,4,-14],[17,-9,-12],[23,-17,-11],[26,-28,-7],[23,-37,-5]],65)
        if royal:pts[:,0]*=.85
        for j in range(3):
            t=np.linspace(0,1,len(pts))
            a=t*29+j*tau/3
            path=pts+np.stack([sin(a)*2.17,cos(a)*.82,sin(2*a)*1.75],1)*(1-t[:,None]*.46)
            m.pipe(path,np.linspace(2.03,1.18,len(pts)),mixed(hair,low,.2*j),'hair',10,side=Z,ripple=.071)
            m.pipe(path+Z*np.linspace(1.93,1.12,len(path))[:,None],.13,hi,'hair',5)
        m.pipe(pts[-5:],[2.5,2.48,2.4],gold,'metal',16)
        lock([pts[-1],[22,-42,-4],[24,-48,-4]],[1.4,2.02,.02],hair,.58,2)
        m.group('Diadem','Head')
        for s in signs:
            path=np.array([[0,13.7,10.73],[3.36,15.22,10.46],[6.6,15.61,8.8],[9.24,15.41,5.11],[9.55,14.02,.7]])*[s,1,1]
            m.pipe(path,[.28,.57,.53,.42,.19],brown if wood else gold,'leather' if wood else 'metal',9,14,side=Y,depth=.56)
            m.pipe(path+Y*.45,.108,trim,'edge',6,14)
            if royal:
                for j in range(3):
                    p=path[j+1]
                    leaf([p,p+V(3*s,4,.4),p+V((5+j*1.6)*s,13-j*2.21,-1)],1.44,gold,trim)
                    leaf([p+Y*.46+Z*.5,p+V(2.55*s,4.51,.8),p+V(4.27*s,8.8-j*1.16,.11)],.74,green,pale,'jewel')
                leaf([path[0],V(1.6*s,17.32,11.44),V(2.3*s,22.6,9.26)],.68,gold,trim)
        setting(V(0,14.73,11.18),1.21 if wood else 1.8,1.87 if wood else 3.56)
    m.transform=origin
    # End of head and headdress.

def rig():
    global leg,arm
    m.bone("Root",[0,0,0])
    m.bone('Hips',[0,92,0],'Root')
    m.bone('Spine',[0,104,0],'Hips')
    m.bone('Chest',[0,123,0],'Spine')
    m.bone('Neck',[0,143,0],'Chest')
    m.bone('Head',[0,151,1],'Neck')
    m.bone('Mantle',[0,140,-10],'Chest')
    leg={};arm={}
    for s in signs:
        suf='.L' if s>0 else '.R'
        hip=V(s*8.32,91,0)
        knee=V(s*10.23 + choose(.6,-1,1.2),51,3+s*choose(2.5,-4,5))
        ankle=V(s*choose(14,15.5,12.3)+1.4,10,s*choose(2,-6,6)-1.23)
        leg[s]=hip,knee,ankle
        shoulder=V(s*16.95,140,0)
        elbow=V(27.45,114,1) if s>0 else V(-24.4,113,-1)
        wrist=V(42,98,13) if s>0 else V(-24.6,89.4,10)
        hand=V(47,95,16) if s>0 else V(-24,83.5,12.7)
        if royal:
            elbow=V(22,114,7) if s>0 else V(-26,118,10)
            wrist=V(9,94,23) if s>0 else V(-12,106,25)
            hand=V(5,88,27) if s>0 else V(-6,103,28)
        arm[s]=shoulder,elbow,wrist,hand
        parent='Hips'
        for name,p in zip(['Thigh','Shin','Foot'],leg[s]):
            m.bone(name+suf,p,parent)
            parent=name+suf
        parent='Chest'
        for name,p in zip(['UpperArm','Forearm','Hand'],arm[s][:3]):
            m.bone(name+suf,p,parent)
            parent=name+suf
    m.bone('Bow',arm[1][3],'Hand.L')

def band(y,rx,rz,w,c,mat='metal',z=0,xc=0,tilt=0,drop=0,n=36):
    def bend(p,a,ys):
        p[:,:,1]+=tilt*sin(a)-drop*np.maximum(cos(a),0)**4
    m.loft([(y+w*k,rx+q,rz+q,z,xc) for k,q in [(-.5,-.29),(-.39,.0),(.39,.0),(.5,-.29)]],c,mat,n,shaper=bend)
def bodice():
    m.group('Neck',blend('Chest','Neck',140,148))
    m.loft([(137,9.5,6),(143,6.64,5.41),(147,4.74,4.63),(153,4.51,4.3,.7),(156,5.1,4.42,1)],
           skin,'skin',28,13)
    m.group('Doublet',blend('Spine','Chest',114,132))
    def shape(p,a,y):
        x=p[:,:,0]
        p[:,:,2]+=np.maximum(cos(a),0)**.42*(2.97*np.exp(-((abs(x)-6)/5.73)**2-((y-130)/5.5)**2))
        if wood:
            p[:,:,2]+=.37*sin(3*a+y*1.68)*sin(6*a+.18*y)*np.clip((124-y)/5+.3,0,1)
    m.loft([(96,13.9,9.8),(105,10.92,7.6),(110,10.4,7.45),(118,12.02,8.47),
            (125,14.31,10.43),(130,15.36,11.75,1.27),(136,15.69,10.43,.73),(140,18.14,8.13,-.35),
            (143,16.5,6.53),(146,6.35,5.2)],
           choose('113151','747348','fff0cb'),choose('metal','cloth','silk'),40,25,shape)
    m.group('Waist',blend('Hips','Spine',96,111))
    m.loft([(84,14.2,9.71,-1),(91,16.3,12.2,-.64),(98,15.54,11.7),(107,12.06,9.3),(113,11.65,8.92),(119,13.8,9.89),(121,13.95,10.96)],
           choose(base,brown,mid),'leather',36,16)
    if royal:
        for j in range(4):
            y=104+4.53*j
            rx=[13.67,12.71,12.52,13.45][j]
            rz=[10.1,9.64,9.55,10.26][j]
            def bend(p,a,y):
                p[:,:,1]-=4*np.maximum(cos(a),0)**5
            m.loft([(y-2,rx,rz),(y+1.5,rx+.77,rz+.76),(y+4,rx+.65,rz+.5)],
                   mixed(boot,mid,j*.26),'metal',32,shaper=bend)
            band(y+3,rx+1,rz+1,.86,gold,drop=4)
            band(y+3.35,rx+1,rz+1,.17,trim,'edge',drop=4)
    for s in signs:
        m.transform=(np.diag([s,1,1]),V(0,0,0))
        if wood:
            for j in range(2):
                line=curve([[3+3*j,100,11.43-j],[2.5+3*j,110,9.3-j],[2.47+3*j,117,9.8-j],[2.89+3*j,121,10.87-j]],13)
                m.pipe(line,.18,'c28a4b','leather',6)
            for j in range(6):
                y=103.6+j*2.72;z=9.75+.028*(y-111)**2
                m.ell([2.42,y,z],[.42,.42,.22],gold,'metal',8,5)
                m.bar([2.42,y,z+.21],[-2.42,y+2.7,z+.25],.116,'d3a161','leather',5)
        else:
            m.group('Gorget','Chest')
            line=[[0,123.16,12.37],[5.45,124.01,13.45],[11.38,127.51,10.71],[14.76,134,5.63],[14.38,139,3.42]]
            for j in range(2):
                line2=np.array(line)+V(0,-j*2,j*-.84)
                m.pipe(line2,[1.1,.73,.67,.92,.08],gold,'metal',9,14)
                m.pipe(line2+Z*.55,[.25,.28,.16,.18,.02],trim,'edge',6,14)
            for j in range(3):
                leaf([[.03,124-j*.58,13.5-j*.52],[5.7+j,128.5-j*1.56,16-j*.8],[11+j*1.9,136-j*1.22,10.3-j*1.65]],
                     1.6-j*.26,choose(green,'',mid) if j!=1 else gold,trim,'metal' if royal else 'silk')
            m.group('Waist',blend('Hips','Spine',96,111))
            line=[[0,101.8,11.85],[5.7,109.9,9.12],[8,118,8.68],[12.7,123,7.37]]
            m.pipe(line,[1,.55,.61,.08],gold,'edge',8,14)
            if toon:
                for j in range(4):
                    y=104.47+j*4.21
                    m.ell([3.33,y,9.14+.031*(y-111)**2],[.46,.46,.37],trim,'metal',10,6)
        m.transform=origin
    if not wood:
        m.group('Gorget','Chest')
        setting(V(0,124,14.21),2.93,5.4)
    if wood:
        m.group('Crossbelt','Chest')
        points=curve([[-12.36,143,5.83],[-8,136,12.5],[-4.76,131,15.94],[0,126,13.33],[5,120,10.03],[10.65,110,6.03],[12.3,103,5.4]],24)
        m.pipe(points,.49,'56301e','leather',12,side=Z,depth=4.46)
        u=unit(np.cross(Z,np.gradient(points,axis=0)))
        for s in signs:
            line=points+s*1.8*u+Z*.32
            m.pipe(line,.12,'bd8d52','leather',5)
            for a,b in zip(line[1::2],line[2::2]):m.bar(a,b,.068,trim,'cloth',5)
        for k in [7,14]:
            p=points[k]+Z*.51
            for s in signs:
                m.bar(p+s*2*u[k]+V(-1.1,1.4,0),p+s*2*u[k]-V(-1.1,1.4,0),.26,gold)
                m.bar(p+2*u[k]+s*V(-1.1,1.4,0),p-2*u[k]+s*V(-1.1,1.4,0),.26,trim)
    m.transform=origin
    # Belt and articulated hip plates.

def skirt():
    m.group('Tassets','Hips')
    # Pleats widen towards the hem. The back panels hang below the hip plates.
    n=80
    a=np.arange(n)*tau/n
    t=np.linspace(0,1,13)[:,None]
    rear=(1-cos(a))*.5
    pleat=sin(16*a+.68*t)*t**1.4
    r=16.25+t*choose(8.6,6.3,12.3)+1.06*pleat
    z=12.3+t*choose(7.4,5.4,10.7)+1.18*pleat
    y=99-t*(choose(20,19,24)+rear*choose(14,12,5)+.73*cos(16*a+.68*t))
    fabric=np.stack([r*sin(a),y,z*cos(a)],2)
    m.grid(fabric[::-1],choose('142744','394634','fff4de'),'silk' if not wood else 'cloth',True)
    if wood:
        for j in range(1,80,2):
            off=V(sin(a[j]),0,cos(a[j]))*.18
            m.bar(fabric[-2,j]+off,fabric[-2,(j+1)%80]+off,.098,'cdb381','cloth',5)
        for j in range(-2,3):
            p=fabric[-3,4*j]+V(0,0,.17)
            leaf([p,p+V(-.6,2.72,-.52),p+V(0,6.22,-1.44)],.93,'98a85d','c9b06d','cloth')
    for row,w in [(-1,.52),(-2,.24)]:
        line=fabric[row,:]
        m.pipe(np.concatenate([line,line[:1]]),w,gold if not wood else '8f6435','edge' if not wood else 'leather',7,side=Y)
    if toon:
        rim=fabric[-1]*[.97,1,.97]
        m.grid(np.array([rim-Y*2.18,rim+.08*Y,rim+2*Y]),'ffcbaa','silk',True)
    count=choose(12,10,10)
    for i in range(count):
        theta=i*tau/count
        if wood and i in (0,9,1):continue
        center=theta+t*choose(.018,.18,.09)
        u=np.linspace(-1,1,9)[None,:]
        angle=center+u*np.pi/count*(1.11-.16*t)
        tail=choose(24,18,17)+(1-cos(theta))*choose(10,6,3)
        if i==0:tail+=choose(12,0,5)
        y=100-t*(tail-(abs(u)**1.64)*choose(8,1.6,4.4)*t**2)
        width=17.22+choose(10,7.4,13)*t+1.27*sin(np.pi*t)-.98*u*u
        depth=13.82+choose(9.12,6.77,10.9)*t+1.15*sin(np.pi*t)-.82*u*u
        p=np.stack([sin(angle)*width,y,cos(angle)*depth],2)
        c=choose(mid if i%2 else '086060','59301e' if i%2 else brown,green if i%2 else mid)
        m.grid(p[::-1],c,choose('metal','leather','silk'))
        edge=np.vstack([p[:-1,0],p[-1],p[-2::-1,-1]])
        m.pipe(edge,.42 if not wood else .21,gold if not wood else 'b37742','edge' if not wood else 'leather',7)
        outer=V(sin(theta),0,cos(theta))
        if not wood:
            arr=p[3:-1,4]+.17*outer
            m.pipe(arr,[.04,1.15,.09],gold,'metal',8,side=outer,depth=1.5)
            setting(p[8,4]+outer*1.41,1.31,2.35,gem if royal else pale,rot(Y,theta/rad))
        else:
            for j in [-2,1]:m.ell(p[4,j],[.34]*3,trim,'metal',8,5)
    band(101.8,16.63,13.33,5.44,brown if wood else base,'leather',tilt=1.83)
    for y in [99.37,104.2]:
        band(y,16.87,13.51,.71,gold,'metal',tilt=1.83)
    for a in np.arange(1,20)*tau/20:
        m.ell([16.74*sin(a),101.8+1.83*sin(a),13.37*cos(a)],[.45,.45,.45],trim,'metal',8,5)
    if wood:
        for s in signs:
            m.bar([s*3.74,99,13.64],[s*3.74,104.5,13.64],.52,gold)
            m.bar([-3.8,101.76+2.76*s,13.78],[3.8,101.76+2.76*s,13.78],.53,gold)
        m.bar([0,101.8,14.4],[4.25,101.8,14.4],.35,trim)
        for i in range(2):
            m.transform=(rot(Y,-43+i*27),V(-14+i*6,95-i*2,9+i*4))
            m.loft([(-6,3,1.72),(-5,4.42,2.46),(1.2,4.45,2.72),(5,3.94,2.25)],brown,'leather',18)
            m.loft([(-.81,2.3,.57,2.58),(1.36,4.73,1.02,2.04),(4.36,4.54,1.1,1.63),(5.53,4,.89,1)],
                   '95532a','leather',16)
            m.bar([0,5,2],[0,-3,2.93],.71,'4f281a','leather')
            m.ell([0,-.2,3.72],[.68,.68,.31],trim,'metal')
        m.transform=origin
    else:
        setting(V(0,101.71,13.99),4.53,5.82)
        if toon:return
        for side in signs:
            for j in range(2):
                a=np.linspace(0,side*1.67,24)
                h=(7.4+j*3.6)*sin(a*1.92)**2
                q=np.array([(18.4+.56*h)*sin(a),100-h,(15.03+.52*h)*cos(a)]).T
                m.pipe(q,.16,trim,'edge',6)
                for pt in q[2::4]:m.ell(pt,[.41]*3,gold,'metal',7,5)

def mantle():
    m.group('Travel_Cloak','Mantle')
    t=np.linspace(0,1,24)[:,None]
    u=np.linspace(-1,1,41)[None,:]
    folds=sin(5*np.pi*u+t*3)*(.6+1.64*t)
    height=choose(102,95,67)
    cloth=np.stack([u*(16.3+17*t+7*sin(t*2.6))-t**2*choose(11,13,18),
          143-t*(height-15*u*u+3*sin(u*12+3*t)+choose(0,9,8)*u),
          -9.3-17*t**.73+5.65*u*u+folds-3*sin(3*t)-toon*3.8*t],-1)
    m.grid(cloth,grad(choose('0b535d','526439','0d9875'),choose('102b4b','263829','117178'),24),'cloth' if wood else 'silk')
    # Embroider the hem on the same folded surface as the cloak.
    from scipy.interpolate import RegularGridInterpolator
    cloth_at=RegularGridInterpolator((t[:,0],u[0]),cloth)
    def embroidery(uv,c,r):
        pts=cloth_at(curve(uv,32))-Z*.205
        m.pipe(pts,r,c,'silk',6,side=Z)
    for s in signs:
        embroidery([[.92,0],[.79,.23*s],[.65,.15*s],[.57,0]],gold,[.19,.51,.33,.09])
        for j in range(3):
            embroidery([[.87-.064*j,.13*s],[.845-.07*j,.32*s],[.77-.078*j,.42*s],[.74-.079*j,.53*s]],
                       trim if not wood else 'c08c4d',[.05,.73,.44,.02])
        embroidery([[.84,0],[.76,.108*s],[.69,.092*s],[.62,0]],trim,[.27,.58,.24,.08])
    embroidery([[.87,0],[.75,0],[.58,0]],gold,[.04,.7,.04])
    for a in [0,1]:
        rim=np.vstack([cloth[:-1-a,a],cloth[-1-a,a:41-a],cloth[-2-a::-1,-1-a]])
        m.pipe(rim,.29 if a else .52,gold if a or not wood else '73522a','edge' if not wood else 'cloth',7)
    m.group('Cowl','Chest')
    def drape(p,a,y):
        h=146-y
        p[:,:,1]-=np.maximum(0,cos(a))**3*(5+.25*h)+1.94*sin(2*a+.3)
        p[:,:,2]+=np.maximum(0,cos(a))*(1.54+.33*h+.51*np.maximum(0,h-2))+.37*sin(5*a+.1*y)
    rows=[(137,21,8.44),(139,21.3,9.36),(142,17,8.52),(145,11.42,8.7),(148,6,5.76)]
    m.loft(rows,green,'cloth' if wood else 'silk',52,15,drape)
    m.loft([(138,11.2,8.76,1.46),(142,9.6,9.36,1.37),(146,6.54,6.47,1.1),(148,5.22,5.51,.9)],green,'cloth',32,10)
    band(147.03,6.17,6.24,.88,mid,'cloth',1.1,tilt=-.3,drop=.58)
    for i,(y,rx,rz) in enumerate([(137.1,21.4,8.95),(139.52,20.84,9.79),(142.11,17.42,9.41),(145,11.84,9.31)]):
        a=np.linspace(0,tau,60)[None,:]
        q=np.stack([rx*sin(a),y+a*0,rz*cos(a)],2)
        drape(q,a,y)
        m.pipe(q[0],.53 if not i else .74,choose(gold,'9e9456',trim) if not i else mixed(mid,green,i/3),'edge' if not i else 'cloth',8,side=Y)
    if toon:
        for s in signs:
            leaf([[0,135,15],[s*5.85,136,14.62],[s*10.76,138.42,10.2]],3.06,'f2504d',None,'silk',.49)
            leaf([[0,135,15],[s*3,129,16.4],[s*8,122,12]],1.94,'ef443e',None,'silk',.32)
    setting(V(-4 if wood else 0,135.25,16.2),choose(3.64,2.56,2.85),choose(5.72,3.13,3.27),pale if toon else gem)
    if wood:
        for i in range(4):
            leaf([[-4,135,16.2],[-7-i,137-i,15],[-11-i,141-i*2,11.6]],1.02,green,trim,'silk')
    # The cloak and the quiver move with the upper body.

def legs():
    for s in signs:
        hip,knee,ankle=leg[s]
        suf='.L' if s>0 else '.R'
        def centre(y):
            return lerp(ankle,knee,(y-10)/41) if y<51 else lerp(knee,hip,(y-51)/40)
        def legband(y,rx,rz,w,c=gold):
            x,yy,z=centre(y)
            band(y,rx,rz,w,c,'leather' if wood else 'metal',z-(.72 if 17<y<49 else 0),x,.52*s,n=24)
        def trouser(rows,c,mat,steps):
            m.loft([(y,xr,zr,centre(y)[2]+offset,centre(y)[0]) for y,xr,zr,offset in rows],c,mat,22,steps)
        m.group('Leggings',blend('Shin'+suf,'Thigh'+suf,46.7,55))
        trouser([(9,3.42,4,0),(20,4.21,4.72,-.61),(36,5.75,6.85,-1.06),(46,4.72,5,0),
             (51,5.13,5.84,.25),(55,5,5.73,0),(64,6.26,7.21,0),(74,7.38,8.63,.13),(85,8.36,9.49,.2),(92,7.61,9,0)],
             base,'cloth',26)
        for j in range(2):
            legband(66+j*3,6.98+j*.31,7.93+j*.43,.63 if not wood else 1.92,trim if not wood else brown)
        m.group('Buskins','Shin'+suf)
        upper=choose(47,42,44)
        c=choose(boot,'582f20',pale)
        mat=choose('metal','leather','horn')
        trouser([(7,4.56,5.13,0),(11,4.34,5,0),(17,4.18,5.24,-.2),(23,4.9,5.89,-1),
                (34,6.28,7.41,-.97),(upper,6.31,7.07,-.7),(upper+3.54,6.53,7.1,-.32)],c,mat,18)
        for j,(y,r,d) in enumerate([(12,4.83,5.39),(17,4.81,5.65),(upper-1,6.81,7.5),(upper+2.8,7.09,7.95)]):
            legband(y,r,d,choose(1.25,2.4,1.41),brown if wood else gold)
        if wood:
            for j in range(8):
                y=17.38+j*2.83
                for direction in signs:
                    def point(l,x):
                        z=np.interp(l,[17,21,24,28,32,36,40,42],[5.12,4.97,5.16,5.94,6.49,6.59,6.45,6.46])
                        return centre(l)+V(x,0,z-.095*x*x+.12)
                    a=point(y,direction*1.89)
                    b=point(y+2.83,-direction*1.89)
                    m.pipe([a,point(y+1.42,0),b],.209,'d09b5b','leather',6,6)
                    m.ell(a,[.44]*3,gold,'metal',7,5)
            for y in [16,40,45]:
                p=centre(y)+V(4.16*s,0,4.24)
                m.ell(p,[1.11,1.04,.53],gold,'metal',9,5)
        else:
            line=[centre(y)+V(0,0,z) for y,z in [(12,5.5),(30,6.47),(upper,6.94),(upper+10,6.2)]]
            leaf(line,5.1,mid if royal else 'fffbeb',trim,mat,.28,17)
            for d in signs:
                line2=[p+V(d*dx,0,-dz) for p,dx,dz in zip(line,[.03,3.93,4.29,0],[0,1.47,1.48,0])]
                m.pipe(line2,[.11,.49,.86,.02],gold,'edge',8,16)
                for j in [0,1]:
                    p=centre(upper-6*j)+V(3.3*d,0,4.92)
                    leaf([p,p+V(d*3.61,5.31,0),p+V(d*4.89,11.41,-2)],1.31,green if j else gold,trim)
            setting(centre(upper)+V(0,0,8.61),2.34,5.42)
        m.group('Buskins','Foot'+suf)
        m.transform=rot(Y,s*choose(14,19,9)),ankle-Y*10
        m.loft([(0,4.55,11.78,5.13),(.74,5.17,12.24,5.4),(2.41,5.21,12.43,5.4),(3.17,4.83,12.14,5.42)],'231821','leather',26)
        m.loft([(2.72,5.04,12.21,5.55),(4.55,5,11.89,5.51),(6.5,4.64,9.33,3.75),(9.41,4.48,5.77,.61),
                (12.67,4.27,4.94,0)],c,mat,24,11)
        band(2.68,5.28,12.58,.8,brown if wood else gold,'metal',5.39,n=24)
        if not wood:
            leaf([[0,4,18],[0,7.1,12],[0,11,5.57]],4,mid,gold,'metal',.24,10,Y)
        else:
            for k in range(3):
                m.pipe([[-4.3,5.3,8+k*1.85],[0,9.14-k*.83,8+k*1.85],[4.3,5.3,8+k*1.85]],.24,'b87446','leather',6,8)
        m.transform=origin

def sleeve_band(a,b,t,r,w,c,mat='edge'):
    v=unit(b-a)
    center=lerp(a,b,t)
    m.pipe([center+v*q*w for q in [-.5,-.4,.4,.5]],[r-.42,r,r,r-.42],c,mat,16,side=Z)
def arms():
    for s in signs:
        suf='.L' if s>0 else '.R'
        a,b,d,p=arm[s]
        m.group('Sleeves',blend('Forearm'+suf,'UpperArm'+suf,110,118))
        m.pipe([a,lerp(a,b,.32),lerp(a,b,.8),b,lerp(b,d,.24),lerp(b,d,.62),d],[6.28,5.47,4.07,4.01,4.37,3.34,2.61],
               choose(base,'737448',base),'cloth',20,22,side=Z)
        m.group('Sleeves','UpperArm'+suf)
        if toon:
            m.pipe([a,lerp(a,b,.18),lerp(a,b,.46),lerp(a,b,.57)],[5.7,8.38,7.39,4.96],pale,'silk',30,14,side=Z,ripple=.08)
        if wood:
            m.pipe([a,lerp(a,b,.2),lerp(a,b,.43),lerp(a,b,.71)],[5.21,5.76,5.76,5.36],'414a31','cloth',22,10,side=Z,ripple=.06)
        for i in range(2):
            sleeve_band(a,b,choose(.43,.62,.54)+.095*i,choose(5.92,6.21,6.1)-i*.43,1.22,gold if not wood else brown)
        m.group('Bracers','Forearm'+suf)
        mat=choose('metal','leather','horn')
        m.pipe([lerp(b,d,t) for t in [.095,.15,.36,.71,.95]],[4.85,5.68,5.15,3.97,3.5],choose(boot,brown,pale),mat,16,10,side=Z)
        for t,r in [(.136,5.93),(.27,5.72),(.79,4.18),(.934,3.99)]:
            sleeve_band(b,d,t,r,1.25 if not wood else 2.27,gold if not wood else '46231c','leather' if wood else 'edge')
        line=[lerp(b,d,t)+V(s*x,0,z) for t,x,z in [(1,0,3.34),(.48,.93,4.44),(.18,1.24,5.15),(-.11,2,4.38)]]
        if wood:
            line=[lerp(b,d,t)+V(.5*s,0,z) for t,z in [(.81,4.11),(.59,4.45),(.39,5.17),(.22,5.58)]]
        leaf(line,3.47,mid if not wood else '94542b',trim if not wood else gold,mat)
        if not wood:
            setting(line[2]+Z*.89,1.49,3.01,R=rot(Z,31 if s>0 else -8))
            for j in range(2):
                q=lerp(b,d,.58-j*.28)+V(s*3.63,0,2.89)
                leaf([q,q+V(2.17*s,5,-.76),q+V(3*s,11,-2.52)],1.51,green,gold)
        else:
            for j in range(4):
                q=lerp(b,d,.35+j*.117)+V(1.41*s,0,4.9-j*.17)
                m.ell(q,[.41]*3,trim,'metal',9,5)
        m.group('Gloves','Hand'+suf)
        c=choose('20233e','40271f','1b284a')
        v=unit(p-d)
        m.pipe([d-v*1.6,d,p-v*1.9,p,p+1.29*v],[2.9,2.8,3.66,3.42,2.42],c,'leather',14,9,side=Y if s>0 else Z,depth=.76)
        if s>0:
            m.ell(p,[3.2,4.13,2.5],c,'leather')
            for k in range(4):
                q=p+Y*(k*1.82-2.76)
                m.pipe([q+V(-1,0,.81),q+V(1.2,0,2.22),q+V(2.82,0,1.34),q+V(2.36,0,-.7)],
                  [.96,1,.86,.55],c,'leather',9,9)
            m.pipe([p+V(-3.9,1.4,.53),p+V(-2.31,3.45,1.9),p+V(.51,3.23,2.44)],[1.46,1.21,.8],c,'leather',9,9)
        else:
            for k in range(4):
                q=p+V(0,-.42,k*1.68-2.57)
                length=[5,6.9,7.32,6.37][k]
                m.pipe([q,q+V(-.25,-length*.46,1.13),q+V(.62,-length*.86,1.73),q+V(2.18,-length,2.1)],
                     [1.01,.89,.76,.46],c,'leather',9,10,side=Z)
            m.pipe([p+V(.36,2,1),p+V(1.46,.95,3.21),p+V(2.24,-1.95,4.29)],[1.51,1.22,.81],c,'leather',10,8)
            if not wood:setting(p+V(-.77,0,3.33),1.41,2.24)
    # Arms completed.

def wings():
    for s in signs:
        m.transform=np.diag([s,1,1]),V(0,0,0)
        m.group('Pauldrons','Chest')
        if royal:
            for j in range(3):
                p=V(17.7+1.95*j,141.8-j*3.91,.12)
                R=rot(Z,-12)
                m.ell(p,[10.5-j,6.6,8.89-j*.45],mid,'metal',20,12,R)
                arc=np.linspace(-.52,2.96,28)
                edge=p+np.stack([(10.63-j)*sin(arc),-2.69*sin(arc)-1.46*cos(arc),(9.16-j*.41)*cos(arc)],1)
                m.pipe(edge,.72,gold,'edge',8,side=Y)
                leaf([p+V(0,0,7.76),p+V(9,3.8,5.62),p+V(16.5-j,10.52,-1)],2.34,gold,trim)
                leaf([p+V(1,0,8.03),p+V(9,3.8,6.2),p+V(15-j,9.17,.32)],1.42,green,pale,'jewel')
            setting(V(19.45,140.65,9.5),3.42,5.16)
            m.group('Aether_Wings','Mantle')
            root=V(11,126,-17)
            for j in range(8):
                p=root+V(j*.54,j*2.18,-.31*j)
                tip=V(63.4-1.34*(j-3)**2,111.3+12.46*j,-24-j*1.24)
                midpt=lerp(p,tip,.57)+V(5,-6.81,-1)
                pts=curve([p,midpt,tip],16)
                t=np.linspace(0,1,len(pts))
                wid=(.015+sin(t*np.pi)**.69)*5.56
                tangent=unit(np.gradient(pts,axis=0))
                axis=unit(np.cross(Z,tangent))
                u=np.array([-1,-.82,0,.83,1])
                blade=pts[:,None,:]+axis[:,None,:]*wid[:,None,None]*u[None,:,None]+Z*(1.26-abs(u))[None,:,None]*wid[:,None,None]*.36
                m.grid(blade,mixed('103557','23e6df',t[:,None,None]**1.36),'jewel')
                m.grid(blade-Z*.36,grad(mid,'83effc',16),'metal',flip=True)
                for k in [0,4]:
                    m.pipe(blade[:,k],[.31,.62,.42,.046],gold if not k else pale,'edge',6)
                m.pipe(blade[:,2],[.45,.57,.31,.03],pale,'glow',6)
                leaf([p+Z*2,midpt+Z*2,lerp(midpt,tip,.26)+Z*1.77],2.2,mid,trim)
                leaf([p+Z*2,p+V(12,-1.3,2.62),midpt+Z*2.41],1.63,gold,trim)
            m.pipe([root,[21,147,-16.7],[32,162,-18],[40,182,-23],[43,199,-29]],[2.56,3.46,2.93,1.62,.04],gold,'metal',10,19)
            setting(V(29,154,-12.95),4.43,8.61)
        elif toon:
            for j in range(3):
                p=V(14.9,143-j*2.28,6.21)
                leaf([p,p+V(6.51,1,1),p+V(13.9-j*1.64,6.37-j*1.7,-2)],2.32,green,trim,'silk')
            flower(V(18.7,141,8),2.57,pale)
        else:
            for i in range(3):
                p=V(17+1.62*i,141-i*3.74,-.23)
                m.ell(p,[7.73,4.77,7.96],mixed(brown,'2d2012',i*.17),'leather',18,10,rot(Z,-19))
                a=np.linspace(-.79,3.33,26)
                edge=p+np.stack([7.71*sin(a),-2.69*sin(a)-1.11,7.84*cos(a)],1)
                m.pipe(edge,.34,'c08142','leather',7,side=Y)
                for q in edge[3:-2:4]:m.ell(q,[.43]*3,gold,'metal',8,5)
        m.transform=origin

def quiver():
    m.group('Quiver','Chest')
    a=V(5.5,100,choose(-27,-26,-30));b=V(-20.33,146,-17.6)
    m.pipe([a,lerp(a,b,.11),lerp(a,b,.89),b],[4.5,4.91,6.72,7.19],brown if wood else base,'leather',22)
    for t,r in [(.04,5.21),(.15,5.68),(.79,6.94),(.91,7.42),(1,7.84)]:
        sleeve_band(a,b,t,r,1.48,gold)
    sleeve_band(a,b,1.021,6.67,.37,'241512','leather')
    for j in range(3):
        start=lerp(a,b,.26+j*.201)
        setting(start-Z*(5.72+j*.53),2.4,4.11,green,rot(Z,29)@rot(Y,180))
    for j in range(6):
        angle=tau*j/6
        begin=b+V(4.41*cos(angle),1.04*cos(angle),4.34*sin(angle))
        end=begin+V(-11.3+5*cos(angle),24+3.24*sin(2*angle),3*sin(angle))
        m.bar(begin,end,.36,choose(trim,'d69b52','ffddb3'),'horn')
        for s in signs:
            u=unit(np.cross(Z,end-begin))*s
            feather=np.array([lerp(begin,end,.61),lerp(begin,end,.84)+u*.91,lerp(begin,end,.969)+u*1.6])
            leaf(feather,1.08,choose(pale,'cc5939','ff6350') if j%2 else 'fff1cc',None,'silk',.32,7)
        sleeve_band(begin,end,.972,.58,.78,trim)

def longbow():
    m.group('Longbow','Bow')
    p=arm[1][3]
    m.bar(p-Y*14,p+Y*14,1.62,brown,'leather',14)
    for j in range(-7,8):
        y=j*1.34
        m.pipe([p+V(-1.42,y-.51,.56),p+V(0,y,1.69),p+V(1.42,y+.51,.56)],.174,'edb277','leather',6,6)
    ends=[]
    for s in signs:
        m.transform=np.diag([1,s,1]),p
        if wood:
            pts=[[0,8,0],[.4,21,0],[.34,36,0],[-4.31,52,0],[-13,71,0],[-13.4,80,0],[-11.46,85,0]]
        elif royal:
            pts=[[0,8,0],[3.85,17,0],[6.22,30,0],[3,42,0],[-10.4,61,0],[-12.3,71,0],[-8.86,78,0]]
        else:
            pts=[[0,8,0],[2.4,18,0],[2.95,32,0],[-1,44,0],[-10,56,0],[-11,62,0],[-8,68,0]]
        path=curve(pts,33)
        ends.append(p+path[-2]*V(1,s,1))
        m.pipe(path,[1.8,2.33,1.6,1.34,.93,.72,.23] if wood else [2.08,3.54,3.04,2.18,1.65,1.31,.17],
               choose(mid,'905530',pale),choose('metal','horn','horn'),12,side=Z,depth=1.19)
        for d in signs:
            axis=unit(np.cross(Z,np.gradient(path,axis=0)))
            edge=path+axis*d*np.linspace(2.39 if wood else 3.74,.39,len(path))[:,None]
            m.pipe(edge,[.33,.52,.26,.062] if wood else [.64,.95,.63,.11],trim if d==1 else gold,'edge',7)
        for j in [0,2]:
            sleeve_band(path[j],path[j+1],.46,2.38 if wood else 3.24,1.35,gold)
        if wood:
            for j in [6,13,24,29]:
                sleeve_band(path[j-1],path[j+1],.5,2.68-j*.052,1.68,'462117','leather')
                sleeve_band(path[j-1],path[j+1],.5,2.77-j*.052,.38,gold)
        else:
            for i in range(3):
                q=V(3.4,17+i*4.27,1.1+i*.46)
                end=q+V(13.3-2.96*i,12+5.18*i,-2)
                leaf([q,q+V(7.32-i*1.46,4.1+3*i,.47),end],2.93-i*.3,gold if royal else green,trim)
                leaf([q+Z,q+V(7.32-i*1.46,4.2+3*i,1.49),end+Z],1.54,green if royal else pale,trim,'jewel')
            arc=[[-.8,14,1],[-5,21,1.34],[-4.5,29,1],[2,39,0]]
            m.pipe(arc,[.14,1.16,.71,.03],gold,'metal',9,16)
            setting(V(2.77,23.83,3.7),4.34,8.16)
            leaf([[-8,54,1],[-14,64,.64],[-7,76 if royal else 69,0]],1.78,gold,trim)
            setting(V(-10,58,1.72),1.89,3.88)
        m.transform=origin
    m.bar(*ends,.109 if wood else .16,'ffe5b2' if wood else pale,'silk' if wood else 'glow',7)
    if toon:
        flower(p+V(3,12,3.33),3,'fc5a54')
        for i in range(2):
            line=p+curve([[4,12,3],[12,6,2],[14,-3,1],[21,-15-i*6,1],[18+i*6,-29-i*6,2]],20)
            m.pipe(line,[.17,.54,.36,.21],'fa5043','silk',8,side=Z,depth=4)
            setting(line[-1],1.63,2.57,pale)

def build(i):
    global m
    palette(i)
    m=Model(names[i])
    rig()
    head()
    if royal:
        import celestial
        import sys
        celestial.sculpt(sys.modules[__name__])
    else:
        hairdo()
        bodice()
        skirt()
        mantle()
        legs()
        arms()
        wings()
        quiver()
        longbow()
    if wood:
        # Bake natural tonal variation in the colour attribute for the ranger.
        for surfaces in m.groups.values():
            for material in ('leather','cloth','horn'):
                for p,no,cl,*_ in surfaces.get(material,[]):
                    x,y,z=p.T
                    mottling=sin(127*x+84*y)*cos(161*z-55*y)+sin(271*x+160*z)*cos(389*y)
                    cl*=np.clip(.84+.076*mottling+.06*sin(29*x+30*y),.61,1)[:,None]
    idle={'Spine':lambda t:(1.24*sin(t*tau),0,0),
          'Chest':lambda t:(.52*sin(t*tau),1.39*sin(t*tau),0),
          'Neck':lambda t:(-.69*sin(t*tau),-1.76*sin(t*tau),0),
          'Head':lambda t:(-.72*sin(t*tau),-2.57*sin(t*tau),.77*sin(t*tau*2)),
          'Mantle':lambda t:(2.12*sin(t*tau*2),.87*sin(t*tau),0),
          'Forearm.L':lambda t:(1.3*sin(t*tau),0,1.31*sin(t*tau)),
          'UpperArm.R':lambda t:(-1.67*sin(t*tau),0,.6*sin(t*tau)),
          'Hand.L':lambda t:(0,1.86*sin(t*tau),-.97*sin(t*tau))}
    if royal:
        for k in ('Forearm.L','UpperArm.R','Hand.L'):del idle[k]
        idle['Mantle']=lambda t:(1.47*sin(t*tau),.82*sin(t*tau),0)
    m.write(OUT/(names[i]+'.glb'),[('Idle',4,idle)])

if __name__=='__main__':
    for i in range(3):build(i)
