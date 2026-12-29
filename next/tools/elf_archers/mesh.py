"""Centimetre-scale parametric sculpture -> skinned glTF 2.0. Y up, front +Z."""
import json, struct, math, functools
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator, CubicSpline
from scipy.spatial.transform import Rotation

X,Y,Z=np.eye(3)
V=lambda *p:np.array(p,float)
rad=np.pi/180
tau=math.tau
sin,cos=np.sin,np.cos
def unit(a):
    a=np.asarray(a,float)
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-10)
def curve(pts,n):
    p=np.array(pts,float)
    t=np.linspace(0,len(p)-1,n)
    return CubicSpline(np.arange(len(p)),p,bc_type='natural')(t)
def lerp(a,b,t): return np.asarray(a)*(1-t)+np.asarray(b)*t
@functools.lru_cache(None)
def rgb(h):
    c=np.array(list(bytes.fromhex(h.lstrip('#'))))/255.
    return np.where(c<.04045,c/12.92,((c+.055)/1.055)**2.4)
def col(c):return rgb(c) if isinstance(c,str) else np.asarray(c,float)
def rot(ax,deg):
    return Rotation.from_rotvec(unit(ax)*np.deg2rad(deg)).as_matrix()

SURFACES={'cloth':(.015,.77),'silk':(.08,.46),'skin':(0,.60),'hair':(.03,.44),
    'leather':(.045,.62),'metal':(.78,.29),'edge':(.66,.24),'jewel':(.38,.17),
    'eye':(.04,.32),'ink':(0,.92),'horn':(.15,.38),'glow':(.26,.23),'light':(0,.30),
    'veil':(.11,.29),'frost':(.35,.21),'starlight':(.1,.18),'azure':(.19,.3)}

