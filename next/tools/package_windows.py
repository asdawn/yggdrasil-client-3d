"""Build, extract and verify a Windows x64 PC Beta candidate."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import hashlib
import os
import shutil
import subprocess
import tempfile
import zipfile

from pc3d_project import stage_project, stage_models, verify_asset, CORE

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT.parent / "builds"
GODOT = Path(os.environ.get("GODOT_WINDOWS_BIN", OUT / "toolchain/godot/Godot_v4.4.1-stable_win64.exe"))
NAME = "Reliquia-PC-3D-Beta-Windows-x64"
CMD = "./cmd/pc-launcher"


def go(*args):
    return subprocess.check_output(["go", *args], cwd=CORE/"src/server", encoding="utf8").strip()


def digest(path):
    with path.open("rb") as f:
        h = hashlib.sha256()
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
        return h.hexdigest()


def stage(folder, engine=GODOT, preview=False):
    folder.mkdir()
    (folder/"bin").mkdir()
    shutil.copyfile(GODOT, folder/"bin/Godot.exe")
    shutil.copyfile(ROOT/".next-root", folder/".next-root")
    shutil.copyfile(ROOT/"doc/Windows_Beta.md", folder/"开始游戏.txt")
    flags = "-s -w -H=windowsgui"
    if preview:
        flags += " -X main.saveProfile=PC-Beta-3D-Preview"
        (folder/"Online.cmd").write_text('@echo off\nstart "" "%~dp0Play.exe"\n', encoding="ascii", newline="\r\n")
        shutil.copyfile(ROOT/"doc/Windows_Preview.txt", folder/"开始游戏.txt")
    else:
        (folder/"Online.cmd").write_text(
            '@echo off\nstart "" "%~dp0bin\\Godot.exe" --path "%~dp0src\\client" -- --server=116.148.192.117:54321\n',
            encoding="ascii", newline="\r\n")
    stage_project(folder/"src/client")
    stage_models(folder)
    for name in ("art", "settings/dataspec_next", "doc/art/boards"):
        base = CORE if name.startswith("settings/") else ROOT
        for p in (base/name).rglob("*"):
            if not p.is_file() or ".godot" in p.parts or p.suffix not in {
                    ".godot", ".gd", ".gdshader", ".tscn", ".txt", ".cfg", ".png", ".wav", ".ogg",
                    ".toml", ".terrain"}:
                continue
            if name == "doc/art/boards" and p.name not in {"triad.png", "myth.png"}:
                continue
            verify_asset(p, base)
            dest = folder / p.relative_to(base)
            dest.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(p, dest)
    go("build", "-trimpath", "-buildvcs=false", "-mod=readonly",
       "-ldflags="+flags, "-o", folder/"Play.exe", CMD)
    with (folder/"NOTICES.txt").open("w", encoding="utf8") as notices:
        print(go("version"), (Path(go("env", "GOROOT"))/"LICENSE").read_text("utf8"), file=notices)
        fmt = "{{if .Module}}{{if not .Module.Main}}{{.Module.Path}} {{.Module.Version}} {{.Module.Dir}}{{end}}{{end}}"
        for row in sorted(set(go("list", "-deps", "-mod=readonly", "-f", fmt, CMD).splitlines())):
            if not row:
                continue
            mod, version, directory = row.split(" ", 2)
            files = [p for p in sorted(Path(directory).iterdir())
                     if p.is_file() and p.name.upper().startswith(("COPYING", "LICENSE", "NOTICE"))]
            if not files:
                raise ValueError(f"No license file for {mod}")
            for path in files:
                print(mod, version, path.name, path.read_text("utf8", errors="replace"), sep="\n", file=notices)
    license_path = folder/"GODOT-LICENSE.txt"
    subprocess.run([engine, "--headless", "--path", folder/"src/client", "--quit-after", "10",
                    "--script", ROOT/"tools/godot_notices.gd", "--", license_path],
                   env=dict(os.environ, APPDATA=str(folder.parent)), check=True, timeout=30)
    if license_path.stat().st_size < 10000:
        raise RuntimeError("Godot license extraction failed")
    with (folder/"SHA256SUMS").open("w", encoding="utf8") as f:
        for path in sorted(folder.rglob("*")):
            if path.is_file() and path.name != "SHA256SUMS":
                print(digest(path), path.relative_to(folder).as_posix(), sep="  ", file=f)


def verify_world_map(folder, engine=None):
    # Check the extracted build too. A correctly named city screenshot is
    # still the wrong splash. Update this fingerprint after visual approval.
    project = folder / "src/client"
    cfg = (project / "project.godot").read_text(encoding="utf8")
    if ('boot_splash/image="res://reliquia.png"' not in cfg or
            'run/main_scene="res://online.tscn"' not in cfg):
        raise ValueError("Windows must boot into online.tscn using the world atlas")
    if digest(project / "reliquia.png") != "b2c6e671a28f2816862268f216f2000d604b4ced96da2da325166df00843cc39":
        raise ValueError("World atlas splash changed. Check next/doc/客户端发版核查.md")
    for path in (project / "world_arrival.gd", project / "world_map.gd", folder / "art/ui/world-parchment.png"):
        if not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Missing world map asset: {path}")
    # Simulate a slow or broken handover on the packaged project. Keep all
    # preferences isolated from the installed client, just like Play.exe -check.
    with tempfile.TemporaryDirectory(prefix="atlas-check-") as data:
        env = dict(os.environ, APPDATA=data, LOCALAPPDATA=data, XDG_DATA_HOME=data, XDG_CONFIG_HOME=data)
        result = subprocess.run([engine or folder/"bin/Godot.exe", "--headless", "--path", project,
                                 "--quit-after", "120", "--script", ROOT/"tools/verify_world_entry.gd"],
                                env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
    if result.returncode or b"ERROR:" in result.stdout or b"ATLAS RECOVERY PASS" not in result.stdout:
        raise RuntimeError(result.stdout.decode("utf8", errors="replace"))
    print("ATLAS PACKAGE PASS / ATLAS RECOVERY PASS", flush=True)


def verify(folder, checks, workers=1):
    verify_world_map(folder)
    # Each check uses its own data directory, client profile and loopback port.
    def run_check(check):
        print("Checking", check, flush=True)
        result = subprocess.run([folder/"Play.exe", "-check", check], stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=390)
        print(result.stdout.decode("utf8", errors="replace"), flush=True)
        result.check_returncode()
        if check.startswith(("legend-", "world-")) and b"ATLAS ENTRY PASS" not in result.stdout:
            raise RuntimeError(f"{check} did not verify the login map and 3D handover")
        print("PASS", check, flush=True)

    with ThreadPoolExecutor(max_workers=workers) as pool:
        list(pool.map(run_check, checks))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cross", action="store_true",
                        help="Cross-compile with host Godot 4.4.1. Windows Play.exe checks require Windows.")
    parser.add_argument("--preview", action="store_true", help="Use isolated saves and local launcher for both entry points.")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--workers", type=int, choices=range(1, 5), default=1)
    parser.add_argument("--checks", nargs="+", default=[
        "world-1", "world-2", "world-3", "world-4", "world-5", "world-11", "world-90", "world-duo", "world-runes",
        "entrance", "mouse", "party", "duo", "vault", "legend-90", "legend-91", "legend-92", "legend-93"])
    args = parser.parse_args()
    engine = GODOT
    if args.cross:
        os.environ.update(GOOS="windows", GOARCH="amd64", CGO_ENABLED="0")
        engine = os.environ.get("GODOT_BIN") or "godot"
        if not subprocess.check_output([engine, "--version"], text=True).startswith("4.4.1.stable."):
            parser.error("--cross requires host Godot 4.4.1 stable")
    if go("env", "GOOS") != "windows" or go("env", "GOARCH") != "amd64":
        raise SystemExit("Build on Windows x64 or pass --cross")
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="candidate-", dir=out) as tmp:
        folder = Path(tmp)/NAME
        stage(folder, engine, args.preview)
        archive = Path(tmp)/(NAME+".zip")
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as z:
            for p in sorted(folder.rglob("*")):
                if p.is_file():
                    z.write(p, p.relative_to(tmp))
        extracted = Path(tmp)/"解压 验证"
        with zipfile.ZipFile(archive) as z:
            z.extractall(extracted)
        if args.cross:
            root = extracted/NAME
            verify_world_map(root, engine)
            for row in (root/"SHA256SUMS").read_text("utf8").splitlines():
                checksum, name = row.split("  ", 1)
                if digest(root/name) != checksum:
                    raise ValueError(f"Checksum mismatch: {name}")
            result = subprocess.run([engine, "--headless", "--path", root/"src/client", "--quit-after", "10"],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90, check=True)
            if b"ERROR:" in result.stdout:
                raise RuntimeError(result.stdout.decode("utf8", errors="replace"))
            print("Host Godot startup passed. Windows Play.exe checks not run.", flush=True)
        else:
            verify(extracted/NAME, args.checks, args.workers)
        checksum = digest(archive)
        result = out / archive.name
        os.replace(archive, result)
        result.with_suffix(".zip.sha256").write_text(checksum+"  "+result.name+"\n", encoding="ascii")
        print(result, checksum, flush=True)


if __name__ == "__main__":
    main()
