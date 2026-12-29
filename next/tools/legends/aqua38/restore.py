"""Validation pass for the unedited Aqua LOD0. Keep source credits, ORM and rest transforms."""
import copy
import io
import json
from pathlib import Path
import struct
from PIL import Image, ImageChops, ImageStat
import sys


def read(path):
    data = Path(path).read_bytes()
    magic, ver, total, size, kind = struct.unpack_from('<4sIII4s',data)
    if (magic,ver,total,kind)!=(b'glTF',2,len(data),b'JSON'):
        raise ValueError(path)
    meta = json.loads(data[20:20+size])
    n, tag = struct.unpack_from('<I4s',data,20+size)
    if tag!=b'BIN\0' or n!=len(data)-28-size:
        raise ValueError(path)
    chunks = []
    for view in meta['bufferViews']:
        start = 28+size+view.get('byteOffset',0)
        chunks.append(data[start:start+view['byteLength']])
    return meta, chunks


def image_views(meta):
    material, = meta['materials']
    pbr = material['pbrMetallicRoughness']
    result = {}
    for key,texture in [('base',pbr['baseColorTexture']),('normal',material['normalTexture']),
                        ('orm',pbr['metallicRoughnessTexture'])]:
        im = meta['images'][meta['textures'][texture['index']]['source']]
        if im['mimeType']!='image/png': raise ValueError('Expected PNG')
        result[key] = im['bufferView']
    return result


def write(path, meta, chunks):
    binary = bytearray()
    for view, chunk in zip(meta['bufferViews'],chunks):
        view.update(byteLength=len(chunk),byteOffset=len(binary))
        binary.extend(chunk)
        binary.extend(bytes(-len(binary)%4))
    meta['buffers'][0]['byteLength'] = len(binary)
    header = json.dumps(meta,separators=(',',':')).encode()
    header += b' '*(-len(header)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(binary),len(header),b'JSON')
                     +header+struct.pack('<I4s',len(binary),b'BIN\0')+binary)


def compare(a,b):
    av,bv = image_views(a[0]), image_views(b[0])
    out = {}
    for k in av:
        old,new = (Image.open(io.BytesIO(chunks[v[k]])).convert('RGB') for chunks,v in ((a[1],av),(b[1],bv)))
        if old.size!=new.size or old.size!=(2048,2048):
            raise ValueError('Expected 2K')
        out[k] = {"source_mean":ImageStat.Stat(old).mean,"mean":ImageStat.Stat(new).mean,
                  "mae":ImageStat.Stat(ImageChops.difference(old,new)).mean}
    return out


def restore_rest(original, meta, chunks):
    old = original[0]
    a, b = old['skins'][0], meta['skins'][0]
    def children(doc, node):
        return [doc['nodes'][i]['name'] for i in node.get('children',[])]
    if len(a['joints'])!=21 or len(b['joints'])!=21:
        raise ValueError("The 21-joint test rig is required")
    for i,j in zip(a['joints'],b['joints']):
        before,after = old['nodes'][i],meta['nodes'][j]
        if before['name']!=after['name'] or children(old,before)!=children(meta,after):
            raise ValueError("Joint order or hierarchy changed")
        for key,default in [('translation',[0,0,0]),('scale',[1,1,1]),('rotation',[0,0,0,1])]:
            x,y = before.get(key,default),after.get(key,default)
            if key=='rotation' and sum(u*v for u,v in zip(x,y))<0:
                y = [-v for v in y]
            if max(abs(u-v) for u,v in zip(x,y))>.0001:
                raise ValueError("Refusing to override an edited rest pose")
            after.pop(key,None)
            if key in before:
                after[key]=before[key]
    def view(doc,skin):
        acc=doc['accessors'][skin['inverseBindMatrices']]
        if acc['type']!='MAT4' or acc['componentType']!=5126 or acc.get('byteOffset',0)!=0:
            raise ValueError('Unexpected inverse-bind format')
        return acc['bufferView']
    vi,vj=view(old,a),view(meta,b)
    if not len(original[1][vi])==len(chunks[vj])==21*64:
        raise ValueError('Unexpected bind dimensions')
    chunks[vj] = original[1][vi]


def main():
    original = read(sys.argv[1])
    returned = read(sys.argv[2])
    folder = Path(sys.argv[3])
    src, dst = map(lambda model: image_views(model[0]), (original,returned))
    if original[0]['meshes'][0]['name']!='AquaSilk' or returned[0]['materials'][0]['name']!='AquaSatin':
        raise ValueError('Only for the unedited Aqua test')
    meta, chunks = copy.deepcopy(returned)
    restore_rest(original,meta,chunks)
    chunks[dst['orm']] = original[1][src['orm']]
    meta['asset']['extras'] = original[0]['asset']['extras']
    meta['asset']['generator'] += ' + restore (source bind pose, ORM and credits)'
    path = folder/'AquaUE.glb'
    write(path,meta,chunks)
    fixed = read(path)
    if fixed[1]!=chunks:
        raise ValueError('Roundtrip buffer mismatch')
    audit = {"ue_raw":compare(original,returned),"restored":compare(original,fixed)}
    if any(audit['restored']['orm']['mae']):
        raise ValueError('ORM mismatch')
    (folder/'texture_diff.json').write_text(json.dumps(audit,indent=2)+'\n')
    print(json.dumps(audit['ue_raw']))

if __name__=='__main__':
    main()
