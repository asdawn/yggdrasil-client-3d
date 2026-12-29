"""Shared UV tiles for study 38. Colour is sRGB, roughness and metal are linear."""
import numpy as np
from numpy import exp, sin, cos, pi, clip, abs


def atlas(size):
    n = size // 4
    y, x = np.mgrid[:n, :n] / (n - 1)
    x = clip((x - .04) / .92, 0., 1.)
    y = clip((y - .04) / .92, 0., 1.)
    t = x * 2 * pi
    color = np.full((size, size, 3), 255., dtype='f')
    orm = np.full_like(color, 255.)
    normals = np.full_like(color, 255.)

    def ink(s):
        return np.array(list(bytes.fromhex(s)), dtype=float)

    def line(d, w):
        return exp(-((d / w)**2))

    def mix(a, b, m):
        return a + (b-a) * m[..., None]

    def put(idx, base, rough, metal=0., height=0.):
        r, c = divmod(idx, 4)
        patch = np.s_[r*n:(r+1)*n, c*n:(c+1)*n]
        color[patch] = base
        orm[patch][..., 1] = rough*255
        orm[patch][..., 2] = metal*255
        dv, du = np.gradient(height + 0*x, 1/n)
        # glTF tangent-space normals, green points towards the top of the tile.
        vec = np.stack([-du, dv, np.ones_like(y)], -1)
        normals[patch] = (1+vec/np.linalg.norm(vec, axis=-1, keepdims=True))*127.5

    put(0, ink('fff6f5'), .67)
    weave = sin(61*t)*sin(2*pi*85*y)
    put(1, ink('fffaff')+weave[...,None]*3, .72, 0, .000065*weave)
    put(2, ink('ffffff'), .24)
    put(3, ink('ffffff'), .43)
    # Keep highlights aligned to each lock, independent of its direction in 3D.
    w = t + .042*sin(t*2+5*y)
    filaments = .49*cos(22*w)+.33*cos(37*w+2*y)+.18*cos(52*w)
    beam = line(y-.295-.05*cos(2*t)-.014*sin(6*t), .055)
    streak = line(y-.74-.06*sin(3*t), .11)
    blue = mix(ink('a1c7ff'), ink('4276d0'), y**1.35)
    blue = mix(blue, ink('e5f3ff'), .57*beam+.16*streak)
    put(4, blue*(.93+.039*filaments+.068*cos(6*t))[...,None],
        .42-.12*beam-.035*filaments, .015, .0007*cos(6*w)+.00047*filaments)
    # Cool refraction around the foot of each cabochon.
    radius = np.hypot(x-.5, y-.5)
    caustic = line(radius-.39,.044) * line(y-.21,.14)
    glass = mix(ink('1253a1'),ink('52dbff'),.83*(1-y)**1.9)
    glass = mix(glass,ink('dffbff'),clip(.92*caustic+.84*line(x-.36,.082)*line(y-.72,.065),0,1))
    put(5,glass,.175,.18)
    gold = ink('ffcf62')
    put(6, ink('fff3cf'), .29, .64)
    put(7, ink('f4ecff'), .49)
    # The ten repeats track the folds. Two wave crests frame each pendant.
    for idx, repeats in [(8,10),(9,6),(10,8),(11,10),(12,2),(13,4),(14,3)]:
        q = t*repeats
        u = (x*repeats+.5)%1-.5
        dx = abs(u)
        scallop = .156-.061*cos(q)
        drop = abs(u)*.35 + abs(y-.255)
        trim = line(y-.042,.008) + .77*line(y-.065,.004)
        cord = line(y-scallop,.009)+.52*line(y-scallop-.026,.005)
        pendant = line(drop-.087,.008) + line(drop,.041)
        sparkle = line(dx,.016)*line(y-.255,.095)+line(dx,.127)*line(y-.255,.008)
        fleck = line(dx-.5,.038)*line(y-.316,.022)
        brocade = .5+.5*cos(3*q+2*sin(12*pi*y))*cos(12*pi*y)
        design = trim+cord+pendant+sparkle+fleck
        if idx == 8:
            cloth = mix(ink('253e96'),ink('527ce2'),(1-y)**1.9)
            cloth = mix(cloth,ink('c5f2ff'),.13*line(y-.30,.20)*brocade)
        elif idx == 9:
            cloth = mix(ink('2c3274'),ink('4353ad'), y)
            design = .19*line(dx-.20-.058*cos(4*y),.022)
        elif idx == 10:
            cloth = mix(ink('1d2557'),ink('313a7b'),y)
            design = .67*(cord+sparkle+pendant)+.47*line(y-.91,.020)
        elif idx == 11:
            cloth = mix(ink('9874bf'),ink('573a94'),y)
            design = .84*(trim+cord+fleck)
        elif idx == 12:
            cloth = mix(ink('343968'),ink('303360'),y)
            design = (pendant+sparkle+.47*cord+.48*line(dx-.20,.009))*(1-y**2)+.8*line(y-.92,.016)*(size>=1024)
        elif idx == 13:
            cloth = mix(ink('d4e2ff'),ink('a0b7dd'),.22+.23*cos(2*q))
            design = .85*(trim+cord+fleck+sparkle)
        else:
            cloth = mix(ink('96ef9a'),ink('3fa67e'),.55+.30*cos(3*t))
            design = .76*line(y-.05,.019)+.76*line(y-.95,.019)
        cloth = cloth*(.98+.018*weave+.034*brocade)[...,None]
        design = clip(design,0,1)
        stitch = mix(gold,ink('fff6c9'),.4+.34*cos(q+4*y))
        put(idx, mix(cloth,stitch,design), .61-.29*design, .02+.50*design,
            .000053*weave+.00145*design+.00035*brocade)
    blush = line(abs(x-.50)-.26,.136)*line(y-.718,.079)
    put(15, mix(ink('fff8f3'),ink('ff8279'),.17*blush), .68)
    return [clip(np.rint(buf),0,255).astype('uint8') for buf in (color,orm,normals)]
