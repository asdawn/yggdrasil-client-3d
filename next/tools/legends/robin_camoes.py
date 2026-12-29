"""Robin Hood and Camões, revision 05. All dimensions in centimetres."""
from geometry import *
from anatomy import torso, pose, hand
from portrait import portrait
from occlusion import bake

forest='254733'
moss='577043'
russet='864328'
hide='452729'
ocean='28394d'
wine='812036'
gilt='d5a056'


class PortraitFigure(Figure):
    generator='Legends | sculpt 05'

    def grid(self,p,c,mat='cloth',loop=False,caps=False,flip=False,flat=False):
        # Only reduce the shared anatomy. Keep the small hand-built surfaces intact.
        l,n=p.shape[:2]
        if self.part=='Face':
            # Concentrate samples on the mouth, nostrils and eyelids.
            i=np.r_[0,2,4:22:2,22:26,27:44:2,45:63:4,66,71,75,78,80]
            j=np.r_[0:11,11:17:2,18:79:6,81:86:2,86:96]
        else:
            limits={'Neck':(7,14),'Torso':(13,24),'Hairline':(10,32),
                    'Ears':(8,9),'Eyes':(14,12),'Eyepatch':(14,12),
                    'Lips':(12,20)}
            count=(8,7) if self.part.startswith('Hand_') else limits.get(self.part)
            if not count:return super().grid(p,c,mat,loop,caps,flip,flat)
            h,w=count
            i=np.rint(np.linspace(0,l-1,min(l,h))).astype(int)
            j=np.rint(np.linspace(0,n-1+int(loop),min(n,w),endpoint=not loop)).astype(int)
        sample=np.ix_(i,j)
        super().grid(p[sample],np.broadcast_to(col(c),p.shape)[sample],mat,loop,caps,flip,flat)
        if self.part=='Face':
            # Use the unabridged face derivatives over the curved cheeks and brow.
            du=np.roll(p,-1,axis=1)-np.roll(p,1,axis=1)
            normals=np.cross(du,np.gradient(p,axis=0))[sample]
            normals=np.concatenate([normals,normals[:,:1]],axis=1)
            self.groups[self.part][mat][-3][1][:]=unit(normals.reshape(-1,3)@np.linalg.inv(self.transform[0]))

    def headgear(self):
        hair_and_beard(self)
        if self.key==36:hunting_hat(self)
        else:wreath(self)


def leaf(m,start,tip,width,out=Z,c=gilt):
    """A creased blade with a raised central vein."""
    d=tip-start
    side=unit(np.cross(d,out))
    normal=unit(np.cross(side,d))
    t=np.array([0,.26,.58,.83,1.])[:,None]
    b=np.array([-1.,0.,1.])
    w=(sin(pi*t)**.76)*width
    p=start+t[...,None]*d+(b*w)[...,None]*side+((.46-.39*abs(b))*w)[...,None]*normal
    m.grid(p,mix(c,light,np.array([.05,.66,.14])),'edge')


def feather(m,points,width,dark,bright):
    # Split vanes follow the curved shaft and taper into distinct barbs.
    path=curve(points,41)
    normal=unit(np.cross(np.gradient(path,axis=0),Z))
    t=np.linspace(0,1,len(path))[:,None]
    for side in signs:
        u=np.array([0,.35,.78,1.])
        cut=np.ones_like(t)
        cut[[9,18,24,31] if side==1 else [12,20,29,34]]=.42
        w=width*(1+.14*side)*sin(pi*t)**.65*side*u*(1+(cut-1)*u**5)
        grid=path[:,None]+w[...,None]*normal[:,None]
        grid+=unit(np.gradient(path,axis=0))[:,None]*(abs(w)*.81)[...,None]
        grid-=Z*(u**2*sin(t*pi))[...,None]*.65
        m.grid(grid,mix(dark,bright,.1+.51*u+.26*(np.arange(len(t))[:,None]%2)),'silk',flip=side<0)
    m.pipe(path[::2]+Z*.08,[.22,.15,.05],light,'silk',5)


def curl(m,points,r,across=X,shade=.12):
    t=np.linspace(0,1,11)[:,None]
    angle=np.arange(7)*tau/7
    tone=shade+.09*cos(3*angle)+.25*np.exp(-((t-.43-.08*cos(angle))/.14)**2)
    m.pipe(curve(points,len(t)),[r*.54,r,r*.89,r*.53,.025],
           mix(m.hair,m.shine,np.clip(tone,0,1)),'hair',7,side=across,depth=.79)


