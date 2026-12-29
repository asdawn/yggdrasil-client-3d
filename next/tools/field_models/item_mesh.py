"""Static hard-surface and jewellery toolkit for the editable item library."""
from math import cos, sin, tau, isfinite
from pathlib import Path
import json
import struct

from places import Place, add, sub, mul, unit, cross

OUT = Path(__file__).resolve().parents[2]/'models'/'items'
X,Y,Z=(1,0,0),(0,1,0),(0,0,1)
ORIGIN=(0,0,0)
SIDE=(-1,1)
G='gold:e1ac4f'
B='gold:976139'
L='gold:ffdb86'
S='steel:c4d4db'
D='steel:454f63'
IV='enamel:f2dfb3'
DK='leather:342430'
WOOD='wood:8c5231'
R='linen:af3139'
BL='gem:217cd0'
TEAL='gem:22ac94'
P='paper:e2ca94'
METAL={'gold':(.69,.30),'steel':(.68,.34),'glass':(.14,.16),'gem':(.18,.18),
       'leather':(.01,.50),'enamel':(.1,.33),'linen':(0,.74),'paper':(0,.82),
       'stone':(0,.79),'wood':(0,.58)}

def mix(col,f):
    a,b=col.split(':')
    return a+':'+bytes(min(255,int(k*f)) for k in bytes.fromhex(b)).hex()


