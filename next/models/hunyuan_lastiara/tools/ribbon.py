"""Fit two folded satin ties to the original collar clasp."""

import numpy as np

from geometry import NAMES, blend, check_edges, unit


# Section centres (mm), half-width (mm) and roll (degrees) from the knot down.
RIGHT = [[-8, 1409, 42, 2.3, -3], [-12, 1401, 48, 5, -6], [-19, 1390, 56, 7, -8],
         [-24, 1377, 66, 8, -6], [-27, 1363, 79, 9, 6], [-33, 1350, 91, 9, 14]]
LEFT = [[-2, 1409, 42, 2.2, 2], [4, 1398, 50, 6, 9], [12, 1385, 60, 8, 14],
        [21, 1369, 70, 9, 5], [26, 1345, 84, 10, -8], [35, 1319, 111, 11, -13]]


def strip(rows):
    x, y, z, half, roll = np.array(rows, dtype=float).T
    centre = np.stack((x, y, z), axis=1)
    tangent = unit(np.gradient(centre, axis=0))
    side = unit(np.cross([0, 0, 1], tangent))
    angle = np.radians(roll)[:, None]
    side = np.cos(angle) * side + np.sin(angle) * np.cross(tangent, side)
    outward = np.cross(tangent, side)

    # Two soft ridges, a shallow central crease and a notched free end.
    across = np.array([-1., -.86, -.28, 0., .34, .86, 1.])
    depth = np.array([.15, .95, -.55, .1, 1.15, .55, 0.])
    tip = np.array([0., -.66, -3.8, -5.6, -3.3, -.67, 0.])
    width = len(across)
    front = centre[:, None] + (half[:, None, None] * side[:, None]) * across[None, :, None]
    front += outward[:, None] * depth[None, :, None]
    front[-1] += tangent[-1] * tip[:, None]
    back = front - outward[:, None] * 1.15

    # Unwrap a closed strip inside the red source swatch. The seam and
    # both cut edges get independent UVs and tangent frames.
    xyz = np.concatenate([front, back[:, ::-1], front[:, :1]], axis=1)
    advance = np.linspace(0, 1, len(centre))
    span = np.r_[across * 5., 6. + 5. * (1. - across[::-1]), 17.]
    uv = np.stack(np.broadcast_arrays(952. + span[None], 3768. + 31. * advance[:, None]), axis=2)
    a = np.arange(len(centre) * len(span)).reshape(len(centre), -1)[:-1, :-1].ravel()
    b = a + len(span)
    faces = [np.stack([a, b, b + 1], 1), np.stack([a, b + 1, a + 1], 1)]
    points = [xyz.reshape(-1, 3)]
    tex = [uv.reshape(-1, 2)]
    for end in (0, -1):
        start = sum(len(row) for row in points)
        points.append(np.vstack((front[end], back[end])))
        tex.append(np.column_stack([954. + np.tile(across, 2) * 5., np.repeat([3770., 3773.], width)]))
        a = start + np.arange(width - 1)
        b = a + width
        patch = np.vstack([np.stack([a, a + 1, b], 1), np.stack([b, a + 1, b + 1], 1)])
        faces.append(patch if end == 0 else patch[:, ::-1])

    p, uv, triangles = np.vstack(points) * .001, np.vstack(tex) / 4096., np.vstack(faces)
    check_edges(p, triangles, triangles)
    return p, uv, triangles


def clear_cord_shadows(p, uv, part, faces, joints, weights):
    # Two atlas islands retain dotted shadows beneath the old cords.
    panel = [2411, 2454, 2947, 3011, 3250, 3251, 3324, 3325, 3400, 3401, 3474, 4166, 4282]
    inside = np.isin(faces, panel).all(axis=1)
    border = np.intersect1d(panel, faces[~inside])
    if inside.sum() != 9 or len(border) != 9:
        raise ValueError("Unknown neckline topology")

    def duplicate(array):
        return np.concatenate([array, array[border]])

    uv = duplicate(uv)
    remap = np.arange(len(p))
    remap[border] = len(p) + np.arange(len(border))
    patch = remap[faces[inside]]
    faces[inside] = patch
    uv[remap[panel]] = np.array([[1423, 3514], [1417, 3545], [1415, 3500], [1360, 3564],
                                 [1350, 3558], [1350, 3558], [1380, 3528], [1380, 3528],
                                 [1405, 3490], [1405, 3490], [1344, 3548], [1349, 3512], [1368, 3466]]) / 4096.
    if np.any(np.linalg.det(uv[patch[:, 1:]] - uv[patch[:, :1]]) >= 0):
        raise ValueError("Inverted neckline UV")
    p = duplicate(p)
    check_edges(p, faces, patch)
    return p, uv, duplicate(part), faces, duplicate(joints), duplicate(weights)


def fit_ribbons(scale, p, uv, part, faces, joints, weights):
    p, uv, part, faces, joints, weights = clear_cord_shadows(p, uv, part, faces, joints, weights)
    keep = ~np.isin(part, [8, 27])
    if ((~keep).sum() != 213 or np.sum(~keep[faces[:, 0]]) != 276 or
            np.any(keep[faces].any(1) != keep[faces].all(1))):
        raise ValueError("Unknown collar cords")
    body = (np.cumsum(keep) - 1)[faces[keep[faces[:, 0]]]]
    a, ua, fa = strip(RIGHT)
    b, ub, fb = strip(LEFT)
    ties = np.vstack([a, b])
    # Match the original collar gradient so both ends stay under the clasp.
    head = blend(.788 * scale, .85 * scale, ties[:, 1])
    bones = np.tile([NAMES.index("Chest"), NAMES.index("Head"), 0, 0], (len(ties), 1))
    skin = np.column_stack([1 - head, head, np.zeros((len(ties), 2))])
    return (np.vstack([p[keep], ties]), np.vstack([uv[keep], ua, ub]),
            np.r_[part[keep], np.repeat(8, len(a)), np.repeat(27, len(b))],
            np.vstack([body, fa + keep.sum(), fb + keep.sum() + len(a)]),
            np.vstack([joints[keep], bones]), np.vstack([weights[keep], skin]))
