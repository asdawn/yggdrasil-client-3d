"""Tailor three field costumes on the existing moon rig. Preserve joint ids,
skin weights, original UVs, textures and hand attachments. UV2 is a second
rest-space chart for trim which follows the skinned garment in motion.
"""
from pathlib import Path
import json
import math
import struct

folder = Path(__file__).resolve().parents[1]/'models/field'


def clamp(x):
    return max(0.0, min(1.0, x))


def tailor(style):
    raw = (folder/'moon.glb').read_bytes()
    size = struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:20+size])
    data = bytearray(raw[28+size:])
    views = doc['bufferViews']
    access = doc['accessors']

    def layout(idx):
        acc = access[idx]
        v = views[acc['bufferView']]
        fmt = '<'+{5123:'H',5125:'I',5126:'f'}[acc['componentType']]*{'SCALAR':1,'VEC3':3}[acc['type']]
        return acc['count'], fmt, v.get('byteOffset',0)+acc.get('byteOffset',0), v.get('byteStride',struct.calcsize(fmt))

    for mesh in doc['meshes']:
        part = mesh['name']
        pieces = mesh['primitives']
        pos = pieces[0]['attributes']['POSITION']
        count, fmt, start, stride = layout(pos)
        mats = {}
        for pr in pieces:
            assert pr['attributes']['POSITION']==pos
            n, typ, off, step = layout(pr['indices'])
            for k in range(n):
                index = struct.unpack_from(typ,data,off+step*k)[0]
                mats[index] = doc['materials'][pr['material']]['name']
        coords = bytearray()
        points = []
        for i in range(count):
            off = start+i*stride
            x,y,z = struct.unpack_from(fmt,data,off)
            mat = mats.get(i,'')
            coords.extend(struct.pack('<ff',x+.5,y*.5))
            if part=='Body' and mat in ('skin','iris'):
                # Vary chin, cheekbones, brow and eye angle in bind space. Move skin,
                # lashes and eyes together. Fall off before the scalp and neck seam.
                jaw=clamp((1.655-y)/.081)*clamp((y-1.512)/.056)
                rim=clamp((z+.015)/.09)
                cheek=math.exp(-((y-1.621)/.029)**2)*rim
                gaze=math.exp(-((y-1.649)/.021)**2)*rim*clamp((abs(x)-.009)/.012)
                if style=='glacier':
                    x*=1-.103*jaw+.018*cheek
                    y+=gaze*(abs(x)-.032)*.157-.006*jaw*rim
                    z+=.0025*rim*jaw
                elif style=='tide':
                    x*=1-.058*jaw+.035*cheek
                    y+=gaze*((y-1.649)*.18-.001)+.004*jaw*rim
                    z+=.002*cheek
                else:
                    x*=1-.14*jaw-.019*cheek
                    y+=gaze*(.032-abs(x))*.08
                    z+=.002*rim*jaw
            if part=='Body' and mat in ('wisps','tresses'):
                # Keep the hairline. Give the back locks different lengths and curl.
                t=clamp((1.58-y)/.39)
                if style=='glacier':
                    y+=.165*t
                    x*=1+.48*t
                elif style=='tide':
                    y-=.255*t
                    x+=.065*t*math.sin(8*t)
                    z-=.102*t
                else:
                    x*=1+.27*t
                    z-=.078*t
            if part in ('StockTorso','Body') and y<1.525:
                if part=='StockTorso':
                    x*=1-.09*clamp((1.505-y)/.16)
                if part=='Body' and mat in ('gold','linen','silk','gem','brocade'):
                    t=clamp((1.025-y)/.8)
                    if abs(x)>.24 and y>.68:
                        t=0
                    if style=='glacier':
                        y+=t*(.16+.13*math.cos(17*x))
                        x*=1-.15*t
                    elif style=='tide':
                        y+=t*(.20+.066*math.cos(37*x))
                        x*=1+.05*t
                    else:
                        y-=t*.052
                        x*=1+.14*t
            if part=='MainHand':
                # Recut the crescent and central gem without moving the grip.
                t=clamp((y-1.28)/.16)
                x=-.39+(x+.39)*(1+t*{'glacier':-.27,'tide':.23,'grace':.04}[style])
                if style=='glacier':
                    y+=max(0,y-1.40)*.57
                if style=='grace':
                    y-=max(0,y-1.40)*.42
            struct.pack_into(fmt,data,off,x,y,z)
            points.append((x,y,z))
        access[pos].update(min=list(map(min,zip(*points))),max=list(map(max,zip(*points))))
        for pr in pieces:
            pr['attributes']['TEXCOORD_1']=len(access)
        access.append(dict(bufferView=len(views),componentType=5126,type='VEC2',count=count))
        views.append(dict(buffer=0,byteOffset=len(data),byteLength=len(coords),target=34962))
        data.extend(coords)
    doc['buffers'][0]['byteLength']=len(data)
    body=json.dumps(doc,separators=(',',':')).encode()
    body+=b' '*(-len(body)%4)
    header=struct.pack('<4sIIII',b'glTF',2,len(data)+len(body)+28,len(body),0x4e4f534a)
    (folder/(style+'.glb')).write_bytes(header+body+struct.pack('<II',len(data),0x4e4942)+data)


if __name__=='__main__':
    for name in ('glacier','tide','grace'):
        tailor(name)