def hair_and_beard(m):
    poet=m.key==37
    m.partname('Waves')
    for s in signs:
        with m.at([0,0,0],np.diag([s,1,1])):
            # Three layers curl behind and below the ears, all the way to the nape.
            for i in range(7):
                a=1.58+i*.247
                out=V(sin(a),0,cos(a))
                across=V(cos(a),0,-sin(a))
                p=out*V(8.9,1,10.52)-Z
                h=1.28*sin(4*i+s)
                f=cos(i*2.45+s)
                curl(m,[p+Y*15,p+out*.46+Y*(10+h)+across*(1.08+f),
                        p+Y*(7+h)+across*(f-.68),p+out*(.88+.43*f)+Y*(4+h)+across*.57,
                        p+out*(1.3+f)+Y*(3+h-.82*f)+across*2.61],1.86,across,.043*(i%4))
                curl(m,[p+Y*9-out*.68,p+Y*5-out*.76,p+Y*2+out*.09+across*(1.4-f),
                        p+Y*(.69+h)+across*.6,p+Y*(.84+h)-out*1.67-across*(.83+f)],1.68,across)
                if poet:
                    curl(m,[p*.81+Y*20,p+Y*16+across*1.62,p*1.09+Y*13,
                            p*1.21+Y*11+across*.54,p*1.14+Y*10+across*2.66],1.77,across)
            curl(m,[[5.9,16.8,7],[8,13.8,5.1],[8.7,11.6,3.5],[8,9,3],[8,7.3,4]],1.33,Z)
            for i in range(3 if poet else 1):
                j=i*1.41
                curl(m,[[.23*s,18+j,8-j*.7],[4.2,16+j,8.86-.32*j],
                        [7.87,14.6+j,5.6],[9.5,13.11+j,1.8],[10,14+j,-2.33]],
                     1.44,Y,.08+i*.052)
    if not poet:
        curl(m,[[-4.44,16,8],[-2.6,14.76,9.3],[.33,14.2,9.91],[1.35,12.56,9.79]],1.06)
        curl(m,[[4.8,16,8],[5,15.3,8.4],[3.4,14.65,9.17],[2.8,13.21,9.43]],.93)
        for s in signs:
            curl(m,[[0,5.06,9.42],[s*1.03,4.95,9.17],[s*2.52,4.66,8.43],[s*3.38,4.1,7.53]],.385,Y,.08)
        return
    # Off-centre part swept over the crown, with a loose lock on the forehead.
    for i in range(7):
        z=7.2-i*2.65
        h=24.35-.053*(z+1)**2
        curl(m,[[6,h-2.1,z],[2,h+.55,z+1.1],[-2.34,h+.3,z+.8],
                [-6.2,h-2.2,z],[-8.92,h-5.2,z-.11]],1.8,Z,.06+.03*(i%3))
    curl(m,[[1.3,22,5],[3.3,19,8.48],[.8,17.7,9.13],[-3.27,16.24,9.23],[-5,15.9,8.33]],1.71,Y)
    curl(m,[[0,20,7],[4.51,19.1,8.2],[6.7,16.45,7.3],[5.6,14.71,8.3],[5.82,13.3,7.84]],1.27)
    m.partname('Beard')
    m.loft([[-3.65,2.57,1.35,7.52],[-2.7,4.93,2.69,6.53],[.34,6.06,3.99,5.72],
            [2.65,6.49,4.01,5.55]],m.hair,'hair',18,8)
    # Follow the jaw back to the ear. Leave an opening under the moustache.
    for s in signs:
        with m.at([0,0,0],np.diag([s,1,1])):
            u=np.linspace(0,1,13)
            t=np.linspace(0,1,7)[:,None]
            x=(7.87-1.22*t)*sin(u*1.54)
            y=lerp(2.92+.87*sin(pi*u)+4.82*u**4,-3.19+4.61*u*u,t)
            z=1.21+(8.65-2.65*t+1.11*sin(pi*t))*cos(1.44*u)
            m.grid(xyz(x,y,z),mix(m.hair,m.shine,.06+.045*cos(21*u)),'hair',flip=True)
            for i in range(8):
                j=i/7
                a=j*1.45
                p=V(7.7*sin(a),2.97+.84*sin(j*pi)+4.86*j**4,1.32+8.67*cos(a))
                tip=V(5.71*sin(a),-4.34+6.36*j**2+.62*cos(i*2),1.61+5.77*cos(a))
                mid=lerp(p,tip,.51)+V(.42,.21,1.35)
                f=sin(i*4+s)
                curl(m,[p,mid+Y*(.95+.47*f)+X*f*.61,mid+V(-.27,-.18,.42),
                        lerp(mid,tip,.69)+X*.71*f,tip-X*.52+Z*.57],1.39,V(cos(a),0,-sin(a)),.047*(i%4))
            curl(m,[[.08,5.57,10.19],[1.77,5.29,10.24],[3.83,4.21,9.13],
                    [5.6,4.04,7.8],[6.85,5.23,6.22]],.96,Y,.05)


def hunting_hat(m):
    m.partname('Bycocket')
    with m.at([0,16.2,-.24],rot(Z,-6)):
        m.loft([[-.68,11.06,12.14,-.38],[3.7,10.69,12.26,-1.07],
                [7.4,9.46,10.66,-2.68],[10.4,6.42,9.58,-5.41],
                [11.88,3.7,6.78,-7.6],[12.42,.57,2.26,-11.26]],forest,'cloth',24,11)
        a=np.linspace(-pi,pi,41)
        t=np.linspace(0,1,6)[:,None]
        up=sin(a)**2
        brim=xyz((10.86+2.44*t-.91*t*t)*sin(a),
                 -.97+(1.31+4.15*up-1.66*cos(a))*t+.76*sin(a),
                 -.52+(11.68+3.12*t)*cos(a)-3.13*t*np.maximum(0,-cos(a))**4)
        m.grid(brim,mix(forest,moss,t*.89),'cloth')
        m.pipe(brim[-1],.26,'b9974d','leather',6,side=Y)
        m.pipe(brim[1],.47,hide,'leather',7,side=Y)
        feather(m,[[-8.6,2.28,9],[-10.27,9.52,6.47],[-15.11,14.98,3],
                   [-23,16,-1],[-30,12.45,-6.52]],2.21,'822323','ee6841')
        m.ell([-8.6,2.41,9.06],[1.61,1.6,1.24],gilt,'metal',10,6)
        m.gem([-8.6,2.41,10.14],.97,1.18,'357464')


