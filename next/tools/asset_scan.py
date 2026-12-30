"""Exclude only JPEG scan data from filename checks, including embedded textures."""
import json
import struct


def searchable(name, data):
    if name.lower().endswith((".jpg", ".jpeg")) and data.startswith(b"\xff\xd8"):
        start = data.find(b"\xff\xda")
        end = data.rfind(b"\xff\xd9")
        if 0 < start < end:
            return data[:start] + data[end:]
    if not name.lower().endswith(".glb") or not data.startswith(b"glTF"):
        return data
    size, kind = struct.unpack_from("<I4s", data, 12)
    if kind != b"JSON":
        raise ValueError(f"Invalid GLB metadata: {name}")
    doc = json.loads(data[20:20+size])
    base = 28 + size
    result = bytearray(data)
    for image in doc.get("images", []):
        if image.get("mimeType") != "image/jpeg" or "bufferView" not in image:
            continue
        view = doc["bufferViews"][image["bufferView"]]
        if view["buffer"] != 0:
            continue
        offset = base + view.get("byteOffset", 0)
        end = offset + view["byteLength"]
        if not base <= offset < end <= len(data) or data[base-4:base] != b"BIN\0":
            raise ValueError(f"Invalid GLB texture: {name}")
        jpeg = data[offset:end]
        if jpeg.startswith(b"\xff\xd8"):
            start = jpeg.find(b"\xff\xda")
            stop = jpeg.rfind(b"\xff\xd9")
            if 0 < start < stop:
                result[offset+start:offset+stop] = bytes(stop-start)
    return result
