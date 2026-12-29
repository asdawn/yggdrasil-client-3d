"""Head sculpt adapted from the project's sword_pair/model.py portrait surface.
Local origin at the base of the chin. All facial features are geometry.
"""
from geometry import *

def portrait(m):
    female=not m.male
    wood=m.male
    toon=female and m.key!=34
    k=m.key
    skin=m.skin
    rose='e08a77' if female else 'bb644c'
    low=m.hair
    trim=light
    eye_color={38:'309cfb',39:'408ce8',16:'db2433',32:'855746',35:'3987cb',34:'8c553a',
               36:'799955',25:'58849c',37:'b76c39',33:'805943'}[m.key]
    def choose(a,b,c):return c if toon else b if wood else a
    def mixed(x,y,t):return lerp(col(x),col(y),t)
    def grad(a,b,n):return mixed(a,b,np.linspace(0,1,n)[:,None,None])
    H=np.diag([1.01 if wood else .96,1,1.05])
    if k in (36,37):
        yaw,tilt,roll={36:(9,-3,-4),37:(-8,-5,3)}[k]
        H=rot(Y,yaw)@rot(X,tilt)@rot(Z,roll)@H
    if female:
        yaw,tilt,roll={38:(1,-1,-1),32:(-4,1,2.5),16:(2,-2,0),35:(-4,2,-2),39:(5,-1,-5),34:(0,0,0)}[k]
        H=rot(Y,yaw)@rot(X,tilt)@rot(Z,roll)@H
    hh=V(0,146,1.7)
    if k==38:
        H=H@np.diag([1.203,1.075,1.064])
        hh=V(0,143.94,1.2)
    m.transform=H,hh
    m.partname('Face')
    # Cheek, jaw and orbital profiles in chin-relative space.
    prof=[[0,.52,1.2,6.05],[.55,2.52,3.1,4.6],[1.45,4.16,5.2,3.03],[2.4,5.14,6.04,2.05],[4.6,6.68,7.42,.90],
          [7.6,7.97,8.91,0],[10.1,8.29,9.38,-.41],[13,8.4,9.81,-.46],[16.1,8.45,9.77,-.77],
          [19,7.8,8.94,-.91],[21,6.4,7.19,-1.1],[22.6,4.23,4.9,-1.3],[23.6,.37,.51,-1.3]]
    if female:
        # Mass at the jaw tapers independently of the temples and skull.
        jaw={34:.95,38:.866,32:.911,35:.911,39:.931,16:.912}[k]
        for row in prof:
            row[1]*=np.interp(row[0],[0,2.5,5,8,13],[1.08,jaw,jaw+.025,.979,1.])
            row[3]+=np.interp(row[0],[0,2.6,6,9],[.28,.15,0,0])
    if k==38:
        # Continuous chin-to-cheek arc, with a small profile at the bridge.
        prof[:6]=[[0,.39,1.12,6.36],[.55,1.73,2.14,5.58],[1.45,3.24,3.82,4.17],
                  [2.4,4.58,5.28,2.88],[4.6,6.74,7.47,1.03],[7.6,7.97,8.93,.05]]
    if wood:
        for row,dx,dz in zip(prof,[0,.39,.89,.68,.48,.17,-.04,0,0,0,0,0],
                             [-.47,-.4,-.22,0,0,.15,.56,0,0,0,0,0]):
            row[1]+=dx
            row[3]+=dz
    face=PchipInterpolator([q[0] for q in prof],[q[1:] for q in prof])
    def bump(x,y,xc,yc,dx,dy):return np.exp(-(((abs(x)-xc)/dx)**2+((y-yc)/dy)**2))
    def detail(x,y):
        return (choose(.78,1.12,.284 if k==38 else .536)*(1.25*bump(x,y,0,8.7,.88,3.6)+1.62*bump(x,y,0,6.62,1.04,.92)+
                  .68*bump(x,y,1.04,6.33,.64,.64))+(.31 if k==38 else .61)*bump(x,y,0,4.12,2.25,1.12)+
                  .35*bump(x,y,4.36,8,2.23,1.62)-.28*bump(x,y,3.35,10.4,2.2,1.2)+.24*bump(x,y,3.7,12.3,2.8,.83)+
                  wood*(.38*bump(x,y,4.81,8.25,2.36,1.53)-.43*bump(x,y,3.42,10.57,2.36,1.27)
                  +.42*bump(x,y,3.45,12.14,2.67,1.32)+.28*bump(x,y,0,1.1,2.56,.93)))
    def sculpt(p,a,y):
        x=p[:,:,0]
        p[:,:,2]+=detail(x,y)*np.maximum(0,cos(a))**.25
        tint=.37*bump(x,y,5,7.85,2.4,1.51)+.31*bump(x,y,0,6.6,1.16,.72)+.45*bump(x,y,3.53,11.57,2.3,1.19)
        if female:tint+=.27*bump(x,y,4.48,7.99,2.5,1.43)+.14*bump(x,y,0,4.03,2.3,1.48)
        if k==38:
            tint=.52*bump(x,y,5.36,7.02,2.06,1.12)+.14*bump(x,y,0,6.62,.87,.72)
        tone=mixed(skin,rose,(tint*np.maximum(0,cos(a)))[:,:,None])
        if k in (36,37):
            jaw=3.24+.105*x*x
            growth=np.clip((jaw-y+.81)*.68,0,1)*np.clip(1.55*cos(a),0,1)
            tone=mixed(tone,low,(growth*(.61 if k==36 else .88))[:,:,None])
        return tone
    def surface(x,y,extra=0):
        rx,rz,off=np.moveaxis(face(y),-1,0)
        return off+rz*np.sqrt(np.maximum(.0,1-(x/rx)**2))+detail(x,y)+extra
    def onface(x,y,e):return np.stack(np.broadcast_arrays(x,y,surface(x,y,e)),-1)
    m.loft(prof,skin,'skin',96,81,sculpt)
    for side in signs:
        m.partname("Ears")
        m.transform=(H@np.diag([side,1,1]),hh)
        if k==38:
            m.ell([8.12,8.85,.06],[1.05,2.53,1.29],skin,'skin',6,4)
            m.partname('Eyes')
            m.draw_eye(onface,side)
            continue
        m.ell([8.22,8.85,.06],[1.18,2.68,1.41],skin,'skin',16,14,rot(X,-12))
        m.ell([8.96,9.25,.55],[.58,1.79,.93],mixed(skin,rose,.65),'skin')
        m.pipe([[8.68,7.71,1],[9.36,9.48,1.18],[9.07,11,.29],[8,10.22,-1]],
               [.16,.36,.32,.15],skin,'skin',8,15)
        if female and m.key!=34:
            m.ell([8.92,6.95,1.29],[.49,.51,.43],trim,'edge')
            m.ring([8.98,6.24,1.48],(.57,.86),.119,gold,Z,14)
            m.gem(V(9.02,5.03,1.56),.46,.94,{38:'2182bf',39:light,16:ruby,32:'469184',35:'8eb5ef'}[k])
        if m.key==37 and side==-1:
            m.partname('Eyepatch')
            m.ell(onface(3.48,10.55,.33),[2.86,2.02,.68],'34242b','leather',24,14,rot(Y,22)@rot(Z,12))
            m.pipe([[7.93,9.44,3.79],[6.3,9.7,6.6],[3.5,10.7,9.27],[0,13.2,9.68],
                    [-4.1,15.7,8.55],[-7.2,17.5,4.7]],.32,'38252a','leather',8,24)
            continue
        m.partname('Eyes')
        # Almond-shaped sclera and iris conform to the surface, including the eyelid tilt.
        ex=3.46 if toon else 3.30;ey=choose(10.14,10.45,9.99)
        ew=choose(1.94,1.82,2.35);eh=choose(1.0,.79,1.50)
        tilt=.23 if wood else .165
        if toon:
            eh,tilt={38:(1.49,.066),39:(1.43,.06),32:(1.28,.138),35:(1.235,.34),16:(1.20,.278)}[k]
            ew=2.18 if k in (32,16) else 2.27
        if female:
            xx=np.linspace(1.31,6.26,24)
            arch={35:.32,16:.24,32:-.06,34:.25,39:-.18,38:-.25}[k]
            t=np.linspace(0,1,len(xx))
            yy=ey+eh+1.44+arch*(2*t-1)+.44*sin(t*pi)-.17*t*t
            m.pipe(onface(xx,yy,.106),[.039,.18,.178,.114,.012],mixed(low,'311524',.44),'hair',9,side=Y,depth=.51)
        if k==39 and side==1:
            u=np.linspace(-1,1,27)
            lash=onface(ex+ew*u,ey-.12+.56*(1-u*u)+.22*u,.134)
            m.pipe(lash,[.035,.133,.162,.197,.058],'462a42','ink',8,side=Y)
            m.pipe(lash+Y*.52,[.019,.046,.018],'bf7d7c','skin',6,side=Y)
            for p in lash[-5::2]:
                m.pipe([p,p+V(.49,.21,-.08),p+V(.81,.59,-.12)],[.129,.076,.006],'402135','ink',6)
            continue
        def eye(u,v,extra):
            x=ex+ew*u
            y=ey+tilt*u+eh*v
            return onface(x,y,extra+.54*(1.-.72*u**2-.45*v**2))
        def top(u):return np.maximum(0,1-u**2)**.81
        def bottom(u):return -.7*top(u)
        u=np.linspace(-1,1,25)
        v=np.linspace(0,1,10)[:,None]
        m.grid(eye(u,lerp(bottom(u),top(u),v),.07),grad('ffe8d5','fcfaf5',10),'eye')
        # Restrict the iris to the eye opening.
        radius=choose(.91,.79,min(1.35,eh*.98))
        ix=np.linspace(-.999,.999,22)
        iu=(radius*ix-.14)/ew
        h=radius*np.sqrt(1-ix**2)/eh
        iz=lerp(np.maximum(.11-h,bottom(iu)),np.minimum(.11+h,top(iu)),np.linspace(0,1,19)[:,None])
        d=np.sqrt(ix**2+((iz-.11)*eh/radius)**2)
        iris=mixed('1c101d',eye_color,np.clip(.49-.78*iz,0,1)[:,:,None])
        if female:
            iris=lerp(iris,rgb('f2e6ae'),(.34*np.exp(-((iz+.50)/.146)**2))[:,:,None])
        iris=lerp(iris,rgb('172234'),np.clip((d-.76)*4.9,0,1)[:,:,None])
        iris=lerp(iris,rgb('10112a'),np.clip((.54-d)*13,0,1)[:,:,None])
        m.grid(eye(iu,iz,.122),iris,'eye')
        for q,b,r in [(-.28,.48,.22),(.5,-.3,.096)]:
            m.ell(eye((q*side*radius-.14)/ew,b,.185),[r*radius,r*radius,.071],'ffffff','light',10,8)
        upper=eye(u,top(u),.14)
        upper=np.vstack([upper,onface(ex+ew+(.32 if wood else .72),ey+(.38 if wood else .9),.18)])
        m.pipe(upper,choose([.035,.118,.145,.18,.025],[.025,.067,.095,.128,.018],[.038,.13,.17,.235,.017]),ink,'ink',7,side=Y,depth=.63)
        m.pipe(eye(u,bottom(u),.135),[.01,.052,.065,.097,.12] if wood else [.01,.018,.027,.054,.109],ink,'ink',6)
        m.pipe(eye(u*.87,top(u*.87)+.4,-.025),[.02,.086,.015],mixed(rose,ink,.37),'skin',6)
        for j in range(0 if wood else 3):
            p=upper[-j-3]
            m.pipe([p,p+V(.43,.19,.05),p+V(.68,.54+j*.08,.02)],[.106,.068,.007],ink,'ink',5)
        xx=np.linspace(1.16,6.33 if wood else 6.67,16)
        yy=ey+eh+1.32+.55*sin(np.linspace(-.7,2.82,len(xx)))
        if wood:
            yy=ey+1.33+.16*(xx-1)+.52*sin(np.linspace(-.43,3.52,len(xx)))
            if k==36:yy+=.31*side-.19
            brow=[.14,.43,.39,.23,.018] if k in (36,37) else [.05,.29,.26,.15,.015]
            m.pipe(onface(xx,yy,.095),brow,mixed(low,'311524',.36),'hair',8,side=Y,depth=.48)
        if not toon:
            xx=np.linspace(.5,1.28,8)
            m.pipe(onface(xx,6.08+.12*sin(np.linspace(0,3.1,8)),.034),[.013,.073,.01],'8b4132','skin',6)
    m.transform=H,hh
    m.partname("Lips")
    u=np.linspace(-1,1,31)
    x=u*choose(2.38,2.59,{38:2.43,39:2.25,32:1.99}.get(k,1.93))
    y=3.87+(.45 if m.key in (38,36,39) else .10 if wood else .24)*u**2-.045*cos(2*np.pi*u)
    if female:
        smile={35:.10,16:.045,39:.58,32:.39,38:.46,34:.27}[k]
        y=3.98+smile*u**2-.043*cos(1.87*pi*u)+(.098*u if k in (39,32) else 0)
    if k==38:
        m.draw_smile(onface)
        m.draw_hair()
        m.transform=np.eye(3),V(0,0,0)
        return
    for s in signs:
        lip=y+s*(1-u*u)*(.385 if s<0 else .312-.11*cos(2.41*np.pi*u))*(.65 if wood else .91)
        yy=lerp(y,lip,np.linspace(0,1,6)[:,None])
        m.grid(onface(x,yy,.049+.16*(1-u*u)*sin(np.linspace(.3,3.04,6)[:,None])),
               choose('c04f50','b75a50','ee826e') if s==1 else rose,'skin',flip=s==-1)
    m.pipe(onface(x,y,.171-.055*u*u),[.006,.048,.063,.05,.008],'742c36','ink',6)

    m.transform=H,hh
    hair(m)
    m.transform=np.eye(3),V(0,0,0)


