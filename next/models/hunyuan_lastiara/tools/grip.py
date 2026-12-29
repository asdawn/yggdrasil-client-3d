"""Fit the scanned index finger around the original leather grip."""
import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from geometry import NAMES, blend, unit
from motion import arc


# One representative per welded point, on the manifest-pinned game mesh.
RINGS = ((24, 29, 43, 45, 50, 86, 95, 136),
         (54, 62, 65, 71, 85, 119, 127, 153),
         (91, 93, 122, 124, 126, 141, 142, 146, 150, 151, 161, 170, 200, 201))


def curl_index(rest, points, uv, faces, joints, weights):
    # Work in mm along the handle. Its taper is slightly offset from the
    # hand-to-tip axis. Leave the palm and the blade's socket in place.
    hand = NAMES.index("Hand_R")
    axis = unit(np.array([-53., -71., 34.]))
    side = unit(np.cross(axis, [0., 0., 1.]))
    basis = np.stack([axis, side, np.cross(axis, side)])
    origin = rest[hand] + .001 * (np.array([10., 6.7, -19.3]) + 17 * axis)
    source = np.array([[52, 22, 13], [75, 7, 20], [89, -10, 20], [101, -27, 18]])
    target = np.array([[52, 22, 13], [70, 6, 25], [71, -18, 14], [68, -20, -10]])
    turns = arc(np.diff(source, axis=0), np.diff(target, axis=0))
    pose = Slerp([0, 1, 2], Rotation.from_matrix(turns))([.51, 1.68, 2]).as_matrix()
    weld = np.unique(points.round(6), axis=0, return_inverse=True)[1].reshape(-1)
    for i, ring in enumerate(RINGS):
        selected = np.isin(weld, weld[list(ring)])
        if np.any(joints[selected, 0] != hand) or not np.allclose(weights[selected, 0], 1.):
            raise ValueError("Finger is not rigidly bound to the hand")
        local = ((points[selected] - origin) @ basis.T) * 1000
        local = (local - source[i + 1]) @ pose[i].T + target[i + 1]
        # Give the web between thumb and index clearance at the knuckle.
        local[weld[selected] == weld[86], 1:] += [1.5, 1.125]
        points[selected] = origin + .001 * (local @ basis)

    # The baked line of contact with the hilt shows through on bare skin.
    # Stay within the existing finger atlas, away from the dark texels.
    x, y = uv.T * 4096
    finger = (x > 2020) & (x < 2097) & (y >= 2125) & (y < 2217)
    before = np.linalg.det(uv[faces[:, 1:]] - uv[faces[:, :1]])
    uv[finger, 0] += ((2081 - x[finger]) * .77 * blend(2217, 2183, y[finger])) / 4096
    uv[[99, 347, 232]] = np.array([[2055, 2192], [2134, 2184], [2119, 2199]]) / 4096.

    # The palm island includes a dark imprint of the pommel. Preserve the
    # UV orientation and sample the clean patch near the heel of this hand.
    palm = (x > 20) & (x < 201) & (y > 920) & (y < 1103)
    heel = (joints[:, 0] == hand) & (x > 2115) & (x < 2219) & (y > 2288) & (y < 2390)
    if palm.sum() != 110 or heel.sum() != 22:
        raise ValueError("Unknown palm UV islands")
    uv[palm] = ([60, 991] + (uv[palm] * 4096 - [111, 1012]) / 8) / 4096.
    uv[heel, 1] -= 21 * blend(2115, 2170, x[heel]) * blend(2288, 2331, y[heel]) / 4096.
    after = np.linalg.det(uv[faces[:, 1:]] - uv[faces[:, :1]])
    if finger.sum() != 44 or np.any(before * after <= 0):
        raise ValueError("Invalid finger texture coordinates")
