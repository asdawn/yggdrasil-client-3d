"""Landmarks, seam-aware normals and skin for the packaged Lastiara game mesh."""
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components


# Anchors measured on stages/game, before centring and scaling to metres.
CENTER = np.array([0.011, 0.0, 0.0])
HEIGHT = 1.747
BONES = {
    "Root": (None, *CENTER),
    "Hips": ("Root", .011, .535, .001),
    "Spine": ("Hips", .011, .605, 0),
    "Chest": ("Spine", .011, .692, 0),
    "Neck": ("Chest", .011, .798, .002),
    "Head": ("Neck", .011, .839, .001),
    "Crown": ("Head", .011, .997, 0),
    "Hair": ("Head", .011, .85, -.097),
    "Arm_R": ("Chest", -.087, .751, 0),
    "Elbow_R": ("Arm_R", -.119, .628, .009),
    "Hand_R": ("Elbow_R", -.156, .484, .035),
    "Sword": ("Hand_R", -.173, .458, .039),
    "Arm_L": ("Chest", .112, .751, 0),
    "Elbow_L": ("Arm_L", .145, .628, .009),
    "Hand_L": ("Elbow_L", .159, .484, .028),
    "Grip_L": ("Hand_L", .164, .459, .024),
    "Thigh_R": ("Hips", -.046, .535, .002),
    "Knee_R": ("Thigh_R", -.058, .3, .016),
    "Foot_R": ("Knee_R", -.067, .063, -.01),
    "Thigh_L": ("Hips", .068, .535, .002),
    "Knee_L": ("Thigh_L", .08, .3, .016),
    "Foot_L": ("Knee_L", .089, .063, -.01),
    "Train": ("Hips", .011, .52, -.065),
    "Hem": ("Hips", .011, .52, .05),
}
NAMES = list(BONES)
PARENTS = [NAMES.index(v[0]) if v[0] else -1 for v in BONES.values()]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def blend(a, b, v):
    t = ((v - a) / (b - a)).clip(0, 1)
    return t * t * (3 - 2 * t)


def close_front_pleats(p, uv, part, faces, joints, weights):
    # The pinned low-poly gown has two open borders and one triangle
    # reaching across the neighbouring fold. Keep the original positions
    # and skin on both sides. Split the UVs for mirrored tangent frames.
    broken = 8765
    if list(faces[broken]) != [2581, 1686, 1766] or np.count_nonzero(faces == 2581) != 1:
        raise ValueError("Unknown front skirt topology")
    border = [2265, 2322, 1509, 1686, 1766, 1847, 2428, 2676, 1875, 2328]
    a, b, c, d, e, g, h, i, j, k = range(len(p), len(p) + len(border))
    patch = np.array([[a, c, d], [a, d, e], [a, e, g], [a, g, b],
                      [h, j, k], [h, k, 2581], [2581, k, i]])
    faces = np.vstack([faces[:broken], patch, faces[broken + 1:]])

    def duplicate(array):
        return np.concatenate([array, array[border]], axis=0)

    # Continue each lower pleat across its hem-side edge. Stop short of
    # the atlas border so the dark underside cannot bleed into the cloth.
    uv = duplicate(uv)
    uv[[a, b, h, i]] = .16 * uv[[d, g, j, k]] + .84 * uv[[1390, 1780, 1826, 2166]]
    uv[2581] = .08 * (uv[j] + uv[k]) + .84 * uv[2117]
    if np.any(np.linalg.det(uv[patch[:, 1:]] - uv[patch[:, :1]]) <= 0):
        raise ValueError("Inverted pleat UV")

    p = duplicate(p)
    check_edges(p, faces, patch)
    return p, uv, duplicate(part), faces, duplicate(joints), duplicate(weights)