def wreath(m):
    m.partname('Laurel')
    for s in signs:
        a=np.linspace(.41,pi,20)
        stem=xyz(s*11.55*sin(a),16.4+3.09*cos(a),12.58*cos(a)-.8)
        m.pipe(stem,.36,gilt,'metal',6,side=Y)
        for j,p in enumerate(stem[1:]):
            r=a[j+1]
            tangent=V(-s*cos(r),.26,sin(r))
            normal=V(s*sin(r),0,cos(r))
            tip=p+tangent*(3.26+.48*cos(j))+(2.04 if j%2 else -.89)*Y+normal*.78
            leaf(m,p,tip,.91,normal)


def boots(m):
    """Build from ankle and knee, with flat soles in world space."""
    hunter=m.key==36
    for s in signs:
        m.partname('Leg_'+str(s+1))
        gap=14.1 if hunter else 12.8
        x=gap*s
        z=-s*(5 if hunter else 3.7)
        knee=V((gap-1)*s,48,z*.68+2.12)
        hip=V(7.66*s,88,-1)
        m.leg[s]=hip,knee,V(x,7,z)
        levels=[(32,5.8,6.45),(41,4.73,5.51),(46,4.69,5.22),(48,5.07,5.91),
                (51,4.91,5.77),(57,5.86,6.27),(62,6.5,7.35)]
        if hunter:levels.extend([(69,7.71,8.65),(81,8.84,9.82),(88,8.34,9.66)])
        rows=[]
        for y,w,d in levels:
            q=lerp(V(x,7,z),knee,(y-7)/41) if y<48 else lerp(knee,hip,(y-48)/40)
            rows.append([y,w,d,q[2],q[0]])
        m.loft(rows,'44312a' if hunter else '312534','cloth',16,15)
        m.partname('Boot_'+str(s+1))
        with m.at([x,0,z],rot(Y,12*s+6)):
            a=np.arange(24)[None,:]*tau/24
            # The toe box is wider on the ball of the foot and rolls up at the tip.
            toe=cos(a)
            w=5.05+1.1*toe-.91*toe**2
            floor=.88*np.maximum(0,toe)**8
            def shoe(r,height,c):
                v=np.asarray(r)[:,None]
                m.grid(xyz(w*v*sin(a),np.array(height)[:,None]+floor,
                           7.08+13.64*v*toe),c,'leather',True,True)
            shoe([.94,1.04,1.04,.99],[0,.38,1.57,1.99],'281d24')
            shoe([1.02,1.04],[1.71,2.06],'a6673c')
            v=np.array([1,.962,.874,.714,.508,.384,.331])[:,None]
            t=np.linspace(0,1,7)[:,None]
            r=v*(w+1.54*t)
            m.grid(xyz(r*sin(a),2+11*t-floor*t-5.72*t*np.maximum(0,toe)+floor,
                       7.08*(1-t)+13.61*v*toe),hide,'leather',True,True)
            m.loft([[6,4.25,4.59],[11,4.11,4.78],[14,4.44,4.96],[15,4.28,4.82],
                    [20,4.69,5.52],[27,5.96,6.88],[32,6.56,7.2],[39,6.23,7.1,.4,-s*.65]],
                    hide,'leather',16,15)
            m.loft([[32,8.36,9.26,1.3,-s*.91],[35.6,8.19,9.18,1.3,-s*.91],
                    [39,8.11,9.08,1.3,-s*.91],[40,7.71,8.64,1.3,-s*.91]],'653825','leather',18)
            for y,rx,rz in [(32.65,8.53,9.45),(38.84,8.31,9.33),(12.8,4.61,5.22)]:
                dz,dx=(1.3,-s*.91) if y>20 else (0,0)
                m.loft([[y-.35,rx,rz,dz,dx],[y+.35,rx,rz,dz,dx]],gilt if y>34 else bronze,'edge',18)
            # High-low strap across the calf, fastened on the outer side.
            u=np.linspace(0,tau,21)
            h=25.6+2.54*s*sin(u)+1.39*cos(u)
            q=xyz((5.76+.18*(h-25.6))*sin(u),h,(6.87+.13*(h-25.6))*cos(u))
            m.grid(np.stack([q-Y*.82,q+Y*.82]),'754227','leather')
            m.ring([s*3.39,28.82,6.11],(1.62,1.23),.27,gilt,unit(V(s*.57,0,.82)),12)
            m.pipe([[s*3.88,6,3],[s*2.78,9.1,6.1],[0,9.21,8.04],
                    [-s*3.06,8.75,6.21],[-s*4.52,5,3]],1.01,'71412c','leather',6,9,side=Y,depth=.39)
            m.gem([s*4.28,7.79,5.06],.96,1.13,gilt,'metal',rot(Y,41*s))


