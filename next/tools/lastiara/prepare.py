"""One-time extraction of the CC0 HM08 topology and vertex pigmentation used by the sculpt."""
import gzip
import hashlib
import json
from pathlib import Path
import sys

from PIL import Image

FILES = {
    "base.obj": "8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c",
    "asian-female-young.target": "095fe79694fa19e1fe98d93009ec116199bd524e081c640351a10eccf2cca1eb",
    "caucasian-female-young.target": "118379f6e8ba9266247fdb8788a20e1df40a239f97ced0b9905bcbcc74f6e820",
    "young_lightskinned_female_diffuse.png": "b2a6ac8cd4f9febdb447368e29c76cd68410bb66e46d9dcfa2d5f75126eea8fc",
}


def prepare(folder):
    for name, digest in FILES.items():
        if hashlib.sha256((folder/name).read_bytes()).hexdigest() != digest:
            raise ValueError(f'Check the revision of {name}')
    points, faces, uv = [], [], []
    body = False
    for line in (folder/'base.obj').read_text().splitlines():
        key, *values = line.split() or ['']
        if key == 'v':
            points.append(list(map(float, values)))
        elif key == 'vt':
            uv.append(tuple(map(float, values)))
        elif key == 'g':
            body = values[0] == 'body'
        elif key == 'f' and body:
            faces.append([tuple(int(i)-1 for i in corner.split('/')) for corner in values])
    for part, blend in [('asian', .18), ('caucasian', .82)]:
        for line in (folder/(part+'-female-young.target')).read_text().splitlines():
            if line and line[0].isdigit():
                index, *offset = line.split()
                for i, d in enumerate(offset):
                    points[int(index)][i] += blend*float(d)
    pigment = Image.open(folder/'young_lightskinned_female_diffuse.png')
    def region(select):
        index, verts, quads = {}, [], []
        for face in faces:
            if not all(select(*points[i]) for i, _ in face):
                continue
            quad = []
            for i, t in face:
                if i not in index:
                    index[i] = len(verts)
                    u, v = uv[t]
                    sample = pigment.getpixel((int(u*pigment.width), int((1-v)*pigment.height)))
                    verts.append([*(round(p, 5) for p in points[i]), *sample[:3]])
                quad.append(index[i])
            quads.append(quad)
        return verts, quads
    # Keep only the visible upper shoulder girdle, head and relaxed hand.
    data = dict(bust=region(lambda x,y,z: y>3.93), hand=region(lambda x,y,z: x>3.54 and y<2.1))
    out = Path(__file__).with_name('hm08.json.gz')
    out.write_bytes(gzip.compress(json.dumps(data, separators=(',',':')).encode(), mtime=0))


if __name__ == '__main__':
    prepare(Path(sys.argv[1]))