def swept(m,path,width,tone=.0,thick=.63,across=X):
    """Sculpt a flattened, convex lock with a pair of irregular glints along it."""
    t=np.linspace(0,1,20)[:,None]
    q=curve(path,len(t))
    tangent=unit(np.gradient(q,axis=0))
    normal=unit(np.cross(tangent,across))
    if normal[:,2].mean()<0:normal=-normal
    lateral=np.cross(normal,tangent)
    w=width*PchipInterpolator([0,.22,.48,.66,.85,1],[.46,.84,1,.82,.45,.015])(t)
    a=np.arange(16)[None,:]*tau/16
    depth=thick*w**.74
    p=q[:,None,:]+(w*sin(a))[...,None]*lateral[:,None,:]+(depth*cos(a))[...,None]*normal[:,None,:]
    highlight=np.exp(-((t-.39-.043*sin(a))/.098)**2)
    color=mix(m.hair,m.shine,np.clip(tone+.32*highlight+.18*cos(a)**4+.11*sin(3*a+t*1.9),0,1))
    m.grid(p,color,'hair',True,True)
    for v in [-.47,.21]:
        offset=v+t*.22
        ridge=q+lateral*(w*offset)+normal*depth*np.sqrt(1-offset*offset)
        m.pipe(ridge,(w*.025).ravel(),mix(m.hair,m.shine,.62 if v>0 else .19),'hair',5)