def close_upper_seams(p, uv, part, faces, joints, weights):
    # After the pleat repair, a redundant flap at the right ear still
    # overlaps the next curl. Replace it with the two sides of the lock.
    flap = 15097
    if list(faces[flap]) != [7199, 7399, 7308]:
        raise ValueError("Unknown hair topology")
    border = [3351, 3393, 3441, 3438, 3485, 3439, 3392, 3416, 3440, 7502, 7306, 7399, 7695]
    a, b, c, d, e, g, h, i, k, m, n, o, r = range(len(p), len(p) + len(border))
    bodice = [[a, b, c], [c, b, d], [c, d, e], [g, h, i], [g, i, k]]
    hair = [[7306, 7516, 7337], [7306, 7502, 7516], [n, o, m], [m, o, r]]
    patch = np.array(bodice + hair)

    def duplicate(array):
        return np.concatenate([array, array[border]], axis=0)

    # Carry the next rib down to the belt and tuck its lining behind it.
    uv = duplicate(uv)
    uv[[a, b, e, d]] = uv[[3141, 3183, 3306, 3313]]
    uv[c] = (uv[a] + uv[e]) * .5
    uv[[g, h, k]] = uv[[3313, 3183, 3316]]
    uv[i] = .47 * uv[3306] + .53 * uv[g]
    uv[[m, n, o, r]] = np.array([[770, 2787], [789, 2813], [765, 2802], [742, 2777]]) / 4096.
    # Inset the right shoulder and lock by four texels to avoid dark bleed.
    before = np.linalg.det(uv[faces[:, 1:]] - uv[faces[:, :1]])
    uv[[1547, 1591], 0] -= 4. / 4096
    uv[[7695, 7502], 1] += 4. / 4096
    after = np.linalg.det(uv[faces[:, 1:]] - uv[faces[:, :1]])
    if np.any(before * after <= 0) or np.any(np.linalg.det(uv[patch[:, 1:]] - uv[patch[:, :1]]) == 0):
        raise ValueError("Invalid bodice or hair UV")
    p = duplicate(p)
    repaired = np.vstack([faces[:flap], patch, faces[flap + 1:]])
    check_edges(p, repaired, np.vstack([patch, faces[flap]]))
    return p, uv, duplicate(part), repaired, duplicate(joints), duplicate(weights)


