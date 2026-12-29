"""Refresh the client data needed for offline previews from the sibling server."""
import argparse
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT.parents[1] / "yggdrasil" / "next"


def exports():
    yield CORE/"doc/careers/atlas.json", ROOT/"doc/careers/atlas.json"
    yield CORE/"settings/dataspec_next/items/items.toml", ROOT/"src/client/settings/items.toml"
    for folder, kind, dest in [("maps", "*.txt", "src/client/maps"), ("terrain3d", "*.json", "client/3d/maps")]:
        for path in sorted((CORE/"settings"/folder).glob(kind)):
            yield path, ROOT/dest/path.name


def sync(check):
    if not (CORE/"src/server/go.mod").is_file():
        raise SystemExit("From yggdrasil-client-3d, run git clone --branch master https://github.com/asdawn/yggdrasil-next.git ../yggdrasil")
    stale = []
    for src, dst in exports():
        if dst.is_file() and src.read_bytes() == dst.read_bytes():
            continue
        if check:
            stale.append(dst.relative_to(ROOT).as_posix())
        else:
            dst.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(src, dst)
            print("Updated", dst.relative_to(ROOT))
    if stale:
        raise SystemExit("Run python3 next/tools/sync_data.py to refresh " + ", ".join(stale))
    print("Client data matches the sibling server")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    sync(parser.parse_args().check)
