"""Revision of our standing figure 38. Dimensions in cm, +Z is front.
Visual reference only: julian's Aqua konosuba, Sketchfab ed0a8da.
No external geometry, texture or fixed camera projection is used.
"""
from geometry import *
from anatomy import torso, legs, pose, hand
from portrait import portrait

blue='444b9b'
navy='303572'
boot='303360'
azure='7fbef7'
sky='d4f6ff'
lime='6cda9b'
white='f7f7ff'
yellow='ffda64'

class AquaFigure(Figure):
    generator='Legends | sculpt 04'
    visual_reference={
        'title':'Aqua konosuba', 'author':'julian (@julianmigueldescolado2008)',
        'source':'https://sketchfab.com/3d-models/aqua-konosuba-ed0a8da0978f4779b3353a84bd21bef2',
        'sourceLicense':'https://creativecommons.org/licenses/by/4.0/',
        'note':'Public preview used for visual reference. Revised Legend_38 geometry, proportions, outfit and pose.'
    }

    def grid(self,p,c,mat='cloth',loop=False,caps=False,flip=False,flat=False):
        # Re-sample the old parametric surfaces along their edge loops. Keep
        # the normals of the original smooth surfaces, especially at the jaw.
        l,n=p.shape[:2]
        counts={'Face':(21,30),'Neck':(6,12),'Torso':(15,24)}
        if self.part.startswith('Hand_'):count=(5,6) if n>=12 else (5,5)
        else:count=counts.get(self.part)
        if count is None:
            return super().grid(p,c,mat,loop,caps,flip,flat)
        h,w=count
        i=np.rint(np.linspace(0,l-1,min(l,h))).astype(int)
        j=np.rint(np.linspace(0,n-1+int(loop),min(n,w),endpoint=not loop)).astype(int)
        if self.part=='Face':
            i=np.array([0,2,5,8,12,15,18,20,22,23,25,27,30,33,37,41,49,62,73,80])
            j=np.r_[0:9,10:16:2,18:79:10,82:88:2,88:96]
        if self.part=='Torso':
            i=np.r_[14,19,24,29,32,35,38,40,42,45,48,51,53,55,57]
        sample=np.ix_(i,j)
        P=p[sample]
        C=np.broadcast_to(col(c),p.shape)[sample]
        super().grid(P,C,mat,loop,caps,flip,flat)
        du=np.gradient(p,axis=1)
        if loop:du[:,0]=p[:,1]-p[:,-1]
        norm=unit(np.cross(du,np.gradient(p,axis=0)))[sample]
        if self.part=='Face':
            # Softly direct the shading across the planes of the cheeks.
            light_dir=unit(V(0,.21,1))
            front=np.clip(norm[:,:,2:3]*2,0,1)
            norm=unit(lerp(norm,light_dir,front*.48))
        if loop:norm=np.concatenate([norm,norm[:,:1]],axis=1)
        norm=unit(norm.reshape(-1,3)@np.linalg.inv(self.transform[0]))
        target=self.groups[self.part][mat][-3 if loop and caps else -1][1]
        valid=np.linalg.norm(norm,axis=1)>.95
        target[valid]=norm[valid]*(-1 if flip else 1)

    def draw_eye(self,surface,side):
        # Model the rims, coloured irises and catchlights as separate curved patches.
        def eye(u,v,d):
            x=3.62+2.32*u
            y=8.84+1.78*v+.29*u
            return surface(x,y,.18+.48*(1-u*u)*(.97-.45*v*v)+d)
        top=lambda u:np.maximum(0,1-u**2)**.72
        bot=lambda u:-.78*top(u)
        u=np.linspace(-1,1,13)
        v=np.linspace(0,1,4)[:,None]
        self.grid(eye(u,lerp(bot(u),top(u),v),0),mix('fffdfe','bfbde2',.58*v**4),'eye')
        t=np.linspace(-1,1,15)
        ix=.63*t-.09
        r=np.sqrt(np.maximum(0,1-t*t))
        iy=lerp(np.maximum(.16-r,bot(ix)),np.minimum(.16+r,top(ix)),np.linspace(0,1,10)[:,None])
        radius=np.sqrt(t*t+(iy-.16)**2)
        tone=mix('102c70','51cbff',np.clip(.62-.94*iy,0,1))
        tone=lerp(tone,rgb('191838'),np.clip((radius-.798)*6,0,1)[...,None])
        tone=lerp(tone,rgb('0d1946'),np.clip((.618-radius)*8,0,1)[...,None])
        self.grid(eye(ix,iy,.097),tone,'eye')
        for x,y,w in [(-.07-side*.245,.42,.345),(-.04+side*.296,-.32,.157)]:
            a=np.arange(9)*tau/9
            self.grid(eye(x+np.array([[0],[1]])*cos(a)*w/2.31,
                          y+np.array([[0],[1]])*sin(a)*w/1.86,.172),'ffffff','light',True)
        arc=top(u)
        line=np.vstack([eye(u,arc,.172),surface(6.63,10.46,.34)])
        w=np.r_[.078+.41*np.sqrt(1-u*u)+.15*u,.01]
        self.grid(np.stack([line-.16*w[:,None]*Y,line+.68*w[:,None]*Y]),'181832','ink')
        self.grid(np.stack([eye(u,bot(u),.067),eye(u,bot(u)-.047,.073)]),'473249','ink')
        u=np.linspace(0,1,10)
        x=1.31+4.79*u
        y=12.32+1.19*sin(u*2.35)
        self.grid(np.stack([surface(x,y,.24),surface(x,y+.29*sin(.37+2.7*u),.24)]),'415580','ink')

    def draw_smile(self,surface):
        u=np.linspace(-1,1,15)
        x=u*1.61
        y=3.47+.41*u**2-.063*u
        self.grid(np.stack([surface(x,y-.126*(1-u*u),.134),surface(x,y+.043,.147)]),'9a4d52','ink')

    def draw_hair(self):
        self.partname('Hairline')
        a=np.arange(23)[None,:]*tau/23
        t=np.linspace(0,1,9)[:,None]
        base=np.arcsin((8.11+6.19*cos(a)-12.32)/12.51)
        b=lerp(base,1.559,t)
        self.grid(xyz(9.35*cos(b)*sin(a),12.32+12.51*sin(b),-1.16+11.03*cos(b)*cos(a)),
                  mix('568edb',sky,.33+.39*sin(b)+.085*sin(9*a)),'hair',True)
        self.partname('Fringe')
        # The centre fringe falls to the bridge, leaving air around each iris.
        locks=[(-6.41,-7.19,-7.38,7.27,1.59),(-4.86,-5.72,-5.41,10.22,1.89),
               (-3.25,-3.91,-2.41,11.84,1.87),(-1.38,-2.14,-.27,8.59,1.83),
               (.52,.71,1.03,7.13,1.78),(2.8,3.91,5.54,11.16,2.02),
               (4.35,5.74,7.17,8.43,1.98),(6.02,7.51,8.61,5.31,1.35)]
        def z(x):return 10.46*np.sqrt(max(.14,1-(x/9.61)**2))
        for i,(x,u,v,y,w) in enumerate(locks):
            mid=.68*u+.32*v
            self.tuft([[x*.55,24.17,.49],[x,21.11,z(x)*.69],[u,17.18,z(u)],
                       [mid,lerp(17.18,y,.53),z(mid)+.51],[v,y,z(v)+.41]],
                      w,8,6,.48,shade=i%3*.055)
        for s in signs:
            self.tuft([[6.67*s,19.14,4.47],[8.05*s,13.65,5.99],[8.53*s,5.12,5.74],
                       [7.63*s,-1.53,6.91],[5.85*s,-5.35,9.22],[3.26*s,-7.62,10.31]],
                      1.81,11,7,.62)
            self.tuft([[7.12*s,17,2.85],[8.91*s,11.32,3.58],[9.13*s,3.12,2.31],
                       [10*s,-1.15,4.04],[8.79*s,-3.89,4.92]],1.16,8,6,.59)
        for i in range(3):
            self.tuft([[-6.13,15.6-i,2.4],[-10.19,15.71-i,1.74],
                       [-13.17+i*1.2,16.62-i*1.49,1.35],[-15.77+i*1.91,21.71-i*3.42,1.85]],
                      1.36-i*.216,7,5,.47,unit(Y+X*.42))
        self.partname('Blue_loop')
        a=np.linspace(-pi*.84,pi*.85,21)[:,None]
        b=np.arange(8)*tau/8
        r=1.06+.49*(1-cos(a*2))+.22*cos(3*b+a)
        self.grid(xyz((5.51+r*cos(b))*sin(a),29.42+(5.54+r*cos(b))*cos(a),
                       -4.97+3.13*sin(b)+1.09*cos(a)),
                  mix('4475c5',sky,.42+.29*sin(2*b+a)+.11*cos(b*3+a)),'hair',True,True)
        self.ell([0,27.85,-1.61],[3.89,3.87,3.99],'36b7ff','jewel',12,8)
        self.ell([-1.25,29.5,1.85],[.82,.76,.26],'eafdff','light',7,4)
        for s in signs:self.ell([3.68*s,25.12,-.32],[1.31]*3,yellow,'metal',7,4)
        self.partname('Tresses')
        # Fan down the back and curve around the waist outside the skirt.
        for i in range(-4,5):
            u=i/4
            edge=abs(u)
            x=u*19.45
            end=-61.64+4.85*sin(i*1.78)+6*edge
            self.tuft([[u*3.24,20.83,-4.49],[u*7.84,12.16,-10.87+5.21*edge**2],
                       [u*10.64,-3.72,-14.46+6.33*edge**2],
                       [x*.88+1.14*sin(i*2),-21.27,-17.89+4.47*edge**2],[x*1.06+.82*cos(i),-39.28,-22.32+6.78*edge**2],
                       [x*1.026+1.26*cos(2*i),end*.846,-23.81+7*edge**2],[x*.913+2.61*sin(i),end,-24+5*edge**2]],
                      3.52+.57*cos(2*i),11,6,.99,shade=.033*(i%3),tail=True)

    def tuft(self,path,w,n,k,depth,across=X,shade=0,tail=False):
        t=np.linspace(0,1,n)[:,None]
        q=curve(path,n)
        tangent=unit(np.gradient(q,axis=0))
        front=unit(np.cross(tangent,across))
        width=np.cross(front,tangent)
        a=np.arange(k)[None,:]*tau/k
        radii=[.48,.71,.92,1,.91,.44,.015] if tail else [.34,.76,1,1,.75,.38,.017]
        r=w*PchipInterpolator([0,.2,.42,.57,.77,.91,1],radii)(t)
        p=q[:,None]+(r*sin(a))[...,None]*width[:,None]+(r*depth*cos(a))[...,None]*front[:,None]
        hl=np.exp(-((t-.306-.051*sin(a))/.101)**2)
        c=.36+.18*cos(a)**2+.077*sin(2*a+1.67*t)+.33*hl+shade
        if tail:c=.24+.28*cos(a)**2+.085*cos(a*4+t)-.1*t+shade
        self.grid(p,mix('4e87e2',sky,np.clip(c*1.12,0,1)),'hair',True)

