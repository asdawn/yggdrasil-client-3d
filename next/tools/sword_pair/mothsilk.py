"""Lastiara IV. Silver-threaded moth silk, one shoulder drape and three dye baths."""
from pathlib import Path
import sys
import model
from wardrobe import Dress, dresses
from model import xyz, along, mixed, blend, frame, leaf, signs, grad
from mesh import X,Y,Z,V,tau,sin,cos,rgb,lerp,unit,np,CubicSpline,PchipInterpolator,SURFACES

SURFACES.update(mithril=(.62,.235),moth_silk=(.187,.36))
silver='e5f3ff'
steel='66829f'
ice='e4fffe'


def ramp(x):
    f=np.clip(x,0,1)
    return f*f*(3-2*f)


def wing_weights(p):
    x,y,z=p.T
    fan=ramp((72-y)/40)
    right=ramp((x+15)/30)
    upper=ramp((y-56)/43)
    return {'Mantle':upper,'Hem':1-upper-fan*(1-upper),
            'WingL':fan*right*(1-upper),'WingR':fan*(1-right)*(1-upper)}


def hem_weights(p):
    x,y,z=p.T
    lower=ramp((76-y)/47)
    right=ramp((x+9)/18)
    return {'Hips':ramp((y-81)/21),'Skirt':1-lower-ramp((y-81)/21),
            'TrainL':lower*right,'TrainR':lower*(1-right)}