def cape(m):
    m.partname('Cape')
    hunter=m.key==36
    u=np.linspace(-1,1,45)[None,:]
    t=np.linspace(0,1,16)[:,None]
    swing=1-t
    half=18.6+(14.6 if hunter else 13.3)*swing
    y=lerp((52 if hunter else 42)+7*u*u+5.6*u+1.4*sin(8*u),135.2-4.65*u*u,t)
    z=-15.1-11.8*swing-6.19*sin(t*pi)+u*u*(7.68+3*t)
    phase=pi*(8.74*u+.27*cos(u*7+t)+t*.52)
    fold=cos(phase)-.27*cos(2*phase)
    p=xyz(u*half-(9.38 if hunter else 4.53)*swing**2,y,z-(1.75-.88*t)*fold)
    m.grid(p,mix('122e29' if hunter else '430e28',moss if hunter else 'b42d42',
                 .39+.18*fold+.08*sin(pi*t)),'cloth',flip=True)
    for edge in [p[0],p[:,0],p[:,-1]]:
        m.pipe(edge,.39,gilt,'edge',5,side=Z)
    # A second woven border is part of the hem, not a separate floating strip.
    m.grid(lerp(p[0],p[1],np.array([.34,.44])[:,None,None])-Z*.075,'b98741','silk')


def sleeves(m,s):
    a,e,w=m.arm[s]
    d=unit(w-e)
    hunter=m.key==36
    m.partname('Sleeve_'+str(s+1))
    if hunter:
        # End inside the shoulder mantle. A linen fold turns over the elbow.
        m.pipe([lerp(a,e,.31),lerp(a,e,.59),lerp(a,e,.81),e,e+d*1.21],
               [4.71,5.41,6.44,5.8,4.14],'d9ba87','cloth',16,10,side=Z,ripple=.061,twist=.46)
        m.pipe([e-d*1.93,e+.29*d,e+2.88*d,e+3.31*d],[5.11,6.71,6.35,5.55],
               'c7a575','cloth',16,6,side=Z,ripple=.026)
        m.pipe([e,e+d*6,w],[4.63,5.05,2.73],m.skin,'skin',12,7)
        m.partname('Bracer_'+str(s+1))
        # Surface and lacing share a local cylindrical frame.
        with m.at(w,frame(-d,Z)):
            m.loft([[-.41,3.65,3.88],[6.71,4.76,5.04],[13,5.71,5.88],[16,5.6,5.76]],hide,'leather',16)
            for h,r in [(0,3.83),(13.4,5.88),(15.33,5.77)]:
                m.loft([[h-.4,r,r+.28],[h+.39,r+.12,r+.4]],'ac6935','edge',16)
            for y in [1.12,3.96,6.8,9.64]:
                for b in signs:
                    m.bar([b*1.49,y,3.91+.148*y],[-b*1.49,y+2.58,4.34+.151*y],.18,'d7a368','leather',5)
    else:
        # A gathered velvet sleeve under the lames and a flared ivory cuff.
        upper=unit(e-a)
        # Round the elbow with a quadratic arc and transport the section
        # parallel to the hinge. This avoids folds flipping at a tight bend.
        t=np.linspace(0,1,9)[:,None]
        pivot=e+1.72*(upper-d)
        arc=(1-t)**2*(e-10*upper)+2*t*(1-t)*pivot+t**2*(e+10*d)
        line=np.vstack([a+6*upper,a+11*upper,a+15*upper,arc,e+13*d,w-8*d,w-4*d,w])
        m.pipe(line,[5.05,5.31,5.78,5.98,5.61,5.72,6.19,5.83,4.43,3.26],
               wine,'silk',18,side=unit(np.cross(upper,d)),ripple=.066,twist=.59)
        with m.at(w,frame(-d,Y)):
            m.loft([[-1.68,5.34,5.26],[.77,4.54,4.71],[4,5.03,5.07]],ivory,'silk',18)
            m.loft([[3.91,5.21,5.19],[6.16,5.68,5.7]],hide,'leather',16)
            m.ring([0,4,0],5.19,.29,gilt,Y,16)


def belt(m,h):
    m.partname('Belt')
    a=np.linspace(-pi,pi,33)
    y=np.array([h-2.61,h-2.29,h+2.29,h+2.61])[:,None]
    q=m.body(y,a,3.04)
    m.grid(q,hide,'leather')
    for p in [q[0],q[-1]]:m.pipe(p,.23,'bd853d','edge',5,side=Y)
    center=q[[0,-1],16].mean(0)+.26*Z
    m.ring(center,(3.55,2.48),.65,gilt,Z,16)
    m.bar(center-3.31*X,center+1.36*X,.34,gilt)
    for s in signs:
        for i in (1,2,3):
            m.gem(m.body(h,s*(.29+i*.23),3.19),.51,.61,gilt,'edge',rot(Y,s*(.29+i*.23)*42))


BOW_AXIS=unit(V(.151,1,-.041))
BOW_REACH=71.


