"""Lastiara V3. Three tailored costumes on the same two V2 poses."""
from dataclasses import dataclass
from pathlib import Path
import sys
import model
from model import xyz, along, mixed, blend, frame, medallion, leaf, signs, grad
from mesh import X, Y, Z, V, tau, sin, cos, rgb, lerp, unit, np


@dataclass(frozen=True)
class Dress:
    code: str
    dark: str
    main: str
    light: str
    shade: str
    trim: str
    jewel: str
    woven=False
    out=Path(__file__).resolve().parents[2]/'models'/'sword_pair_v3'

    def name(self,guard):
        return 'Lastiara_'+self.code+('_Guard' if guard else '_Travel')

    def bodice(self,m):
        # The V2 chest profile is sampled in separate cloth and collarbone bands.
        profile=np.array([[104,13.46,9.8,0],[112,10.86,8.32,0],[121,12.71,9.17,0],
                         [128,15.46,11.39,1],[135,16.21,10,0],[138,14.85,9.05,0],
                         [141,7.61,6.93,0],[146,6.72,6.43,0]])
        section=model.PchipInterpolator(profile[:,0],profile[:,1:])
        def point(a,y,h=0):
            a,y=np.broadcast_arrays(a,y)
            rx,rz,z=np.moveaxis(section(y),-1,0)
            x=rx*sin(a)
            volume,width,height=(4.69,34,21.2) if self.woven else (3.27,31,18.32)
            lift=np.maximum(0,cos(a))**2*(volume*np.exp(-((abs(x)-5.65)**2/width+(y-127.91)**2/height)))
            return xyz((rx+h)*sin(a),y,z+(rz+h)*cos(a)+lift)
        def neckline(a):
            delta={'Jade':.12,'Garnet':-.49,'Iris':.47}[self.code]
            return (131.11 if self.woven else 130.63)+2.83*np.exp(-((abs(sin(a))-.438)/.315)**2)+delta-1.48*(1-cos(a))
        def corset(a):return 120.84-1.86*sin(2*a)**2
        a=np.arange(104)[None,:]*tau/104
        def band(y0,y1,mat,colors,offset):
            t=np.linspace(0,1,24)[:,None]
            y=y0*(1-t)+y1*t
            m.grid(point(a,y,offset),colors(t),mat,True)
        def bodice_colors(t):
            f=np.maximum(cos(a),0)
            field=mixed('817184' if self.code!='Iris' else '646584',self.light,
                        along(.37+.39*f+.19*t-.16*sin(a*4)**2))
            edge=np.clip((np.abs(sin(a))-.636)*3.2,0,1)
            return lerp(field,rgb(self.dark),along(.93*edge))
        band(104,corset(a),'silk',lambda t:mixed(self.dark,self.main,along(.31+.23*cos(8*a)+.35*t)),.17)
        band(corset(a),neckline(a),'silk',bodice_colors,.21)
        band(neckline(a),141.47,'skin',lambda t:mixed('f4bcaa',model.skin,along(.55+.37*t+.06*cos(2*a))),0)
        a=np.linspace(-np.pi,np.pi,156)
        for height,r,c in [(corset(a),.43,self.trim),(neckline(a),.534,self.trim),
                           (neckline(a)-.82,.241,self.dark),(neckline(a)-1.27,.122,self.trim)]:
            m.pipe(point(a,height,.29),r,c,'edge',8)
        for s in signs:
            for j in [0,1]:
                z=np.linspace(0,1,28)
                angle=s*(.071+j*.21+z*(.57+.2*j))
                y=111.4+z*(corset(angle)-111.4)
                m.pipe(point(angle,y,.38),.219,self.trim,'edge',7)
            for off in [0,.093]:
                t=np.linspace(0,1,28)
                angle=s*(.327+off+.416*sin(t*1.55))
                y=lerp(corset(angle),neckline(angle),t)
                m.pipe(point(angle,y,.38),.181 if off else .27,self.trim,'edge',7)
            if self.woven:
                continue
            # Slender curved straps connect the neckline and cape.
            q=point(.88*s,neckline(.88*s),.39)
            strap=[q,V(13.15*s,136.43,6.48),V(13.88*s,139.51,5),
                   V(13.39*s,141.72,1.64),V(12.77*s,140.35,-4.61),
                   V(12.98*s,136.1,-9.1),V(s*12.06,131.36,-13.91)]
            m.pipe(strap,.639,self.dark,'silk',9,27,side=X,depth=.49)
            for edge in [-1,1]:
                m.pipe(np.array(strap)+X*edge*.54,.145,self.trim,'edge',6,27)
            medallion(q,1.56,V(s*.66,0,.84),self.jewel)
        upper=(131.32,point(0,131.32,.51)[2],1.67) if self.woven else (130.86,13.38,1.66)
        for y,z,r in [(120.25,10.21,1.63),upper]:
            m.gem(V(0,y,z),r,r*1.39,self.trim,'edge',sides=4)
            m.gem(V(0,y,z+.55),r*.65,r*.9,self.jewel,'jewel')
        # A narrow velvet choker with a small drop above the neckline.
        m.loft([[142.34,6.65,6.58,.35],[144.28,6.57,6.34,.42]],self.dark,'silk',44)
        for y in [142.34,144.28]:
            m.pipe(xyz(6.62*sin(a),y,6.57*cos(a)+.4),.196,self.trim,'edge',7)
        medallion(V(0,143,6.96),1.08,Z,self.jewel)
        m.pipe([[0,142.08,7.1],[0,140.61,7.64],[0,138.45,9.31]],.16,self.trim,'metal',7,14)
        m.gem(V(0,138.01,9.58),.826,1.42,self.trim,'edge')
        m.gem(V(0,138.05,9.94),.581,1.08,self.jewel,'jewel')

    def sleeves(self,m,s,shoulder,elbow):
        # Shoulder and upper arm, then a dropped sleeve with a leaf clasp.
        d=unit(elbow-shoulder)
        # One continuous profile from the shoulder cap to inside the cuff.
        m.transform=frame(-d,Z),shoulder
        m.loft([[-18.4,3.67,3.87],[-12,4.78,4.96],[-6,5.31,5.46],
                [-1.4,5.66,5.94,0,-.17*s],[1.2,5.47,5.84,-.14,-.58*s],
                [3.06,4.24,4.93,-.13,-1.43*s],[4.23,2.48,2.77,-.11,-2.21*s],
                [4.58,.32,.63,-.11,-2.65*s]],model.skin,'skin',32,35)
        m.transform=model.origin
        start=11.1 if self.code!='Iris' else 9.89
        m.pipe([shoulder+d*start,lerp(shoulder,elbow,.667),elbow],
               [5.23,5.16,4.27,4.21],self.dark,'silk',26,21)
        m.ell(elbow,[4.52]*3,self.dark,'silk')
        m.transform=frame(-d,Z),shoulder
        a=np.linspace(-np.pi,np.pi,54)
        y=-start-1.86-1.62*s*sin(a)
        r=5.62
        m.grid(xyz(r*sin(a),y+np.linspace(-2.24,2.76,7)[:,None],r*cos(a)),
               grad(self.dark,self.main,7),'silk')
        for edge in (-2.24,2.76):
            m.pipe(xyz(r*sin(a),y+edge,r*cos(a)),.31,self.trim,'edge',7)
        medallion(V(4.41*s,-start-3.21,3.76),1.87,V(s*.7,0,.76),self.jewel)
        for j in range(7):
            a0=s*(.26+j*.417)
            n=V(sin(a0),0,cos(a0))
            pos=r*n-Y*(start+3.98+1.62*s*sin(a0))
            leaf([pos,pos-Y*1.12+n*.39,pos-Y*(2.34+.54*sin(j*2.6))+n*.61],.88,self.light,mat='silk',side=n,steps=7)
        m.transform=model.origin

    def skirt(self,m,surface):
        wine=self.code=='Garnet'
        night=self.code=='Iris'
        bright=self.light
        metal=self.trim
        # The left leg leads in both poses. Open the lining as well as the outer panel.
        # Move the two selvages apart with a curved seam at knee height.
        def slit(t):
            f=np.clip((t-.538)/.454,0,1)
            return f**.82*(1.64-.64*f)
        def inner(a,t,h=0):
            shift=slit(t)
            return surface(.433+a+shift*(.754-1.286*a/tau),t,h)
        a=np.linspace(0,tau,194)[None,:]
        t=np.linspace(1,0,58)[:,None]
        ang=.433+a+slit(t)*(.754-1.286*a/tau)
        fold=.5+.34*sin(15*ang+1.07*t)+.145*sin(30*ang+1.56*t+.4)
        def line(path,r=.21,c=metal):
            m.pipe(path,r,c,'edge',7)
        def fabric(c0,c1,a,t):
            grain=.57+.27*sin(15*a+1.07*t)+.12*sin(30*a+1.56*t+.4)
            return mixed(c0,c1,along(grain))
        m.grid(inner(a,t),mixed(self.shade,bright,along(.28+.68*fold)),'silk')
        for seam in [0,tau]:
            v=np.linspace(.538,1.,63)
            line(inner(seam,v,.51),.355)
            line(inner(seam+(.028 if seam==0 else -.028),v,.37),.129,self.dark)
        border=.885 if not night else .825
        q=np.linspace(.979,border,12)[:,None]
        m.grid(inner(a,q,.27),fabric(self.dark,self.main,a,q),'silk')
        ring=np.linspace(0,tau,245)
        for z,r in [(1,.22),(.977,.33),(border,.33),(border-.017,.152)]:
            line(inner(ring,z,.46),r)
        for i in range(28):
            alpha=tau*(i+.5)/28
            u=np.array([0,.049,0,-.049,0])
            v=np.array([0,.5,1,.5,0])
            line(inner(alpha+u,border+.015+v*(.949-border),.51),.14)
            if i%2==0:
                line(inner(alpha+.5*u,border+.022+v*(.935-border),.57),.1,bright)
        # Cut two outer panels. The opening, length and second layer differ by costume.
        for s in signs:
            def panel(u,t,h=0):
                opening=(.11+.91*t**1.48 if wine else .204+.468*t**1.17)
                if night:opening=.078+.32*t+.084*sin(t*5)
                if s==1:
                    opening=np.maximum(opening,.13+.97*t**1.21)
                ang=s*(opening+(np.pi-opening)*u)
                length=(.786+.14*sin(np.pi*u)-.046*cos(9*u) if wine else
                        .923+.041*sin(3.1*u)-.032*cos(8*u))
                if night:length=.94-.051*cos(6*np.pi*u)
                return surface(ang,t*length,1.16+.61*t+.37*sin(ang*6+t)+h)
            u=np.linspace(0,1,97)
            v=np.linspace(1,0,54)[:,None]
            a0=(.117+.66*v**1.23)*(1-u)+np.pi*u
            dye=fabric(self.dark,self.main,s*a0,v)
            if night:dye=lerp(dye,rgb('53529f'),along(.44*v**3))
            m.grid(panel(u,v),dye,'silk',flip=s==-1)
            z=np.linspace(.017,1,89)
            for w,r in [(0,.34),(.026,.133)]:
                line(panel(w,z,.22),r)
            for h in (1,.973):
                line(panel(u,h,.22),.29 if h==1 else .14)
            # A repeated pointed leaf border at the opening.
            for i in range(6):
                start=.38+.098*i
                size=.067
                line(panel(np.array([.015,.037,.063,.037,.015]),
                           start+size*np.array([1,.59,0,.26,1]),.36),.142)
            if wine:
                # Scalloped, pearl-coloured hip drape over the long garnet skirt.
                t=np.linspace(0,1,32)[:,None]
                def petal(t,u,h=0):
                    ang=s*(.274+.75*t+1.74*u)
                    return surface(ang,t*(.38+.15*sin(np.pi*u)+.031*cos(6*np.pi*u)),2.67+h)
                m.grid(petal(t,u),fabric('b98660',bright,s*(.274+.75*t+1.74*u),t),'silk',flip=s==1)
                for end in [1,.944]:line(petal(end,u,.31),.24)
                line(petal(t[:,0],0,.18),.32)
            elif night:
                # Silver arched rays on the blue overskirt.
                for j in range(7):
                    w=np.linspace(0,1,27)
                    x=.056+.126*(w+j)
                    y=.939-.144*sin(np.pi*w)
                    line(panel(x,y,.32),.15)
                    line(panel(.056+.126*(j+.5)+V(0,.018,0,-.018,0),
                               V(.854,.893,.934,.893,.854),.34),.21,bright)
            else:
                # A second, shorter layer with a sweeping cut.
                q=np.linspace(1,0,31)[:,None]
                def flap(w,t,h=0):
                    return surface(s*(.141+t*.966+w*1.715),t*(.549+.18*sin(3.24*w)),2.6+h)
                m.grid(flap(u,q),fabric(self.dark,'188379',s*(.141+q*.966+u*1.715),q),'silk',flip=s==-1)
                for h in (1,.963):line(flap(u,h,.18),.253)
                line(flap(0,z,.24),.316)
        # Narrow embroidered stole, or a short split waist sash.
        length=.334 if wine else (.519 if night else .479)
        def stole(t,w,h=0):
            width=.198 if not night else .28
            depth=.041+length*t*(1-.167*abs(w))
            return surface(w*width*(1-.29*t),depth,3.13+h+.28*cos(2.81*w))
        t=np.linspace(0,1,55)
        w=np.linspace(-1,1,19)
        m.grid(stole(t[:,None],w),grad(self.dark,self.main,len(t)) if not night else grad(bright,'91afd5',len(t)),'silk',flip=True)
        for s in signs:
            line(stole(t,s,.23),.289)
            line(stole(t,s*.86,.27),.129)
        line(stole(1,w,.17),.29)
        thread=self.dark if night else metal
        line(stole(np.linspace(.21,.79,32),0,.33),.203,thread)
        for j in range(3):
            for s in signs:
                dt=.27+j*.128
                line(stole(dt+V(.016,.046,.126,.062,.016),
                           s*V(.56,.14,0,.4,.56),.38),.162,thread)
        for radius,col in [(1,thread),(.57,self.jewel)]:
            line(stole(.797+radius*V(-.126,0,.126,0,-.126),
                       radius*V(0,.44,0,-.44,0),.36),.235,col)

    def mantle(self,m,cape,layer):
        u=np.linspace(-1,1,163)
        m.pipe(layer(u,1),.31,self.trim,'edge')
        m.pipe(layer(u,.942),.19,self.trim,'edge')
        for i in range(25):
            a=(i-12)*.078
            leaf([layer(a,.954),layer(a,1),layer(a,1.082)],1.03,
                 self.trim if i%2==0 else self.light,mat='silk',side=-Z,steps=7)
        m.group('Mantle_Embroidery',blend('Hem','Mantle',49,97))
        for s in signs:
            z=np.linspace(.031,1,116)
            for a,r in [(.992,.37),(.913,.172)]:
                m.pipe(cape(s*a,z,.22),r,self.trim,'edge',7)
        for t in (1,.945):
            m.pipe(cape(u,t,.33),.26,self.trim,'edge',7)
        for a in np.linspace(-.835,.835,15):
            m.pipe(cape(a+V(0,.038,0,-.038,0),V(.869,.91,.944,.91,.869),.46),
                   .18,self.trim,'edge',6)

    def finish(self,m,arms):
        # Contrast at cuffs and upper arms is independent of the pose.
        for s,(shoulder,elbow,wrist) in arms.items():
            if self.woven:
                self.bracer(m,s,shoulder,elbow,wrist)
                continue
            k=model.law(s)
            m.group('Embroidered_Sleeves','Arm'+k)
            d=unit(elbow-shoulder)
            for frac,r in [(.818,4.56),(.866,4.55)]:
                q=lerp(shoulder,elbow,frac)
                m.pipe([q-.356*d,q+.356*d],r,self.trim,'edge',28)
            m.group('Embroidered_Sleeves','Elbow'+k)
            d=unit(wrist-elbow)
            for height,radius in [(1.91,4.784),(2.78,4.73)]:
                q=elbow+height*d
                m.pipe([q-.4*d,q+.4*d],radius,self.trim if height>2 else self.dark,'edge',26)
            q=lerp(elbow,wrist,.235)
            m.pipe([q-1.27*d,q+1.27*d],4.64,self.main,'silk',26)
            for h in (-1.28,1.28):
                m.pipe([q+(h-.27)*d,q+(h+.27)*d],4.67,self.trim,'edge',26)
        m.group('Girdle','Hips')
        for s in signs:
            # Delicate double chain suspended below the waist.
            for i in range(2):
                a=np.linspace(.151,1.39,47)
                drop=(3.44+i*2.31)*sin(np.pi*(a-.151)/1.239)
                chain=xyz((18.33+.68*drop)*sin(s*a),109.25-drop,(15.33+.862*drop)*cos(a))
                m.pipe(chain,.168,self.trim,'edge',7)
            medallion(chain[23],1.24,V(s*.74,0,.8),self.jewel)


dresses=[
    Dress('Jade','05222d','076660','ffefd0','948268','f1bf63','a60526'),
    Dress('Garnet','350d25','a0193c','fff0d9','946f68','ffcc75','b70824'),
    Dress('Iris','0d153b','343d88','eaf4ff','8693b8','c7e8ff','4338aa'),
]
if __name__=='__main__':
    model.v2=True
    for dress in dresses:
        for index in ([2] if 'draft' in sys.argv else [2,3]):
            model.build(index,dress)
