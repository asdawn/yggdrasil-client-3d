"""Read the original sculpt-04 grids in authoring order, before Blender splits seams."""
from pathlib import Path
import hashlib
import json
import struct
import numpy as np


def read_source(path):
    data = Path(path).read_bytes()
    # Tile seams and the loft index ranges depend on the exact authoring order.
    expected = '4eee7e1866029f00639d6b68bb5715d639281c3e2012d97e943457809ef6312b'
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError('Unexpected sculpt; check grid indices before adapting a new revision')
    magic, version, length, n = struct.unpack_from('<4sIII', data)
    assert magic == b'glTF' and version == 2 and length == len(data)
    doc = json.loads(data[20:20+n])
    if doc['asset']['generator'] != 'Legends | sculpt 04' or doc['nodes'][0]['name'] != 'Legend_38':
        raise ValueError('Expected the original legends/38.glb, sculpt 04')
    raw = memoryview(data)[28+n:]

    def get(index):
        a = doc['accessors'][index]
        v = doc['bufferViews'][a['bufferView']]
        return np.frombuffer(raw, dtype={5126:'<f4',5123:'<u2'}[a['componentType']],
                             offset=v['byteOffset'], count=a['count']*(3 if a['type']=='VEC3' else 1)).reshape(-1,3)
    parts = []
    for mesh in doc['meshes']:
        for p in mesh['primitives']:
            a = p['attributes']
            parts.append((mesh['name'],doc['materials'][p['material']]['name'],
                          get(a['POSITION']),get(a['NORMAL']),get(a['COLOR_0']),get(p['indices'])))
    assert sum(len(p[-1]) for p in parts) == 12836
    return parts, doc['asset']['extras']


def grid(rows, cols):
    v,u = np.mgrid[:rows, :cols]
    return np.stack((u.ravel()/(cols-1), v.ravel()/(rows-1)),axis=1)


def project(p, axes=(0,1)):
    lo,hi = p.min(0), p.max(0)
    return ((p-lo)/np.maximum(hi-lo,.00001))[:,axes]


def surface(name, mat, p, colors):
    tile = dict(skin=0,cloth=1,eye=2,light=2,ink=3,hair=4,jewel=5,metal=6,
                silk=1,edge=6,leather=7)[mat]
    uv = project(p)
    c = colors.astype(float)
    if mat=='hair':
        if name=='Fringe':
            sizes = [(8,7)]*8+[(11,8),(8,7)]*2+[(7,6)]*3
            uv = np.vstack([grid(*s) for s in sizes])
        elif name=='Tresses':
            uv = np.tile(grid(11,7),(9,1))
        elif name=='Hairline':
            uv = grid(9,24)
            uv[:,1] = (1-uv[:,1])*.47
        else:
            uv[:189] = grid(21,9)
        c = .23 + .75*c/np.array([.47,.66,.91])
    elif name=='Face':
        tile = 15
        uv[:,1] = 1-uv[:,1]
        # The cheeks face +Z. Keep the back of the head outside the blush.
        uv[p[:,2]<.01,1] *= .4
    elif name=='Royal_skirt' and mat=='silk':
        tile = 8
        uv = np.vstack((grid(2,51),grid(6,51)))
        uv[:102,1] *= .017
        c = np.repeat((.48+.46*(c[:,2:3]/.39))**1.55,3,axis=1)
        c[:102] *= .55
    elif name=='Torso':
        tile = 9
        uv = grid(17,25)
        c = c/np.array([.06,.07,.33])
    elif name=='Doublet' and mat=='cloth':
        tile = 10
        uv = grid(5,29)
        c /= np.array([.062,.072,.334])
    elif name=='Violet_lining':
        tile = 11
        uv = np.vstack((grid(4,51),grid(2,51),grid(2,51)))
        c = np.repeat((c[:,2:3]/.31)**.7,3,axis=1)
    elif name.startswith('Knee_boot') and mat=='leather':
        tile = 12
        uv = grid(12,15)
        uv[:,1] = 1-uv[:,1]
        c /= np.array([.029,.033,.117])
    elif name.startswith('Sleeve') and mat=='cloth':
        tile = 13
        uv = grid(10,12)
        uv[:,1] = 1-uv[:,1]
        c /= np.array([.836,.905,1.])
    elif name=='Sailor_collar' and mat=='silk':
        # The upper ribbon overlaps the cylindrical neckpiece in sculpt 04.
        c[:85] *= [.80,.84,.91]
    elif name=='Green_bow' and mat=='silk':
        tile = 14
        c /= np.array([.21,.48,.29])
    elif mat=='jewel':
        c = .81+.19*c
    elif mat in ('edge','metal'):
        c = np.maximum(c,[.92,.64,.16])
    assert len(uv)==len(c), (name,mat,len(uv),len(c))
    return (uv*.92+.04+[tile%4,tile//4])/4, np.clip(c,0,1)


def unit(n):
    return n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True),1.e-8)


def refine(p, n, uv, color, tri, strength):
    # Hermite midpoint. Keep open boundaries at their exact source positions
    # so neighbouring materials, especially shoe cuffs, cannot separate.
    edges = np.stack((tri,tri[:,[1,2,0]]),axis=-1).reshape(-1,2)
    edge,ids,counts = np.unique(np.sort(edges,axis=1),axis=0,return_inverse=True,return_counts=True)
    left,right = edge.T
    def mean(a):
        return (a[left]+a[right])*.5
    def expand(a):
        return np.vstack((a,mean(a)))
    delta = p[right]-p[left]
    def shift(k):
        return n[k]*np.sum(n[k]*delta,axis=1,keepdims=True)
    adjustment = (shift(right)-shift(left))*(strength/8)
    adjustment[(counts!=2)|(np.sum(n[left]*n[right],axis=1)<.42)] = 0
    v = np.vstack((p,mean(p)+adjustment))
    a,b,c = tri.T
    ab,bc,ca = (ids.reshape(-1,3)+len(p)).T
    tris = np.hstack([np.stack(t) for t in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))]).T
    return v,unit(expand(n)),expand(uv),expand(color),tris


def collect(parts, detailed):
    verts,faces,groups = [],[],[]
    start = 0
    for name,mat,p,n,c,t in parts:
        uv,col = surface(name,mat,p,c)
        if name=='Sailor_collar' and mat=='silk':
            p = p.copy()
            # The initial loft has three rows and two 17-vertex caps.
            p[85:119,0] *= 1.05
            p[85:119,2] = (p[85:119,2]+.007)*1.05-.007
        n = unit(n)
        if detailed:
            strength = .0 if name in ('Eyes','Lips') else .45 if name in ('Face','Doublet','Torso') else .91
            p,n,uv,col,t = refine(p,n,uv,col,t,strength)
        keep,remap = np.unique(t,return_inverse=True)
        verts.append(np.column_stack((p,n,uv,col))[keep])
        faces.append(remap.reshape(-1,3)+start)
        groups.append((name,slice(start,start+len(keep))))
        start += len(keep)
    return np.vstack(verts),np.vstack(faces),groups