def longbow(m,q):
    """Shape one limb and mirror it about the grip in the inclined bow plane."""
    m.partname('Longbow')
    d=BOW_AXIS
    back=unit(np.cross(d,V(-.41,0,.92)))
    front=unit(np.cross(back,d))
    t=np.linspace(-1,1,43)
    def profile(values):
        return PchipInterpolator([0,.14,.32,.55,.74,.91,1],values)(abs(t))
    bend=profile([0,.18,2.75,8.45,14.72,19.62,18.17])
    p=q+np.outer(t*BOW_REACH,d)-np.outer(bend,back)
    w=profile([1.26,1.96,1.71,1.56,1.23,.93,.53])
    m.pipe(p,w,'a96231','leather',10,side=back,depth=.65)
    # Boxwood belly, dark heartwood and bound horn nocks.
    m.pipe(p+np.outer(.93*w,back),.31*w,'dca651','silk',6,side=front,depth=.56)
    m.pipe(p-np.outer(.9*w,back),.28*w,'5b2c1d','leather',6,side=front,depth=.58)
    m.bar(q-9*d,q+9*d,1.83,hide,'leather',12)
    a=np.linspace(0,16*pi,73)
    m.pipe(q+np.outer(a*16/(16*pi)-8,d)+1.81*(np.outer(sin(a),back)+np.outer(cos(a),front)),.21,
           'bd8148','leather',5,side=d)
    for sign in signs:
        for y,r in [(8.46,2.05),(10.38,1.95),(13.18,1.91)]:
            m.ring(q+sign*y*d-back*(y-8)*.112,(r,r*.95),.31,gilt,d,12)
        end=p[0] if sign<0 else p[-1]
        v=unit(end-p[1 if sign<0 else -2])
        m.pipe([end-v*6,end-v*3,end,end+v*1.39],[.93,1.09,.71,.14],gilt,'edge',8)
        m.ring(end-v*5,1.02,.29,hide,v,10,'leather')
    m.partname('Bowstring')
    m.bar(p[0],p[-1],.165,'ffdfa3','silk',6)
    center=.5*(p[0]+p[-1])
    m.bar(center-7*d,center+7*d,.27,'d19348','leather',6)


def mantle(m):
    m.partname('Mantle')
    a=np.linspace(-pi,pi,65)
    # A shaped hem dips over the right shoulder and rises above the bow arm.
    top=np.array([7.6,7.31,144.37])
    rings=np.array([[30,18.67,114.1],[29.34,17.28,120.6],[28,15.18,129.9],
                    [25.42,12.88,134.8],[19.54,10.79,138.25],[12.6,9.36,141.4],top])
    t=np.linspace(0,1,17)[:,None]
    rx,rz,y=PchipInterpolator(np.linspace(0,1,len(rings)),rings)(t).transpose(2,0,1)
    ridge=cos(11*a+.81*sin(2*a)+1.1*t)
    r=1+.035*ridge+.018*sin(6*a-2*t)
    hem=6.38*sin(a)+2.64*cos(a*3)+1.12*cos(a*6)
    spread=(1-t)**1.3*abs(sin(a))**4
    p=xyz((rx*r+5.72*spread)*sin(a),y+hem*(1-t)**2,
          (rz*r+5.47*spread)*cos(a)-.79+spread*3.15*sin(a))
    p[:,:,1]+=1.72*np.maximum(0,-sin(a))**4*(1-t)
    m.grid(p,mix('142f23',moss,.45+.21*ridge+.12*cos(3*a+2*t)),'cloth')
    m.pipe(p[0],.42,'cf9c4b','edge',6,side=Y)
    for s in [0.49,.93]:
        m.grid(lerp(p[0],p[1],np.array([s,s+.13])[:,None,None])*V(1.005,1,1.005),'ac914f','silk')
    m.partname('Hood')
    # A turned-back hood with its volume gathered behind the neck.
    m.loft([[120,3.64,3.33,-16.9],[130,12.56,7.49,-15.1],[140,14.16,9.37,-9.4],
            [145,11.17,8.45,-6.71],[147,8.1,6.14,-6.61]],forest,'cloth',22,10)
    m.pipe([[-11,142,-11],[-5,144.39,-12.69],[5,144.39,-12.69],[11,142,-11]],
           [2.51,3.11,3.11,2.51],forest,'cloth',10,11,side=Y)
    for s in signs:
        for j in range(3):
            h=j*2.81
            m.pipe([[s*5,143.43+h*.61,-12.42],[s*13.26,141+h*.61,-4.9],[s*(14-j),137.78+h,5.7],
                    [s*9,133+h,12.82],[s*2-3.38,129.11+h,15.09],[-s*5,130.6+h,14.11]],
                   [2.31,3.49,2.72,2.55,1.89,.26],mix(forest,moss,.16+.2*j),'cloth',9,14,side=Y,depth=.78)
    m.pipe([[-10,142,-7],[-11,142.91,3],[-8,139.3,8],[4,135.5,13.69],[12,139.6,6.3],[11,142,-7]],
           [2.94,3.36,3.21,2.84,2.71,2.4],'3d613e','cloth',10,17,side=Y)
    m.pipe([[10,139,1],[7,139,7.67],[1,141.53,8.26],[-6,143.06,6.86],[-10,142.5,2.2]],
           [1.95,2.21,2.82,2.78,2.31],mix(forest,moss,.38),'cloth',9,13,side=Y)
    m.partname('Oak_clasp')
    q=V(-3.22,131.13,18.16)
    for s in signs:
        for i in range(6):
            v=V(s*(.85+i*1.31),i*.52,i*-.22)
            leaf(m,q+v,q+v+V(s*2.62,3.13-(i%2)*3.72,-.26),.98)
        m.bar(q,q+V(s*8.2,3.64,-2.83),.28,gilt)
    m.ring(q,1.83,.48,gilt,Z,14)
    m.gem(q,1.73,2.12,'379071')


