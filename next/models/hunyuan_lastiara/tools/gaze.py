"""Restore the face on the manifest-pinned game mesh using its existing material."""
import numpy as np

from geometry import NAMES, blend, check_edges, unit


# The two orbits differ slightly. For each original iris, follow its own upper
# and lower sclera borders and the front edge of the upper lid, outside in.
EYES = (
    (37, [8441, 8493, 8562, 8630, 8691, 8741, 8771],
     [8435, 8467, 8483, 8509, 8601, 8689, 8756, 8780],
     [8427, 8486, 8548, 8625, 8692, 8742, 8772]),
    (38, [9808, 9749, 9697, 9623, 9567, 9507, 9463],
     [9809, 9784, 9760, 9721, 9665, 9566, 9478, 9451],
     [9819, 9761, 9702, 9624, 9568, 9508, 9464]),
)

# Lower lash line, two rows above the upper lash line and the outer corner.
LIDS = (
    ([8422, 8440, 8476, 8502, 8595, 8688, 8758, 8782],
     [8474, 8538, 8631, 8702, 8750, 8773], [8455, 8535, 8632, 8707, 8754, 8784], 8404),
    ([9831, 9797, 9771, 9727, 9664, 9565, 9479, 9452],
     [9778, 9707, 9625, 9553, 9498, 9462], [9792, 9710, 9626, 9546, 9490, 9453], 9858),
)


def rings(steps, radii):
    angle = np.arange(steps) * (2 * np.pi / steps)
    radial = np.column_stack([np.cos(angle), np.sin(angle)])
    points = np.vstack([[0., 0.], *(r * radial for r in radii)])
    k = np.arange(steps)
    hub = np.column_stack([k * 0, k + 1, (k + 1) % steps + 1])
    i = (np.arange(len(radii) - 1)[:, None] * steps + k + 1).ravel()
    j = i + np.where(i % steps == 0, 1 - steps, 1)
    faces = np.vstack([hub, np.column_stack([i, i + steps, j + steps]),
                       np.column_stack([i, j + steps, j])])
    return points, faces


def iris(side):
    # In the eye's tangent plane, shade the pupil, ruby stroma and dark rim.
    radii = [.248, .32, .40, .64, .78, .93, 1.]
    xy, faces = rings(22, radii)
    x, y = xy.T
    r = np.linalg.norm(xy, axis=1)
    palette = [[30, 26, 34, 135, 188, 181, 104, 52],
               [11, 9, 10, 32, 50, 63, 34, 17],
               [20, 19, 17, 42, 47, 51, 35, 26]]
    rgb = np.column_stack([np.interp(r, [0, *radii], channel) for channel in palette])
    spokes = np.cos(8 * np.arctan2(y, x) + r * 1.8)
    shade = .80 * np.minimum(0., -.55 * y - .07)
    amber = np.clip(-y + .03, 0, 1) ** 1.4 * np.clip((r - .28) * 6, 0, 1) * np.clip((1 - r) * 7, 0, 1)
    rgb *= 1 + (.113 * spokes * (r < .9) + shade)[:, None]
    rgb += amber[:, None] * [85, 158, 100]

    # Two fixed catchlights just above the curved face of the iris.
    for a, b, size in [(-.43, .24, .121), (.47, .16, .049)]:
        glint, triangles = rings(9, [size])
        glint[:, 1] = .78 * glint[:, 1] - .2 * glint[:, 0]
        faces = np.vstack([faces, triangles + len(xy)])
        xy = np.vstack([xy, glint + [a, b]])
        rgb = np.vstack([rgb, np.full((len(glint), 3), 248.)])
    depth = 2.34 - 1.20 * (xy * xy).sum(1) + .36 * xy[:, 1]
    depth[len(r):] += .17
    xyz = np.column_stack([xy * [13.01, 13.38] + [.69 * side, .62], depth])
    return xyz, rgb, faces