def outfit(m):
    m.partname('Doublet')
    # Hem attached to two fitted darts, forming a double point in front.
    a=np.arange(28)[None,:]*tau/28
    hem=100.2-6.33*np.maximum(0,1-abs(np.arccos(cos(a))-.67)/.67)
    t=np.array([0,.063,.18,.33,.57,.81,1.])[:,None]
    y=lerp(hem,111.2,t)
    q=m.body(y,a,.23+2.13*(1-t)**2+.48*np.exp(-((t-.67)/.12)**2))
    m.grid(q[2:],mix(blue,'1e214f',.15*(1-cos(a*5+t[2:]*2))*(1-t[2:])),'cloth',True)
    m.grid(q[:2],light,'edge',True)
    m.grid(q[1:3],white,'silk',True)
    # Narrow central placket, fitted across the bust to the collar jewel.
    y=np.array([100.24,101.2,103,105.2,106.4,107.4,109.4,111,113,115,117,119,120,122,124,126,128,130,132,134])[:,None]
    off=np.where(y<111.2,np.interp(y[:,0],q[:,0,1],q[:,0,2])[:,None]-m.body(y,0)[:,:,2]+.16,.25)
    m.grid(m.body(y,np.array([-.047,.047]),off),white,'silk')
    m.partname('Sailor_collar')
    m.loft([[138.91,6.4,6.04,-.88],[140.2,4.82,5.21,-.76],[143,4.33,4.88,-.62]],'363169','silk',16)
    m.loft([[140.44,4.67,5.22,-.76],[141.18,4.61,5.17,-.74]],'8377be','silk',16,caps=False)
    for s in signs:
        # Roll the narrow sailor collar over the shoulder.
        edge=np.array([[2.6,132,7.84],[6.41,135,6.15],[10.75,136.57,4.72],[13.49,137.62,1.94],
                       [13.17,138.13,-1.85],[12.38,137.17,-5.63],[10.97,133.76,-8.16],
                       [6.12,129.71,-11.18],[0,125.66,-12.27]])
        inner=np.array([[.53,133,7.72],[2.17,136.97,5.36],[4.39,139.79,3.4],[6.11,140.46,.84],
                        [6.11,140.12,-2.38],[5.48,139.56,-4.71],[4.55,138.98,-6],[2.53,138.5,-6.74],[0,138.46,-6.91]])
        for lo,hi,c in [(0,.13,navy),(.13,.51,'6972bd'),(.51,1,white)]:
            m.grid(np.stack([lerp(edge,inner,l) for l in [lo,hi]])*V(s,1,1),c,'silk',flip=s<0)
    m.partname('Green_bow')
    pin=V(0,133.1,8.06)
    with m.at(pin,rot(X,-19)):
        for s in signs:
            with m.at([0,0,0],np.diag([s,1,1])):
                # Sculpt a pair of overlapping loops with deep middle creases.
                for sign in signs:
                    edge=np.linspace(0,1,6)[:,None]
                    u=np.linspace(0,1,5)
                    x=1+edge*(7.01+.56*sin(u*pi))
                    y=sign*(.03+u*(1.01+2.41*edge))+.94*edge
                    z=.45+1.27*sin(edge*pi)*sin(u*pi)-1.42*edge**3
                    m.grid(xyz(x,y,z),mix('238674','a9f6aa',.2+.6*sin(pi*u)+.15*edge),'silk',flip=sign<0)
                m.pipe([[1.18,.31,-.07],[4.32,.63,-.45],[8.28,.87,-1.66]],
                       [1.16,2.22,3.21],'409777','silk',6,4,side=Y,depth=.27)
                tail=np.array([[[.99,-.72,.11],[2.66,-.49,-.19]],
                               [[1.42,-3.18,.55],[4.49,-2.11,.24]],
                               [[2.56,-6.21,1.19],[5.91,-4.41,1.31]],
                               [[2.92,-6.98,1.17],[6.35,-5.23,1.36]]])
                m.grid(tail[:3],lime,'silk')
                m.grid(tail[2:],yellow,'edge')
        m.ell([0,0,1.31],[2.09,2.21,.91],yellow,'metal',10,5)
        m.ell([0,0,1.93],[1.57,1.72,.91],'1b82d1','jewel',10,5)
        m.ell([-.44,.57,2.77],[.41,.36,.13],'edffff','light',6,4)