def quiver(m):
    m.partname('Quiver')
    with m.at([-3,105,-23.41],rot(Z,24)):
        m.loft([[-7,5.54,5.55],[23,6.35,6.35],[39,7.21,7.21]],hide,'leather',16,caps=False)
        m.loft([[36,6.75,6.75],[38,6.86,6.86]],'281a21','leather',16)
        for y,r in [(-6,5.89),(32,7.22),(38.32,7.52)]:
            m.loft([[y-1.01,r,r],[y+1,r+.13,r+.13]],bronze,'leather',18,caps=y<0)
            m.ring([0,y+.51,0],r+.14,.32,gilt,Y,16)
        for i in range(7):
            a=tau*i/7
            u=V(4.47*sin(a),36,4.47*cos(a))
            v=u+V(3.31*sin(a),21.61+2.63*(i%3),3.31*cos(a))
            m.bar(u,v,.39,'c88f56','leather',6)
            d=unit(v-u)
            for j in range(3):
                b=a+tau*j/3
                r=V(cos(b),0,sin(b))
                m.grid(np.array([[v-d*11,v-d*10+.47*r],[v-d*6.32,v-d*5.82+1.54*r],
                                 [v-d*2.77,v-d*1.67+1.56*r]]),[ivory,'c4482f',moss][i%3],'silk')


def robin():
    m=PortraitFigure(36,179,True,'e7ac7c','603322','ae6a3a')
    torso(m,russet)
    portrait(m)
    boots(m)
    cape(m)
    mantle(m)
    m.partname('Jerkin')
    a=np.linspace(-pi,pi,45)
    t=np.linspace(0,1,10)[:,None]
    r=1+(.028*cos(a*9)+.014*cos(a*5))*(1-t)
    y=lerp(73.4+1.72*cos(a*5)+3.71*sin(a),103,t)
    p=xyz((22.88-5.94*t)*r*sin(a),y,(16.93-4.26*t)*r*cos(a)-.4)
    m.grid(p,mix('4c2726',russet,.68+.17*cos(9*a+t)),'leather')
    m.pipe(p[0],.48,'bf8042','edge',6,side=Y)
    for s in signs:
        m.pipe(m.body(np.linspace(104,122,8),s*.18,.28),.37,hide,'leather',6)
        for h in range(104,122,3):
            m.bar(m.body(h,s*.17,.44),m.body(h+2.41,-s*.17,.7),.23,'d8af69','leather',5)
    # Leather seams break up the long untrimmed skirt of the jerkin.
    m.grid(lerp(p[0],p[1],np.array([.56,.77])[:,None,None])*V(1.006,1,1.006),'b57340','leather')
    for d in signs:
        for j in range(3):
            a=d*(.32+.13*j)
            m.pipe([[21.91*sin(a),77.31+d+1.23*j,16.52*cos(a)], [20.1*sin(a),87.76,15.14*cos(a)],
                    [17.84*sin(a),99,13.14*cos(a)]],[.07,.38,.26],'ac6035','leather',5)
    belt(m,101.66)
    m.partname('Satchel')
    with m.at([-12.71,95.41,11.71],rot(Y,-31)):
        m.loft([[-6,4.91,2.45],[-3.64,7.3,3.52],[2.26,7.04,3.94],[5.21,5.97,1.91]],hide,'leather',15)
        m.loft([[-1,3.66,2.21,2.23],[1.53,6.96,2.41,2.01],[4.01,6.72,2.95,.81],[5.33,6.18,1.98]],
               '764028','leather',14)
        m.gem([0,.22,4.59],1,1.18,gilt)
    pose(m,1,[25.1,106.33,5.91],[34.8,103.6,29.54])
    pose(m,-1,[-26.25,105.62,-2.81],[-29.13,81.71,5.29])
    for s in signs:sleeves(m,s)
    hand(m,-1,'relaxed',hide)
    q=hand(m,1,'grip',hide,axis=BOW_AXIS)
    longbow(m,q)
    quiver(m)
    return bake(m)


