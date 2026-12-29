"""Build one optional Lastiara preview from the seven manifest-pinned GLBs."""
import argparse
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import struct

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from earrings import restore_earrings
from gaze import blink, closed_eyes, fit_eyes, fit_lips
from geometry import (BONES, CENTER, HEIGHT, NAMES, PARENTS, close_front_pleats, close_overskirt,
                      close_upper_seams, fit_rear_lining, fit_side_chains, fit_side_pleats,
                      fit_sleeves, normals, shape_hair, skin, unit)
from grip import curl_index
from motion import clear_sleeves, connect_guard, ground, retarget
from ribbon import fit_ribbons

BASE = Path(__file__).resolve().parents[1]
ACTIONS = ("idle", "walk", "run", "attack", "hit", "death")
SOURCES = ("root Hips Spine Spine1 Spine2 Neck Head Head_end LeftShoulder LeftArm LeftForeArm "
           "LeftHand LeftHand_end RightShoulder RightArm RightForeArm RightHand RightHand_end "
           "LeftUpLeg LeftLeg LeftFoot LeftToeBase LeftToeBase_end RightUpLeg RightLeg RightFoot "
           "RightToeBase RightToeBase_end neutral_bone").split()
DTYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}
SHAPES = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}


class Source:
    def __init__(self, path, hashes):
        raw = (BASE / path).read_bytes()
        if hashlib.sha256(raw).hexdigest() != hashes[path]:
            raise ValueError(f"Source differs from manifest: {path}")
        length = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20:20 + length])
        self.blob = memoryview(raw)[28 + length:]

    def array(self, index):
        a = self.doc["accessors"][index]
        v = self.doc["bufferViews"][a["bufferView"]]
        dtype = np.dtype(DTYPES[a["componentType"]])
        width = next(k for k, name in SHAPES.items() if name == a["type"])
        return np.ndarray((a["count"], width), dtype, self.blob,
                          offset=v.get("byteOffset", 0) + a.get("byteOffset", 0),
                          strides=(v.get("byteStride", width * dtype.itemsize), dtype.itemsize))

    def geometry(self):
        parts = [m["primitives"][0] for m in self.doc["meshes"]]
        xyz = [self.array(p["attributes"]["POSITION"]) for p in parts]
        indices = [self.array(p["indices"]).astype(int).reshape(-1, 3) for p in parts]
        faces = np.vstack([f + start for f, start in zip(indices, np.cumsum([0] + list(map(len, xyz))))])
        uv = np.vstack([self.array(p["attributes"]["TEXCOORD_0"]) for p in parts])
        return np.vstack(xyz).astype(float), uv, np.repeat(np.arange(len(parts)), list(map(len, xyz))), faces

    def samples(self):
        animation = self.doc["animations"][0]
        samplers = animation["samplers"]
        nodes = self.doc["nodes"]
        skin_doc = self.doc["skins"][0]
        ids = skin_doc["joints"]
        if [nodes[k]["name"] for k in ids] != SOURCES:
            raise ValueError("Unknown source landmarks")
        times = max((self.array(s["input"]).ravel() for s in samplers), key=len).astype(float)
        tracks = {}
        for channel in animation["channels"]:
            sampler = samplers[channel["sampler"]]
            path = channel["target"]["path"]
            x = self.array(sampler["input"]).ravel()
            y = self.array(sampler["output"])
            if sampler.get("interpolation") == "STEP" or len(x) == 1:
                values = y[np.maximum(0, np.searchsorted(x, times, side="right") - 1)]
            elif path == "rotation":
                values = Slerp(x, Rotation.from_quat(y))(times.clip(x[0], x[-1])).as_quat()
            else:
                values = np.column_stack([np.interp(times, x, col) for col in y.T])
            tracks[channel["target"]["node"], path] = values
        parents = {child: i for i, n in enumerate(nodes) for child in n.get("children", [])}
        world = {}
        for k in self.doc["scenes"][0]["nodes"] + ids:
            # Prefix each sampled track with its *own* source bind transform.
            frame = np.tile(np.eye(4), (len(times) + 1, 1, 1))

            def curve(key, default):
                base = nodes[k].get(key, default)
                return np.vstack((base, tracks.get((k, key), np.tile(base, (len(times), 1)))))

            frame[:, :3, 3] = curve("translation", [0, 0, 0])
            rot = Rotation.from_quat(curve("rotation", [0, 0, 0, 1])).as_matrix()
            frame[:, :3, :3] = rot * curve("scale", [1, 1, 1])[:, None, :]
            world[k] = world[parents[k]] @ frame if k in parents else frame
        global_pose = np.stack([world[k] for k in ids], axis=1)
        bind = global_pose[0]
        ibm = self.array(skin_doc["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        if not np.allclose(bind @ ibm, np.eye(4), atol=1e-5):
            raise ValueError("Inverse bind check failed")
        # Resolve landmark trajectories from the original skin transforms.
        positions = (global_pose[1:] @ ibm @ bind)[:, :, :3, 3]
        times[0] = 0  # FBX starts at 1/60 s. Preserve the end time and first pose.
        return times, positions


class Bundle:
    def __init__(self, game):
        self.doc = {
            "asset": {"version": "2.0", "generator": "Lastiara preview"},
            "bufferViews": [], "accessors": [], "animations": [],
            "scene": 0, "scenes": [{"nodes": [0, len(NAMES)]}],
            **{k: game.doc[k] for k in ("materials", "textures", "samplers") if k in game.doc},
        }
        self.blob = bytearray()
        self.doc["images"] = []
        for img in game.doc["images"]:
            v = game.doc["bufferViews"][img["bufferView"]]
            start = v.get("byteOffset", 0)
            view = self.view(game.blob[start:start + v["byteLength"]])
            self.doc["images"].append({"bufferView": view, "mimeType": img["mimeType"]})

    def view(self, data):
        views = self.doc["bufferViews"]
        views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data)})
        self.blob.extend(data)
        self.blob.extend(bytes(-len(self.blob) % 4))
        return len(views) - 1

    def add(self, data, kind=5126, bounds=False):
        a = np.asarray(data, dtype=DTYPES[kind])
        entry = {"bufferView": self.view(a.tobytes()), "componentType": kind,
                 "count": len(a), "type": SHAPES[a.size // len(a)]}
        if bounds:
            entry.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        self.doc["accessors"].append(entry)
        return len(self.doc["accessors"]) - 1

    def character(self, rest, p, uv, f, joints, weights, parts, equipment, colors):
        nodes = []
        for k, (name, parent) in enumerate(zip(NAMES, PARENTS)):
            nodes.append({"name": name, "translation": (rest[k] - rest[max(0, parent)]).tolist()})
            if parent >= 0:
                nodes[parent].setdefault("children", []).append(k)
        self.doc["nodes"] = nodes
        inv = np.tile(np.eye(4), (len(rest), 1, 1))
        inv[:, 3, :3] = -rest  # glTF column-major
        self.doc["skins"] = [{"skeleton": 0, "joints": list(range(len(rest))),
                              "inverseBindMatrices": self.add(inv)}]
        normal, tangent = normals(p, f, uv)
        if not np.allclose(np.linalg.norm(normal, axis=1), 1, atol=1e-5):
            raise ValueError("Degenerate normal")
        groups = [("Lastiara", np.ones(len(p), dtype=bool))]
        if equipment:
            # Use disconnected source parts so the field LOD pass cannot open
            # seams. The gown shares a shell with hands and bare shoulders.
            # Only the separate embroidery and belt accept the gem overlay.
            blade = np.isin(parts, [4, 39, 40, 41, 42])
            # Both red collar ribbons (8 and 27) keep the gown's material.
            trim = np.isin(parts, [6, 7, 12, 13, 14, 15, 18, 19, 21, 22, 25, 26, 30, 32, 33])
            if p[trim, 1].max() > 1.15:
                raise ValueError("Gem overlay extends above the waist trim")
            groups = [("Lastiara", ~(blade | trim)), ("Costume", trim), ("Longsword", blade)]
            materials = []
            for name, value, metal in (("Lastiara", .61, .86), ("Gold", .93, .91), ("Steel", 1., .72)):
                mat = deepcopy(self.doc["materials"][0])
                mat["name"] = name
                pbr = mat["pbrMetallicRoughness"]
                pbr["baseColorFactor"] = [value, value, value, 1.]
                pbr["metallicFactor"] = metal
                materials.append(mat)
            self.doc["materials"] = materials
        self.doc["meshes"] = []
        roots = self.doc["scenes"][0]["nodes"]
        for index, (name, mask) in enumerate(groups):
            if index:
                roots.append(len(nodes))
            nodes.append({"name": name, "mesh": index, "skin": 0})
            if name == "Longsword":
                # The source sword tilts away from the PC actor's usual
                # axis. Preserve the line from hand pivot to tip on resize.
                offsets = p[mask] - rest[NAMES.index("Hand_R")]
                tip = offsets[np.argmax(np.linalg.norm(offsets, axis=1))]
                nodes[-1]["extras"] = {"blade_axis": unit(tip).tolist()}
            attributes = {"POSITION": self.add(p[mask], bounds=True), "TEXCOORD_0": self.add(uv[mask]),
                          "NORMAL": self.add(normal[mask]), "TANGENT": self.add(tangent[mask]),
                          "JOINTS_0": self.add(joints[mask], 5121), "WEIGHTS_0": self.add(weights[mask])}
            if name == "Lastiara":
                attributes["COLOR_0"] = self.add(colors[mask], 5121)
                self.doc["accessors"][attributes["COLOR_0"]]["normalized"] = True
            selected = f[mask[f[:, 0]]]
            if not mask[selected].all():
                raise ValueError(f"Triangle crossing group boundary: {name}")
            indices = (np.cumsum(mask) - 1)[selected].ravel()
            primitive = {"attributes": attributes, "indices": self.add(indices, 5123), "material": index}
            mesh = {"primitives": [primitive]}
            if name == "Lastiara":
                closed = closed_eyes(p)
                n, t = normals(closed, f, uv)
                primitive["targets"] = [{"POSITION": self.sparse((closed - p)[mask]),
                                         "NORMAL": self.sparse((n - normal)[mask]),
                                         "TANGENT": self.sparse((t - tangent)[mask, :3])}]
                mesh.update(weights=[0.], extras={"targetNames": ["Blink"]})
            self.doc["meshes"].append(mesh)
            print(f"  {name}: {int(mask.sum())} vertices, {len(selected)} triangles")

    def sparse(self, delta):
        # glTF morph data defaults to zero. Store just the eyelid offsets,
        # including normals and tangent vectors along their UV borders.
        ids = np.flatnonzero(np.max(abs(delta), axis=1) > 1e-8)
        if not len(ids) or ids[-1] > 65535:
            raise ValueError("Invalid eyelid indices")
        values = delta[ids].astype("<f4")
        entry = {"type": "VEC3", "componentType": 5126, "count": len(delta),
                 "min": np.minimum(0, values.min(0)).tolist(),
                 "max": np.maximum(0, values.max(0)).tolist(),
                 "sparse": {"count": len(ids),
                            "indices": {"componentType": 5123, "bufferView": self.view(ids.astype("<u2").tobytes())},
                            "values": {"bufferView": self.view(values.tobytes())}}}
        self.doc["accessors"].append(entry)
        return len(self.doc["accessors"]) - 1

    def clip(self, name, times, matrices, shift):
        channels, samplers = [], []
        key = self.add(times[:, None], bounds=True)

        def write(node, path, values):
            channels.append({"sampler": len(samplers), "target": {"node": node, "path": path}})
            samplers.append({"input": key, "output": self.add(values), "interpolation": "LINEAR"})

        write(0, "translation", shift)
        for k, parent in enumerate(PARENTS[1:], 1):
            local = matrices[:, parent].transpose(0, 2, 1) @ matrices[:, k]
            if np.allclose(local, np.eye(3), atol=1e-6):
                continue
            q = Rotation.from_matrix(local).as_quat()
            q[1:] *= np.cumprod(np.where((q[:-1] * q[1:]).sum(1) < 0, -1, 1))[:, None]
            write(k, "rotation", q)
        # Reset the eyes even on locomotion clips entered from a fall.
        write(len(NAMES), "weights", blink(name, times)[:, None])
        self.doc["animations"].append({"name": name, "channels": channels, "samplers": samplers})

    def save(self, path):
        self.doc["buffers"] = [{"byteLength": len(self.blob)}]
        data = json.dumps(self.doc, separators=(",", ":"), allow_nan=False).encode()
        data += b" " * (-len(data) % 4)
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("wb") as out:
            out.write(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(data) + len(self.blob), len(data), b"JSON"))
            out.write(data)
            out.write(struct.pack("<I4s", len(self.blob), b"BIN\0"))
            out.write(self.blob)


def build(path, equipment=False):
    if path.suffix.lower() != ".glb" or path.resolve().is_relative_to(BASE.parents[2]):
        raise ValueError("Use a .glb path outside the client repository")
    manifest = json.loads((BASE / "manifest.json").read_text(encoding="utf8"))
    hashes = {f["path"]: f["sha256"] for f in manifest["files"]}
    game = Source("stages/game/lastiara_game_texture3_6.glb", hashes)
    p, uv, part, f = game.geometry()
    joints, weights = skin(p, part, f)
    scale = HEIGHT / np.ptp(p[:, 1])
    rest = (np.array([v[1:] for v in BONES.values()]) - CENTER) * scale
    p = (p - CENTER) * scale
    source_uv = uv
    p, uv, part, f, joints, weights = close_front_pleats(p, uv, part, f, joints, weights)
    p, uv, part, f, joints, weights = close_upper_seams(p, uv, part, f, joints, weights)
    f = close_overskirt(p, uv, f)
    fit_rear_lining(p, f)
    p, uv, part, f, joints, weights = fit_side_pleats(p, uv, part, f, joints, weights)
    shape_hair(p, part, joints, weights)
    fit_side_chains(p, part)
    fit_sleeves(p, joints, weights)
    curl_index(rest, p, uv, f, joints, weights)
    p, uv, part, f, joints, weights = restore_earrings(rest, p, uv, part, f, joints, weights)
    p, uv, part, f, joints, weights = fit_ribbons(scale, p, uv, part, f, joints, weights)
    p, uv, part, f, joints, weights, colors = fit_eyes(p, uv, part, f, joints, weights)
    p, uv, part, f, joints, weights, colors = fit_lips(p, uv, part, f, joints, weights, colors)
    bundle = Bundle(game)
    bundle.character(rest, p, uv, f, joints, weights, part, equipment, colors)
    print(f"{len(p)} vertices, {len(f)} triangles, {len(rest)} joints, height {np.ptp(p[:, 1]):.3f} m")
    idle = None
    for name in ACTIONS:
        source = Source(f"stages/rig/lastiara_rig_{name}_from_fbx.glb", hashes)
        if not np.array_equal(source.geometry()[1], source_uv):
            raise ValueError(f"Source UV order differs: {name}")
        times, positions = source.samples()
        print(f"{name}: {len(times)} keys, {times[-1]:.4f} s")
        matrices, flight = retarget(name, times, positions, rest, equipment)
        if name == "idle":
            idle = times, matrices
        if name in ("attack", "hit", "death"):
            connect_guard(name, times, matrices, idle)
            clear_sleeves(name, times, matrices, rest)
        shift = ground(name, times, matrices, flight, rest, p, joints, weights, part == 4, np.isin(part, [2, 3]))
        bundle.clip(name, times, matrices, shift)
    bundle.save(path)
    print(f"BUILT {path} ({path.stat().st_size:,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--equipment", action="store_true", help="Separate sword and costume trim for the PC viewer")
    options = parser.parse_args()
    build(options.out, options.equipment)