class MothSilk(Dress):
    woven=True
    out=Path(__file__).resolve().parents[2]/'models'/'sword_pair_v4'

    def rig(self,m):
        for s in signs:
            k=model.law(s)
            m.bone('Wing'+k,[s*21,65,-49],'Hem')
            m.bone('Train'+k,[s*16,67,-5],'Skirt')
            m.bone('Streamer'+k,[s*29,89,-35],'Mantle')

    @staticmethod
    def airflow():
        def gust(a,b,c,lag):
            def motion(time):
                p=tau*time-lag
                return (a*(sin(p)+.18*sin(2*p+.8)),b*sin(p+.8),c*sin(p*2-.5))
            return motion
        return {'Mantle':gust(3.1,2.1,1.7,.09),'Hem':gust(4.7,3.5,1.9,.74),
                'WingL':gust(6.3,3.5,3.6,1.39),'WingR':gust(5.9,3.4,-3.5,1.92),
                'Skirt':gust(1.05,1.08,.83,.21),
                'TrainL':gust(2.68,2.08,2.17,1.04),'TrainR':gust(3.25,2.04,-2.35,1.55),
                'StreamerL':gust(6.91,4.1,3.7,.84),'StreamerR':gust(7.8,3.5,-4.3,1.08)}

    def brooch(self,m,p,normal,r,up=Y):
        # A pointed stone with a raised silver bezel and four enamelled wings.
        R=frame(up,normal)
        z=R[:,2]
        for w,h,d,c,mat in [(1,1.34,0,self.trim,'edge'),(.85,1.13,.24,self.dark,'silk'),
                            (.68,.95,.41,silver,'mithril'),(.51,.8,.56,self.jewel,'jewel')]:
            m.gem(p+r*d*z,r*w,r*h,c,mat,R,sides=6)
        for s in signs:
            for j in signs:
                pts=np.array([[s*.42,.16*j,.13],[s*1.04,j*.46,0],[s*(1.65 if j>0 else 1.37),j*1.03,-.29]])
                ribbon=p+r*pts@R.T
                leaf(ribbon,r*.31,silver,self.trim,mat='mithril',steps=9,side=z)

    def sleeves(self,m,s,shoulder,elbow):
        d=unit(elbow-shoulder)
        length=np.linalg.norm(shoulder-elbow)
        # One ring strip across the bent elbow so the bare arm has no cuff seam.
        wrist=model.arms[s][2]
        lower=unit(wrist-elbow)
        def weights(p):
            f=ramp((p-elbow)@unit(d+lower)/9+.5)
            k=model.law(s)
            return {'Arm'+k:1-f,'Elbow'+k:f}
        m.group('Sleeves',weights)
        upper=frame(-d,Z)
        profile=np.array([[-length+5.21,3.81,3.98,0,0],[-19,4.24,4.43,0,0],
                [-12,4.78,4.96,0,0],[-6,5.31,5.46,0,0],
                [-1.4,5.66,5.94,0,-.17*s],[1.2,5.47,5.84,-.14,-.58*s],
                [3.06,4.24,4.93,-.13,-1.43*s],[4.23,2.48,2.77,-.11,-2.21*s],
                [4.58,.32,.63,-.11,-2.65*s]])
        y=np.linspace(4.58,-length+5.21,39)
        rx,rz,z,x=PchipInterpolator(profile[:,0],profile[:,1:])(y).T
        a=np.arange(30)*tau/30
        shell=xyz(x[:,None]+rx[:,None]*sin(a),y[:,None],z[:,None]+rz[:,None]*cos(a))@upper.T+shoulder
        v=np.linspace(0,1,16)[1:,None]
        # Ease into the forearm and keep the inner elbow from folding back on itself.
        bend=elbow+5.21*(lower*v**2-d*(1-v)**2)
        path=np.vstack([bend,lerp(elbow+5.21*lower,wrist+3.6*lower,np.linspace(.05,1,21)[:,None])])
        radius=np.interp(np.arange(len(path)),[0,7,15,21,28,35],[3.81,3.61,3.85,3.68,2.91,2.39])
        rows=[]
        axis=upper[:,0]
        for p,tangent,r in zip(path,unit(np.gradient(path,axis=0)),radius):
            axis=unit(axis-tangent*np.dot(axis,tangent))
            rows.append(p+r*(along(sin(a))*axis+along(cos(a))*np.cross(tangent,axis)*1.045))
        m.grid(np.concatenate([shell,np.array(rows)]),model.skin,'skin',True,True,flip=True)
        m.group('Jewelled_Armlet','Arm'+model.law(s))
        m.transform=upper,shoulder
        # Narrow floating armlet, leaving skin clear from shoulder to elbow.
        a=np.linspace(0,tau,54)
        for j in signs:
            y=-15.75+j*(.49+.45*cos(2*a))-.78*sin(a)*s
            m.pipe(xyz(4.84*sin(a),y,4.94*cos(a)),.207,self.trim if j>0 else silver,'mithril')
        n=unit(V(s*.78,0,.61))
        self.brooch(m,n*4.84-Y*16.2,n,1.04)
        m.transform=model.origin

    def bracer(self,m,s,shoulder,elbow,wrist):
        # The sleeve ends below the elbow. Curved vanes point up the outside of the arm.
        d=unit(elbow-wrist)
        length=np.linalg.norm(elbow-wrist)
        k=model.law(s)
        m.group('Mithril_Bracers','Elbow'+k)
        m.transform=frame(d,unit(V(s*.81,0,.86))),wrist
        def band(a,t,h=0):
            a,t=np.broadcast_arrays(a,t)
            height=length*(.53+.139*np.maximum(cos(a),0)**4+.036*cos(3*a))
            y=.13+t*height
            r=3.14+1.31*t+.19*t*t+h
            return xyz(r*sin(a),y,r*cos(a))
        a=np.linspace(-np.pi,np.pi,56)
        t=np.linspace(0,1,24)
        m.grid(band(a,t[:,None]),grad(self.dark,self.main,len(t)),'silk')
        for v in (.015,.118,.921,1):
            m.pipe(band(a,v,.08),.339 if v in (1,.015) else .193,self.trim if v in (1,.015) else silver,'mithril')
        for i in range(5):
            angle=i*tau/5
            f=np.linspace(-1,1,11)
            def scale(t,w):
                x=angle+.581*w*(1-.64*t**2)
                return band(x,.112+t*(.918-.294*np.abs(w)),.21+.17*cos(2*w))
            m.grid(scale(t[:,None],f),mixed(steel,silver,along(.38+.53*cos(2*f))),'mithril')
            m.pipe(scale(1,f),.22,self.trim,'edge',7)
            for j in signs:
                m.pipe(scale(t,j),.16,self.trim,'edge',6)
            if i==0:
                m.pipe(scale(t,0)+Z*.26,[.07,.24,.16,.04],self.main,'silk',7)
        self.brooch(m,band(0,.54,.43),Z,1.64)
        for j in signs:
            leaf([band(j*.51,.51,.46),band(j*.76,.73,.61),band(j*.67,.98,1.14)],
                 .78,silver,self.trim,mat='mithril',side=unit(V(j*.62,0,.78)))
        m.transform=model.origin

    def boots(self,m):
        for s,(_,knee,ankle) in model.legs.items():
            k=model.law(s)
            m.group('Mithril_Greaves','Calf'+k)
            m.transform=frame(knee-ankle,Z)@np.diag([.90,1,.90]),ankle
            shin=PchipInterpolator([0,3,7,16,24,32,35,38],
                                   [[3.83,4.56,0],[3.81,4.4,0],[3.59,4.02,0],[5.4,6.37,-.4],
                                    [6.38,7.13,-.76],[6.41,7,-.65],[6.91,7.62,-.4],[7.16,7.88,-.4]])
            def greave(a,y,h=0):
                a,y=np.broadcast_arrays(a,y)
                x,z,o=np.moveaxis(shin(y),-1,0)
                return xyz((x+h)*sin(a),y,o+(z+h)*cos(a))
            # Coloured inlays on the shin, with a rising thorn and silver edge piping.
            w=np.linspace(-1,1,19)
            t=np.linspace(0,1,38)
            for j in signs:
                def plate(t,w):
                    a=j*(.39+.54*t+w*(.26+.33*t))
                    return greave(a,3.28+t*(29.3-4.41*np.abs(w)),.26)
                m.grid(plate(t[:,None],w),grad(self.dark,self.main,len(t)),'silk',flip=j<0)
                for a in (-1,1):
                    m.pipe(plate(t,a),.21,self.trim,'edge',6)
                m.pipe(plate(1,w),.27,self.trim,'edge',6)
                for i in range(3):
                    low=13+4.3*i
                    theta=j*(.58+.18*i)
                    n=unit(V(sin(theta),0,cos(theta)))
                    leaf([greave(theta*.64,low,.51),greave(theta,low+4,.68),greave(theta*1.25,low+7.9,.64)],
                         1.03,silver,self.trim,mat='mithril',side=n)
            a=np.linspace(-np.pi,np.pi,60)
            def lip(a,t):
                return greave(a,32+t*(2.36+2.62*np.maximum(0,cos(a))**7),.74)
            m.grid(lip(a,np.linspace(0,1,9)[:,None]),grad(self.dark,self.main,9),'silk')
            for top in [0,1]:
                m.pipe(lip(a,top),.31,self.trim,'edge')
            self.brooch(m,V(0,33.5,8.45),Z,2.32)
            self.brooch(m,V(0,8.71,5.26),Z,1.65)
            # Foot details follow the toe-off rotation exactly.
            m.group('Winged_Sabaton','Foot'+k)
            m.transform=model.feet[s]
            for j in signs:
                for i in range(2):
                    path=[[j*1.28,6.94,10.41],[j*(3.11+i*.56),7.91,7.07-i*.76],
                          [j*(4.41+.46*i),9.75+2.3*i,3.31-i*2.13],
                          [j*(5.01+.46*i),12.17+3.24*i,-.43-i*2.67]]
                    leaf(path,1.08,silver,self.trim,mat='mithril',side=unit(V(j,.42,.53)),steps=15)
                m.pipe([[j*3.99,6.33,3.41],[j*4.75,3.46,10],[j*4.55,2.34,15],[j*2.72,2.33,18.8],[0,2.39,20.03]],
                       .285,self.trim,'edge',7,21)
            n=unit(V(0,1,.46))
            self.brooch(m,V(0,6.89,12.37),n,1.53,-Z)
            a=np.linspace(0,tau,51)
            m.pipe(xyz(2.98*sin(a),1.44,2.71*cos(a)-2.05),.24,self.trim,'edge',7)
            m.transform=model.origin

    def finish(self,m,arms):
        super().finish(m,arms)
        self.boots(m)

    def skirt(self,m,surface):
        # Bank the hem backwards. All stitched edges share the same rest surface
        # and skin weights, including the two sides of the slit.
        def wind(a,t,h=0,outer=0):
            a,t=np.broadcast_arrays(a,t)
            p=surface(a,t,h,outer)
            fall=t**2.33
            wave=sin(5*a-4*t+.66)
            side=sin(a)
            back=.5-.5*cos(a)
            p[...,0]+=fall*(side*(9.6+3.1*wave)+2.71*cos(a*2.1+1.38*t))
            p[...,1]+=fall*(8.36+5.4*wave+2.41*sin(9*a+1.43*t)+3.3*back)
            p[...,2]-=fall*(1.16+back*(20.42+3.8*wave)+side**2*10.25)
            return p
        m.group('Pleated_Gown',hem_weights)
        super().skirt(m,wind)
        # Two narrow floating silk gores, silver-stitched and cut away over the boots.
        for s in signs:
            t=np.linspace(0,1,55)
            w=np.linspace(-1,1,26)
            def panel(t,w,h=0):
                a=s*(.971+.61*t+.193*w*(1+.44*t))
                return wind(a,t*(.79-.119*w+.081*cos(3*w)),3.79+1.31*t+h)
            m.grid(panel(t[:,None],w),grad(self.main,self.light,len(t)),'veil',flip=s==1)
            for k in signs:
                m.pipe(panel(t,k,.14),.148,silver,'mithril',6)
            m.pipe(panel(1,w,.16),.207,self.trim,'edge',6)
            m.pipe(panel(.958,w,.16),.121,silver,'mithril',6)

    def shoulders(self,m):
        # A short yoke flows across each shoulder from the brooch into the mantle.
        # It is attached to Chest to hold the clasps still during the wind cycle.
        m.group('Draped_Shoulders','Chest')
        for s in signs:
            m.transform=np.diag([s,1,1]),V(0,0,0)
            inner=CubicSpline([0,.19,.39,.6,.83,1],[[11.54,136.81,8.86],[9.17,139.71,7.44],
                              [7.96,142.32,3.82],[7.93,142.03,-3.33],[6.36,138.79,-10.33],[3.61,131.41,-16.93]])
            outer=CubicSpline([0,.19,.39,.6,.83,1],[[14.31,135.45,7.61],[18.21,136.27,6.58],
                              [21.36,136.14,3.21],[22.53,135.74,-3.72],[22.61,132.63,-9.87],[23.31,123.62,-14.12]])
            def drape(t,w,offset=0):
                t,w=np.broadcast_arrays(t,w)
                p=lerp(inner(t),outer(t),along(w))
                p[...,0]+=1.74*w**1.5*sin(t*np.pi)**2
                p[...,1]+=1.38*np.exp(-((w-.813)/.197)**2)*sin(t*np.pi)**3
                p[...,1]+=(3.67+.46*sin(13*w+3*t))*sin(np.pi*w)*sin(t*np.pi)**.53+offset
                p[...,2]+=(1.18+.53*sin(12*w+1.17*t))*sin(np.pi*w)*cos(np.pi*t)
                return p
            t=np.linspace(0,1,45)
            w=np.linspace(0,1,34)
            col=mixed(self.dark,self.main,along(.57+.27*sin(13*w+3*t[:,None])))
            m.grid(drape(t[:,None],w),col,'moth_silk')
            for i,r in [(0,.24),(.073,.125),(.91,.139),(1,.34)]:
                m.pipe(drape(t,i,.13),r,self.trim if i in [0,1] else silver,'edge',7)
            m.pipe(drape(0,w),.242,self.trim,'edge')
            m.pipe(drape(1,w),.23,self.trim,'edge')
            for i in range(6):
                v=.18+.11*i
                leaf([drape(v,.91,.22),drape(v+.04,.79,.33),drape(v+.062,.65,.31)],
                     .482,silver,side=Y,mat='mithril',steps=7)
            self.brooch(m,V(12.24,136.8,9.38),V(.41,.24,.94),2.34)
            for k in [0,1]:
                m.pipe([[12.83,135.3,9.37],[15.23,134.08-k*.83,7.6],
                        [18.51,134.59-.49*k,6.38],[20.07,136.11,5.03]],
                       .17 if k==0 else .116,silver if k else self.trim,'edge',6,19)
            m.transform=model.origin

    def drape(self,m):
        self.shoulders(m)
        m.group('Mothwing_Mantle',wing_weights)
        def cape(u,t,h=0):
            u,t=np.broadcast_arrays(u,t)
            phase=16*u-4.51*t
            billow=sin(phase)+.34*sin(phase*2.05+2.11*t)
            reach=t**1.2
            w=19.41+27.4*t**.93
            x=(w+h+(1.41+3.85*t)*billow)*sin(u*1.37)+6.61*t*t*sin(t*5.34)
            y=137.14-(101.6-9.64*u*u-6.95*cos(6.2*u)+2.88*cos(14*u))*t
            y+=reach*(5.18*sin(12*u+3*t)+3.34*cos(20*u)+3.4*u)
            z=-14.46+9.21*u*u-(66.7+8.1*u*u)*reach+billow*(1.7+4.86*t)-h*cos(u*1.37)
            z+=4.71*sin(9*t+3.28*u)*t
            return xyz(x,y,z)
        t=np.linspace(0,1,69)
        u=np.linspace(-1,1,154)
        v=t[:,None]
        shine=.44+.31*sin(16*u-4.51*v)+.18*v
        col=mixed(self.dark,self.main,along(shine))
        col=lerp(col,rgb('b8eff7'),along(.086*v**3*(.5+.5*cos(13*u+v*4))))
        m.grid(cape(u,v),col,'moth_silk')
        # Scalloped silver filigree and branching wing veins.
        for s in signs:
            for q,r,c in [(1,.38,self.trim),(.982,.148,silver),(.902,.161,self.trim)]:
                m.pipe(cape(q*s,t,.27),r,c,'mithril',7)
            for f in [.52,.65,.78]:
                z=np.linspace(0,1,28)
                for flip in signs:
                    line=cape(s*(.941+.057*sin(z*np.pi)*flip),f+.119*z,.36)
                    m.pipe(line,.152,silver,'mithril',6)
        for k,r in [(1,.37),(.958,.18)]:
            m.pipe(cape(u,k,.28),r,self.trim,'mithril',7)
        for i in range(-6,7):
            q=i*.131
            m.pipe(cape(q+V(0,.035,0,-.035,0),V(.874,.913,.957,.913,.874),.41),
                   .19,silver,'mithril',6)
        # An overlapping capelet with a shallow central notch.
        m.group('Gossamer_Capelet',blend('Mantle','Chest',117,137))
        def shell(u,t,h=0):
            return cape(u,t*(.454-.164*u*u-.065*cos(8*u)+.017*cos(36*u)),2.92+h)-Z*2.48
        m.grid(shell(u,v),mixed(self.dark,self.main,along(.58+.18*v+.22*cos(16*u-3*v))),'moth_silk')
        for k,r in [(1,.31),(.944,.16)]:
            m.pipe(shell(u,k,.16),r,self.trim,'edge',7)
        for i in range(-10,11):
            q=i*.091
            leaf([shell(q,.935,.22),shell(q,1,.24),shell(q,1.082,.18)],
                 1.02,silver if i%2 else self.trim,side=-Z,mat='mithril',steps=8)
        for s in signs:
            k=model.law(s)
            m.group('Silk_Trails',blend('Streamer'+k,'Mantle',66,103))
            def tail(w,t):
                t,w=np.broadcast_arrays(t,w)
                path=cape(s*(.851+.109*t+.069*w),t*(1.019-.064*w),3.11)
                path[...,0]+=s*t*(5.84+4.61*sin(8*t+.71*s))
                path[...,1]+=7.23*t*sin(7.32*t+s)
                path[...,2]-=t*(6.13+5.89*cos(8*t+s))
                return path
            w=np.linspace(-1,1,15)
            m.grid(tail(w,v),grad(self.main,self.light,len(t)),'veil',flip=s==-1)
            for q in signs:m.pipe(tail(q,t),.168,silver,'mithril',6)
            m.pipe(tail(w,1),.24,self.trim,'edge',6)