def breeches(m):
    m.partname('Breeches')
    for d in signs:
        hip,knee,_=m.leg[d]
        # Centre each gathered leg on its own femur, including the forward knee.
        ys=[57.6,59.11,61,65,72,81,86,92,96]
        rows=[]
        for y,rx,rz in zip(ys,[6.44,6.82,8.71,10,10.65,11.6,11.4,9.97,8.73],
                             [7.21,7.45,9.24,11.48,12.29,13.53,13.28,12.32,10.55]):
            q=lerp(knee,hip,(y-48)/40)
            rows.append([y,rx,rz,q[2],q[0]])
        prof=PchipInterpolator(ys,np.array(rows)[:,1:])
        t=np.linspace(0,1,15)[:,None]
        y=lerp(57.6,96,t)
        rx,rz,z,x=prof(y).transpose(2,0,1)
        a=np.linspace(0,tau,61)
        f=cos(a*10)
        r=1+.066*f*sin(t*pi)**.61
        p=xyz(x+rx*r*sin(a),y,z+rz*r*cos(a))
        m.grid(p,mix('3e1428','a8313f',.5+.41*f),'silk')
        for j in range(0,60,6):
            m.pipe(p[:,j],.24,'b8813d','edge',5)
        m.loft(rows[:2],gilt,'edge',18)
    m.partname('Fauld')
    for j in range(3):
        a=np.linspace(-pi,pi,41)
        t=np.array([0,.13,.83,1])[:,None]
        w=j+t
        point=cos(a)**12
        p=xyz((23.48-1.63*w)*sin(a),89.46+3.1*j+3.63*t-point*2.21,
              (16.48-1.02*w)*cos(a)-.37)
        m.grid(p,mix(ocean,'8093a1',.09+.22*t),'metal')
        m.pipe(p[0],.33,gilt,'edge',6,side=Y)


def cuirass(m):
    m.partname('Breastplate')
    a=np.linspace(-pi,pi,49)
    t=np.linspace(0,1,17)[:,None]
    y=lerp(98.5,139.52-3.61*sin(a)**2,t)
    def plate(y,a,extra=0):
        p=m.body(y,a,1.41+extra)
        p[...,2]+=(2.42*np.maximum(0,cos(a))**5+1.27*np.exp(-(a/.14)**2))*sin((y-98.5)*pi/41)
        return p
    strength=.09+.29*t+.17*cos(a*12)**8
    m.grid(plate(y,a),mix('192238','687687',strength),'metal')
    for d in signs:
        for j in range(4):
            u=np.linspace(0,1,10)
            arc=plate(130.32-24*u+j*1.48,d*(.98-.19*j)*(1-.89*u),.21)
            m.pipe(arc,[.1,.32,.21,.06],gilt if j==0 else '69768a','edge',5,side=Z)
    for j in range(2):
        a=np.linspace(-1.13,1.13,32)
        m.pipe(plate(130.41+4.8*sin(a)**2+1.35*j,a,.35),.36,gilt,'edge',6,side=Z)
    q=plate(126,0,.64)
    m.ell(q-.34*Z,[3.16,3.53,1.27],hide,'leather',15,7)
    m.ring(q+.14*Z,(2.84,3.29),.36,gilt,Z,18)
    m.gem(q+.81*Z,1.59,2.66,'b72735')
    for d in signs:
        for i in range(4):
            p=plate(123.58+1.82*i,d*(.22+.061*i),.78)
            leaf(m,p,p+V(2.37*d,1.89,-.38),.84)
    m.partname('Ruff')
    # The inlet at the chin flares over the gorget. Each edge folds back
    # laterally to form a row of open figure-eight pleats.
    a=np.linspace(-pi,pi,193)
    t=np.linspace(0,1,6)[:,None]
    phase=24*a
    b=a+.038*cos(phase)*t
    r=6.12+7.82*t
    y=141.47+1.66*sin(phase)*t+1.09*t-2.16*cos(a)
    p=xyz(r*sin(b),y,(r*.89)*cos(b)-.48)
    m.grid(p,mix('ba926c',ivory,.69+.26*sin(phase)),'silk')
    m.pipe(p[-1],.23,pearl,'silk',5,side=Z)
    m.loft([[136.32,9.19,8.32],[140.68,7.87,7.44],[143.5,6.5,6.61]],ivory,'silk',20)
    m.ring([0,136.61,0],(9.23,8.45),.56,gilt)


def pauldron(m,d):
    m.partname('Laurel_pauldron_'+str(d+1))
    with m.at([d*20.01,131.7,-.36],rot(Y,18*d)@rot(Z,12*d)):
        # The bell covers three articulated lames with a gold rolled rim.
        for j in range(3):
            y=-13.55+3*j
            w=8.2+.79*j
            m.loft([[y,w,w+1.23],[y+1,w+.25,w+1.57],[y+4.6,w-.11,w+1.24]],ocean,'metal',20)
            m.ring([0,y+.24,0],(w+.18,w+1.54),.41,gilt,Y,20)
        a=np.linspace(-pi,pi,41)
        v=np.linspace(-.3,1.55,11)[:,None]
        p=xyz(10.42*sin(a)*cos(v),-1.8+10.85*sin(v),12.3*cos(a)*cos(v))
        m.grid(p,mix(ocean,'77859b',.21+.32*cos(a*14)**8+.15*sin(v)),'metal')
        for j in [0,1,6]:
            m.pipe(p[j],.46 if j==0 else .29,gilt,'edge',6,side=Y)
        for q in p[1,::2]:
            m.ell(q,[.53]*3,light,'metal',6,4)
        for face in signs:
            with m.at([0,0,0],rot(Y,90-90*face)):
                def surface(x,y):
                    z=12.3*np.sqrt(1-(x/10.42)**2-((y+1.8)/10.85)**2)
                    return V(x,y,z+.12)
                for s in signs:
                    stem=[]
                    for i in range(8):
                        u=i*.226
                        x,y=s*5.24*sin(u),-2.29+5.24*(1-cos(u))
                        q=surface(x,y)
                        stem.append(q)
                        tip=surface(x+s*(1.84 if i%2 else -.61),y+1.87)
                        leaf(m,q,tip,.89,unit(V(q[0]*.12,.25,1)))
                    m.pipe(stem,.22,gilt,'edge',5)
                m.gem([0,.74,12.28],1.79,2.48,gilt,'metal')
                m.gem([0,.74,13.09],1.04,1.67,'ad1e38')
    m.partname('Cape_yoke')
    for j in range(2):
        path=[[-d*1.3,135-j*2,-15.02],[d*10,136-j*2,-14],[d*16,140-j*2,-9],
              [d*15,140.77-j*2,1.2],[d*14.35,137.8-j*2,9.34],[d*10.01,132.17-j*1.62,12.19]]
        m.pipe(path,[3.4,4.39,4.83,3.11,2.58,1.61],wine if j==0 else '5b1830',
               'silk',10,15,side=X,depth=.73)
    m.ell([d*10.1,131.81,12.53],[2.37,2.48,1.12],gilt,'metal',12,7)
    m.gem([d*10.1,131.81,13.61],1.38,1.72,ruby)


