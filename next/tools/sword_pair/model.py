"""Sword study. Build four posed, skinned glTF meshes. Y up, forward +Z, cm."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'elf_archers'))
from mesh import *

v2='--v2' in sys.argv
OUT=Path(__file__).resolve().parents[2]/'models'/('sword_pair_v2' if v2 else 'sword_pair')
names=['01_Warrior_Travel','02_Warrior_Guard','03_Lastiara_Travel','04_Lastiara_Guard']
origin=(np.eye(3),V(0,0,0))
signs=(-1,1)
gold='cd8936'
trim='ffe39a'
brass='98602a'
pearl='fff7eb'
ruby='ae0624'
leather='633b27'
iron='383039'
silver='c6c7d2'

def mix(a,b,u):return np.asarray(a)+(np.asarray(b)-np.asarray(a))*u
def frame(up,normal):
    y=unit(up)
    x=unit(np.cross(y,normal))
    return np.stack((x,y,np.cross(x,y)),1)
def along(q):return q[...,None]
def xyz(x,y,z):return np.stack(np.broadcast_arrays(x,y,z),-1)
def palette(f):
    global style,wood,toon,female,skin,rose,ink,base,mid,hair,low,hi,cloth,shadow
    female,wood,toon=f,not f,False
    style=0 if f else 1
    skin,rose=('ffdbc6','ed9383') if f else ('ecaf84','bf6346')
    ink='311724' if f else '1c1013'
    base,mid=('0b3845','2c7471') if f else ('071932','1e4860')
    hair,low,hi=('eda953','995325','ffdc89') if f else ('22212a','100e18','48434a')
    cloth,shadow=('ebe6e4','9088a0') if f else ('f5e4c9','b1987d')

def choose(a,b,c):return (a,b,c)[style]
def mixed(a,b,t):return lerp(col(a),col(b),t)
def grad(a,b,n):return mixed(a,b,np.linspace(0,1,n)[:,None,None])
def blend(a,b,y1,y2):
    def weights(p):
        t=np.clip((p[:,1]-y1)/(y2-y1),0,1)
        return {a:1-t,b:t}
    return weights

def leaf(pts,w,c,vein=None,mat='metal',d=.26,steps=11,side=Z):
    line=curve(pts,steps)
    t=np.linspace(0,1,steps)
    a=(.025+.975*sin(t*np.pi)**.75)*(1.22-.5*t)*w
    m.pipe(line,a*d,c,mat,n=8,side=side,depth=1/d)
    if vein is not None:m.pipe(line+side[:,None].T*a[:,None]*d,[.1,max(.11,w*.09),.018],vein,'edge',6)
def head():
    global H,hh
    H=rot(Y,3 if not guard else -5)@rot(X,1.4 if not female else 0)*(.947 if female else 1)
    hh=V(0,146 if female else 154,2.1)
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
        return (choose(.79,1.16,.47)*(1.25*bump(x,y,0,8.7,.88,3.6)+1.62*bump(x,y,0,6.62,1.04,.92)+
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
        m.ell([8.22,8.85,.06],[1.18,2.68,1.41],skin,'skin',16,14,rot(X,-12))
        m.ell([8.96,9.25,.55],[.58,1.79,.93],mixed(skin,rose,.65),'skin')
        m.pipe([[8.68,7.71,1],[9.36,9.48,1.18],[9.07,11,.29],[8,10.22,-1]],
               [.16,.36,.32,.15],skin,'skin',8,15)
        if female:
            m.ell([8.81,6.94,1],[.44,.47,.42],trim,'edge')
            m.gem(V(8.81,5.94,1.16),.44,.84,ruby)
        # Almond-shaped sclera and iris conform to the surface, including the eyelid tilt.
        ex=3.52 if toon else 3.34;ey=choose(10.14,10.45,9.99)
        ew=choose(2.18,1.97,2.47);eh=choose(1.19,.81,1.72)
        def eye(u,v,extra):
            x=ex+ew*u
            y=ey+(.31 if wood else .28)*u+eh*v
            return onface(x,y,extra+.54*(1.-.72*u**2-.45*v**2))
        def top(u):return np.maximum(0,1-u**2)**.81
        def bottom(u):return -.7*top(u)
        u=np.linspace(-1,1,25)
        v=np.linspace(0,1,10)[:,None]
        m.grid(eye(u,lerp(bottom(u),top(u),v),.07),grad('ffe8d5','fcfaf5',10),'eye')
        # Restrict the iris to the eye opening.
        radius=choose(1.09,.77,1.46)
        ix=np.linspace(-.999,.999,26)
        iu=(radius*ix-.14)/ew
        h=radius*np.sqrt(1-ix**2)/eh
        iz=lerp(np.maximum(.11-h,bottom(iu)),np.minimum(.11+h,top(iu)),np.linspace(0,1,27)[:,None])
        d=np.sqrt(ix**2+((iz-.11)*eh/radius)**2)
        iris=mixed('390e1c',choose('ed341b','a85726','00e6dc'),np.clip(.49-.78*iz,0,1)[:,:,None])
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
        for j in range(0 if wood else 3):
            p=upper[-j-3]
            m.pipe([p,p+V(.43,.19,.05),p+V(.68,.54+j*.08,.02)],[.106,.068,.007],ink,'ink',5)
        xx=np.linspace(1.16,6.33 if wood else 6.67,16)
        yy=ey+eh+1.32+.55*sin(np.linspace(-.7,2.82,len(xx)))
        if wood:
            yy=ey+1.33+.16*(xx-1)+.52*sin(np.linspace(-.43,3.52,len(xx)))
            for j in range(18):
                x=1.31+j*.23
                y=np.interp(x,xx,yy)
                m.bar(onface(x,y-.3,.18),onface(x+.39,y+.24,.2),.052,low,'hair',5)
        m.pipe(onface(xx,yy,.095),[.05,.29,.26,.15,.015],mixed(low,'311524',.46),'hair',8,side=Y,depth=.48)
        if not toon:
            xx=np.linspace(.5,1.28,8)
            m.pipe(onface(xx,6.08+.12*sin(np.linspace(0,3.1,8)),.034),[.013,.073,.01],'8b4132','skin',6)
    m.transform=H,hh
    u=np.linspace(-1,1,31)
    x=u*choose(2.3,2.59,1.81)
    y=3.87+(.1 if wood else .27)*u**2-.045*cos(2*np.pi*u)
    for s in signs:
        lip=y+s*(1-u*u)*(.385 if s<0 else .312-.11*cos(2.41*np.pi*u))*(.65)
        yy=lerp(y,lip,np.linspace(0,1,6)[:,None])
        m.grid(onface(x,yy,.049+.16*(1-u*u)*sin(np.linspace(.3,3.04,6)[:,None])),
               choose('c04f50','b75a50','ee826e') if s==1 else rose,'skin',flip=s==-1)
    m.pipe(onface(x,y,.171-.055*u*u),[.006,.048,.063,.05,.008],'742c36','ink',6)
    m.transform=origin


def hairdo():
    m.group('Tresses' if female else 'Raven_Hair','Head')
    m.transform=H,hh
    rng=np.random.default_rng(45)
    def curl(pts,w,normal=Z,thick=.53,light=.2,step=19,side=None):
        line=curve(pts,step)
        t=np.linspace(0,1,step)
        c=mixed(low,hair,(.44+.56*sin(np.pi*t*.93)**.54)[:,None,None])
        c=lerp(c,rgb(hi),light*(.16+.84*sin(t*np.pi*1.51)**8)[:,None,None])
        direction=unit(np.gradient(line,axis=0))
        r=unit(np.cross(direction,normal)) if side is None else side
        sizes=PchipInterpolator([0,.19,.42,.66,.89,1],[.37,.87,1,.78,.31,.012])(t)*w
        m.pipe(line,sizes,c,'hair',10,side=r,depth=thick)
        out=unit(np.cross(r,direction))
        m.pipe(line+out*along(sizes*thick*.945),[.02,.115*w,.05*w,.008],mixed(hair,hi,.42+light),'hair',6,side=r,depth=.32)
    if v2:
        from sculpt_v2 import Hair
        curl=Hair(m,female,low,hair,hi)
    def hairline(p,a,y):
        p[:,:,1]-=(.5-.5*cos(a))**.9*10*np.maximum(0,(25-y)/11)
        return mixed(low,hair,(.26+.5*(y-14)/11)[:,:,None])
    m.loft([[14,9.02,10.38,-1],[16,9.3,10.9,-1.19],[19.1,8.88,10,-1.5],[22.8,6.46,7.56,-1.4],[24.6,3.67,4.17,-1.6],[25.26,.5,.57,-1.43]],hair,'hair',40,21,hairline)
    # Overlapping locks sweep away from the parting.
    for s in signs:
        m.transform=H@np.diag([s,1,1]),hh
        for i in range(12):
            a=.39+i*.236
            d=V(sin(a),0,cos(a))
            b=V(sin(a+.32),0,cos(a+.32))
            w=rng.uniform(1.69,2.32)
            top=V(.6,24.82,-.53)
            stop=8.1+3.31*cos(a)-rng.random()*1.6
            curl([top, V(0,23.5,-1)+d*6,V(0,19,-1)+d*10.05,
                  V(0,14.2,-1)+b*10.39,V(0,stop,-1.2)+b*(9.2 if female else 10+rng.uniform(-1.8,1.2))],w,d,.51,.22)
            if not female:
                end=V(0,15+rng.uniform(-2,2),-1.3)+b*rng.uniform(10.52,13.95)
                curl([top+d*2,V(0,24,-1)+d*6.97,V(0,20,-1)+b*10.95,
                      V(0,16,-1)+b*11.28,end],w*.83,b,.5,.13)
                if i>=5:
                    curl([V(0,17,-1)+d*8,V(0,11,-1)+b*9.73,V(0,6,-.8)+d*8.9,V(0,2+rng.random()*3,-1)+d*10.07],
                         1.86,b,.54,.15)
        for j in range(4):
            x=.55+j*1.83
            shift=.7 if s==1 else -1
            end=11.1+j*.61 if female else 10.8+rng.uniform(-1.96,1.5)
            if v2:
                curl.fringe(s,j)
                continue
            curl([[shift,24,-.1],[shift+x*.42,22,7.46],[x*.8+shift,17.92,10.63-x*.33],
                  [x+shift+1,14.1,10.59-.086*x*x],[x+shift+(3.4 if female else -.54),end,10.46-.096*x*x]],
                  1.88 if female else 1.63,Z,.47,.21)
        curl([[7,17,6],[8,13,5.6],[8.24,9.9,4.7],[7.34,6.43,4.01]],1.62,X)
        if v2:
            curl.temple(s)
        if not female:
            for j in (() if v2 else range(6)):
                curl([[1,23,1-1.3*j],[5+j*.67,23.12-j*.5,6.8-j*2.1],
                      [9.6,18,5.3-j*1.99],[10.67,15.9-j*.44,2.3-j*1.86],
                      [11.49,17-j*.5,-1.7-j*1.8]],1.67,X,.51,.16)
            for j in range(4):
                curl([[0,23,-3*j],[1.28+j,25.15,-1-j*2],[4.3+j,25.6-j*.42,-j*2],
                      [6+j,23.4,-j*2.5],[8+j,22.56-j*.6,-2-j*2]],.87,Z,.64,.21)
            continue
        curl([[4.26,18,7],[7.24,12,6.86],[7.51,5,6.03],[7.37,-1,8.74],
              [9.31,-6.84,9],[9,-10.62,9.85],[7.1,-11,10]],1.27,Z,.54,.19,30)
        curl([[6.2,16,6.37],[8.32,10,6.15],[8.35,4,6],[9.72,-2,6.8],
              [11.1,-6.4,6.17],[10.5,-9,7.42]],.56,Z,.61,.41,24)
        # Gold coronet with overlapping laurel branches and a ruby centrepiece.
        band=[V(11.17*sin(a),18.39+1.29*cos(a*1.72),12.72*cos(a)-1) for a in np.linspace(0,3.14,28)]
        m.pipe(band,1.12,gold,'metal',10,side=Y,depth=.46)
        for h in (-1,1):
            m.pipe(band+h*Y*.91,.24,trim,'edge',7)
        for j in range(6):
            a=.58+j*.264
            p=V(11.58*sin(a),18.6+.82*cos(a*1.72),13.04*cos(a)-1)
            leaf([p,p+V(.45,1.62,-1.1),p+V(.76,2.8+j*.44,-2.38)],1.04,gold,trim,side=unit(V(sin(a),0,cos(a))))
        m.transform=H,hh
    m.transform=H,hh
    if v2 and not female:
        curl.crown()
    if female:
        m.gem(V(0,20.27,11.16),3.21,4.22,gold,'metal',sides=4)
        m.gem(V(0,20.26,11.96),2.29,3.17,trim,'edge',sides=6)
        m.gem(V(0,20.27,12.51),1.84,2.53,ruby,'jewel')
        m.ell([-.53,21.43,13.27],[.34,.51,.21],pearl,'light')
        m.group('Windswept_Hair',blend('Hair','Head',113,146))
        for j in range(25):
            a=(j-12)/12
            k=rng.uniform(-.9,.9)
            end=-35+rng.uniform(-10,4)
            pts=[[a*8,16,-5-5*(1-a*a)],[a*9,5,-9-4*(1-a*a)],
                 [a*12,-3,-17+2*k],[a*16+k*2,-11,-22-4*(1-a*a)+4*k],
                 [a*20-1,-22,-33+4*k],[a*19+k*4,-31,-34+k*5],
                 [a*22+2,end-3,-40+k*3],[a*24,end-.33,-43+6*k]]
            curl(pts,rng.uniform(1.76,2.91),unit(V(a,.21,-1)),.62,rng.uniform(.08,.31),42)
        if v2:
            curl.ringlets()
        for s in (() if v2 else signs):
            for i in range(5):
                curl([[8*s,16,-4],[s*10,7,-8],[s*(11+i),-1,-16-i],
                      [s*(18+i),-11,-19-i*2],[s*(16+i),-19,-28-3*i],
                      [s*(22+i),-24-i,-31-3.01*i],[s*23,-32-i,-28-4*i],
                      [s*20,-37,-34-2.35*i]],.47+i*.153,unit(V(s,.4,-.7)),.61,.32,38)
    m.transform=origin


def law(s):
    return 'L' if s==1 else 'R'
def layout():
    global neck,belt,legs,arms,grip,slant,mouth,scabbard,feet
    neck,belt=(138,111) if female else (145,108)
    legs,arms,feet={},{},{}
    m.bone('Hips',[0,92,0])
    m.bone('Spine',[0,belt,0],'Hips')
    m.bone('Chest',[0,neck-18,0],'Spine')
    m.bone('Head',[0,neck+6,1],'Chest')
    m.bone('Hair',[0,neck+10,-9],'Head')
    m.bone('Mantle',[0,neck,-10],'Chest')
    m.bone('Hem',[0,68,-41],'Mantle')
    m.bone('Skirt',[0,91,0],'Hips')
    for s in signs:
        k=law(s)
        front=s==1
        hip=V(s*(7.3 if female else 8),91,0)
        ankle=V(s*((13.1 if guard else 6) if female else (14 if guard else 6.8)),8,
                (17.5 if front else -17.5) if guard else (25 if front else -24))
        # Heel strike on the leading foot, toe-off on the rear foot.
        pivot=V(0,0,(-4 if female else -3.4) if front else (14 if female else 18))
        yaw=rot(Y,s*(16 if guard else 6))
        foot=yaw@rot(X,0 if guard else (-12 if front else 12))
        basepoint=ankle-Y*8+(yaw-foot)@pivot
        feet[s]=(foot,basepoint)
        ankle=basepoint+foot@(Y*8)
        knee=lerp(hip,ankle,.516)+V(1.3*s,-.6,4.54 if front else (.72 if guard else 3.11))
        legs[s]=hip,knee,ankle
        m.bone('Thigh'+k,hip,'Hips')
        m.bone('Calf'+k,knee,'Thigh'+k)
        m.bone('Foot'+k,ankle,'Calf'+k)
        shoulder=V(s*(15.71 if female else 18.4),neck-1,0)
        elbow=shoulder+V(s*5.3,-29.8 if female else -31.2,3.2 if s==-1 and not guard else -4)
        if s==-1 and guard:
            fist=V(-22.6,108,23.7) if female else V(-25,114,26.6)
            slant=unit(V(.086,.775,.647))
            wrist=fist-unit(fist-elbow)*6.2
            grip=fist
        elif s==-1:
            wrist=elbow+V(-2.5,-19.8,15 if female else 18)
        else:
            wrist=elbow+V(7.56,-23,-6 if not guard else 7)
            elbow+=V(2,-.45,-6 if not guard else 0)
        arms[s]=shoulder,elbow,wrist
        m.bone('Arm'+k,shoulder,'Chest')
        m.bone('Elbow'+k,elbow,'Arm'+k)
        m.bone('Hand'+k,wrist,'Elbow'+k)
    mouth=V(20.1 if female else 22.5,belt-8,6)
    scabbard=unit(V(.102,-.785,-.612))
    if not guard:
        grip=mouth-8*scabbard
        slant=scabbard
    m.bone('Scabbard',mouth,'Hips')
    m.bone('Sword',grip,'HandR' if guard else 'Scabbard')

def legs_feet():
    scale=(.90 if female else .936) if v2 else 1.
    for s,(hip,knee,ankle) in legs.items():
        k=law(s)
        m.group('Legs',blend('Calf'+k,'Thigh'+k,43,54))
        line=curve([knee-Y*1.68,lerp(hip,knee,.5)+Z*1.8,hip],23)
        m.pipe(line,np.array([4.86,5.6,6.96,7.82,7.87])*scale,skin,'skin',22,depth=1.14)
        m.ell(knee+Z*1.89*scale,V(4.52*scale,5.34,4.03*scale),skin,'skin')
        m.group('Footwear','Calf'+k)
        R=frame(knee-ankle,Z)
        # Apply the same radial factor to skin, greaves, their piping and sandal bindings.
        m.transform=R@np.diag([scale,1,scale]),ankle
        length=np.linalg.norm(knee-ankle)
        heights=[-3,1,7,15,24,29,34,length]
        radii=[3.08,3.35,3.19,4.11,5.49,5.83,5.17,4.97]
        leg=PchipInterpolator(heights,radii)
        def calf(y):return -.64*sin(y/length*np.pi)
        m.loft([[y,r,r*1.13,calf(y)] for y,r in zip(heights,radii)],skin,'skin',24,32)
        if female:
            m.loft([[-3,3.8,4.7],[1,3.83,4.56],[7,3.59,4.02],[16,5.4,6.37,-.4],[24,6.38,7.13,-.76],[32,6.41,7,-.65],[35,6.91,7.62,-.4]],silver,'edge',26,23)
            for h,r in [(3,4.2),(32,6.85),(35,7.18)]:
                m.loft([[h-.63,r,r*1.18,-.38],[h+.63,r,r*1.18,-.38]],gold,'metal',28)
            m.pipe([[0,3,4.25],[0,16,6.02],[0,30,6.64],[0,35,7.15]],[.23,.53,.21],pearl,'edge',8,19)
            m.gem(V(0,33,7.93),1.56,3,gold,'metal')
        else:
            # Crossed greave bindings, with a raised edge on each band.
            for direction in signs:
                t=np.linspace(0,1,94)
                angle=direction*t*4.46*np.pi+.73+direction*.54
                radius=leg(1+t*33)+.39
                path=xyz(radius*sin(angle),1+t*33,radius*1.136*cos(angle)+calf(1+t*33))
                m.pipe(path,1.37,'704329','leather',10,side=Y,depth=.255)
                m.pipe(path+Y*1.09+xyz(.25*sin(angle),0,.25*cos(angle)),.116,'aa7245','leather',6)
            for h,r in [(1,4.1),(32,6.17),(34.2,5.96)]:
                m.loft([[h-1.08,r,r*1.14,-.55],[h+.89,r,r*1.14,-.55]],leather,'leather')
            m.ell([s*6.13,33.4,.23],[.35,.96,1],gold,'metal')
        m.group('Footwear','Foot'+k)
        m.transform=feet[s]
        # Horizontal foot sections along the length of the shoe.
        def shoe(rows,c,mat):
            a=np.linspace(0,tau,24,endpoint=False)[None,:]
            z,w,bottom,top=np.array(rows).T[:,:,None]
            m.grid(xyz(w*sin(a),(top+bottom)/2+(top-bottom)*cos(a)/2,z),c,mat,True,True,flip=True)
        if female:
            shoe([[-5,2.8,5,9],[-2.9,3.89,4.6,13],[.6,4,4.34,15],[4,4.42,2.5,11.1],[9,4.78,.64,7],[14.5,4.64,.68,5.22],[18.4,3.22,.86,4.15],[20.03,.43,1.74,3.27]],'e9e1d8','edge')
            shoe([[-5,2.69,4.34,5.56],[0,4,3.8,5.33],[8,4.91,0,1.42],[14.2,4.84,0,1.46],[18.4,3.2,.52,1.86],[20.21,.61,1.49,2.36]],iron,'leather')
            m.loft([[0,2.53,2.09,-2.1],[4.99,3.38,3.1,-1.87]],'493536','leather',10)
            for z,w,y in [(11,4.9,6.45),(3.9,4.56,11.83)]:
                a=np.linspace(-1.8,1.8,26)
                m.pipe(xyz(w*sin(a),y*.57+y*.44*cos(a),z),.57,gold,'metal',8,side=Z,depth=.54)
        else:
            shoe([[-5.29,2.28,.43,2.17],[-3.4,4,0,2.22],[4,4.42,0,2.14],[12,5.67,0,2.16],[18,5.33,0,2.13],[21,3.57,.48,2.03],[21.7,.82,.76,1.94]],'482c20','leather')
            shoe([[-5.03,1.82,2,6.2],[-3.2,3.72,1.84,9],[0,4,1.86,11.32],[5,4.1,1.84,8.53],[12,5.01,1.8,5.81],[16,4.8,1.73,5.36],[17.32,3.72,2,4.74]],skin,'skin')
            for j in range(5):
                m.ell([s*(-3.67+j*1.94),3.37,17.76-.39*j],[1.27-.091*j,1.36-.11*j,3.09-.19*j],skin,'skin')
            for z,w,h in [(1,4.38,11.51),(7.74,4.68,7.8),(14,5.39,5.91)]:
                a=np.linspace(-1.61,1.61,26)
                m.pipe(xyz(w*sin(a),1.86+(h-1.86)*cos(a),z+.32*cos(a)),1.39,leather,'leather',10,side=Z,depth=.29)
            for i in signs:
                m.pipe([[4.24*i,1.9,4],[4.52*i,6.22,2],[3.91*i,11,-1]],1.03,leather,'leather',8,side=Z,depth=.23)
        m.transform=origin


def skirt(dress=None):
    m.group('Pleated_Gown' if female else 'Double_Tunic',blend('Skirt','Hips',59,94))
    def surface(a,t,h=0,outer=0):
        a,t=np.broadcast_arrays(a,t)
        flare=np.maximum(0,t)**.85
        wave=sin(15*a+1.07*t)+.32*sin(30*a+1.56*t+.4)
        extra=h+wave*(.39+1.15*t)+outer*2.64
        length=(89-8*cos(a)+2.8*sin(a*3+.86)+.93*wave if female else
                50-3.31*cos(a)+1.8*sin(4*a+.12)+9*outer*(-.72-.53*sin(3*a))+.57*wave)
        rx=14.31+(17.8 if female else 9.79)*flare+extra
        rz=11.26+(27 if female else 17.04)*flare+extra
        return xyz(rx*sin(a),belt-t*length,rz*cos(a)-t**2*(3 if female else 1))
    if dress is not None:
        dress.skirt(m,surface)
        return
    a=np.arange(192)[None,:]*tau/192
    for j in range(1 if female else 2):
        surf=lambda a,t,h=0:surface(a,t,h,j)
        t=np.linspace(1,0,32)[:,None]
        shade=.12+.27*(1-sin(15*a+t))+.12*sin(30*a+1.56*t)
        m.grid(surf(a,t),mixed(cloth,shadow,along(np.clip(shade,0,.92))),'silk' if female else 'cloth',True)
        width=.076 if female else .104
        for offset in (.005,.039,width+.045):
            m.grid(surf(a,np.array([1-offset,1.011-offset])[:,None],.19),pearl if female else shadow,'silk',True)
        # Woven angular meander at the hem.
        count=44 if female else 36
        trail=[[0,0],[.85,0],[.85,.78],[.33,.78],[.33,.41],[.55,.41]]
        for i in range(count):
            line=np.array(trail)
            m.pipe(surf((i+line[:,0])*tau/count, .953-width*line[:,1],.29),.173,
                   'c6b7ab' if female else 'be9e74','silk',6)
    # Overlapping diagonal skirt panels.
    for s in signs:
        for j in range(2 if female else 1):
            start=.249+j*.35
            t=np.linspace(0,1,47)[:,None]
            w=np.linspace(-1,1,11)
            def panel(t,w):
                a=s*(start+t*(.91+j*.49)+w*(.216-.09*t))
                return surface(a,t*(.969-.24*j-.045*w),.91+j*.42+.23*cos(w*2.7),0 if female else 1)
            m.grid(panel(t,w),mixed(shadow,cloth,along(.54+.35*cos(2*w))),'silk',flip=s==1)
            for border in signs:
                m.pipe(panel(t[:,0],border),.246,gold if j or not female else pearl,'edge',7)
                m.pipe(panel(t[:,0],border*.83),.104,pearl,'silk',6)
            if female:
                z=np.linspace(0,1,65)
                m.pipe(panel(z,.08),.21,'b9a796','silk',6)
                for i in range(3,18):
                    v=np.array([0,.49,.98,.49,0])
                    m.pipe(panel((i+v)/18, V(.16,.55,.16,-.24,.16)),.161,'b2a298','silk',5)
    # Central hanging band finished with a stepped lozenge.
    def sash(t,w):
        a=w*(.225-.063*t)+.07*sin(t*3.8)
        return surface(a,t*(1.034-.05*abs(w)),(2.17 if female else 5.16)+.34*cos(w*2))
    t=np.linspace(0,1,48)
    w=np.linspace(-1,1,14)
    m.grid(sash(t[:,None],w),grad(shadow,cloth,48) if female else mid,'silk',flip=True)
    for u in (-1,-.81,.81,1):
        m.pipe(sash(t,u),.257,'c8ab86' if female else gold,'edge',7)
    for j in range(1,10):
        a=np.array([0,.5,1,.5,0])
        m.pipe(sash((j+a)/10,V(0,.57,0,-.57,0))+.09*Z,.168,pearl if female else gold,'edge',6)
    if not female:
        for s in signs:
            t=np.linspace(0,1,39)
            def fall(t,w):return surface(s*t*1.84,.147+.161*t+w*.053,5.61)
            m.grid(fall(t[:,None],np.linspace(-1,1,8)),base,'silk')
            for b in signs:m.pipe(fall(t,b),.27,gold,'edge')
            for f in np.linspace(.08,.94,13):
                m.ell(fall(f,0),[.61,.68,.6],trim,'metal',8,6)

def mantle(dress=None):
    m.group('Wind_Mantle',blend('Hem','Mantle',49,97))
    def cape(u,t,h=0):
        u,t=np.broadcast_arrays(u,t)
        phase=13.5*u+3.8*t
        f=(1.4+4.68*t)*cos(phase)+sin(phase*2.1)*1.04
        w=(13.02 if female else 18.14)+23.3*t**.73
        x=(w+f*.41+h)*sin(1.46*u)+t*t*5
        y=neck+(3.5 if not female else -1.26)-(121 if not female else 117)*t+6.7*t*sin(7*u+2.9)+3.1*t*cos(15*u)+1.29*u*u
        z=-15.6+12.7*u*u-64*t**1.15+f-h*cos(1.46*u)+4*sin(t*10+u*2)
        return xyz(x,y,z)
    u=np.linspace(-1,1,111)
    t=np.linspace(0,1,66)
    w=u[None,:]
    v=t[:,None]
    m.grid(cape(w,v),mixed(base,mid,along(.56+.29*sin(13.5*w+v*3.8)+.14*v)),'silk')
    # Borders and stitched climbing leaves follow the full 3D fold surface.
    for s in signs:
        for a in (1,.878,.854) if not female else (1,.976):
            m.pipe(cape(s*a,t,.15),.4 if a==1 else .188,mid if female else gold,'silk' if female else 'edge',7)
        if not female:
            def branch(t,q):return cape(s*(.939+q+.022*sin(t*55)),t,.38)
            m.pipe(branch(np.linspace(.06,.98,167),0),.212,gold,'edge',6)
            for f in np.linspace(.09,.961,39):
                h=1 if cos(f*55)>0 else -1
                leaf([branch(f,0),branch(f+.014,.025*h),branch(f+.02,.039*h)],.47,gold,side=s*X,steps=7)
    for t0 in ([1,.987] if female else [1,.98,.938]):
        m.pipe(cape(u,t0,.18),.361 if t0==1 else .232,mid if female else gold,'edge')
    if not female:
        m.pipe(cape(u,.961+.014*sin(u*46),.4),.25,trim,'edge',7)
        for i in range(15):
            u0=(i-7)*.109
            leaf([cape(u0,.936,.3),cape(u0+.019,.913,.4),cape(u0,.884,.26)],.81,gold,side=-Z)
    else:
        # Short outer layer with a cut feathered hem.
        m.group('Feathered_Capelet','Mantle')
        def layer(u,t):
            return cape(u,t*(.468-.116*abs(u)+.018*cos(44*u)),2.52)-Z*2.11
        m.grid(layer(w,v),mixed(base,mid,along(.76+.23*sin(13.5*w+v))),'silk')
        if dress is not None:
            dress.mantle(m,cape,layer)
            return
        m.pipe(layer(u,1),.38,'d1c694','silk')
        for i in range(37):
            a=(i-18)*.053
            leaf([layer(a,.94),layer(a,1),layer(a,1.064)],.87,'c2b98f',mat='silk',side=-Z,steps=8)


def medallion(p,r,normal=Z,gem=None):
    R=frame(Y,normal)
    z=R[:,2]
    for f,w,c in [(0,1,brass),(.13,.93,trim),(.21,.78,gold),(.29,.56,brass)]:
        m.ell(p+z*r*f,[r*w,r*w,r*.22],c,'metal',18,10,R)
    for a in np.arange(10)*tau/10:
        m.ell(p+r*(z*.34+R@V(.691*sin(a),.691*cos(a),0)),[r*.085]*3,trim,'edge',7,5)
    m.gem(p+r*z*.51,.42*r,.587*r,gem or trim,'jewel' if gem else 'edge',R)

def torso(dress=None):
    m.group('Tunic',blend('Spine','Chest',belt,neck-16))
    m.loft([[neck-8,8,6.3],[neck,6.62,6.86],[neck+6,5.61,5.72,.5],[neck+14,6,5.46,.35]],skin,'skin',26,21)
    if dress is not None:
        dress.bodice(m)
    elif female:
        def armor(p,a,y):
            x=p[:,:,0]
            f=np.maximum(cos(a),0)
            p[:,:,2]+=f**2*(3.27*np.exp(-((abs(x)-5.65)**2/31+(y-127.91)**2/18.32)))
            return mixed('928c9e','fff7ec',along(.36+.52*f-.18*sin(5*a)**2+0*y))
        m.loft([[104,13.46,9.8],[112,10.86,8.32],[121,12.71,9.17],[128,15.46,11.39,1],[135,16.21,10],[138,14.85,9.05],[141,7.61,6.93],[146,6.72,6.43]],silver,'edge',60,49,armor)
        for row in [[143,7.01,6.93],[145.3,7.34,7.06],[120,13.06,9.54]]:
            y,x,z=row
            m.loft([[y-.43,x,z],[y+.43,x,z]],gold,'metal')
        for s in signs:
            for off in (0,1.96):
                m.pipe([[0,110+off,8.61],[s*3.8,115+off,8.72],[s*9,119+off,7.01],[s*13.41,123+off,3.2]],
                       .28,'87818b','metal',8,20)
            m.pipe([[0,121,10.42],[s*6.1,119.75,8.67],[s*12,122,6.32],[s*14,133,5.7],[s*11.52,138.36,6]],
                   .34,gold,'edge',8,24)
            m.pipe([[0,122,10.17],[s*6.4,121,9.44],[s*10.16,123,9.86],[s*10.84,130,10.88],[s*9.1,134.82,9.4],[s*10.36,137,7.46]],
                   .31,'fff3d9','edge',8,26)
            m.pipe([[0,133,12.64],[s*4,134.6,11.03],[s*10,136,8.9],[s*13,139,5.84]],.41,gold,'edge',8,20)
        for y,z,r in [(120,10.08,2.04),(115,9,1.4),(135.23,11.28,2.28)]:
            m.gem(V(0,y,z),r,r*1.34,gold,'metal',sides=4)
            m.gem(V(0,y,z+.5),r*.62,r*.88,ruby if y>130 else pearl,'edge',sides=4)
    else:
        def blouse(p,a,y):
            wave=sin(a*12+.14*y)+.3*cos(22*a-.26*y)
            p[:,:,2]+=wave*cos(a)*.84
            p[:,:,0]+=wave*sin(a)*.69
            return mixed(shadow,cloth,along(.68+.22*wave))
        m.loft([[104,15.24,10],[111,14.88,10.74],[115,17.4,13.16],[125,17.34,11.3],[136,19.33,13.37],[144,19,11.41],[148,9,8]],cloth,'cloth',78,38,blouse)
        m.pipe([[0,111,11.5],[.46,121,12.9],[-.96,130,13.55],[0,144,12]],.56,shadow,'silk',8,17)
        for h in [119,123.5,128]:
            m.ell([0,h,13.14],[.63,.64,.47],gold,'metal')
    # Collar and front drape.
    m.group('Mantle_Clasp','Chest')
    if not female:
        m.ell([0,neck+.93,-9.16],[16.36,6.5,9.96],base,'silk',28,16)
        for j in range(4):
            a=np.linspace(-np.pi,np.pi,61)
            m.pipe(xyz((11+j*2.19)*sin(a),150-j*1.6-(4.8+j*1.6)*cos(a),(10.84+j*2.02)*cos(a)),
                   2.73-j*.166,mixed(base,mid,.71-.13*j),'silk',11,side=Y)
        a=np.linspace(-1.48,1.48,48)
        for h in [0,2.93]:
            m.pipe(xyz(18.45*sin(a),133+h+8.5*(1-cos(a)),18.07*cos(a)),.29,gold,'edge')
        m.pipe(xyz(18.55*sin(a),134.48+8.5*(1-cos(a))+.94*sin(22*a),18.48*cos(a)),.17,trim,'metal',6)
        medallion(V(0,132,18.63),2.55)
        for y in [128,125.6,122.91]:m.ell([0,y,17.76-(128-y)*.32],[.71,1.31,.67],gold,'metal')
    for s in signs:
        m.transform=np.diag([s,1,1]),V(0,neck,0)
        # Split the short shoulder mantle to leave the sword arm free.
        u=np.linspace(-1.36,1.12,53)
        def hood(u,t):
            x=(6+10*t)*cos(u)+4+10.31*sin(1.9*t)
            y=6.21-18.6*t*t+1.74*sin(3*t)+.74*sin(7*u+1.7*t)
            z=(9.81+11.57*t)*sin(u)-4.61*t**2
            return xyz(x,y,z)
        t=np.linspace(0,1,24)
        if not female:
            m.grid(hood(u,t[:,None]),mixed(base,mid,along(.5+.26*sin(7*u+2*t[:,None]))),'silk')
            for w in [1,.86]:
                m.pipe(hood(u,w),.45,gold,'edge')
            m.pipe(hood(u,.927+.035*sin(27*u))+.24*X,.18,trim,'edge',6)
            for w in [-1.36,1.12]:m.pipe(hood(w,t),.34,gold,'edge')
            medallion(V(11.86,-.81,13.27),3.79,V(.51,0,.94))
            # Gold palmette around the shoulder fastening.
            for j in range(8):
                z=.995-j*.199
                leaf([hood(z,.76)+X*.21,hood(z-.038,.672)+X*.23,hood(z-.105,.586)+X*.21],
                     .56,gold,mat='edge',side=X)
            m.pipe(hood(u,.78)+X*.29,.19,trim,'edge')
        elif dress is None:
            m.ell([16,-1,.2],[9.31,6.31,10.3],silver,'edge',26,16)
            for j in range(2):
                a=np.linspace(-np.pi,np.pi,49)
                x=15.87+(9.49+1.68*j)*sin(a)
                z=(10.91+j*1.11)*cos(a)
                y=-2.51-j*3.17-2.04*sin(a)
                m.grid(xyz(np.vstack([x,15.87+(x-15.87)*.71]),np.vstack([y,y+4.48]),np.vstack([z,.78*z])),grad('bcb8c8','fdf5e9',2),'edge')
                m.pipe(xyz(x,y,z),.45,trim if j==0 else pearl,'edge',8)
            for a in np.arange(-.69,3.93,.237):
                p=V(15.86+11.13*sin(a),-5.61-2.03*sin(a),12.11*cos(a))
                d=V(sin(a),0,cos(a))
                leaf([p+Y*1,p+d-Y,p+d*1.44-Y*(3.6+.81*cos(a*12))],1.63,pearl,mat='silk',side=d)
            medallion(V(10.67,.72,9.62),2.47,V(.26,0,.9),ruby)
        m.transform=origin
    m.group('Sword_Belt','Hips')
    h=belt
    b=dress.dark if dress else (gold if female else leather)
    m.loft([[h-4.1,16.64,12.89],[h+1,15.86,12.06],[h+3.89,15.31,11.91]],b,'metal' if female and not dress else 'leather',44)
    for off,x,z in [(-4.2,16.64,12.81),(1.51,16.1,12.33),(3.86,15.64,12.07)]:
        a=np.arange(48)*tau/47
        m.pipe(xyz(x*sin(a),h+off,z*cos(a)),.5,trim if female else brass,'edge')
    for a in np.arange(-16,16)*tau/32:
        m.ell([16.58*sin(a),h-.8,12.68*cos(a)],[.57,.59,.54],gold if not female else trim,'metal',8,6)
    medallion(V(0,h-1,13),4.7 if female else 3.86,Z,ruby if female else None)


def hands(dress=None):
    scale=(.89 if female else .93) if v2 else 1.
    for s,(shoulder,elbow,wrist) in arms.items():
        k=law(s)
        a=unit(elbow-shoulder)
        d=unit(wrist-elbow)
        m.group('Sleeves','Arm'+k)
        if dress:
            dress.sleeves(m,s,shoulder,elbow)
        else:
            c=silver if female else cloth
            m.pipe([shoulder-a,lerp(shoulder,elbow,.33),lerp(shoulder,elbow,.73),elbow],
                   np.array([6.1,6.71,5.52,4.58] if female else [4.97,6.89,7.06,6.14])*scale,c,'silk' if female else 'cloth',24,20,
                   ripple=.031 if female else .114,twist=.54)
            m.ell(elbow,[(5.14 if female else 6.66)*scale]*3,c,'silk')
        m.group('Vambrace' if female else 'Rolled_Linen','Elbow'+k)
        size=.87 if female else 1.
        # Taper towards the original wrist to keep the grip unchanged.
        woven=dress and dress.woven
        if not woven:
            m.pipe([elbow,elbow+d*7,wrist,wrist+4*d],np.array([4.51,4.94,4.15,3.28,2.83,2.87])*size*[scale,scale,scale,scale,.5+.5*scale,1.],skin,'skin',18,22,depth=1.076)
        if female and not woven:
            m.pipe([elbow,lerp(elbow,wrist,.46),wrist],np.array([5,4.96,3.43,3.26])*scale,silver,'edge',22,18,twist=.27)
            for f,r in [(.21,5.17),(.8,3.65),(.96,3.46)]:
                q=lerp(elbow,wrist,f)
                m.pipe([q-d*.58,q+d*.58],r*scale,trim if f==.96 else pearl,'edge',20)
            m.pipe([elbow+X*s*4.93*scale,lerp(elbow,wrist,.42)+X*s*4.81*scale,wrist+X*s*3.21*scale],.261,gold,'metal',8,14)
        elif not female:
            for i in range(3):
                q=elbow+d*(i*2.65-1.48)
                m.pipe([q-d*2.11,q-X*(i%2)*.47,q+d*2.26],np.array([6,7.19-.33*i,6-.41*i])*scale,
                       mixed(shadow,cloth,.92-.2*(i%2)),'cloth',21,7,ripple=.056)
            m.pipe([elbow+d*4,elbow+d*5.2,elbow+d*6.6],np.array([5.98,6.23,5.56])*scale,cloth,'cloth',22,7,ripple=.043)
        m.group('Fingers','Hand'+k)
        if guard and s==-1:
            R=frame(slant,-X)
            m.transform=R*size,grip
            m.ell([.82,0,2.1],[3.65,4.66,1.98],skin,'skin',19,13)
            for j in range(4):
                y=3.25-2.13*j
                m.pipe([[.51,y,2.67],[-1.73,y,2.19],[-2.37,y,1.08],[-2.21,y,-1.61],[-.72,y,-2.11],[.41,y,-1.61]],
                       [1.28,1.19,1.09,.98,.92,.81],skin,'skin',11,17)
            m.pipe([[3.11,1.26,1.3],[2.76,3.62,.09],[1.15,3.31,-1.97],[-.71,2.37,-2.87]],
                   [1.87,1.51,1.29,1.03],skin,'skin',12,14)
        else:
            R=frame(-d,s*X)
            m.transform=R*size,wrist
            m.ell([0,-3.54,0],[3.86,5.06,2.29],skin,'skin',16,13)
            for j in range(4):
                x=2.76-1.82*j
                length=[6.07,7.11,6.46,5.01][j]
                m.pipe([[x*.9,-5.33,.31],[x,-8.2,.36],[x,-9.11-length*.4,-.51],[x*.92,-7.69-length,-2.27]],
                       [1.09,1,.85,.72],skin,'skin',10,12)
                m.ell([x*.92,-7.69-length,-2.27],[.72,.75,.71],skin,'skin',8,7)
            m.pipe([[s*2.21,-1,0],[s*3.83,-3.83,-.93],[s*4.01,-6.31,-2.23],[s*3.43,-8.34,-3.26]],
                   [1.57,1.47,1.12,.86],skin,'skin',10,13)
        m.transform=origin

def sword():
    P=frame(-scabbard,X)
    m.group('Sword_Frog','Scabbard')
    for j in range(2):
        q=mouth+scabbard*(12+j*13)+P[:,2]*2.37
        a=V(14,belt,7-14*j)
        m.pipe([a,lerp(a,q,.33)+V(6,0,0),q],[1.72,1.53,1.31],leather,'leather',11,14,side=Z,depth=.34)
        medallion(q,1.92,X)
    m.transform=P,mouth
    m.loft([[-71,.63,.41],[-65,1.94,.95],[-3,2.81,1.52],[0,2.92,1.62]],'332c31','leather',16)
    for h in [-65,-25,-12,-2,0]:
        w=2.98+h*.015
        m.loft([[h-1.13,w,w*.61],[h,w+.21,w*.68],[h+.32,w,w*.61]],gold if h in [-65,-2,0] else leather,'metal',18)
    m.loft([[-73,.06,.06],[-70,1.46,.87],[-65,2.39,1.26]],gold,'metal',12)
    m.loft([[.31,2.73,1.56],[.47,2.68,1.49]],'16121d','ink',16)
    m.group('Blade_and_Hilt','Sword')
    m.transform=frame(slant,-X if guard else X),grip
    m.loft([[-10,1.89,1.81],[-7,1.53,1.47],[4,1.35,1.39],[6,1.93,1.91]],iron,'leather',16)
    a=np.linspace(0,18*np.pi,139)
    m.pipe(xyz(1.49*sin(a),-8+a/(18*np.pi)*13,1.49*cos(a)),.217,'996847','leather',6)
    for y in [-8.41,5.72]:
        m.loft([[y-.61,1.88,1.88],[y+.43,1.96,1.96]],trim,'metal')
    m.ell([0,-10.44,0],[2.84,2.31,2.71],gold,'metal',16,11)
    m.pipe([[-8.52,8.63,0],[-6.67,7.03,0],[0,7.64,0],[6.67,7.03,0],[8.52,8.63,0]],
           [1.16,1.41,1.81,1.41,1.16],gold,'metal',14,28,side=Y,depth=.84)
    for s in signs:
        m.ell([8.19*s,8.15,0],[1.21,1.89,1.42],trim,'edge')
        m.gem(V(0,-10.51,2.57*s),1.18,1.28,ruby if female else trim,'jewel',rot(Y,90*(s-1)))
        m.gem(V(0,7.54,1.61*s),4.22,3.54,brass,'metal',rot(Y,90*(s-1)),sides=4)
        m.gem(V(0,7.55,2.57*s),2.91,2.67,trim,'edge',rot(Y,90*(s-1)),sides=4)
        m.gem(V(0,7.55,3.13*s),1.73,1.78,ruby if female else iron,'jewel',rot(Y,90*(s-1)),sides=4)
    # Diamond ground steel with an inset fuller on each face.
    y,w,d=np.array([[8,2.77,.64],[13,2.56,.62],[65,1.84,.39],[72,1.42,.31],[79,.019,.02]]).T[:,:,None]
    for s in signs:
        for i in signs:
            u=V(0,.11,.19,.73,1)
            h=V(.72,.79,1,.58,.035)
            tint=['8c8b9e','b5b6c9','f9fafb','d0d5e6','fafafd'] if i==1 else ['727488','87899a','ceccda','9b9daf','fdfcf6']
            m.grid(xyz(w*u*i,y,s*d*h),np.array([rgb(c) for c in tint]),'edge',flip=s!=i,flat=True)
    m.transform=origin

def build(index,dress=None):
    global guard,m,base,mid
    palette(index>=2)
    guard=index%2==1
    if dress is not None:
        assert female and v2
        base,mid=dress.dark,dress.main
    m=Model(dress.name(guard) if dress else names[index])
    layout()
    woven=dress and dress.woven
    if woven:dress.rig(m)
    legs_feet()
    skirt(dress)
    torso(dress)
    hands(dress)
    if woven:dress.drape(m)
    else:mantle(dress)
    if dress is not None:
        dress.finish(m,arms)
    head()
    hairdo()
    sword()
    idle={'Head':lambda t:(.71*sin(t*tau),1.71*sin(t*tau),.39*sin(t*tau*2)),
          'Chest':lambda t:(-.91*sin(t*tau),.48*sin(t*tau),0),
          'ElbowR':lambda t:(.84*sin(t*tau),0,0),
          'ArmL':lambda t:(-.82*sin(t*tau),0,0),
          'Mantle':lambda t:(2.4*sin(t*tau),1.36*sin(t*tau),1.98*sin(t*tau*2)),
          'Hem':lambda t:(3.2*sin(t*tau-.48),2.7*sin(t*tau*2),1.23*sin(t*tau)),
          'Hair':lambda t:(2.6*sin(t*tau-.18),3*sin(t*tau),-1.18*sin(t*tau*2)),
          'Skirt':lambda t:(.74*sin(t*tau+.4),.68*sin(t*tau),.54*sin(t*tau))}
    if woven:idle.update(dress.airflow())
    m.write((dress.out if dress else OUT)/(m.name+'.glb'),[('Idle',4.,idle)])

if __name__=='__main__':
    for i in range(4):build(i)