def silk_materials(path):
    # Store the fictional fabric and shared material definition in the portable GLB.
    import struct,json
    contents=path.read_bytes()
    size=struct.unpack_from('<I',contents,12)[0]
    doc=json.loads(contents[20:20+size])
    binary=contents[20+size:]
    doc['asset']['generator']='Lastiara IV / Moth silk'
    doc['extras']={'fabric':'秘银与天蛾丝混纺','properties':['轻盈','抵御物理攻击','抵御魔法攻击']}
    for material in doc['materials']:
        name=material['name']
        if name.endswith('_veil'):
            material.pop('emissiveFactor',None)
            material['pbrMetallicRoughness'].update(baseColorFactor=[1,1,1,.43],metallicFactor=.19,roughnessFactor=.39)
        if name.endswith(('_silk','_moth_silk','_veil')):
            material['extras']=doc['extras']
            material['extensions']={'KHR_materials_sheen':{'sheenColorFactor':[.18,.23,.29],'sheenRoughnessFactor':.53}}
    doc['extensionsUsed']=sorted(set(doc.get('extensionsUsed',[])+['KHR_materials_sheen']))
    data=json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode('utf8')
    data+=b' '*(-len(data)%4)
    path.write_bytes(struct.pack('<4sIIII',b'glTF',2,20+len(data)+len(binary),len(data),0x4e4f534a)+data+binary)


if __name__=='__main__':
    model.v2=True
    for original in dresses:
        costume=MothSilk(**vars(original))
        if 'jade' in sys.argv and costume.code!='Jade':continue
        for i in ([2] if 'draft' in sys.argv else [2,3]):
            model.build(i,costume)
            silk_materials(costume.out/(model.m.name+".glb"))