def fringe(m):
    # Each tuple gives root, sweep, tip x, tip height and half width.
    layouts={
       32:[(-3,-6.09,-6.08,9.53,1.38),(-2,-4.24,-3.3,12.87,1.43),(-1.89,-2.86,-.44,12.73,.88),
           (-.36,1.84,1.54,14.42,1.31),(.84,3.08,6.32,10.96,1.68),(2.06,5.43,7.01,7.48,1.7)],
       16:[(-3,-6.64,-7.15,8.88,1.69),(-2.21,-4.93,-5.99,11.67,1.83),(-.1,-2.38,-3.45,12.01,1.6),
           (.97,-.52,-.96,10.96,1.44),(1.6,1.49,3.5,13.72,1.82),(3.31,3.91,4.8,12.11,1.41),(4.34,6.17,6.3,9.14,1.55)],
       35:[(-3,-6.22,-7.54,9.39,1.83),(-2,-4.13,-3.91,13.72,2.11),(-.49,-2.28,.29,11.43,2.03),
           (.33,.94,1.11,9.87,1.86),(1.35,2.74,4.61,11.82,1.8),(3,4.29,6.29,10.97,1.55),(4.47,6.91,7.25,8.16,1.49)],
       39:[(-3.27,-6.39,-7.23,7.71,1.6),(-2.88,-4.64,-4.9,12.89,1.46),(-2.65,-3.42,-1.38,13.14,1.55),
           (-1.4,-1.22,.67,10.75,1.53),(.11,1.01,3.23,12.23,1.69),(2,4.45,5.52,10.33,1.83),(3.61,6.53,6.92,7.72,1.6)]}
    for i,(x,u,v,y,w) in enumerate(layouts[m.key]):
        def front(x):return 10.04*np.sqrt(max(.12,1-(x/9.33)**2))
        a=x*.31+u*.69
        swept(m,[[x*.54,23.47,.17],[a*.8,21.74,5.46-1.43*(u/8)**2],
                [u,17.51,front(u)-.28],[.65*u+.35*v,lerp(17.51,y,.54),front(.65*u+.35*v)+.11],
                [v,y,front(v)+.43] ],w,.062*(i%3),.56)
    for d in signs:
        long=m.key in (32,39)
        swept(m,[[6.47*d,18,4.8],[7.91*d,13.34,5.9],[8.04*d,8.96,5.18],
                 [7.52*d,4.59,6.01],[d*(8.68 if long else 6.15),-4 if long else 1.7,7.95]],1.46,.12)
        swept(m,[[7.13*d,15.68,3.82],[8.71*d,11.22,3.76],[9.04*d,6.91,3.59],
                 [d*9.98,1.55,5.2],[8.23*d,-2.52+d,6.8]],.94,.02)
        if m.key in (32,35,39):
            swept(m,[[8.55*d,10.61,2.16],[9.3*d,1.2,2.86],[9.98*d,-5.21,5.71],
                [8.38*d,-11.12,9.41],[9.27*d,-16.86,11.51],[7.3*d,-20+d,12.58]],.99,.11)

