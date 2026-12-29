"""Make a UE 5.5 Interchange copy, retaining all reference information and binary payload."""
import hashlib
import json
from pathlib import Path
import struct

base = Path("inbound")
src = base/"Aqua.glb"
original = src.read_bytes()
magic,version,size,length,kind = struct.unpack_from("<4sIII4s", original)
if (magic,version,size,kind) != (b"glTF",2,len(original),b"JSON"):
    raise ValueError("Not a GLB 2.0 asset")
meta = json.loads(original[20:20+length])
body = original[20+length:]
# AquaRig is only an identity wrapper. Keep the joint hierarchy unchanged.
roots = meta["scenes"][meta["scene"]]["nodes"]
rig = meta["nodes"][roots[0]]
if len(roots)!=1 or set(rig)!={"name","children"} or rig["name"]!="AquaRig":
    raise ValueError("Unexpected rig wrapper. Do not detach a mesh from a transformed parent.")
mesh, = [i for i in rig["children"] if "skin" in meta["nodes"][i]]
rig["children"].remove(mesh)
roots.append(mesh)
text = json.dumps(meta, ensure_ascii=False, separators=(",",":")).encode()
text += b" "*(-len(text)%4)
copy = struct.pack("<4sIII4s",magic,version,20+len(text)+len(body),len(text),kind)+text+body
dest = base/"AquaSilk.glb"
dest.write_bytes(copy)
assert dest.read_bytes()[20+len(text):] == body
print("UNCHANGED_BINARY_CHUNK",len(body),hashlib.sha256(body).hexdigest())