class Model:
    def __init__(self,name):
        self.name=name
        self.groups={}
        self.joints={}
        self.part="Body"
        self.bind="Hips"
        self.transform=(np.eye(3),V(0,0,0))
    def bone(self,name,p,parent=None):
        self.joints[name]=(len(self.joints),np.array(p,float),parent)
    def group(self,name,bind):self.part=name;self.bind=bind
    def raw(self,p,f,c,mat,uv=None,normal=None):
        p=np.array(p,float).reshape(-1,3)
        f=np.array(f,int).reshape(-1,3)
        m,t=self.transform
        p=p@m.T+t
        if np.linalg.det(m)<0:f=f[:,::-1]
        if normal is None:
            a,b,d=p[f].transpose(1,0,2)
            fn=unit(np.cross(b-a,d-a))
            normal=np.zeros_like(p)
            for k in range(3):np.add.at(normal,f[:,k],fn)
            normal=unit(normal)
        else:normal=unit(np.reshape(normal,(-1,3))@np.linalg.inv(m))
        normal[np.linalg.norm(normal,axis=1)<.01]=Y
        # Nearly coincident cap triangles can leave a small nonzero vector.
        normal=unit(normal)
        color=col(c)
        if color.ndim==1:color=np.broadcast_to(color,(len(p),3))
        color=color.reshape(-1,3)
        if uv is None:uv=p[:,[0,1]]/20
        js=np.zeros((len(p),4),np.uint16)
        ws=np.zeros((len(p),4),np.float32)
        weights=self.bind(p) if callable(self.bind) else {self.bind:1}
        for i,(key,w) in enumerate(weights.items()):
            js[:,i]=self.joints[key][0]
            ws[:,i]=w
        ws/=ws.sum(axis=1,keepdims=True)
        js[ws==0]=0
        self.groups.setdefault(self.part,{}).setdefault(mat,[]).append((p/100,normal,np.clip(color,0,1),uv.reshape(-1,2),js,ws,f))
    def grid(self,p,c,mat='cloth',loop=False,caps=False,flip=False,flat=False):
        p=np.array(p,float)
        l,n=p.shape[:2]
        # Winding along the ring then up its centre line.
        if loop:p=np.concatenate((p,p[:,:1]),axis=1)
        w=p.shape[1]
        a=(np.arange(l-1)[:,None]*w+np.arange(w-1)[None,:]).ravel()
        f=np.stack((a,a+1,a+w+1,a,a+w+1,a+w),1).reshape(-1,3)
        color=np.broadcast_to(col(c),(l,n,3))
        if loop:color=np.concatenate((color,color[:,:1]),axis=1)
        uv=np.stack(np.meshgrid(np.linspace(0,1,w),np.linspace(0,1,l)),axis=-1)
        if flip:f=f[:,::-1]
        if flat:
            idx=f.ravel()
            self.raw(p.reshape(-1,3)[idx],np.arange(len(idx)).reshape(-1,3),color.reshape(-1,3)[idx],mat,uv.reshape(-1,2)[idx])
        else:
            du=np.gradient(p,axis=1)
            if loop:du[:,0]=du[:,-1]=p[:,1]-p[:,-2]
            nv=unit(np.cross(du,np.gradient(p,axis=0)))
            self.raw(p,f,color,mat,uv,-nv if flip else nv)
        if caps and loop:
            for i in [0,-1]:
                ring=p[i,:n]
                cen=ring.mean(axis=0)
                f=[[n,k,(k+1)%n] for k in range(n)]
                if (i==0)!=flip:f=np.array(f)[:,::-1]
                self.raw(np.vstack([ring,cen]),f,color[i,:n].mean(axis=0),mat)
    def loft(self,rows,c,mat='cloth',n=28,steps=0,shaper=None,flat=False,caps=True):
        # y, x radius, z radius, z offset, x offset
        rows=np.array([list(r)+[0.]*(5-len(r)) for r in rows],float)
        if steps:
            ys=np.linspace(rows[0,0],rows[-1,0],steps)
            rows=PchipInterpolator(rows[:,0],rows,axis=0)(ys)
        y,rx,rz,z,x=rows.T[:,:,None]
        a=np.arange(n)[None,:]*tau/n
        p=np.stack(np.broadcast_arrays(x+rx*sin(a),y,z+rz*cos(a)),axis=-1)
        color=col(c)
        if shaper is not None:
            out=shaper(p,a,y)
            if out is not None:color=out
        self.grid(p,color,mat,True,caps,flat=flat)
    def ell(self,p,size,c,mat='cloth',n=14,l=10,R=None,flat=False):
        a=np.linspace(-1.552,1.552,l)[:,None]
        b=np.arange(n)[None,:]*tau/n
        q=np.stack(np.broadcast_arrays(cos(a)*sin(b),sin(a),cos(a)*cos(b)),axis=-1)*size
        if R is not None:q=q@R.T
        self.grid(q+p,c,mat,True,True,flat=flat)
    def pipe(self,pts,r,c,mat='cloth',n=9,steps=0,side=X,depth=1.,flat=False,caps=True,ripple=0.,twist=0.):
        path=curve(pts,steps) if steps else np.array(pts,float)
        def prof(val):
            if np.ndim(val)==0:return np.full((len(path),1),val)
            return PchipInterpolator(np.linspace(0,1,len(val)),val)(np.linspace(0,1,len(path)))[:,None]
        rr=prof(r)
        dd=prof(depth)
        tg=unit(np.gradient(path,axis=0))
        ref=np.tile(side,(len(tg),1)) if np.ndim(side)==1 else np.asarray(side)
        if np.ndim(side)==1 and np.max(abs(tg@unit(side)))>.999:
            ref=np.tile(np.eye(3)[np.argmin(np.max(abs(tg),axis=0))],(len(tg),1))
        z=unit(np.cross(ref,tg))
        x=np.cross(tg,z)
        a=(np.arange(n)[None,:]*tau/n)+np.linspace(0,twist,len(path))[:,None]
        scale=rr*(1+ripple*sin(a*5+.43))
        grid=path[:,None,:]+(scale*sin(a))[:,:,None]*x[:,None,:]+(dd*scale*cos(a))[:,:,None]*z[:,None,:]
        self.grid(grid,c,mat,True,caps,flat=flat)
    def bar(self,a,b,r,c,mat='metal',n=8):
        self.pipe([a,b],r,c,mat,n)
    def gem(self,p,w,h,c,mat='jewel',R=None,depth=.58,sides=6):
        a=np.arange(sides)*tau/sides
        v=np.stack([sin(a)*w,cos(a)*h,a*0],1)
        v=np.vstack([v-Z*.1*w,v*.57+Z*depth*w*.8,Z*depth*w,-Z*depth*w*.5])
        faces=[]
        for i in range(sides):
            j=(i+1)%sides
            faces += [[i,i+sides,j],[j,i+sides,j+sides],[i+sides,2*sides,j+sides],[i,j,2*sides+1]]
        if R is not None:v=v@R.T
        v=v[np.array(faces).ravel()]+p
        self.raw(v,np.arange(len(v)).reshape(-1,3),c,mat)
    def write(self,dst,anim):
        out=Path(dst)
        out.parent.mkdir(exist_ok=True,parents=True)
        data=bytearray()
        doc=dict(asset=dict(version="2.0",generator="Arcadia / Forest Oath • procedural sculpture"),
                 scene=0,scenes=[dict(nodes=[0],name=self.name)],nodes=[dict(name=self.name,children=[])],
                 bufferViews=[],accessors=[],meshes=[],skins=[],materials=[],animations=[])
        def add(a,typ='VEC3',ctype=5126,limit=False):
            a=np.ascontiguousarray(a,dtype={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[ctype])
            assert np.isfinite(a).all()
            data.extend(b'\0'*(-len(data)%4))
            info=dict(bufferView=len(doc['bufferViews']),componentType=ctype,count=len(a),type=typ)
            if limit:info.update(min=a.reshape(len(a),-1).min(axis=0).tolist(),max=a.reshape(len(a),-1).max(axis=0).tolist())
            doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=a.nbytes))
            doc['accessors'].append(info)
            data.extend(a.tobytes())
            return len(doc['accessors'])-1
        def ref(k):return self.joints[k][0]+1 if k else 0
        nodes=doc['nodes']
        ib=[]
        for name,(i,p,parent) in self.joints.items():
            nodes[ref(parent)].setdefault('children',[]).append(i+1)
            delta=p-(self.joints[parent][1] if parent else 0)
            nodes.append(dict(name=name,translation=(delta/100).tolist()))
            M=np.eye(4);M[:3,3]=-p/100
            ib.append(M.T.flatten())
        doc['skins'].append(dict(name="Arcadia_Rig",inverseBindMatrices=add(ib,'MAT4'),skeleton=1,joints=list(range(1,len(ib)+1))))
        mats={}
        tris=verts=0
        for group,surfs in self.groups.items():
            primitives=[]
            for mat,parts in surfs.items():
                if mat not in mats:
                    metal,rough=SURFACES[mat]
                    desc=dict(name=self.name+"_"+mat,doubleSided=True,pbrMetallicRoughness=dict(metallicFactor=metal,roughnessFactor=rough))
                    if mat in ['glow','light']:desc['emissiveFactor']=[.01,.43,.36] if mat=='glow' else [.50,.48,.40]
                    if mat=='frost':desc['emissiveFactor']=[.009,.25,1.]
                    if mat=='azure':desc['emissiveFactor']=[.002,.026,.21]
                    if mat=='starlight':
                        desc['emissiveFactor']=[.5,.85,1.]
                        doc['extensionsUsed']=['KHR_materials_emissive_strength']
                        desc['extensions']={'KHR_materials_emissive_strength':{'emissiveStrength':9.4}}
                    if mat=='frost':
                        doc['extensionsUsed']=['KHR_materials_emissive_strength']
                        desc['extensions']={'KHR_materials_emissive_strength':{'emissiveStrength':2.45}}
                    if mat=='veil':
                        desc['alphaMode']='BLEND'
                        desc['pbrMetallicRoughness']['baseColorFactor']=[.22,.55,1.,.36]
                        desc['emissiveFactor']=[.006,.082,.74]
                    mats[mat]=len(doc['materials'])
                    doc['materials'].append(desc)
                p,no,cl,uv,js,ws=[np.concatenate(a,axis=0) for a in list(zip(*parts))[:6]]
                off=np.cumsum([0]+[len(q[0]) for q in parts])
                ix=np.concatenate([row[6]+b for b,row in zip(off,parts)])
                tris+=len(ix);verts+=len(p)
                attrs=dict(POSITION=add(p,limit=True),NORMAL=add(no),COLOR_0=add(cl),TEXCOORD_0=add(uv,'VEC2'),
                           JOINTS_0=add(js,'VEC4',5123),WEIGHTS_0=add(ws,'VEC4'))
                primitives.append(dict(attributes=attrs,indices=add(ix.ravel(),'SCALAR',5123 if len(p)<65536 else 5125),material=mats[mat]))
            nodes[0]['children'].append(len(nodes))
            nodes.append(dict(name=group,mesh=len(doc['meshes']),skin=0))
            doc['meshes'].append(dict(name=group,primitives=primitives))
        for clip,duration,inputs in anim:
            channels=[];samplers=[]
            tm=np.linspace(0,duration,33)
            times=add(tm,'SCALAR',limit=True)
            for bone,fn in inputs.items():
                euler=np.array([fn(t/duration) for t in tm])
                quats=Rotation.from_euler('xyz',euler,degrees=True).as_quat()
                channels.append(dict(sampler=len(samplers),target=dict(node=ref(bone),path='rotation')))
                samplers.append(dict(input=times,output=add(quats,'VEC4'),interpolation='LINEAR'))
            doc['animations'].append(dict(name=clip,samplers=samplers,channels=channels))
        data.extend(b'\0'*(-len(data)%4))
        doc['buffers']=[dict(byteLength=len(data))]
        txt=json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode('utf8')
        txt+=b' '*(-len(txt)%4)
        out.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(data)+len(txt),len(txt),0x4E4F534A)+txt+struct.pack('<II',len(data),0x004E4942)+data)
        print(f'{out.name} | {tris:,} triangles | {verts:,} vertices | {len(ib)} joints | {out.stat().st_size:,} bytes')