def fit_eyes(p, uv, part, faces, joints, weights):
    # The head texture already carries both brows and a partial imprint of
    # each eye. Keep the painted brows and replace the overlapping iris fans.
    keep = ~np.isin(part, [37, 38, 43, 44])
    if (~keep).sum() != 74 or np.any(keep[faces].any(1) != keep[faces].all(1)):
        raise ValueError("Unknown eye topology")
    index = np.cumsum(keep) - 1
    body = index[faces[keep[faces[:, 0]]]]
    pos, tex, parts = p[keep], uv[keep], part[keep]
    colors = np.full((len(pos), 3), 255.)
    head = NAMES.index("Head")

    def white(xyz):
        # Sample a clear region of the source sclera. Vertex colors provide
        # the gradient without a new texture or draw call.
        return (xyz[:, :2] * [.12, -.09] + [1727.5, 3301.5]) / 4096

    for (eye, upper, lower, lid), (rim, crease, brow, corner) in zip(EYES, LIDS):
        patch = index[upper + lower]
        anchors = upper + lower + lid + rim + crease + brow + [corner]
        if not np.array_equal(index[anchors], anchors) or not np.all(weights[anchors, 0] == 1):
            raise ValueError("Unknown eyelid anchors")
        if not np.all(joints[anchors, 0] == head):
            raise ValueError("Eye rim does not follow the head")
        pos[index[upper + lid], 1] -= np.tile([0., .50, 1.68, 2.50, 2.04, 1.08, .2], 2) * .001
        original = p[part == eye]
        center = original.mean(0)
        a, b, c = p[faces[part[faces[:, 0]] == eye]].transpose(1, 0, 2)
        axis = unit(np.cross(b - a, c - a).sum(0))
        right = unit(np.cross([0., 1., 0.], axis))
        frame = np.array([right, np.cross(axis, right), axis])

        # Only split the UVs still shared with the eyelids.
        inside = np.isin(body, patch).all(1)
        edge = np.intersect1d(patch, body[~inside])
        if inside.sum() != 13 or len(original) != 23 or axis[2] < .90:
            raise ValueError("Unknown iris or sclera")
        remap = np.arange(len(pos))
        remap[edge] = len(pos) + np.arange(len(edge))
        body[inside] = remap[body[inside]]
        seam = body[inside]
        panel = remap[patch]
        local = (pos[patch] - center) @ frame.T * 1000
        shade = np.interp(local[:, 1], [-10, 1, 10], [1, .93, .65])
        xyz, rgb, triangles = iris(1 if eye == 37 else -1)
        body = np.vstack([body, triangles + len(pos) + len(edge)])
        pos = np.vstack([pos, pos[edge], center + xyz @ frame * .001])
        tex = np.vstack([tex, tex[edge], white(xyz)])
        colors = np.vstack([colors, colors[edge], rgb])
        parts = np.r_[parts, np.full(len(edge) + len(xyz), eye)]
        tex[panel] = white(local)
        colors[panel] = shade[:, None] * [225, 213, 208]
        check_edges(pos, body, seam)

        # The open lid occupies only one or two texels between the lashes
        # and brow. Continue the cheek texture over it before it unfolds.
        lid_skin = crease + brow
        inside = np.isin(body, lid_skin).all(1)
        if inside.sum() != 10:
            raise ValueError("Unknown eyelid topology")
        remap = np.arange(len(pos))
        remap[lid_skin] = len(pos) + np.arange(len(lid_skin))
        body[inside] = remap[body[inside]]
        pos = np.vstack([pos, pos[lid_skin]])
        skin = np.column_stack([np.tile([878, 870, 861, 852, 845, 837], 2), np.repeat([4044, 4023], 6)])
        tex = np.vstack([tex, skin / 4096])
        tint = [[229, 217, 212], [245, 235, 234], [252, 241, 241], [245, 232, 232], [217, 197, 196], [163, 142, 139],
                [247, 237, 234], [252, 243, 238], [255, 252, 247], [254, 248, 244], [239, 222, 216], [175, 153, 152]]
        colors = np.vstack([colors, tint])
        parts = np.r_[parts, np.full(len(lid_skin), eye)]
        check_edges(pos, body, body[inside])

    def rigid(array, value):
        return np.vstack([array[keep], np.tile(value, (len(pos) - keep.sum(), 1))])

    rgba = np.full((len(pos), 4), 255, np.uint8)
    rgba[:, :3] = np.rint((colors.clip(0, 255) / 255.) ** 2.2 * 255)
    return pos, tex, parts, body, rigid(joints, [head, 0, 0, 0]), rigid(weights, [1., 0., 0., 0.]), rgba