def poetry(m,grip):
    m.partname('Poetry')
    with m.at(grip+V(-2.06,6.35,-1.44),rot(Y,9)@rot(Z,-11)):
        def cover(w,h,z,r,c,mat):
            # Rectangular vellum block with rounded edges and stiffer covers.
            corner=np.array([[-w+.48,-r],[w-.48,-r],[w,-r*.69],[w,r*.69],
                             [w-.48,r],[-w+.48,r],[-w,r*.69],[-w,-r*.69]])
            m.grid(xyz(corner[:,0],np.array([[-h],[h]]),z+corner[:,1]),c,mat,True,True,flip=True)
        cover(6.77,8.89,0,1.38,'f3d397','silk')
        for s in signs:
            cover(7.24,9.41,1.68*s,.42,'583025','leather')
        m.bar([-6.97,-9.41,0],[-6.97,9.41,0],1.96,hide,'leather',12)
        for y in [-8.56,-5.65,5.65,8.56]:
            m.ring([-6.97,y,0],1.98,.25,gilt,Y,12)
        for s in signs:
            m.bar([s*6.22,-8.42,2.13],[s*6.22,8.42,2.13],.21,gilt)
            m.bar([-6.22,s*8.42,2.13],[6.22,s*8.42,2.13],.21,gilt)
            for d in signs:
                m.gem([s*5.72,7.94*d,2.13],.81,1.13,gilt)
        m.ring([0,1.01,2.14],(3.71,4.54),.26,gilt,Z,20)
        for j in range(8):
            a=j*pi/4
            leaf(m,V(0,1,2.19),V(sin(a)*3.09,1+cos(a)*3.86,2.22),.71)
        m.gem([0,1,2.51],.98,1.31,ruby)


def rapier(m):
    m.partname('Rapier')
    with m.at([20,94,11.55],rot(Z,13)@rot(X,17)):
        m.pipe([[0,-61,0],[0,-58,0],[0,-7,0],[0,0,0]],[.43,1.22,1.71,1.8],hide,'leather',10)
        for h,r,w in [(-62,1.28,4),(-10,1.86,1.36),(-4,1.92,1.36),(-2,1.96,2)]:
            m.bar([0,h,0],[0,h+w,0],r,gilt)
        m.bar([0,0,0],[0,12,0],1.26,'40272e','leather')
        m.ell([0,12,0],[1.91,2.21,1.91],gilt,'metal',9,6)
        m.pipe([[-6,1,0],[-4,-.24,0],[0,0,0],[4,.24,0],[7,-1,0]],.61,gilt,'metal',7,10,side=Y)
        m.pipe([[0,0,0],[4,2,1],[4.53,6,1],[3.9,9,1],[.5,11.5,0]],.63,gilt,'metal',7,12)
        m.ring([0,.18,0],(4.69,3.71),.51,gilt,unit(V(0,.89,.45)),18)


def camoes():
    m=PortraitFigure(37,177,True,'d99a70','392221','854b32')
    torso(m,ocean)
    portrait(m)
    boots(m)
    cape(m)
    breeches(m)
    cuirass(m)
    belt(m,100.13)
    pose(m,-1,[-25.41,105.15,4.06],[-9.27,115.26,21.52])
    pose(m,1,[26,105.04,2.87],[22.14,100.43,27.58])
    for s in signs:
        sleeves(m,s)
        pauldron(m,s)
    q=hand(m,-1,'grip',axis=rot(Z,28)@Y)
    m.partname('Signet')
    with m.at(q,rot(Z,28)):
        m.ring([-.21,-1.05,2.66],(1.09,1.14),.27,gilt,X,12)
        m.gem([-.21,-1.05,3.87],.77,.84,ruby)
    m.partname('Quill')
    with m.at(q,rot(Z,28)):
        m.pipe([[0,-8,0],[0,-4,0],[0,3,0],[0,11,0]],[.06,.39,.41,.31],gilt,'metal',8)
        feather(m,[[0,3,0],[.68,10,0],[.32,18,-.52],[-2.26,26,-1.72],[-5.22,31,-2.98]],
                3.11,'b79465','fff4d8')
    poetry(m,hand(m,1,'grip'))
    rapier(m)
    return bake(m)
