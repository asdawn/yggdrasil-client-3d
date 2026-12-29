"""Mint the three AQUA coins as full relief and lightweight self-contained GLBs."""
import argparse
from dataclasses import dataclass
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates
from scipy.spatial import Delaunay

from dies import AQUA, MOTTO, PX, R, X, Y, obverse, reverse, clamp, soften

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'models/coins'
FIELD = .055
LIP = .945


@dataclass(frozen=True)
class Coin:
    metal: str
    initial: str
    inscription: str
    arc: int
    diameter_mm: int
    color: tuple[float, float, float]


COINS = (
    Coin('gold', 'G', '1 GOLD AQUA', 133, 40, (1., .630, .193)),
    Coin('silver', 'S', '1 SILVER AQUA', 146, 32, (.79, .86, .96)),
    Coin('copper', 'A', '1 AQUA', 88, 24, (.94, .338, .163)),
)


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def finish(die, coin):
    """Lightly antique the recessed field. Keep the polished relief brighter."""
    height, tint = die
    h = soften(height, .00145) * .84
    dy, dx = np.gradient(h * PX)
    normal = unit(np.dstack((-dx, dy, np.ones_like(h))))
    occlusion = clamp((soften(h, .008) - h) * 77) * .67 + clamp((soften(h, .025) - h) * 44) * .39
    light = (.54 + .46*clamp(h*83)) * np.maximum(.13, 1-occlusion) * tint
    patina = (light**1.32, light**1.15, light) if coin.metal == 'silver' else (light, light**1.22, light**1.52)
    color = np.asarray(coin.color, dtype=np.float32) * np.stack(patina, axis=2)
    return h, normal, clamp(color)


def sample(field, xy):
    uv = [PX-.5 - xy[..., 1]*PX, PX-.5 + xy[..., 0]*PX]
    return map_coordinates(field, uv, order=1)


def relief(h, edge):
    """Refine each triangle at its largest height error. Keep the common rim fixed."""
    grid = np.mgrid[-.94:.94:.014, -.94:.94:.014].reshape(2, -1).T
    xy = np.vstack((edge, grid[(grid**2).sum(1) < .933**2]))
    for _ in range(7):
        faces = Delaunay(xy).simplices
        z = sample(h, xy)
        a, b, c = xy[faces].transpose(1, 0, 2)
        points = np.stack([(a+b+c)/3, (a+b)/2, (b+c)/2, (c+a)/2], axis=1)
        x, y, t = z[faces].T
        linear = np.stack([(x+y+t)/3, (x+y)/2, (y+t)/2, (t+x)/2], axis=1)
        err = abs(sample(h, points) - linear)
        refine = err.max(1) > .0012
        points = points[refine, err[refine].argmax(1)]
        points = points[(points**2).sum(1) < (LIP-.001)**2]
        if len(points) < 4:
            break
        xy = np.vstack([xy, np.unique(points, axis=0)])
    return xy, Delaunay(xy).simplices


def face(h, sign, circle, lite):
    if lite:
        xy = np.vstack((circle*LIP, [0., 0.]))
        i = np.arange(len(circle))
        triangles = np.column_stack((np.full_like(i, len(i)), i, np.roll(i, -1)))
        z = np.zeros(len(xy))
    else:
        xy, triangles = relief(h, circle*LIP)
        z = sample(h, xy)
        z[:len(circle)] = 0
    pos = np.column_stack((xy, FIELD+z)) * [sign, 1, sign]
    # A planar tangent frame for the full-resolution die normal, independent of tessellation.
    attrs = dict(POSITION=pos, NORMAL=np.tile([0, 0, sign], (len(xy), 1)),
                 TANGENT=np.tile([sign, 0, 0, 1], (len(xy), 1)),
                 TEXCOORD_0=(xy*[1, -1]+1)*[.25, .5] + [(1-sign)*.25, 0])
    return attrs, triangles