def pleats(m):
    # Two independent layers. The skirt, hem edging and lining share rings,
    # preventing gaps when viewed from the side.
    for lower in [True,False]:
        m.partname('Violet_lining' if lower else 'Royal_skirt')
        n=10
        a=np.arange(n*5)[None,:]*tau/(n*5)
        if lower:
            rows=[[74.9,24.86,21.66],[77.68,22.38,20.21],[82.1,19.03,16.64],[89.7,14.24,11.2]]
        else:
            rows=[[80.42,24.25,21.8],[81.11,24.15,21.67],[83.14,23.21,20.96],[85.91,21.9,19.76],
                  [89.9,18.22,14.39],[94,15.33,10.97],[99,12.67,8.95],[101.4,11.07,7.02]]
        y,rx,rz=np.array(rows).T[:,:,None]
        w=(y[-1]-y)/(y[-1]-y[0])
        f=cos(n*a+.13+.51*w)
        r=1+(.011+.065*w)*(f-.21*cos(2*n*a+w))
        q=xyz(rx*r*sin(a),y+w*(.53*f+.85*cos(3*a+.41)),rz*r*cos(a)-1.17)
        if lower:
            m.grid(q,mix('49346f','a974be',.45+.28*f+.16*w),'cloth',True)
        else:
            m.grid(q[:2],navy,'silk',True)
            m.grid(q[1:3],mix('d99839','fff19b',.66+.28*f[1:3]),'edge',True)
            m.grid(q[2:],mix('26337b','526bcd',(.44+.27*f+.23*w)[2:]),'silk',True)
        m.grid(np.stack([q[0]*V(.92,1,.92)+.76*Y,q[0]]),'4e366b' if lower else navy,'cloth',True)
        if lower:
            m.grid(np.stack([q[0]*V(.92,1,.92)+.76*Y,q[0]*V(.26,1,.26)+6.4*Y]),'453163','cloth',True)