class Item(Place):
    def __init__(self,row):
        super().__init__()
        self.key=row['美术键']
        self.title=row['名称']
        self.tone=row['点睛']
        self.sections={}
        self.current='Root'
        self.height=.30

    def c(self,mat):
        return mat+':'+self.tone

    def part(self,name,at=ORIGIN,parent='Root'):
        if name in self.sections:
            self.current=name
            self.parts=self.sections[name][2]
            return
        assert parent in self.sections or parent=='Root', parent
        self.current=name
        self.parts={}
        self.sections[name]=(at,parent,self.parts)

    def profile(self,color,rows,n=24):
        """Sections (height, x radius [, z radius, x shift, z shift])."""
        rings=[]
        for row in rows:
            y,w=row[:2]
            d=row[2] if len(row)>2 else w
            x=row[3] if len(row)>3 else 0
            z=row[4] if len(row)>4 else 0
            rings.append([(x+w*cos(tau*j/n),y,z-d*sin(tau*j/n)) for j in range(n)])
        self.loft(color,rings)

    def curve(self,c,points,r,n=6,loop=False):
        # Parallel-transport a circular tube along the path, including tilted hoops.
        widths=r if isinstance(r,list) else [r]*len(points)
        rings=[]
        u=None
        for i,(p,w) in enumerate(zip(points,widths,strict=True)):
            tangent=unit(sub(points[(i+1)%len(points)] if loop else points[min(i+1,len(points)-1)],
                             points[i-1] if loop or i else points[0]))
            if u is None: u=Z if abs(tangent[2])<.9 else X
            v=unit(cross(tangent,u))
            u=unit(cross(v,tangent))
            rings.append([add(p,add(mul(u,w*cos(tau*j/n)),mul(v,w*sin(tau*j/n)))) for j in range(n)])
        if not loop:
            self.loft(c,rings)
            return
        for i,ring in enumerate(rings):
            a=rings[i-1]
            for j in range(n):
                self.face(c,[a[j-1],a[j],ring[j],ring[j-1]])

    def ring(self,c,o,r,w=.008,u=X,v=Y,n=28):
        self.curve(c,[add(o,add(mul(u,r*cos(k*tau/n)),mul(v,r*sin(k*tau/n))))
                      for k in range(n)],w,6,True)

    def oval(self,c,o,r,n=12):
        a,b,d=r if isinstance(r,tuple) else (r,r,r)
        self.profile(c,[(o[1]+b*sin(t),a*cos(t),d*cos(t),o[0],o[2])
                     for t in [(i/7-.5)*3 for i in range(8)]],n)

    def stud(self,o,r,c=G):
        self.tube(c,add(o,(0,0,-r*.24)),add(o,(0,0,r*.31)),r,r*.88,10)
        self.tube(L if c==G else S,add(o,(0,0,r*.31)),add(o,(0,0,r*.53)),r*.88,r*.62,10)

    def jewel(self,o,r,c=BL):
        self.tube(B,o,add(o,(0,0,.24*r)),r*1.19,r*1.21,12)
        self.tube(L,add(o,(0,0,.24*r)),add(o,(0,0,.37*r)),r*1.21,r,12)
        self.tube(c,add(o,(0,0,.34*r)),add(o,(0,0,.88*r)),r,.58*r,8)

    def star(self,o,r,n=8,c=L):
        for i in range(n):
            a=tau*i/n
            self.tube(c,o,add(o,((1 if i%2==0 else .72)*r*cos(a),
                     (1 if i%2==0 else .72)*r*sin(a),0)),r*.21,.003,4)

    def leaves(self,o,r,c=L):
        for s in SIDE:
            path=[add(o,(s*r*cos(a),r*sin(a),0)) for a in [-1.32+.26*i for i in range(10)]]
            self.curve(c,path,.028*r)
            for i,p in enumerate(path[1:-1]):
                d=-1.2+i*.26
                self.tube(c,p,add(p,(s*r*(.168-.15*sin(d)),r*(.14+.15*cos(d)),.008)),
                          r*.075,.002,5)

    def save_item(self):
        """Export named rigid parts and local pivots, in metres. No external resources."""
        low=list(map(min,zip(*self.verts)))
        hi=list(map(max,zip(*self.verts)))
        assert min(sub(hi,low))>0 and all(isfinite(k) for v in self.verts for k in v)
        assert len(self.norms)==len(self.verts)==len(self.rgb)
        assert all(.999<sum(t*t for t in n)<1.001 for n in self.norms)
        factor=self.height/(hi[1]-low[1])
        origin=((low[0]+hi[0])/2,low[1],(low[2]+hi[2])/2)
        raw=bytearray()
        acc,views,mats,meshes=[],[],[],[]
        mat_index={}
        nodes=[dict(name='Root',children=[],extras=dict(artKey=self.key,title=self.title))]
        ids={'Root':0}
        total=0

        def write(rows,fmt,ty,bounds=False):
            while len(raw)%4: raw.append(0)
            start=len(raw)
            pack=struct.Struct('<'+fmt)
            for row in rows: raw.extend(pack.pack(*row))
            d=dict(bufferView=len(views),count=len(rows),type=ty,
                   componentType={'f':5126,'H':5123,'B':5121}[fmt[-1]])
            if bounds: d.update(min=list(map(min,zip(*rows))),max=list(map(max,zip(*rows))))
            if fmt=='4B': d.update(normalized=True)
            views.append(dict(buffer=0,byteOffset=start,byteLength=len(raw)-start))
            acc.append(d)
            return len(acc)-1

        for name,(o,parent,surfaces) in self.sections.items():
            pivot=self.sections[parent][0] if parent!='Root' else origin
            ids[name]=len(nodes)
            nodes[ids[parent]].setdefault('children',[]).append(ids[name])
            node=dict(name=name,translation=mul(sub(o,pivot),factor))
            nodes.append(node)
            if not surfaces: continue
            node['mesh']=len(meshes)
            primitives=[]
            for mat,faces in surfaces.items():
                if mat not in mat_index:
                    metallic,rough=METAL[mat]
                    d=dict(name=mat,pbrMetallicRoughness=dict(metallicFactor=metallic,roughnessFactor=rough))
                    mat_index[mat]=len(mats)
                    mats.append(d)
                remap={}
                idx=[]
                for face in faces:
                    a,b,c=(self.verts[i] for i in face)
                    assert sum(k*k for k in cross(sub(b,a),sub(c,a)))>1e-21,(name,mat,face)
                    for i in face: idx.append((remap.setdefault(i,len(remap)),))
                assert len(remap)<65536
                pos=[mul(sub(self.verts[i],o),factor) for i in remap]
                rgba=[(*(min(255,max(0,round(255*t))) for t in self.rgb[i]),255) for i in remap]
                attr=dict(POSITION=write(pos,'3f','VEC3',True),
                          NORMAL=write([self.norms[i] for i in remap],'3f','VEC3'),
                          COLOR_0=write(rgba,'4B','VEC4'))
                primitives.append(dict(attributes=attr,indices=write(idx,'H','SCALAR'),material=mat_index[mat]))
                total+=len(faces)
            meshes.append(dict(name=name,primitives=primitives))
        assert total>20 and len(self.sections)>1 and meshes
        while len(raw)%4: raw.append(0)
        doc=dict(asset=dict(version='2.0',generator='Aegean Atelier | Goods'),scene=0,scenes=[dict(nodes=[0])],
                 nodes=nodes,materials=mats,meshes=meshes,buffers=[dict(byteLength=len(raw))],
                 accessors=acc,bufferViews=views)
        meta=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode()
        meta+=b' '*(-len(meta)%4)
        content=struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(raw),len(meta),b'JSON')
        content+=meta+struct.pack('<I4s',len(raw),b'BIN\0')+raw
        OUT.mkdir(parents=True,exist_ok=True)
        (OUT/(self.key+'.glb')).write_bytes(content)
        return len(self.sections),total,len(content)