def hair(m):
    k=m.key
    m.partname('Hairline')
    # Scalp from nape, up behind ears to temples, receding forehead in older men.
    a=np.arange(48)[None,:]*tau/48
    t=np.linspace(0,1,18)[:,None]
    start=8.5+6.9*cos(a)+.7*sin(a*3+.7)
    if k==33:start+=6.2*np.maximum(0,cos(a))
    if k==34:start+=1.3*cos(a)**4
    f=np.arcsin(np.clip((start-12.5)/11.7,-.94,.99))
    v=f+(1.566-f)*t
    y=12.5+11.93*sin(v)
    contour=PchipInterpolator([0,4,7,10,13,16,19,21,22.6,23.6,24.43],[
        (5,6),(7.7,8.3),(8.34,9.6),(8.69,10.14),(8.94,10.66),(8.95,10.43),
        (8.37,9.65),(7.31,8.36),(5.52,6.39),(3.87,4.49),(.18,.28)])
    rx,rz=np.moveaxis(contour(y),-1,0)
    m.grid(xyz(rx*sin(a),y,-1.+rz*cos(a)),
           mix(m.hair,m.shine,.21*(sin(15*a+v*.9)+1)*.5),'hair',True)
    if k in (36,37):
        m.headgear()
        return
    m.partname('Fringe')
    if k==34:
        for d in signs:
            with m.at([0,0,0],np.diag([d,1,1])):
                for i in range(5):
                    u=.83*i
                    swept(m,[[-.23,18.6+u,8.04-u*.69],[3.99,16.86+u,8.42-u*.46],
                        [7.68,12.38+u,4.81-.15*u],[8.7,10.75+u,.23-u*.36],
                        [7.2,9.72+u*.25,-6],[3,7.5,-11]],1.36,.041*(i%2),.87,Y)
                m.lock([[7.47,14.52,4.26],[8.26,11.12,3.96],[7.92,9.61,3.88],[8.02,8.11,3.34]],.42)
    elif m.male:
        for d in signs:
            with m.at([0,0,0],np.diag([d,1,1])):
                if k!=33:
                    for i in range(5):
                        u=i*.96
                        m.lock([[-.28,16.7+u,9.38-u*.59],[4.6,16.2+u,8.14-.58*u],
                            [7.49,13.42+u,4.78-.23*u],[8.38,11.4+u,.14-u*.7],
                            [7.8,10+u*.4,-5.4],[4.2,8,-9.1]],
                            [1.05,1.34,1.3,1.2,.8,.4],mix(m.hair,m.shine,.045*(i%3)),side=Y,depth=.86)
                if k!=34:
                    for i in range(5):
                        x=7.7-.27*i
                        m.lock([[x,14.7,3-i*2],[x+1.06,10.5,2-i*2],
                            [x+.33,7.4,1-i*2],[x+1.1,5-i*.32,-2-i*2]],[1,1.45,1.31,.08],side=Z)
    else:
        fringe(m)
    if k==34:
        m.partname('Chignon')
        m.ell([0,6.45,-10.81],[6.1,4.81,5.12],m.hair,'hair',22,16)
        for i in range(-3,4):
            f=i*.82
            m.lock([[-4.8,7.3+f,-12],[-3.7,6.58+f,-14.58+f*f*.17],
                [.7,6.28+f,-15.81+f*f*.12],[4.5,6.8+f,-14.01+f*f*.15],[5,8.42+f,-11.78]],
                .72,mix(m.hair,m.shine,.03*(i%3)),side=Y)
        m.partname('Lace_cap')
        a=np.linspace(0,tau,57)[None,:]
        t=np.linspace(.009,1,16)[:,None]
        e=t*1.42
        p=xyz((10.5+.26*cos(16*a))*sin(e)*sin(a),14.3+11.74*cos(e)+sin(e)*(4.84*cos(a)-1.3),
              -3.51+11.65*sin(e)*cos(a)-1.44*sin(e)*np.maximum(0,cos(a))**3)
        m.grid(p,pearl,'cloth',flip=True)
        m.pipe(p[-1],.52,'e7d4c3','silk',7,side=Y)
        m.pipe(p[-1]+Y*.83,.29,ivory,'silk',7,side=Y)
        r=np.linspace(-1.48,1.48,121)
        t=np.linspace(0,1,8)[:,None]
        c=cos(r)
        q=xyz((10.39+1.28*t)*sin(r),13.36+5.96*c+2.18*t+.53*t*cos(39*r),
            -4.2+11.9*c+1.19*t*cos(39*r)+1.09*t)
        m.grid(q,pearl,'silk')
        m.pipe(q[-1],.17,ivory,'silk',6,side=Y)
    else: coiffure(m)


