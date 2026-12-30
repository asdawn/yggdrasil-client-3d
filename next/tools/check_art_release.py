"""Check the live Git tree and Windows build against retired asset IDs without extracting old assets."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import zipfile
from asset_scan import searchable

ROOT = Path(__file__).resolve().parents[2]
FINGERPRINTS = Path(__file__).with_name("retired_blobs.sha1")


def tree(revision):
    listing = subprocess.check_output(
        ["git", "ls-tree", "-rz", revision, "--"], cwd=ROOT
    )
    for row in listing.split(b"\0"):
        if row:
            meta, path = row.split(b"\t", 1)
            yield path.decode(), meta.split()[2].decode()


def check(archive, revision):
    retired = set(FINGERPRINTS.read_text(encoding="ascii").splitlines())
    if len(retired) != 109:
        raise ValueError("Expected the 109 historical asset IDs")
    found = []
    def inspect(name, oid):
        path = "/" + name.lower().replace("\\", "/")
        if oid in retired or path.endswith((".bmd", ".ozt", ".ozj", ".ozb")) or "/local_assets/" in path:
            found.append(name)
    for name, oid in tree(revision):
        inspect(name, oid)
    if archive is None:
        if found:
            raise ValueError(sorted(set(found)))
        print(f"PASS {len(retired)} retired IDs, {revision}")
        return
    with zipfile.ZipFile(archive) as package:
        for item in package.infolist():
            data = package.read(item)
            header = f"blob {len(data)}\0".encode()
            inspect(item.filename, hashlib.sha1(header + data).hexdigest())
            raw = searchable(item.filename, data).lower().replace(b"\\", b"/")
            if any(t in raw for t in (b"local_assets/", b".bmd", b".ozt", b".ozj", b".ozb")):
                found.append(item.filename)
        if found:
            raise ValueError(sorted(set(found)))
        print(f"PASS {len(retired)} retired IDs, {revision}, {len(package.infolist())} archive entries")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", default="HEAD")
    parser.add_argument("--tree-only", action="store_true", help="Only scan the Git tree")
    parser.add_argument("archive", type=Path, nargs="?",
                        default=ROOT/"builds/Reliquia-PC-3D-Beta-Windows-x64.zip")
    args = parser.parse_args()
    check(None if args.tree_only else args.archive, args.revision)