def footwear(m,s):
    _,knee,ankle=m.leg[s]
    m.partname('Boot_'+str(s+1))
    # Stacked horizontal contours give the toe and heel a continuous contact
    # patch. Blend the rotation out at the ankle to match the upright shaft.
    a=np.arange(14)[None,:]*tau/14
    rows=[[0,3.76,10.76,6.87],[.45,4.16,11.72,6.98],[1.66,4.27,11.86,7.04],
          [2.47,4.26,11.9,7.12],[4.47,4.16,10.91,6.42],[5.41,3.78,8.37,4.03],
          [7.09,3.61,5.18,.83],[9.25,3.52,4.05,-.43]]
    y,rx,rz,z=np.array(rows).T[:,:,None]
    x=rx*sin(a)*(1+.075*cos(a)*(1-y/9.25))
    toe=rz*cos(a)+z
    theta=(8*s+4)*pi/180*np.clip((9.25-y)/4,0,1)
    sole=xyz(ankle[0]+x*cos(theta)+toe*sin(theta),y,ankle[2]+toe*cos(theta)-x*sin(theta))
    m.grid(sole[:3],'251e3e','leather',True)
    # A fan without duplicate centre vertices or zero-area triangles.
    m.raw(np.vstack((sole[0],sole[0].mean(axis=0))),[[k,14,(k+1)%14] for k in range(14)],
          '251e3e','leather')
    m.grid(sole[2:],boot,'leather',True)
    m.partname('Knee_boot_'+str(s+1))
    # White stocking and dark heel meet along a gold-edged V, dipping at the shin.
    v=6.31*np.maximum(1-np.arccos(cos(a))*.63,0)
    rows=[[4.51,3.51,4.17,-.72],[9.25,3.52,4.05,-.43],[11.5,3.17,3.79,-.12],
          [15,3.17,3.84,-.25],[21,3.53,4.03,-.66],[29,4.48,5.16,-1.11],
          [34,4.68,5.32,-1.25],[39,4.29,4.87,-.84],[44,3.68,4.27,-.34],
          [48,3.88,4.58,.21],[51,4.09,4.66,.34],[57,4.86,5.51,.37],
          [61.61,5.45,6.09,.54],[63.16,5.58,6.25,.77],[67.91,6.08,6.93,1.04],
          [69.43,6.29,7.07,1.17],[71.24,6.49,7.29,1.25]]
    y,xr,zr,z=np.array(rows).T[:,:,None]
    w=np.interp(y[:,0],[50,57,61.6,63.16,67.91],[0,.54,1,1,0])[:,None]
    y=y-v*w
    t=(y-7.1)/(48-7.1)
    q=lerp(ankle,knee,np.minimum(t,1)[...,None])
    q[...,1]=y
    q[...,0]+=s*.017*np.maximum(y-48,0)
    q[...,2]-=.076*np.maximum(y-48,0)
    p=q+xyz(xr*sin(a),0,zr*cos(a)+z)
    p[1]=sole[-1]
    for lo,hi,c,mat in [(1,12,boot,'leather'),(12,13,yellow,'edge'),(13,15,'eaf2ff','silk'),(15,16,navy,'silk')]:
        m.grid(p[lo:hi+1],c,mat,True)
    seam=q[-1]+.953*(p[-1]-q[-1])
    m.grid(np.stack([p[-1],seam]),navy,'silk',True)
    hip=m.leg[s][0]
    a=a[0]
    m.partname('Leg_'+str(s+1))
    m.grid(np.stack([seam,lerp(q[-1],hip,.46)+xyz(6.84*sin(a),0,7.73*cos(a)+1.02),
                     hip+xyz(7.09*sin(a),0,8.26*cos(a))]),m.skin,'skin',True)

