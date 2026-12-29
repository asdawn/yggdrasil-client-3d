"""Exercise the packaged scene switching path without starting a world or loading saves."""
import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from pc3d_project import stage_project, ROOT

parser = argparse.ArgumentParser()
parser.add_argument("--shots", type=Path, help="Render the scenery to WebP files")
parser.add_argument("--benchmark", action="store_true", help="Measure 120 frames at each view without VSync")
parser.add_argument("--resolution", choices=("1280x720", "1920x1080", "2560x1440"), default="1280x720")
parser.add_argument("views",nargs="*")
args = parser.parse_args()
if args.benchmark and not args.shots:
    parser.error("--benchmark requires --shots")
engine = os.getenv("GODOT_BIN") or shutil.which("godot") or ROOT.parent/"builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
with tempfile.TemporaryDirectory(prefix=".land-",dir=ROOT/"src") as project, tempfile.TemporaryDirectory() as profile:
    project=Path(project)
    stage_project(project)
    shutil.copyfile(Path(__file__).with_name("landscape_check.gd.inc"),project/"landscape_check.gd")
    command=[engine,"--path",project,"--audio-driver","Dummy","--quit-after","4000"]
    if args.shots:
        args.shots.mkdir(parents=True,exist_ok=True)
        command.extend(["--windowed","--position","-2400,0","--resolution",args.resolution])
    else:
        command.append("--headless")
    if args.benchmark:
        command.append("--disable-vsync")
    command.extend(["--script","res://landscape_check.gd","--",str((args.shots or project).resolve()),str(int(args.benchmark)),*args.views])
    process = subprocess.run(command,env=dict(os.environ,APPDATA=profile,XDG_DATA_HOME=profile),timeout=180,
                             stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding="utf-8",errors="replace")
    print(process.stdout)
    raise SystemExit(process.returncode or int("ERROR:" in process.stdout or "LANDSCAPE PASS" not in process.stdout))
