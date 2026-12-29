"""Assemble a local Linux beta with native Go binaries and an external Godot 4.4 runtime."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile

from pc3d_project import stage_models, stage_project, CORE

ROOT = Path(__file__).resolve().parents[1]
SERVER = CORE / "src/server"
GO = os.getenv("GO_BIN") or shutil.which("go") or Path.home()/".local/opt/go/bin/go"
ENV = dict(os.environ, CGO_ENABLED="0", GOMAXPROCS=os.getenv("GOMAXPROCS", "2"))
COMMANDS = ["./cmd/next-server", "./cmd/road-lab"]


def go(*args):
    return subprocess.check_output([GO, *args], cwd=SERVER, env=ENV, text=True).strip()


def digest(path):
    with path.open("rb") as stream:
        state = hashlib.sha256()
        for block in iter(lambda: stream.read(1024*1024), b""):
            state.update(block)
        return state.hexdigest()


def stage_runtime(folder):
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--", ".next-root", "art", "src/client",
         "tools/play_online.py"], cwd=ROOT)
    paths += subprocess.check_output(
        ["git", "ls-files", "-z", "--", "settings/dataspec_next"], cwd=CORE)
    required = {"src/client/ui/relic.gd", "src/client/ui/system_panel.gd",
                "art/ui/gryphons.png", "art/ui/arcane.png", "art/ui/sylvan.png", "art/ui/oath.png",
                "art/ui/embossed.png", "tools/pc_save.py", "tools/play_3d.py", "doc/art/boards/triad.png", "doc/art/boards/myth.png",
                "src/client/ui/bronze.gd", "src/client/ui/item_art.gd", "src/client/ui/role_art.gd"}
    required.update(f"src/client/ui/{name}.gd" for name in
                    ("elven", "elven_craft", "elven_table", "gem_panel", "gem_art", "rescue", "treasure"))
    required.update(p.relative_to(ROOT).as_posix() for p in (ROOT/"art/runes").glob("*.png"))
    required.update(("art/runes/OFL.txt", "art/icon/aqua.png"))
    required.update(f"art/entrance/vocations_{i}.png" for i in (1, 23, 45))
    for filename in sorted(required.union(paths.decode("utf8").split("\0"))):
        if not filename or (filename.startswith("src/client/tests/") and filename != "src/client/tests/entrance.gd"):
            continue
        base = CORE if filename.startswith("settings/") else ROOT
        source = base / filename
        if filename != ".next-root" and source.suffix not in {
                ".godot", ".gd", ".gdshader", ".tscn", ".txt", ".cfg", ".png", ".wav", ".ogg",
                ".toml", ".terrain", ".py"}:
            continue
        if source.is_symlink() or not source.resolve().is_relative_to(base):
            raise ValueError(filename)
        target = folder / filename
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    stage_project(folder/"client/3d")
    stage_models(folder, folder/"client/3d")
    shutil.copyfile(ROOT/"doc/PC.md", folder/"START.md")


def stage_files(folder):
    stage_runtime(folder)
    (folder/"bin").mkdir()
    for cmd in COMMANDS:
        go("build", "-trimpath", "-buildvcs=false", "-mod=readonly", "-ldflags=-s -w",
           "-o", folder/"bin"/Path(cmd).name, cmd)

    with (folder/"NOTICES.txt").open("w", encoding="utf8") as notices:
        print(go("version"), (Path(go("env", "GOROOT"))/"LICENSE").read_text(), file=notices)
        fmt = "{{if .Module}}{{if not .Module.Main}}{{.Module.Path}} {{.Module.Version}} {{.Module.Dir}}{{end}}{{end}}"
        for row in sorted(set(go("list", "-deps", "-mod=readonly", "-f", fmt, *COMMANDS).splitlines())):
            if not row:
                continue
            mod, version, directory = row.split(" ", 2)
            files = [p for p in sorted(Path(directory).iterdir())
                     if p.is_file() and p.name.upper().startswith(("COPYING", "LICENSE", "NOTICE"))]
            if not files:
                raise ValueError(f"No license file for {mod}")
            for path in files:
                print(mod, version, path.name, path.read_text(), sep="\n", file=notices)

    for name, cmd in {
        "Play": 'python3 tools/play_3d.py --save "$@"',
        "Practice": 'bin/road-lab -client src/client -godot "$GODOT_BIN" "$@"',
        "Check": 'python3 tools/play_online.py "$@"',
    }.items():
        path = folder / f"{name}.sh"
        path.write_text('#!/bin/sh\nset -eu\ncd "$(dirname "$0")"\n'
                        'export GODOT_BIN="${GODOT_BIN:-godot}"\n'
                        'command -v "$GODOT_BIN" >/dev/null || { echo "Set GODOT_BIN to Godot 4.4.1. See START.md." >&2; exit 1; }\n'
                        f'exec {cmd}\n')
        path.chmod(0o755)
    with (folder/"SHA256SUMS").open("w") as sums:
        for f in sorted(folder.rglob("*")):
            if f.is_file() and f.name != "SHA256SUMS":
                print(f"{digest(f)}  {f.relative_to(folder)}", file=sums)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    output = parser.parse_args().output.resolve()
    if go("env", "GOOS") != "linux":
        raise SystemExit("Only Linux launchers are packaged.")
    name = "Reliquia-PC-3D-beta-linux-" + go("env", "GOARCH")
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as tmp:
        folder = Path(tmp)/name
        folder.mkdir()
        stage_files(folder)
        archive = folder.with_suffix(".tar.gz")
        with tarfile.open(archive, "w:gz", compresslevel=4) as tar:
            for path in sorted(folder.rglob("*")):
                info = tar.gettarinfo(str(path), arcname=str(path.relative_to(tmp)))
                info.uid = info.gid = 0
                info.uname = info.gname = ""
                if info.isfile():
                    with path.open("rb") as stream:
                        tar.addfile(info, stream)
                else:
                    tar.addfile(info)
        checksum = f"{digest(archive)}  {archive.name}\n"
        archive.replace(output/archive.name)
        (output/(archive.name+".sha256")).write_text(checksum)
        print(checksum, end="")


if __name__ == "__main__":
    main()