def sleeve(m,s):
    sh,el,wr=m.arm[s]
    a=unit(el-sh)
    b=unit(wr-el)
    m.partname('Shoulder_'+str(s+1))
    # The compact deltoid runs beneath the white sailor collar.
    arc=np.arange(16)[None,:]*tau/16
    ys,dx,rx,rz=np.array([[5.52,-3.54,.87,1.12],[4.71,-2.54,2.56,2.69],
                           [3.53,-1.18,3.55,3.84],[1.91,-.34,4.07,4.41],
                           [-.09,0,4.28,4.64],[-3.07,0,4.25,4.54],
                           [-6.09,0,4.12,4.21],[-9.17,0,3.86,4.04],
                           [-11.13,0,3.67,3.83]]).T[:,:,None]
    q=sh+np.maximum(ys,0)*Y+s*dx*X-np.minimum(ys,0)*a
    lean=np.clip(-ys/7,0,1)
    u=unit(lerp(X,unit(np.cross(Z,a)),lean))
    v=unit(lerp(Z,unit(np.cross(a,u)),lean))
    p=q[:,None]+u[:,None]*(rx*sin(arc))[...,None]+v[:,None]*(rz*cos(arc))[...,None]
    m.grid(p,m.skin,'skin',True,flip=True)
    m.partname('Sleeve_'+str(s+1))
    start=sh+a*10.34
    centers=np.array([start,start+2.63*a,start+3.09*a,start+4.41*a,start+4.69*a,
                      el-6*a,el-2.51*a,el+.6*(b-a),el+2.31*b,el+5*b,el+9*b,wr-6*b,
                      wr-2.61*b,wr-2.34*b,wr+.63*b,wr+.64*b])
    radius=np.array([4.35,4.49,4.61,4.58,4.22,3.97,3.66,3.71,3.64,3.81,3.9,4.11,4.62,4.87,4.91,2.58])[:,None]
    t=np.arange(11)*tau/11
    u=unit(np.cross(a,b))
    angle=np.array([0]*6+[.15,.5,.85]+[1]*7)[:,None]
    side=unit(np.cross(lerp(a,b,angle),u))
    w=np.array([0]*5+[.01,.062,.009,.049,.021]+[0]*6)[:,None]
    folds=radius*(1+w*cos(3*t+angle*6))
    points=centers[:,None]+(folds*sin(t))[...,None]*u+(folds*cos(t))[...,None]*side[:,None]
    for lo,hi,color,mat in [(0,2,yellow,'edge'),(2,4,blue,'silk'),(4,13,'ecf4ff','cloth'),(13,15,navy,'silk')]:
        m.grid(points[lo:hi+1],color,mat,True)
    m.grid(np.stack([start+(points[0]-start)*.81,points[0]]),yellow,'edge',True)

def aqua():
    m=AquaFigure(38,165,False,'ffe2cf',azure,sky)
    legs(m,m.skin,boot,8)
    torso(m,blue)
    portrait(m)
    pleats(m)
    outfit(m)
    pose(m,-1,[-26.44,107,5],[-39,93,22.37])
    # Keep the gripping hand beyond the two-layer hem, retaining its reach.
    pose(m,1,[18.72,104.6,-3.35],[28.78,82.62,7.98])
    for s in signs:
        footwear(m,s)
        sleeve(m,s)
    hand(m,-1,'wave')
    axis=unit(V(-.67,.66,.31))
    q=hand(m,1,'grip',axis=axis)
    m.partname('Wand')
    p=q-18.9*axis
    m.bar(q+axis*5.91,p,1.03,gold)
    m.ell(p,[3.72]*3,'2787ec','jewel',11,7)
    m.ring(p,3.81,.32,yellow,Z,10)
    m.ell(p+V(-1,1.32,3.17),[.66,.71,.32],'c6ffff','light',6,4)
    return m
