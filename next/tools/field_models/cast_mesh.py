"""Compact cloth, jewellery and mesh assembly tools for the original cast."""
import json
from math import sin, cos, tau, pi, isfinite
from pathlib import Path
import struct
from rig_mesh import Rig, add, sub, mul, unit, cross

FOLDER = Path(__file__).resolve().parents[2] / 'models' / 'field'
UP = (0, 1, 0)
X = (1, 0, 0)
Z = (0, 0, 1)


def lerp(a,b,t):
    return add(a,mul(sub(b,a),t))


class Model(Rig):
    def __init__(self):
        super().__init__()
        self.chunks = {}
        self.shapes = {}
        self.uv = {}
        self.textures = {}
        self.start = 0

    def section(self,name):
        if not self.parts:
            return
        self.chunks[name] = self.start, len(self.verts), self.parts
        self.parts = {}
        self.start = len(self.verts)

    def tube(self,bone,color,points,r=.005,n=6):
        rad = r if isinstance(r,list) else [r]*len(points)
        self.sweep(bone,color,[(*p,w,w) for p,w in zip(points,rad,strict=True)],n)

    def ring(self,bone,col,o,r,t=.005,u=X,v=UP,n=24):
        points = [add(o,add(mul(u,r*cos(k*tau/n)),mul(v,r*sin(k*tau/n)))) for k in range(n+1)]
        self.tube(bone,col,points,t,6)

    def cloth(self,bone,col,rows,span=(0,tau),pleats=0,hem=0,weight=None,n=40,*,progress=None):
        """Open elliptic cloth panels, hem falls in scallops, width may vary by row."""
        base = len(self.verts)
        b, parent, _ = self.joints[bone]
        p = self.joints[parent][0] if parent else 0
        kind,_,tone = col.rpartition(':')
        faces = self.parts.setdefault(kind or 'matte',[])
        color = tuple((x/255)**2.2 for x in bytes.fromhex(tone))
        for i,(y,rx,rz,z) in enumerate(rows):
            for j in range(n+1):
                f = progress[i] if progress is not None else i/(len(rows)-1)
                a = span[0]+(span[1]-span[0])*j/n
                fold = cos(a*pleats) if pleats else 0
                d = 1+.046*fold*(1-.7*f)
                yy = y+hem*(1-f)**3*(1-cos(4*a))
                self.verts.append((rx*sin(a)*d,yy,z+rz*cos(a)*d))
                self.norms.append((0,0,0))
                self.rgb.append(mul(color,.865+.09*fold+.025*cos(a)))
                self.bones.append((b,p,0,0))
                t = weight[i] if weight else 0
                self.weights.append((1-t,t,0,0))
                if i and j:
                    k = len(self.verts)-1
                    a1,a2,a3 = k-n-2,k-n-1,k-1
                    faces.extend([(a1,a2,a3),(a3,a2,k)])
                    for a,b1,c in faces[-2:]:
                        norm = unit(cross(sub(self.verts[b1],self.verts[a]),sub(self.verts[c],self.verts[a])))
                        for idx in [a,b1,c]:
                            self.norms[idx] = add(self.norms[idx],norm)
        for i in range(base,len(self.norms)):
            self.norms[i] = unit(self.norms[i])

    def export(self,name,scale):
        # Surfaces in a single mesh share vertex streams. Equipment occupies its own
        # skinned node so the engine can hide it without touching the body material.
        self.section('Body')
        data = bytearray()
        views,acc,meshes,nodes,mats=[],[],[],[],[]
        def put(rows,fmt,ty,bounds=False):
            while len(data)%4: data.append(0)
            start = len(data)
            layout = struct.Struct('<'+fmt)
            for row in rows:
                data.extend(layout.pack(*row))
            d = dict(bufferView=len(views),count=len(rows),type=ty,
                     componentType={'B':5121,'H':5123,'f':5126}[fmt[-1]])
            if bounds:
                d.update(min=list(map(min,zip(*rows))),max=list(map(max,zip(*rows))))
            views.append(dict(buffer=0,byteOffset=start,byteLength=len(data)-start))
            acc.append(d)
            return len(acc)-1
        inv=[]
        for label,(idx,parent,pos) in self.joints.items():
            offset = sub(pos,self.joints[parent][2]) if parent else pos
            item = dict(name=label,translation=mul(offset,scale))
            children = [i for i,p,_ in self.joints.values() if p==label]
            if children: item['children']=children
            nodes.append(item)
            inv.append((1,0,0,0,0,1,0,0,0,0,1,0,*mul(pos,-scale),1))
        skin = dict(inverseBindMatrices=put(inv,'16f','MAT4'),skeleton=0,joints=list(range(len(inv))))
        roots=[0]
        matmap={}
        images=[]
        textures={}
        for finish, png in self.textures.items():
            while len(data)%4: data.append(0)
            textures[finish]=len(images)
            images.append(dict(bufferView=len(views),mimeType="image/png",name=finish))
            views.append(dict(buffer=0,byteOffset=len(data),byteLength=len(png)))
            data.extend(png)
        tris=0
        for group,(a,b,parts) in self.chunks.items():
            roots.append(len(nodes))
            nodes.append(dict(name=group,mesh=len(meshes),skin=0))
            surfaces=[]
            assert b-a<65536 and all(abs(sum(w)-1)<.0001 and min(w)>=0 for w in self.weights[a:b])
            assert all(isfinite(v) for row in self.verts[a:b] for v in row)
            assert all(.99<sum(v*v for v in norm)<1.01 for norm in self.norms[a:b])
            attrs=dict(POSITION=put([mul(p,scale) for p in self.verts[a:b]],'3f','VEC3',True),
                       NORMAL=put(self.norms[a:b],'3f','VEC3'),
                       COLOR_0=put(self.rgb[a:b],'3f','VEC3'),
                       WEIGHTS_0=put(self.weights[a:b],'4f','VEC4'),
                       JOINTS_0=put(self.bones[a:b],'4B','VEC4'))
            uv=None
            for finish,faces in parts.items():
                if finish not in matmap:
                    metal=finish in ('gold','steel')
                    rough={'hair':.46,'skin':.58,'leather':.51,'iris':.19,'gem':.2}.get(finish,.32 if metal else .76)
                    mat=dict(name=finish,doubleSided=finish in ('silk','linen','velvet'),
                             pbrMetallicRoughness=dict(metallicFactor=.74 if metal else 0,roughnessFactor=rough))
                    if finish in textures:
                        mat['doubleSided']=finish!='skin'
                        mat['pbrMetallicRoughness']['baseColorTexture']=dict(index=textures[finish])
                    if finish in ("tresses","wisps"):
                        mat["pbrMetallicRoughness"]["roughnessFactor"]=.62
                        mat["doubleSided"]=finish=="wisps"
                        if finish=="wisps":
                            mat.update(alphaMode="MASK",alphaCutoff=.44)
                    if finish=='gem': mat['emissiveFactor']=[.014,.1,.26]
                    if finish=='ember': mat['emissiveFactor']=[.38,.039,.003]
                    matmap[finish]=len(mats)
                    mats.append(mat)
                ids=[(i-a,) for f in faces for i in f]
                assert min(ids)[0]>=0 and max(ids)[0]<b-a
                attributes=attrs
                if finish in textures:
                    # Unmapped skin (hands and neck) uses the neutral texel at (0,0).
                    if finish!='skin':
                        assert all(i in self.uv for f in faces for i in f)
                    if uv is None:
                        uv=put([self.uv.get(i,(0,0)) for i in range(a,b)],'2f','VEC2')
                    attributes=dict(attrs,TEXCOORD_0=uv)
                surfaces.append(dict(attributes=attributes,material=matmap[finish],indices=put(ids,'H','SCALAR')))
                tris+=len(faces)
            mesh=dict(name=group,primitives=surfaces)
            if group in self.shapes:
                targets=[]
                for verts,norms in self.shapes[group].values():
                    assert len(verts)==b-a==len(norms)
                    delta=[mul(sub(v,o),scale) for v,o in zip(verts,self.verts[a:b])]
                    normal=[sub(v,o) for v,o in zip(norms,self.norms[a:b])]
                    targets.append(dict(POSITION=put(delta,'3f','VEC3',True),NORMAL=put(normal,'3f','VEC3')))
                for surface in surfaces:
                    surface["targets"]=targets
                mesh.update(weights=[0.]*len(targets),extras=dict(targetNames=list(self.shapes[group])))
            meshes.append(mesh)
        while len(data)%4: data.append(0)
        doc=dict(asset=dict(version='2.0',generator='Lion Gate | Cast atelier'),scene=0,scenes=[dict(nodes=roots)],
                 nodes=nodes,skins=[skin],materials=mats,meshes=meshes,buffers=[dict(byteLength=len(data))],
                 accessors=acc,bufferViews=views)
        if images:
            doc.update(images=images,textures=[dict(source=i) for i in range(len(images))])
        meta=json.dumps(doc,separators=(',',':')).encode()
        meta+=b' '*(-len(meta)%4)
        raw=struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(data),len(meta),b'JSON')
        raw+=meta+struct.pack('<I4s',len(data),b'BIN\0')+data
        FOLDER.mkdir(parents=True,exist_ok=True)
        (FOLDER/(name+'.glb')).write_bytes(raw)
        print('%-8s  %5d triangles  %5d KiB   %s'%(name,tris,len(raw)//1024,', '.join(self.chunks)))
