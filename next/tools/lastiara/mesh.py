"""Small loft/sweep modeller. Metres, Y up, model faces +Z, clockwise U from +Z."""
from collections import defaultdict
from math import cos, sin, pi, tau, sqrt
import json
import struct


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x*k for x in a)


def mix(a, b, t):
    return add(mul(a, 1-t), mul(b, t))


def dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def cross(a, b):
    x, y, z = a
    i, j, k = b
    return y*k-z*j, z*i-x*k, x*j-y*i


def unit(a):
    return mul(a, 1/sqrt(max(1e-24, dot(a, a))))


def clamp(v):
    return min(1., max(0., v))


def spline(path, t):
    """Catmull-Rom spine with optional width and depth channels."""
    n = len(path)-1
    i = min(n-1, int(t*n))
    u = t*n-i
    a, b, c, d = [path[max(0, min(n, j))] for j in range(i-1, i+3)]
    return tuple(y + u*.5*(z-x + u*(2*x-5*y+4*z-w + u*(3*y-3*z+w-x)))
                 for x, y, z, w in zip(a, b, c, d))


def rgb(code):
    return tuple((int(code[i:i+2], 16)/255.)**2.2 for i in (0, 2, 4))


X, Y, Z = (1., 0., 0.), (0., 1., 0.), (0., 0., 1.)
O = (0., 0., 0.)
WHITE = (1., 1., 1.)