def coiffure(m):
    k=m.key
    m.partname('Tresses')
    if k in (25,16,39,35,32):
        if k==35:
            d=1
            start=V(4*d,17,-7)
            for i in range(11):
                u=(i-5)/5
                m.lock([start,[d*10+3*u,16.3,-11.3+u*1.3],[d*14+u*7,-2,-15.7-1.72*cos(i)],
                        [d*12+u*8,-17,-21.2-2.71*sin(i)],[d*15+u*7,-27,-19.2+2.5*cos(i)],
                        [d*12+u*8,-37+5*cos(i*.8),-18+3*sin(i)]],[2,3.14,3.08,2.92,1.93,.1],
                       mix(m.hair,m.shine,.24*(i%3)),depth=1.22,n=21)
        elif k==32:
            for d in signs:
                m.ell([d*8,17,-4],[4.26,5.28,4.49],m.hair,'hair',20,13)
                for i in range(3):
                    m.ring([d*8,17,-4+i*.85],(3.52,4.47),.93,mix(m.hair,m.shine,.15*i),Z,24,'hair')
                m.ring([d*9.38,14.27,-4.26],(3.2,3.44),.54,'9892d3',Y)
                for j in range(5):
                    u=j-2
                    m.lock([[d*8,16,-5.1],[d*(10+u),5,-7.34],
                      [d*(15+u),-5,-11.41],[d*(20+u*1.63),-15,-15.3-u],
                      [d*(18+u),-33,-17+u*1.17],[d*(15+u),-44+4*sin(j),-13.9]],
                      [1.13,2.81,2.35,2.2,1.76,.1],mix(m.hair,m.shine,.17*(j%3)),depth=1.13,n=21)
                for i in range(5):
                    a=i*tau/5
                    m.ell([d*10.2+1.23*cos(a),15.01+1.23*sin(a),1.11],[.96,1.03,.75],'d9ceff','silk',10,7)
                m.ell([d*10.2,15,1.8],[.83]*3,gold,'metal')
        else:
            for i in range(15):
                u=(i-7)/7
                length={25:24,16:48,39:42}[k]-u*u*5+2.8*cos(i*2.4)
                m.lock([[u*6.97,17,-6.23+u*u*4],[u*9.55,6.01,-9.51+u*u*6.1],
                       [u*13.8+.65*sin(i),-6,-13.57+u*u*4.6+sin(i)*1.8],
                       [u*17.37+1.36*cos(i),-length*.51,-17.2+2*sin(i)],
                       [u*18-2.3*sin(i),-length*.8,-20+3*cos(i)],
                       [u*14.3+3.62*cos(i),-length,-16.61+sin(i)]],
                       [1.9,2.67,3.41,3.45,2.72,.07],mix(m.hair,m.shine,.15*(i%4)),depth=1.08,n=22)
            if k in (25,16):
                for s in signs:
                    m.lock([[s*7,15.3,3],[s*9.28,6,4.06],[s*10.19,-3,5.76],[s*11.47,-10,9.46],
                           [s*13,-19,9.5]],2.36,depth=.89)
    if k==39:
        m.partname('Indigo_veil')
        # Open arch in front with the rolled veil running behind the ears.
        a=np.linspace(-pi/2,pi/2,97)[None,:]
        t=np.linspace(0,1,28)[:,None]
        def hood(t):
            return xyz((11.48+2.61*t)*sin(a),8.46+16.27*cos(a)-20.23*t**2+3.12*sin(t*pi)*cos(a),
                      -2.18+8.47*cos(a)-19.38*t+4.64*cos(a)*np.exp(-23*t*t))
        p=hood(t)
        m.grid(p,'46387a','silk')
        m.pipe(p[0],.43,gold,'edge',7,side=Z)
        m.pipe(p[1],.21,light,'edge',7,side=Z)
        a=np.linspace(-1.44,1.44,139)[None,:]
        t=np.linspace(0,1,8)[:,None]
        q=hood(0)+xyz(-sin(a)*t*(1.62+.47*cos(27*a)),
                      -cos(a)*t*(2.32+.71*cos(27*a)),t*(.72+.92*sin(27*a)))
        m.grid(q,pearl,'silk')
        m.pipe(q[-1],.21,'f1d291','silk',7,side=Z)
        m.loft([[-17,13.33,4.12,-18.23],[-9,14.84,6.25,-15.79],[3,12.38,8.72,-9.56],
               [15,11.84,9.81,-6.57],[21.4,9.12,8.02,-4.51],[24.28,5.7,5.36,-2.02],
               [25.43,.27,1.25,-.48]],'46387a','silk',44,32)
        m.ring([0,-16.94,-18.3],(13.36,4.12),.44,gold)
    if k in (25,35):
        m.partname('Hat')
        c={25:'545766',35:'272843'}[k]
        with m.at([0,15.85,0],rot(Z,{25:6,35:12}[k])):
            if k==25:
                m.loft([[-1,18.7,18.72,-.62],[0,20.32,20.21,-.65],[1.77,12,12.61,-.38],
                 [3.31,10.3,11.5,-1.22],[8.75,8.25,9.45,-2.36],[11.17,6.09,7.37,-3,-2],
                 [13,4.08,4.86,-3.11,-4],[14.27,1.35,2.18,-3,-5]],c,'cloth',36,22)
                m.pipe([[-2,9,-3],[-7.4,10.49,-3.4],[-12,8.8,-4.8],[-16,3.81,-5],[-19.74,3.27,-4.81]],
                      [4.61,3.75,2.38,1.2,.08],c,'cloth',18,21)
                m.ring([0,2.68,-1.17],(11,12),.59,'383949',Y,42,'leather')
            else:
                m.loft([[.32,9.45,10.3,-1],[1.54,10.58,11.1,-1],[4.21,12.31,12.81,-1.71,-1.21],
                     [7.91,11.25,11.46,-1.78,-2.35],[10.4,4,5,-1.33,-2.22]],c,'cloth',30,15)
                m.loft([[.08,10.83,11.86,-.45],[2.98,11.48,12.39,-.62]],'20243e','silk',44)
                m.ring([0,.22,-.45],(10.86,11.91),.22,gold)
                m.ring([0,2.76,-.61],(11.53,12.48),.14,light)
                for i in range(5):
                    a=tau*i/5
                    m.lock([[5,5,10.25],[5+1.35*cos(a),5+1.35*sin(a),10.7],
                            [5+2.59*cos(a),5+2.59*sin(a),10.11]],.59,gold,.36,unit(V(-sin(a),cos(a),0)),9,'metal')
                m.gem([5,5,10.73],.89,1.31,'2a5c91')
    if k==16:
        m.partname('Tiara')
        with m.at([0,18.96,0]):
            m.loft([[-.34,9.83,10.94],[.41,9.79,10.8]],'bd8132','metal',48,caps=False)
            m.ring([0,0,0],(9.8,10.83),.42,gold)
            for s in signs:
                for j in range(9):
                    a=s*(j+.7)*.257
                    start=V(9.8*sin(a),0,10.86*cos(a))
                    tangent=V(cos(a)*s,0,-sin(a)*s)
                    h=2.54 if j==0 else 1.79 if j%2 else .91
                    m.pipe([start,start+tangent+Y*h,start+tangent*2.56],.24,gold,'metal',7,10)
                    m.ell(start+tangent+h*Y,[.38]*3,light,'edge',9,7)
            m.gem([0,1.2,11.27],2.24,4.06,gold,'metal')
            m.gem([0,1.2,12.03],1.34,2.92,ruby)
    if k in (25,33):
        m.partname('Beard')
        size={25:31.5,33:11}[k]
        m.loft([[-size,1.21,1.84,9.12],[-size*.46,5.03,3.15,7.1],[0,6.21,4.64,5.18],
            [3.75,6.58,4.34,4.57],[5.28,5.7,3.86,4.3]],m.hair,'hair',26,17)
        for i in range(-6,7):
            u=i/6
            m.lock([[u*7.93,2.88+4*u*u,8.11-6*u*u],[u*7.48,1.28+2*u*u,9.22-4*u*u],
                   [u*7.19+.62*cos(i),-size*.38,10.33-2*u*u+size*.08],[u*6.8+.48*sin(i),-size*.8+u*u*3,10.58+size*.16],
                   [u*4.33,-size*(1-.51*u*u)-1.73*sin(i*.81),10.94+size*.15]],
                   [1.01,1.53,1.48,1,.01],mix(m.hair,m.shine,.12*(i%4)),depth=1.19,n=16)
        for d in signs:
            m.lock([[0,5.46,10.32],[d*2.16,5.3,10.07],[d*4.74,4.01,9.02],[d*6.55,1.61,7.68]],
               [.38,.84,.74,.05],side=Y,depth=1.12)
