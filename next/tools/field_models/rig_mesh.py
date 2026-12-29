"""Small glTF 2.0 authoring tools for coloured, skinned field meshes. Y up, +Z front."""
from math import sin, cos, pi, sqrt
import struct
import json
from pathlib import Path


def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def mul(a,k): return tuple(x*k for x in a)
def unit(a): return mul(a,1/max(1e-12,sqrt(sum(x*x for x in a))))
def cross(a,b):
    x,y,z=a
    u,v,w=b
    return (y*w-z*v,z*u-x*w,x*v-y*u)


class Rig:
    def __init__(self):
        self.joints = {}
        self.verts, self.norms, self.rgb, self.weights, self.bones = [],[],[],[],[]
        self.parts = {}

    def joint(self, name, parent, point):
        assert name not in self.joints and (parent in self.joints or not self.joints)
        self.joints[name] = (len(self.joints),parent,point)

    def sweep(self, bone, color, rows, n=9, axis=None, *, deform=None):
        """Elliptic sections with optional shaping before computing shared normals."""
        material, _, tone = color.rpartition(':')
        faces = self.parts.setdefault(material or 'matte',[])
        ring = len(self.verts)
        first = len(faces)
        direction = unit(sub(rows[-1][:3],rows[0][:3]))
        ref = (1,0,0) if abs(direction[0])<.85 else (0,0,1)
        rgb = tuple((x/255)**2.2 for x in bytes.fromhex(tone))
        b, parent, _ = self.joints[bone]
        p = self.joints[parent][0] if parent else 0
        for i,row in enumerate(rows):
            center = tuple(row[:3])
            rx,rz = row[3:5]
            normal = axis or unit(sub(rows[min(i+1,len(rows)-1)][:3],rows[max(i-1,0)][:3]))
            v = unit(cross(normal,ref))
            ref = unit(cross(v,normal))
            blend = row[5] if len(row)>5 else 0
            for j in range(n):
                a = j*2*pi/n
                point=add(center,add(mul(ref,rx*cos(a)),mul(v,rz*sin(a))))
                self.verts.append(deform(i,a,point) if deform else point)
                self.norms.append((0.,0.,0.))
                self.rgb.append(rgb)
                self.bones.append((b,p,0,0))
                self.weights.append((1-blend,blend,0,0))
                if i:
                    x,y = ring+(i-1)*n+j, ring+(i-1)*n+(j+1)%n
                    faces.extend([(x,y,x+n),(y,y+n,x+n)])
        last = ring+(len(rows)-1)*n
        for j in range(1,n-1):
            faces.extend([(ring,ring+j+1,ring+j),(last,last+j,last+j+1)])
        for a,b,c in faces[first:]:
            nm = unit(cross(sub(self.verts[b],self.verts[a]),sub(self.verts[c],self.verts[a])))
            for i in [a,b,c]:
                self.norms[i] = add(self.norms[i],nm)
        for i in range(ring,len(self.verts)):
            self.norms[i] = unit(self.norms[i])
            assert sum(x*x for x in self.norms[i])>.999, (i,bone,color)
            # A subdued underside keeps small silhouettes legible in the overhead camera.
            shade = .81+.18*self.norms[i][1]+.08*self.norms[i][2]
            self.rgb[i] = tuple(min(1,max(0,x*shade)) for x in rgb)

    def band(self, bone, col, rows, n=10):
        self.sweep(bone,col,rows,n,(0,1,0))

    def oval(self,bone,col,center,r,n=9,m=6):
        x,y,z = center
        a,b,c = r if isinstance(r,tuple) else (r,r,r)
        self.band(bone,col,[(x,y+b*sin(t),z,a*cos(t),c*cos(t)) for t in
                             ((i/m-.5)*(pi-.12) for i in range(m+1))],n)

    def limb(self,bone,col,start,end,r0,r1=None,n=8):
        if r1 is None: r1 = r0
        rows = []
        for u,r in [(0,r0),(.12,r0*1.06),(.82,r1+(r0-r1)*.2),(1,r1)]:
            a,b = r if isinstance(r,tuple) else (r,r)
            rows.append((*add(start,mul(sub(end,start),u)),a,b))
        self.sweep(bone,col,rows,n)

    def save(self,key,scale=1):
        """One skin and one indexed primitive per finish. No external media or dependencies."""
        doc = {'asset': {'version':'2.0','generator':'Field atelier'},
               'scene':0,'scenes':[{'nodes':[0,len(self.joints)]}],
               'nodes':[], 'meshes':[], 'skins':[], 'materials':[],
               'bufferViews':[],'accessors':[]}
        raw = bytearray()

        def accessor(rows,fmt,typ,bounds=False):
            while len(raw)%4: raw.append(0)
            size = len(raw)
            pack = struct.Struct('<'+fmt)
            for x in rows: raw.extend(pack.pack(*x))
            desc = dict(bufferView=len(doc['bufferViews']),type=typ,count=len(rows),
                        componentType={'f':5126,'B':5121,'H':5123}[fmt[-1]])
            if bounds:
                desc.update(min=list(map(min,zip(*rows))),max=list(map(max,zip(*rows))))
            doc['bufferViews'].append(dict(buffer=0,byteOffset=size,byteLength=len(raw)-size))
            doc['accessors'].append(desc)
            return len(doc['accessors'])-1

        matrices = []
        for name,(i,p,t) in self.joints.items():
            delta = sub(t,self.joints[p][2]) if p else t
            node = dict(name=name,translation=mul(delta,scale))
            children = [j for j,pr,_ in self.joints.values() if pr==name]
            if children: node.update(children=children)
            doc['nodes'].append(node)
            matrices.append((1,0,0,0,0,1,0,0,0,0,1,0,*mul(t,-scale),1))
        attrs = dict(POSITION=accessor([mul(v,scale) for v in self.verts],'3f','VEC3',True),
                     NORMAL=accessor(self.norms,'3f','VEC3'),
                     COLOR_0=accessor(self.rgb,'3f','VEC3'))
        if matrices:
            doc['skins'].append(dict(joints=list(range(len(matrices))),skeleton=0,
                                     inverseBindMatrices=accessor(matrices,'16f','MAT4')))
            doc['nodes'].append(dict(name=key,mesh=0,skin=0))
            attrs.update(WEIGHTS_0=accessor(self.weights,'4f','VEC4'),
                         JOINTS_0=accessor(self.bones,'4B','VEC4'))
        else:
            doc.pop('skins')
            doc['scenes']=[{'nodes':[0]}]
            doc['nodes'].append(dict(name=key,mesh=0))
        primitives = []
        for mat,faces in self.parts.items():
            metal = mat=='metal'
            data = dict(name=mat,pbrMetallicRoughness=dict(metallicFactor=.58 if metal else .03,
                                                         roughnessFactor=.32 if metal else .75))
            if mat in ('ember','jade','amber'):
                data.update(emissiveFactor={'ember':[1,.06,.01],'jade':[.02,.78,.62],
                                           'amber':[1,.54,.08]}[mat])
            if key in ('golem','maze_lord') and mat=='jade':
                data['emissiveFactor']=[.012,.225,.19]
            doc['materials'].append(data)
            idx = accessor([(v,) for face in faces for v in face],'H','SCALAR')
            primitives.append(dict(attributes=attrs,indices=idx,material=len(primitives)))
        doc['meshes'].append(dict(name=key,primitives=primitives))
        while len(raw)%4: raw.append(0)
        doc['buffers']=[dict(byteLength=len(raw))]
        js = json.dumps(doc,separators=(',',':')).encode()
        js += b' '*(-len(js)%4)
        header = struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(raw),len(js),b'JSON')
        content = header+js+struct.pack('<I4s',len(raw),b'BIN\x00')+raw
        out = Path(__file__).resolve().parents[2]/'models'/'field'
        out.mkdir(parents=True,exist_ok=True)
        (out/(key+'.glb')).write_bytes(content)
        print('%-12s %3d joints  %5d triangles  %4d KB'%(key,len(self.joints),
              sum(map(len,self.parts.values())),len(content)//1024))
