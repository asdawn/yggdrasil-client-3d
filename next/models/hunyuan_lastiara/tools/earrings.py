"""Restore the reference's open lozenges using the source chain and gold atlas."""
import numpy as np
from scipy.spatial.transform import Rotation

from geometry import NAMES, check_edges


def pendant():
    # Sweep four facets around the opening. Duplicate both UV seam edges.
    outline = np.array([[0, 1], [.56, .5], [1, 0], [.56, -.5], [0, -1],
                        [-.56, -.5], [-1, 0], [-.56, .5], [0, 1]])
    profile = np.array([[12.5, 18.3, 0], [9.7, 14.5, 2.1], [6.6, 10.7, 0],
                        [9.7, 14.5, -2.1], [12.5, 18.3, 0]])
    u, v = np.meshgrid(np.arange(len(outline)), np.arange(len(profile)), indexing="ij")
    xy = outline[u] * profile[v, :2]
    xyz = np.dstack([xy, profile[v, 2]]).reshape(-1, 3)
    axis = Rotation.from_euler("y", -32, degrees=True).as_matrix()
    # Right pendant in metres from Head. The top enters the last chain link.
    points = (xyz @ axis.T + [-81, 53.5, 11.5]) * .001
    uv = np.stack((2097 + v, 4047 + 2 * u), axis=2).reshape(-1, 2) / 4096.
    a = (u[:-1, :-1] * len(profile) + v[:-1, :-1]).ravel()
    faces = np.vstack([np.stack([a, a + 1, a + 6], 1), np.stack([a, a + 6, a + 5], 1)])
    check_edges(points, faces, faces)
    return points, uv, faces


def restore_earrings(rest, p, uv, part, faces, joints, weights):
    # Only the right chain and a solid charm survived simplification.
    keep = part != 28
    chain = part == 11
    links = faces[chain[faces[:, 0]]]
    head = NAMES.index("Head")
    if (chain.sum() != 100 or len(links) != 148 or (~keep).sum() != 63 or
            not chain[links].all() or np.any(joints[chain, 0] != head) or
            not np.allclose(weights[chain, 0], 1.)):
        raise ValueError("Unknown earring topology or skin")

    # The two lobes are asymmetric. Offset the reflected chain and charm
    # together to meet the left lobe, clear of the front lock.
    mirror = np.array([-1, 1, 1])
    shift = np.array([-5.6, -1.3, -3.5]) * .001
    left = (p[chain] - rest[head]) * mirror + rest[head] + shift
    offset, atlas, patch = pendant()
    pos = np.vstack([p[keep], left, rest[head] + offset, rest[head] + offset * mirror + shift])
    tex = np.vstack([uv[keep], uv[chain], atlas, atlas])
    parts = np.r_[part[keep], part[chain], np.repeat(28, 2 * len(atlas))]
    if np.any(keep[faces].any(1) != keep[faces].all(1)):
        raise ValueError("Solid charm shares a face with the body")
    body = (np.cumsum(keep) - 1)[faces[keep[faces[:, 0]]]]
    reflected = keep.sum() + (np.cumsum(chain) - 1)[links[:, ::-1]]
    start = keep.sum() + chain.sum()
    triangles = np.vstack([body, reflected, start + patch, start + len(atlas) + patch[:, ::-1]])

    def skin(array):
        rigid = np.tile(array[chain][0], (2 * len(atlas), 1))
        return np.vstack([array[keep], array[chain], rigid])

    return pos, tex, parts, triangles, skin(joints), skin(weights)