def rim(circle, lite, coin):
    """Turn the rolled lips and mill the edge of the full coin."""
    count = len(circle)
    if lite:
        profile = [(LIP, FIELD, .48), (.961, .10, 1.), (.984, .10, 1.), (1., .081, .82)]
        grooves = np.zeros(count)
    else:
        profile = [(LIP, FIELD, .48), (.948, .062, .63), (.957, .093, .93),
                   (.962, .099, 1.), (.969, .100, 1.), (.981, .100, 1.),
                   (.989, .097, .96), (.998, .086, .88), (1., .080, .79),
                   (1., .069, .76), (1., .062, .63)]
        grooves = np.tile([0., 0., .011, .011], count//4)
    profile += [(r, -z, tone) for r, z, tone in reversed(profile)]
    side = []
    shades = []
    for r, z, tone in profile:
        cut = grooves if abs(z) <= .062 and r == 1 else 0.
        side.append(np.column_stack((circle*np.reshape(r-cut, (-1, 1)), np.full(count, z))))
        shades.append(np.broadcast_to(tone - cut*37, (count,)))
    pos = np.stack(side)
    tangent = np.roll(pos, -1, axis=1) - np.roll(pos, 1, axis=1)
    normal = unit(np.cross(np.gradient(pos, axis=0), tangent))
    idx = np.arange(len(profile)*count).reshape(len(profile), count)[:-1].ravel()
    j = idx + 1 - (idx % count == count-1)*count
    tri = np.vstack([np.column_stack((idx, idx+count, j)), np.column_stack((j, idx+count, j+count))])
    return dict(POSITION=pos.reshape(-1, 3), NORMAL=normal.reshape(-1, 3),
                COLOR_0=np.asarray(coin.color, dtype=np.float32)*np.concatenate(shades)[:, None]), tri


def atlas(dies, channel, size):
    # Standard glTF colour maps are sRGB. Normals are linear, with green pointing up.
    values = np.hstack([die[channel] for die in dies])
    if channel == 1:
        values = .5 + .5*values
    else:
        values = np.where(values <= .0031308, 12.92*values, 1.055*values**(1/2.4)-.055)
    image = Image.fromarray(np.uint8(np.rint(clamp(values)*255)))
    image = image.resize((size*2, size), Image.Resampling.LANCZOS)
    data = BytesIO()
    image.save(data, format='PNG')
    return data.getvalue()


def pickup_icon(die):
    """Light the copper die for the shared 2D pickup and the 3D nameplate."""
    _, normal, color = die
    key = clamp(normal @ np.array([-.56, .70, .44], dtype=np.float32))
    rgb = color*(.32 + 1.20*key + 2.1*key**9)[:, :, None]
    # Turn the lip toward the same key light, leaving a dark outer contour.
    lip = (.28 + .62*clamp(Y-X+.55)) * clamp((.998-R)*45)
    edge = lip[:, :, None] * np.array([1., .49, .22], dtype=np.float32)
    rgb = np.where((R > LIP)[:, :, None], edge, rgb)
    rgba = np.dstack((clamp(rgb)**(1/2.2), R < 1))
    image = Image.fromarray(np.uint8(rgba*255))
    image.resize((96, 96), Image.Resampling.LANCZOS).save(ROOT/'art/icon/aqua.png')


def export(output, coin, dies, lite):
    blob = bytearray()
    doc = dict(asset=dict(version='2.0', generator='Reliquia | Aqua mint',
                          extras=dict(portrait=AQUA.relative_to(ROOT).as_posix(), motto=MOTTO, denomination=coin.inscription)),
               scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name='Aqua_1_'+coin.metal.title(), children=[1, 2, 3])],
               bufferViews=[], accessors=[], textures=[], images=[], materials=[], meshes=[])

    def view(data, **options):
        doc['bufferViews'].append(dict(buffer=0, byteOffset=len(blob), byteLength=len(data), **options))
        blob.extend(data)
        blob.extend(bytes(-len(blob) % 4))
        return len(doc['bufferViews'])-1

    def accessor(name, values):
        index = name == 'INDEX'
        dtype = ('<u2' if values.max() < 65536 else '<u4') if index else '<f4'
        data = np.ascontiguousarray(values, dtype=dtype)
        acc = dict(bufferView=view(data.tobytes(), target=34963 if index else 34962),
                   componentType={'<f4': 5126, '<u2': 5123, '<u4': 5125}[dtype],
                   count=len(data), type='SCALAR' if index else 'VEC'+str(data.shape[1]))
        if name == 'POSITION':
            acc.update(min=data.min(0).tolist(), max=data.max(0).tolist())
        doc['accessors'].append(acc)
        return len(doc['accessors'])-1

    for i, channel in enumerate((2, 1)):
        png = atlas(dies, channel, 512 if lite else 1024)
        doc['images'].append(dict(bufferView=view(png), mimeType='image/png'))
        doc['textures'].append(dict(source=i))
    doc['materials'] = [
        dict(name='Struck '+coin.metal, normalTexture=dict(index=1),
             pbrMetallicRoughness=dict(baseColorTexture=dict(index=0), metallicFactor=.78, roughnessFactor=.345)),
        dict(name='Burnished edge', pbrMetallicRoughness=dict(metallicFactor=.82, roughnessFactor=.28))]
    angles = np.linspace(0, 2*np.pi, 64 if lite else 384, endpoint=False)
    circle = np.column_stack([np.cos(angles), np.sin(angles)])
    circle[abs(circle) < 1.e-12] = 0  # bit-identical points where the two faces meet the rim
    tris = 0
    for name, (attrs, faces) in [(coin.initial+'_Ripples', face(dies[0][0], 1, circle, lite)),
                                  ('Aqua', face(dies[1][0], -1, circle, lite)),
                                  ('Rim', rim(circle, lite, coin))]:
        attrs['POSITION'] = (attrs['POSITION'] + [0, 1, 0])*(coin.diameter_mm/2000)
        attrs = {k: accessor(k, v) for k, v in attrs.items()}
        prim = dict(attributes=attrs, indices=accessor('INDEX', faces.ravel()), material=int(name == 'Rim'))
        doc['nodes'].append(dict(name=name, mesh=len(doc['meshes'])))
        doc['meshes'].append(dict(name=name, primitives=[prim]))
        tris += len(faces)

    doc['buffers'] = [dict(byteLength=len(blob))]
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' ' * (-len(header) % 4)
    output.write_bytes(struct.pack('<4sIII4s', b'glTF', 2, 28+len(header)+len(blob), len(header), b'JSON')
                       + header + struct.pack('<I4s', len(blob), b'BIN\0') + blob)
    print(output.name, tris, 'triangles,', output.stat().st_size, 'bytes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--initial', default='/usr/share/texmf/fonts/opentype/public/tex-gyre/texgyrepagella-bold.otf')
    parser.add_argument('--inscription', default='/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf')
    parser.add_argument('--metal', choices=[c.metal for c in COINS], help='Rebuild just one coin')
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True)
    for coin in COINS:
        if args.metal and coin.metal != args.metal:
            continue
        dies = [finish(obverse(args.initial, coin.initial), coin),
                finish(reverse(args.inscription, coin.inscription, coin.arc), coin)]
        export(OUT/f'{coin.metal}-aqua.glb', coin, dies, False)
        export(OUT/f'{coin.metal}-aqua-lite.glb', coin, dies, True)
        if coin.metal == 'copper':
            pickup_icon(dies[0])
