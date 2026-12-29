"""Static full volume sculptures. Author in cm with Y up, +Z facing the viewer.
Reuse the project's parametric grid, sweep, loft and gemstone primitives.
"""
import sys, struct, json
from pathlib import Path
from contextlib import contextmanager
import numpy as np
from scipy.interpolate import PchipInterpolator
ROOT = Path(__file__).resolve().parents[2]
ART, OUT = ROOT/'doc/art/legends', ROOT/'models/legends'
sys.path.insert(1,str(ROOT/'tools'))
from elf_archers.mesh import Model, SURFACES, V, X, Y, Z, rot, unit, curve, lerp, col, rgb, tau, sin, cos

signs=(-1,1)
gold='d7a04c'
light='ffdf97'
ivory='fff2d7'
pearl='f9f1e8'
ink='2b1d29'
ruby='b9263a'
leather='59382c'
bronze='955529'
steel='9daebb'
wood='72452e'
pi=tau/2

def xyz(x,y,z):
    return np.stack(np.broadcast_arrays(x,y,z),-1)

def frame(up,front):
    y=unit(up)
    x=unit(np.cross(y,front))
    return np.stack((x,y,np.cross(x,y)),1)

def mix(c,d,t):
    return lerp(col(c),col(d),np.asarray(t)[...,None])

class Figure(Model):
    def __init__(self,key,stature,male,skin,hair,shine):
        super().__init__('Legend_'+str(key))
        self.key=key
        self.scale=stature/169.6
        self.male=male
        self.skin,self.hair,self.shine=skin,hair,shine
        self.arm={}
        self.leg={}
        self.bone('Hips',[0,88,0])

    def partname(self,name):
        self.group(name,'Hips')

    @contextmanager
    def at(self,offset,R=np.eye(3)):
        prev=self.transform
        a,b=prev
        self.transform=a@R,b+a@np.array(offset)
        try:yield
        finally:self.transform=prev

    def ring(self,center,radius,tube,c=gold,normal=Y,n=32,mat='metal'):
        a=np.linspace(0,tau,n+1)
        rx,rz=radius if np.ndim(radius) else (radius,radius)
        u=unit(np.cross(normal,Z if abs(np.dot(unit(normal),Z))<.93 else -Y))
        v=unit(np.cross(u,normal))
        self.pipe(np.asarray(center)+cos(a)[:,None]*u*rx+sin(a)[:,None]*v*rz,tube,c,mat,7,side=normal,caps=False)

    def lock(self,points,w,c=None,depth=.62,side=X,n=14,mat='hair',line=True):
        """Rounded, tapered strand with a ridge on its outer surface."""
        points=curve(points,n)
        width=np.asarray(w)
        if width.ndim==0:width=np.array([w*.57,w,w*.81,.04])
        width=PchipInterpolator(np.linspace(0,1,len(width)),width)(np.linspace(0,1,n))
        self.pipe(points,width,c if c is not None else self.hair,mat,10,side=side,depth=depth)
        if line:
            dz=unit(np.cross(side,np.gradient(points,axis=0)))
            if np.mean(dz[:,2])<0:dz=-dz
            self.pipe(points+dz*width[:,None]*depth*.96,width*.085,self.shine if mat=='hair' else light,mat,5,side=side)

    def write(self,dst=None):
        """Compact unskinned glTF. Vertex colours are linear, without UVs or images."""
        dst=dst or OUT/f'{self.key}.glb'
        dst.parent.mkdir(exist_ok=True,parents=True)
        blob=bytearray()
        desc={'asset':{'version':'2.0','generator':getattr(self,'generator','Legends | sculpt 02' if self.male else 'Legends | sculpt 03')},
              'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':self.name,'children':[]}],
              'meshes':[],'materials':[],'bufferViews':[],'accessors':[]}
        if hasattr(self,'visual_reference'):
            desc['asset']['extras']={'visualReference':self.visual_reference}
        def put(arr,semantic):
            is_index=semantic=='INDEX'
            arr=np.ascontiguousarray(arr,dtype='<u2' if is_index else '<f4')
            assert np.isfinite(arr).all()
            view={'buffer':0,'target':34963 if is_index else 34962,'byteOffset':len(blob),'byteLength':arr.nbytes}
            acc={'bufferView':len(desc['bufferViews']),'componentType':5123 if is_index else 5126,
                 'count':len(arr),'type':'SCALAR' if is_index else 'VEC3'}
            if semantic=='POSITION':
                acc.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
            blob.extend(arr.tobytes())
            blob.extend(bytes(-len(blob)%4))
            desc['bufferViews'].append(view)
            desc['accessors'].append(acc)
            return len(desc['accessors'])-1
        mats={}
        total=0
        for name,groups in self.groups.items():
            prims=[]
            for mat,parts in groups.items():
                if mat not in mats:
                    metal,rough=SURFACES[mat]
                    mats[mat]=len(mats)
                    material=dict(name=mat,doubleSided=True,pbrMetallicRoughness=dict(metallicFactor=metal*.8,roughnessFactor=rough))
                    if mat=='glow':material['emissiveFactor']=[1,.36,.05]
                    desc['materials'].append(material)
                p,n,colors=[np.concatenate(a,axis=0) for a in list(zip(*parts))[:3]]
                offset=np.cumsum([0]+[len(row[0]) for row in parts])
                tri=np.concatenate([row[6]+b for row,b in zip(parts,offset)])
                a,b,c=p[tri].transpose(1,0,2)
                tri=tri[np.linalg.norm(np.cross(b-a,c-a),axis=1)>1e-12]
                assert tri.min()>=0 and tri.max()<len(p)<65535, (name,len(p))
                total+=len(tri)
                attrs={k:put(q,k) for k,q in [('POSITION',p*self.scale),('NORMAL',n),('COLOR_0',colors)]}
                prims.append(dict(attributes=attrs,indices=put(tri.ravel(),'INDEX'),material=mats[mat]))
            desc['nodes'][0]['children'].append(len(desc['nodes']))
            desc['nodes'].append(dict(name=name,mesh=len(desc['meshes'])))
            desc['meshes'].append(dict(name=name,primitives=prims))
        desc['buffers']=[dict(byteLength=len(blob))]
        data=json.dumps(desc,separators=(',',':')).encode()
        data+=b' '*(-len(data)%4)
        dst.write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(data)+len(blob),len(data),0x4e4f534a)
            +data+struct.pack('<II',len(blob),0x004e4942)+blob)
        print(self.key,len(self.groups),'parts',total,'tris',flush=True)
        return total