def fit_lips(pos, tex, parts, body, joints, weights, colors):
    # The left UV island has a red sawtooth and dark pits below the lip.
    # Follow the opposite island, with an extra point halfway up the seam.
    left, right = np.array([
        (9068, 9067), (9070, 9069), (9073, 9074), (9076, 9075), (9078, 9077), (9092, 9091),
        (9147, 9017), (9148, 9019), (9149, 9007), (9156, 9006), (9157, 9008), (9169, 8994),
        (9171, 9003), (9178, 8989), (9209, 8964), (9210, 8966), (9222, 8960), (9230, 8954),
        (9232, 8951), (9235, 8939), (9252, 8905), (9253, 8918), (9254, 8916), (9268, 8906),
        (9269, 8919), (9274, 8900), (9280, 8896), (9291, 8884), (9296, 8886), (9305, 8872),
        (9319, 8856), (9333, 8838), (9344, 8820), (9352, 8828), (9387, 8799), (9413, 8755),
        (9485, 8715), (9486, 8724),
    ]).T
    patch = np.r_[left, 9170]
    inside = np.isin(body, patch).all(1)
    edge = np.intersect1d(patch, body[~inside])
    if inside.sum() != 53 or len(edge) != 21:
        raise ValueError("Unknown lip topology")

    # Soften the baked highlight in linear vertex colour, on both sides.
    colors[[9006, 9069, 9070, 9156], :3] = [210, 182, 181]
    colors[[8900, 8954, 9230, 9274], :3] = [223, 190, 192]
    colors[[8918, 8966, 9019, 9074, 9073, 9148, 9210, 9253], :3] = [195, 153, 145]
    colors[[8939, 9235], :3] = [247, 228, 223]

    remap = np.arange(len(pos))
    remap[edge] = len(pos) + np.arange(len(edge))
    body[inside] = remap[body[inside]]
    pos, tex, parts, joints, weights, colors = (
        np.concatenate([a, a[edge]]) for a in (pos, tex, parts, joints, weights, colors)
    )
    tex[remap[left]] = tex[right]
    tex[remap[9170]] = [821.5 / 4096, 3996. / 4096]
    if np.any(np.linalg.det(np.diff(tex[body[inside]], axis=1)) <= 0):
        raise ValueError("Folded lip UV")
    check_edges(pos, body, body[inside])
    return pos, tex, parts, body, joints, weights, colors


def closed_eyes(p):
    # Work in millimetres in the rest pose. Match seven pairs along the
    # lashes and the inner rim, interpolating the extra lower corner point.
    source = p * 1000
    result = source.copy()
    x, y, z = source.T
    weld = np.unique(p.round(6), axis=0, return_inverse=True)[1].reshape(-1)
    paired = [0, 2, 3, 4, 5, 6, 7]
    for (_, upper, lower, lid), (rim, crease, _, corner) in zip(EYES, LIDS):
        def along(v):
            return (v - x[upper[0]]) / (x[upper[-1]] - x[upper[0]])

        def arc(t):
            return y[lower[4]] + 3.1 + 20 * (t - .585) ** 2 + 1.4 * (1 - t)

        def join(top, bottom, line, gap):
            result[top] = line + [0, gap / 2, 0]
            result[np.array(bottom)[paired]] = line - [0, gap / 2, 0]
            result[bottom[1]] = .74 * result[bottom[0]] + .26 * result[bottom[2]]

        # Roll the upper lid around the iris. Keep a narrow clearance so
        # the opposing surfaces never coincide. Preserve the outer hinge.
        t = along(x)
        edge = .68 * source[lid] + .32 * source[np.array(rim)[paired]]
        h = along(edge[:, 0])
        edge[:, 1] = arc(h)
        edge[:, 2] = np.interp(h, t[rim], z[rim]) + [.34, .8, 1.42, 1.53, 1.2, .65, .36]
        edge[0, 0] = .55 * x[lid[0]] + .45 * x[rim[0]]
        edge[0, 1:] = [y[corner] + .26, z[corner] + 1]
        join(lid, rim, edge, .065)

        inner = .63 * source[upper] + .37 * source[np.array(lower)[paired]]
        h = along(inner[:, 0])
        inner[:, 1] = arc(h)
        inner[:, 2] = .82 * np.interp(h, t[lower], z[lower]) + .18 * np.interp(h, t[upper], z[upper])
        inner[0] = .55 * source[upper[0]] + .45 * source[lower[0]]
        inner[0, 1] = y[corner]
        join(upper, lower, inner, 1.)

        result[crease, 1] = arc(t[crease]) + [5.45, 3.4, 3.2, 3.2, 2.5, .9]
        result[crease, 2] += .4 * np.minimum(result[lid[1:], 2] - z[lid[1:]], 0.)
        for i in upper + lower + lid + rim + crease:
            result[weld == weld[i]] = result[i]
    return result * .001


def blink(name, times):
    if name == "idle":
        return blend(1.25, 1.32, times) * (1 - blend(1.35, 1.49, times))
    if name == "hit":
        return blend(.015, .09, times) * (1 - .83 * blend(.16, .34, times) - .17 * blend(.34, .88, times))
    if name == "death":
        return blend(1.88, 2.52, times)
    return np.zeros_like(times)
