"""Stage both Godot front ends together without changing either source tree."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import threading
import sys
import zipfile
from pc_save import snapshot_save

root = Path(__file__).resolve().parents[1]
installed = root/"client/3d"
parser = argparse.ArgumentParser()
parser.add_argument("--verify", action="store_true", help="Register and play in a disposable world")
parser.add_argument("--runes", action="store_true", help="Verify rune loot, engraving and backup in a disposable world")
parser.add_argument("--satchel", action="store_true", help="Create an 8x5 character, verify moves and restore an isolated save")
parser.add_argument("--rescue", action="store_true", help="Verify the starter town rescue in a disposable world")
parser.add_argument("--treasure", action="store_true", help="Verify the starter town treasure hunt in a disposable world")
parser.add_argument("--duo", action="store_true", help="Include a second client, party and equipment sync in --verify")
parser.add_argument("--job", type=int, choices=[1, 2, 3, 4, 5, 11, 90], default=1, help="Role used in a disposable verification world")
parser.add_argument("--terrain", type=Path, help="Use a custom 3D terrain with a source build")
parser.add_argument("--save", action="store_true", help="Use the separate PC 3D save")
parser.add_argument("--server", help="Join an existing 3D server instead of starting one")
parser.add_argument("--shots", type=Path, help="Render verification screenshots here")
args = parser.parse_args()
if args.satchel and (not args.verify or args.duo or args.runes or args.rescue or args.treasure):
    parser.error("--satchel requires single-client --verify without other scenarios")
if args.duo and (not args.verify or args.job != 1):
    parser.error("--duo requires --verify with the default warrior")
if (args.rescue or args.treasure) and (not args.verify or args.duo or args.runes):
    parser.error("--rescue and --treasure require single-client --verify without --runes")
if args.runes and (not args.verify or args.duo):
    parser.error("--runes requires single-client --verify")
if args.job != 1 and not args.verify:
    parser.error("--job requires --verify")
if args.verify and (args.server or args.save):
    parser.error("Verification uses an isolated temporary server")
if args.shots and not args.verify:
    parser.error("--shots requires --verify")
if args.save and args.server:
    parser.error("The host controls persistence")
bundled = root.parent / "builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
godot = os.getenv("GODOT_BIN") or shutil.which("godot") or (str(bundled) if bundled.exists() else "godot")
go = os.getenv("GO_BIN") or shutil.which("go") or str(Path.home()/".local/opt/go/bin/go")

def play(project, addr, restore=False):
    cmd = [godot, "--path", project]
    if args.verify and (not args.shots or restore):
        cmd += ["--headless"]
    elif args.verify and args.shots and os.name == "nt":
        cmd += ["--windowed", "--position", "-2200,0", "--audio-driver", "Dummy"]
    cmd += ["--", "--server="+addr]
    if args.verify:
        cmd += ["--verify-online", "--job="+str(args.job)]
        if project == installed:
            cmd.append("--package-check")
    if args.duo:
        cmd += ["--duo"]
    if args.runes:
        cmd += ["--runes"]
    if args.satchel:
        cmd.append("--satchel")
    if args.rescue:
        cmd.append("--rescue")
    if args.treasure:
        cmd.append("--treasure")
    if restore:
        cmd.append("--check-restored")
    elif args.shots:
        args.shots.mkdir(exist_ok=True, parents=True)
        cmd += ["--shots="+str(args.shots.resolve())]
    if not args.verify:
        return subprocess.run(cmd).returncode
    result = subprocess.run(cmd, timeout=300 if args.shots or args.runes else 205, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding="utf-8", errors="replace")
    print(result.stdout, flush=True)
    marker = "3D RESTORE PASS" if restore else ("3D DUO PASS" if args.duo else "3D ONLINE PASS")
    return result.returncode or int("ERROR:" in result.stdout or marker not in result.stdout)

def run(project, scratch):
    if args.server:
        return play(project,args.server)
    executable = "next-server.exe" if os.name=="nt" else "next-server"
    if project == installed:
        binary = root/"bin"/executable
        if not binary.is_file():
            raise SystemExit("Missing next-server. Extract the entire PC beta archive.")
    else:
        binary = scratch/executable
        subprocess.run([go,"build","-mod=readonly","-o",binary,"./cmd/next-server"],cwd=CORE/"src/server",check=True)
    base = Path(os.getenv("XDG_DATA_HOME") or Path.home()/".local/share")/"yggdrasil/pc-3d" if args.save else scratch
    world = base/"world"
    if args.save and world.exists():
        snapshot_save(base)
    result = host(project, binary, world)
    if result or not args.verify or args.duo or args.rescue or args.treasure:
        return result
    snapshot_save(base)
    restored = scratch/"restored"
    with zipfile.ZipFile(base/"before-start.zip") as backup:
        backup.extractall(restored)
    return host(project,binary,restored/"world",restore=True)

def host(project, binary, world, restore=False):
    command = [binary,"-savedb",world,"-listen","127.0.0.1:0","-terrain3d",project/"maps/royalia.json"]
    if not world.exists():
        if restore:
            raise RuntimeError("No restored world")
        command.append("-init")
    with subprocess.Popen(command,cwd=root if project == installed else CORE,stderr=subprocess.PIPE,text=True,encoding="utf-8") as server:
        try:
            line = server.stderr.readline()
            match = re.search(r"127\.0\.0\.1:\d+",line)
            if not match:
                raise RuntimeError(line)
            print(line,flush=True)
            log=threading.Thread(target=shutil.copyfileobj,args=(server.stderr,sys.stderr),daemon=True)
            log.start()
            return play(project,match.group(),restore)
        finally:
            server.terminate()
            server.wait()

with tempfile.TemporaryDirectory() as tmp:
    if (installed/"shell.gd").is_file() and (installed/"online.tscn").is_file():
        if args.terrain:
            parser.error("--terrain requires a source build")
        if args.verify:
            os.environ["XDG_DATA_HOME"] = tmp
            os.environ["APPDATA"] = tmp
        sys.exit(run(installed, Path(tmp)))
    from pc3d_project import stage_project, CORE
    with tempfile.TemporaryDirectory(prefix=".play3d-",dir=root/"src") as project:
        stage_project(Path(project), args.terrain)
        sys.exit(run(Path(project), Path(tmp)))