class Model:
    def __init__(self, field=False, festival=False, name="Lastiara"):
        self.name = name
        self.festival = festival
        self.field = field
        self.bones = {}
        self.nodes = []
        self.rest = []
        self.groups = defaultdict(lambda: ([], []))
        self.materials = {}
        self.morphs = {}
        self.channels = defaultdict(list)
        self.part = 'Body'
        self.bind = 'Hips'

    def bone(self, name, parent, pos):
        index = len(self.nodes)
        self.bones[name] = index
        self.rest.append(pos)
        local = pos
        if parent:
            p = self.bones[parent]
            self.nodes[p].setdefault('children', []).append(index)
            local = sub(pos, self.rest[p])
        self.nodes.append(dict(name=name, translation=local))

    def motion(self, name, joint, times, path, values):
        self.channels[name].append((self.bones[joint], times, path, values))

    def material(self, name, color, rough=.55, metal=0., maps=None, glow=None):
        self.materials[name] = (rgb(color), rough, metal, maps, glow)
        return name

    def patch(self, mat, nu, nv, point, *, close=False, uv=None, color=None, reverse=False, swept=False):
        """Parametric surface. V is top to bottom. Average the U seam before splitting UVs."""
        if self.field:
            # Keep sharp sword bevels and enough angular resolution for the pleats.
            nu = max(min(nu, 5), round(nu * (.79 if mat == 'dress' else .62)))
            if not swept:
                nv = max(min(nv, 3), round(nv * .65))
        # The field mesh batches surfaces by material, keeping the weapon removable.
        part = 'Costume' if self.field and self.part not in ('Hair', 'Longsword', 'Longbow', 'Quiver', 'StockTorso') else self.part
        verts, faces = self.groups[part, mat]
        rows = [[point(i/nu, j/nv) for i in range(nu+1)] for j in range(nv+1)]
        start = len(verts)
        for j, row in enumerate(rows):
            for i, p in enumerate(row):
                u, v = i/nu, j/nv
                du = sub(row[(i+1) % nu if close else min(nu, i+1)],
                         row[(i-1) % nu if close else max(0, i-1)])
                dv = sub(rows[min(nv, j+1)][i], rows[max(0, j-1)][i])
                n = unit(cross(du, dv) if reverse else cross(dv, du))
                assert dot(n, n) > .99, (self.part, mat, i, j, p)
                weights = self.bind(p) if callable(self.bind) else [(self.bind, 1.)]
                assert len(weights) <= 4 and abs(sum(w for _, w in weights)-1.) < .00001
                bones = [self.bones[b] if w > 0 else 0 for b, w in weights]+[0]*4
                influence = [w for _, w in weights]+[0.]*4
                shade = tuple(map(clamp, color(u, v))) if color else WHITE
                verts.append((p, n, uv(u,v) if uv else (u,v), shade, bones[:4], influence[:4]))
                if i and j:
                    d = start + j*(nu+1)+i
                    a, b, c = d-nu-2, d-nu-1, d-1
                    faces.extend((a,b,c,b,d,c) if reverse else (a,c,b,b,c,d))

    def oval(self, mat, p, radius, sides=12, bands=8, basis=(X,Y,Z), **options):
        x, y, z = [mul(axis, r) for axis, r in zip(basis, radius)]
        def pos(u, v):
            a, b = tau*u, .001+(pi-.002)*v
            ring = add(mul(x, sin(a)), mul(z, cos(a)))
            return add(p, add(mul(ring, sin(b)), mul(y, cos(b))))
        self.patch(mat, sides, bands, pos, close=True, **options)

    def tube(self, mat, path, r=None, sides=7, steps=None, axis=X, **options):
        """Sweep round or oval sections, using parallel transport to avoid twists."""
        if steps is None:
            steps = (len(path)-1)*3
        if r is not None:
            path = [(*p, r) for p in path]
        if self.field:
            # Re-evaluate the frames at the chosen resolution rather than skipping them.
            steps = max(min(3,steps),round(steps*.65))
        line = [spline(path, j/steps) for j in range(steps+1)]
        frames = []
        for j, row in enumerate(line):
            tangent = unit(sub(line[min(j+1,steps)][:3], line[max(0,j-1)][:3]))
            if abs(dot(tangent, axis)) > .999:
                axis = Y if abs(tangent[1]) < .9 else Z
            out = unit(cross(tangent, axis))
            axis = cross(out, tangent)
            frames.append((row[:3], mul(axis, max(.00005, row[3])), mul(out, max(.00005, row[-1]))))

        def pos(u, v):
            p, x, z = frames[round(v*steps)]
            return add(p, add(mul(x, sin(u*tau)), mul(z, cos(u*tau))))
        self.patch(mat, sides, steps, pos, close=True, swept=True, **options)

    def write(self, path):
        """Single GLB. All skin joints are translations in the rest pose."""
        data = bytearray()
        doc = dict(asset=dict(version="2.0", generator="Reliquia / "+self.name),
                   scene=0, scenes=[dict(name=self.name, nodes=[0])], nodes=self.nodes,
                   meshes=[], accessors=[], bufferViews=[], materials=[], textures=[],
                   images=[], animations=[], samplers=[dict(magFilter=9729, minFilter=9987)])
        def align():
            data.extend(bytes(-len(data) % 4))

        def view(buf):
            align()
            doc['bufferViews'].append(dict(buffer=0, byteOffset=len(data), byteLength=len(buf)))
            data.extend(buf)
            return len(doc['bufferViews'])-1

        def acc(rows, fmt='f', limits=False, target=None):
            n = len(rows[0])
            pack = struct.Struct('<'+str(n)+fmt).pack
            a = dict(bufferView=view(b''.join(pack(*row) for row in rows)),
                     componentType=dict(f=5126,H=5123,B=5121,I=5125)[fmt], count=len(rows),
                     type={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4',16:'MAT4'}[n])
            if target:
                doc['bufferViews'][a['bufferView']]['target'] = target
            if limits:
                a.update(min=list(map(min,zip(*rows))), max=list(map(max,zip(*rows))))
            doc['accessors'].append(a)
            return len(doc['accessors'])-1

        def texture(name, png):
            i = len(doc['images'])
            doc['images'].append(dict(name=name, mimeType='image/png', bufferView=view(png)))
            doc['textures'].append(dict(source=i, sampler=0))
            return dict(index=i)

        ids = {}
        for name, (color, rough, metal, maps, glow) in self.materials.items():
            if not any(mat == name for part,mat in self.groups):
                continue
            pbr = dict(baseColorFactor=(*color,1.), roughnessFactor=rough, metallicFactor=metal)
            if maps:
                pbr.update(baseColorTexture=texture(name+'_albedo', maps[0]))
                if len(maps)>1:
                    pbr.update(metallicRoughnessTexture=texture(name+'_rm', maps[1]))
            material = dict(name=name, pbrMetallicRoughness=pbr, doubleSided=True)
            if name == "Filaments":
                material.update(alphaMode="MASK", alphaCutoff=.43)
            if glow:
                material['emissiveFactor'] = rgb(glow)
            ids[name] = len(doc['materials'])
            doc['materials'].append(material)

        inv = [(1,0,0,0, 0,1,0,0, 0,0,1,0, -x,-y,-z,1) for x,y,z in self.rest]
        doc['skins'] = [dict(name=self.name+'Rig', joints=list(range(len(inv))),
                             skeleton=0, inverseBindMatrices=acc(inv))]
        parts = {}
        tris = 0
        for (part, mat), (verts, faces) in self.groups.items():
            if part not in parts:
                parts[part] = []
                doc['scenes'][0]['nodes'].append(len(self.nodes))
                self.nodes.append(dict(name=part, mesh=len(doc['meshes']), skin=0))
                doc['meshes'].append(dict(name=part, primitives=parts[part]))
            names = ['POSITION','NORMAL','TEXCOORD_0','COLOR_0','JOINTS_0','WEIGHTS_0']
            attrs = {key:acc(rows, 'B' if key=='JOINTS_0' else 'f', key=='POSITION',34962)
                     for key, rows in zip(names, zip(*verts))
                     if key!='TEXCOORD_0' or self.materials[mat][3]}
            indices = acc([(i,) for i in faces], 'I' if len(verts)>65535 else 'H', target=34963)
            parts[part].append(dict(attributes=attrs, indices=indices, material=ids[mat]))
            if (part,mat) in self.morphs:
                # Only the isolated animated part needs additional position/normal data.
                name, target = self.morphs[part,mat]
                assert len(verts) == len(target) and len(parts[part]) == 1
                parts[part][-1]['targets'] = [dict(
                    POSITION=acc([sub(b[0],a[0]) for a,b in zip(verts,target)], limits=True, target=34962),
                    NORMAL=acc([sub(b[1],a[1]) for a,b in zip(verts,target)], target=34962))]
                doc['meshes'][-1].update(weights=[0.0], extras=dict(targetNames=[name]))
            tris += len(faces)//3
        for name, channels in self.channels.items():
            anim = dict(name=name, samplers=[], channels=[])
            for node, times, mode, keys in channels:
                si = len(anim['samplers'])
                anim['samplers'].append(dict(input=acc([(t,) for t in times],limits=True),output=acc(keys)))
                anim['channels'].append(dict(sampler=si, target=dict(node=node,path=mode)))
            doc['animations'].append(anim)
        align()
        doc['buffers'] = [dict(byteLength=len(data))]
        text = json.dumps(doc, separators=(',',':'),allow_nan=False).encode()
        text += b' ' * (-len(text)%4)
        with path.open('wb') as f:
            f.write(struct.pack('<4sIIII', b'glTF', 2, 28+len(text)+len(data), len(text), 0x4e4f534a))
            f.write(text)
            f.write(struct.pack('<I4s', len(data), b'BIN\0'))
            f.write(data)
        print(path, tris, 'triangles,', len(inv), 'joints,', len(data)+len(text)+28, 'bytes')