def components(p, faces):
    # Join the two sides of each UV seam before tracing connected cloth.
    points, weld = np.unique(p.round(6), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    triangles = weld[faces]
    edges = np.vstack([triangles[:, [i, (i + 1) % 3]] for i in range(3)])
    graph = csr_matrix((np.ones(len(edges)), edges.T), shape=(len(points),) * 2)
    _, labels = connected_components(graph, directed=False)
    return labels[weld]


def fit_rear_lining(p, faces):
    # Below the waistband the lining and the blue shell are disconnected.
    # Follow only the inner panel, keeping the outer folds and chains still.
    x, y, z = p.T
    band = (y[faces].min(1) > .80) & (y[faces].max(1) < 1.08)
    labels = components(p, faces[band])
    inner = (labels == labels[2539]) & (y > .84) & (z < -.032)
    if inner.sum() != 108 or labels[2539] == labels[1192]:
        raise ValueError("Unknown rear lining topology")
    side = blend(.015, .104, abs(x[inner]))
    tuck = blend(.84, .895, y[inner]) * blend(-.010, -.045, z[inner])
    p[inner, 0] -= .014 * np.sign(x[inner]) * side * tuck
    p[inner, 2] += .018 * (.6 + .4 * side) * tuck * blend(-.014, -.075, z[inner])


def close_overskirt(p, uv, faces):
    # Only close the outer blue shell below the left belt chain and at
    # the back of that hip. The white underskirt has its own open folds.
    side = [[5580, 5486, 6299], [6300, 5487, 5491]]
    hip = [[5177, 4951, 4676], [4676, 4951, 4495], [4813, 5177, 4676]]
    patch = np.array(side + hip)
    # Keep the lining's baked pink highlight off the blue fold.
    adjacent = faces[(faces == 5487).any(1)]
    before = np.linalg.det(uv[adjacent[:, 1:]] - uv[adjacent[:, :1]])
    uv[5487] = .2 * uv[5487] + .8 * uv[5491]
    after = np.linalg.det(uv[adjacent[:, 1:]] - uv[adjacent[:, :1]])
    if np.any(before * after <= 0) or np.any(np.linalg.det(uv[patch[:, 1:]] - uv[patch[:, :1]]) >= 0):
        raise ValueError("Invalid overskirt UV")
    repaired = np.vstack([faces, patch])
    check_edges(p, repaired, patch)
    return repaired


def fit_side_pleats(p, uv, part, faces, joints, weights):
    # The pale lining crosses the right pleat near the hip. Ease the two
    # upper rows outwards with their coincident UV seam vertices. Leave
    # ridges at 1094, 1100 and 1133 in place below both belt chains.
    fold = [1149, 1152, 1186, 1192, 1205, 1437, 1439,
            1447, 1452, 1457, 1458, 1517, 1518, 1519, 1551, 1558]
    p[fold, 0] -= .0125 * blend(.08, .033, abs(p[fold, 2]))

    # Keep the original atlas. Sample plain blue folds where chain
    # highlights baked into the cloth would move away from the gold mesh.
    right = [481, 703, 728, 817, 1133, 1152, 1186, 1192, 1226,
             1437, 1439, 1452, 1457, 1488, 1517, 1523, 1558, 1631]
    pivot = np.array([1518, 1228]) / 4096
    right_uv = .43 * (uv[right] - pivot) + pivot + np.array([35, -25]) / 4096

    # On the left follow the grain of each pleat down to the original
    # lower edge. Leaving that row in place avoids a horizontal seam.
    top = [5224, 5249]
    middle = [5353, 5489, 5494, 5401, 5553, 5581, 5491]
    low = [6149, 6301, 6237, 5944, 5945, 6416, 6495, 6300]
    base = np.vstack([uv[low[:3]], uv[low[3:5]].mean(0), uv[low[5:]]])
    grain = uv[middle] - base
    left = top + middle + low
    left_uv = np.vstack([base[4:6] + .39 * grain[4:6], base + .29 * grain, uv[low]])
    back = [5580, 5584, 6299, 6410, 6446]
    back_uv = (.55 * (4096 * uv[back] - [2490, 1000]) + [2440, 1208]) / 4096

    panels = [(right, right_uv, 19, 15), (left, left_uv, 17, 7), (back, back_uv, 3, 5)]
    inside = np.zeros(len(faces), dtype=bool)
    borders = []
    for panel, target, count, splits in panels:
        rows = np.isin(faces, panel).all(axis=1)
        moved = np.array(panel)[(target != uv[panel]).any(axis=1)]
        edge = np.intersect1d(moved, faces[~rows])
        if rows.sum() != count or len(edge) != splits:
            raise ValueError("Unknown side pleat topology")
        inside |= rows
        borders.append(edge)
    border = np.concatenate(borders)
    index = np.arange(len(p))
    index[border] = len(p) + np.arange(len(border))
    patch = index[faces[inside]]
    faces[inside] = patch

    def duplicate(array):
        return np.concatenate([array, array[border]], axis=0)

    uv = duplicate(uv)
    for panel, target, _, _ in panels:
        uv[index[panel]] = target
    if np.any(np.linalg.det(uv[patch[:, 1:]] - uv[patch[:, :1]]) >= 0):
        raise ValueError("Invalid side pleat UV")
    p = duplicate(p)
    check_edges(p, faces, patch)
    return p, uv, duplicate(part), faces, duplicate(joints), duplicate(weights)


def check_edges(p, faces, patch):
    # Verify local seams after welding coincident UV vertices.
    weld = np.unique(p.round(6), axis=0, return_inverse=True)[1].reshape(-1)
    triangles = weld[faces]
    edges = np.vstack([triangles[:, [0, 1]], triangles[:, [1, 2]], triangles[:, [2, 0]]])
    for a, b, c in weld[patch]:
        for u, v in ((a, b), (b, c), (c, a)):
            forward = (edges[:, 0] == u) & (edges[:, 1] == v)
            reverse = (edges[:, 0] == v) & (edges[:, 1] == u)
            if forward.sum() != 1 or reverse.sum() != 1:
                raise ValueError(f"Open or overlapping edge {u} to {v}")


def fit_sleeves(p, joints, weights):
    # Compress only the inward folds against the skirt. The sword arm
    # has a wider sleeve in the source pose than the free arm.
    arm_bones = [NAMES.index(bone + side) for side in ("R", "L") for bone in ("Arm_", "Elbow_", "Hand_")]
    arm = (weights * np.isin(joints, arm_bones)).sum(axis=1)
    x, y, _ = p.T
    edge = np.where(x < 0, .248, .216)
    cuff = blend(edge, edge - .085, abs(x)) * blend(.846, .905, y) * blend(1.18, 1.02, y)
    upper = blend(.186, .120, abs(x)) * blend(1., 1.10, y) * blend(1.265, 1.17, y)
    p[:, 0] += np.sign(x) * (.019 * cuff + .006 * upper) * arm


def fit_side_chains(p, part):
    # Both long belt ornaments cut into the skirt below the buckles.
    # Ease them out over the folds, retaining the upper attachment points.
    x, y, _ = p.T
    trim = np.isin(part, [14, 15, 18, 19, 32, 33])
    p[trim, 0] += np.sign(x[trim]) * .019 * blend(1.053, .91, y[trim])
    for chain, disc, side in ((14, 33, 1), (15, 33, -1), (19, 32, 1), (18, 32, -1)):
        tip = (part == chain) & (y < .735)
        medallion = p[part == disc]
        if len(medallion) != 28 or tip.sum() != 2 or np.ptp(p[tip], axis=0).max() > 1e-6:
            raise ValueError("Unknown belt chain topology")
        p[tip] = medallion.mean(0) + [0, .006, .0025 * side]


def shape_hair(p, part, joints, weights):
    # In metres, preserve the scalp and curl the hair around the collar
    # before applying animation. The outer locks need room for the sleeves.
    x, y, z = p.T
    front = blend(1.465, 1.30, y) * blend(.008, .060, z)
    back = blend(1.455, 1.327, y) * blend(-.001, -.050, z)
    sides = blend(1.465, 1.245, y) * blend(-.001, -.065, z) * blend(.07, .17, abs(x))
    p[part == 1, 2] += (.011 * front - .020 * sides - .020 * back)[part == 1]

    # Bring each front lock over the shoulder in a shallow arc. Keep the
    # roots by the earrings on Head and let the lower length ride on Chest.
    locks = (part == 1) * blend(.048, .078, abs(x)) * blend(-.054, -.024, z)
    follow = locks * blend(1.467, 1.397, y)
    mask = follow > 0
    head = NAMES.index("Head")
    influence = (weights[mask] * (joints[mask] == head)).sum(1) * (1 - .92 * follow[mask])
    joints[mask] = [NAMES.index("Chest"), head, 0, 0]
    weights[mask] = 0
    weights[mask, :2] = np.column_stack((1 - influence, influence))
    arc = locks * blend(1.492, 1.407, y)
    sweep = ((part == 1) * blend(-.043, -.074, z) * blend(.045, .11, abs(x))
             * blend(1.504, 1.356, y) * blend(1.20, 1.285, y))
    p[:, 0] += .009 * arc * blend(1.332, 1.433, y) * np.sign(x)
    p[:, 2] += .018 * arc * blend(1.298, 1.390, y) - .029 * sweep
    p[:, 1] += .014 * arc * blend(1.335, 1.440, y)
    # Let the sword-side curl fall inside the embroidered cuff on recovery.
    tip = locks * (x < 0) * blend(1.364, 1.242, y)
    p[:, 0] += .035 * tip
    p[:, 2] += .013 * tip


def normals(p, f, uv):
    # Smooth across UV splits only. The elbow and waist touch at one position
    # but belong to different surfaces, already separated in skin().
    points, weld = np.unique(p.round(6), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    # The undersides of two bangs share positions with their lit fronts.
    # Keep the inner faces from reversing the outer shading normals.
    inside = [9549, 9884]
    weld[inside] = len(points) + np.arange(len(inside))
    points = np.vstack([points, p[inside]])
    e1, e2 = (p[f[:, i]] - p[f[:, 0]] for i in (1, 2))
    d1, d2 = (uv[f[:, i]] - uv[f[:, 0]] for i in (1, 2))
    cross = np.cross(e1, e2)
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    scale = np.where(abs(det) > 1e-12, det, 1)[:, None]
    t = (d2[:, 1:] * e1 - d1[:, 1:] * e2) / scale
    b = (d1[:, :1] * e2 - d2[:, :1] * e1) / scale
    n = np.zeros_like(points)
    tangent = np.zeros_like(p)
    bitangent = np.zeros_like(p)
    for i in f.T:
        np.add.at(n, weld[i], cross)
        np.add.at(tangent, i, t)
        np.add.at(bitangent, i, b)
    n = unit(n[weld])
    tangent -= (tangent * n).sum(1, keepdims=True) * n
    invalid = np.linalg.norm(tangent, axis=1) < 1e-8
    tangent[invalid] = np.cross(n[invalid], np.eye(3)[abs(n[invalid]).argmin(1)])
    sign = np.where((np.cross(n, tangent) * bitangent).sum(1) < 0, -1, 1)
    return n, np.column_stack((unit(tangent), sign))


def skin(p, part, f):
    # These UV indices and anchors apply only to the manifest-pinned mesh.
    if not np.array_equal(p[5323], p[5324]):
        raise ValueError("Unknown left sleeve topology")
    p[5323, 0] -= .0002
    p[5324, 0] += .0002
    labels = components(p, f[(part[f[:, 0]] == 0) & (p[f, 1].max(1) < .745)])
    x, y, z = p.T
    weights = np.zeros((len(p), len(BONES)))
    # The same gradient drives belt trim and dress to keep embroidery seated.
    head = blend(.788, .85, y)
    # Only the central neckline follows the head. Binding the outer
    # shoulders to it would drag one forward and pinch the other on turns.
    head[part == 0] *= blend(.079, .022, abs(x[part == 0] - CENTER[0]))
    chest = blend(.63, .73, y)
    spine = blend(.54, .64, y)
    skirt = blend(.524, .29, y)
    front = blend(-.115, .094, z)
    for name, w in (("Hips", 1 - spine - skirt), ("Spine", spine - chest),
                    ("Chest", chest - head), ("Head", head),
                    ("Train", skirt * (1 - front)), ("Hem", skirt * front)):
        weights[:, NAMES.index(name)] = w

    def assign(mask, **bones):
        weights[mask] = 0
        for name, w in bones.items():
            weights[mask, NAMES.index(name)] = w if np.isscalar(w) else w[mask]

    assign(np.isin(part, [5, 11, 20, 28, 31, 34, 37, 38, 43, 44]), Head=1)
    # Release the back sheet from the head earlier than the front locks
    # so its lower strands can lie across the shoulders when prone.
    hair = blend(.864, .655 + .035 * blend(-.011, -.019, z), y)
    # The two long front locks rest on the shoulders, while the back sheet
    # can trail freely. Don't let the far lock hold up the head during a fall.
    locks = blend(-.006, .043, z)
    assign(part == 1, Head=1 - hair, Hair=hair * (1 - locks), Chest=hair * locks)
    assign(np.isin(part, [4, 39, 40, 41, 42]), Sword=1)
    for side, sign, boots in (("R", -1, [2, 9, 16, 23, 35]),
                              ("L", 1, [3, 10, 17, 24, 36])):
        q = BONES["Hand_" + side][1:]
        sleeve = labels == labels[np.linalg.norm(p - q, axis=1).argmin()]
        if not 500 < sleeve.sum() < 1100:
            raise ValueError(f"Unknown {side} sleeve component {sleeve.sum()}")
        lateral = sign * (x - CENTER[0])
        cap = (y >= .736) & (lateral > .064) & (y < .79) & (part == 0)
        side_weight = blend(.051, .097, lateral)
        arm = blend(.787, .714, y) * side_weight
        # The front edge of the bodice is level with the upper arm but
        # should not lift with it or poke through the hair.
        arm[cap] *= blend(.078, .046, z[cap])
        # Ease from the chest into the embroidered band across the entire
        # fold. On the front lip reduce the pull as the arm swings forward.
        rim = blend(.801, .690, y) * side_weight
        band = rim + (1 - rim) * blend(.750, .694, y)
        lip = blend(.005, .044, z) * blend(.650, .699, y) * blend(.752, .725, y)
        arm = np.where(sleeve, band * (1 - .245 * lip), arm)
        elbow = blend(.675, .578, y)
        hand = blend(.509, .466, y)
        assign(sleeve | cap, Chest=1 - arm, **{
            "Arm_" + side: arm * (1 - elbow),
            "Elbow_" + side: arm * (elbow - hand), "Hand_" + side: arm * hand})
        foot = blend(.105, .043, y)
        assign(np.isin(part, boots), **{"Knee_" + side: 1 - foot, "Foot_" + side: foot})
    if weights.min() < -1e-7 or not np.allclose(weights.sum(1), 1):
        raise ValueError("Skin weights out of range")
    joints = np.argsort(-weights, axis=1)[:, :4].copy()
    w = np.take_along_axis(weights, joints, axis=1)
    if not np.allclose(w.sum(1), 1):
        raise ValueError("More than four influences")
    return joints, w
