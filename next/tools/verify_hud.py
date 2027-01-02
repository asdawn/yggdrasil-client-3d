"""Check the live HUD or equipped starter bodies without a player account."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from pc3d_project import ROOT, stage_project

parser = argparse.ArgumentParser()
parser.add_argument("--image", type=Path)
parser.add_argument("--armour", action="store_true", help="Test the six equipped models in place of the HUD")
parser.add_argument("--atelier", action="store_true", help="Test Blender bodies, sets and creatures. --image takes an output directory.")
parser.add_argument("--poses", type=Path, help="Export editable action samples for Blender to DIR")
parser.add_argument("--baseline", type=Path, help="Path to an older 3D checkout for side-by-side comparisons")
parser.add_argument("--frames", action="store_true", help="Also render 30 fps motion frames for an atelier review")
args = parser.parse_args()
if (args.frames or args.baseline) and not (args.atelier and args.image):
    parser.error("Use --atelier --image DIR with --frames or --baseline")
if args.poses and not args.atelier:
    parser.error("Use --atelier with --poses")
if args.armour and args.atelier:
    parser.error("Choose one review scene")
bundled = ROOT.parent/"builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
godot = os.getenv("GODOT_BIN") or shutil.which("godot") or bundled
with tempfile.TemporaryDirectory(prefix=".hud-", dir=ROOT/"src") as tmp:
    project = Path(tmp)
    stage_project(project)
    script = "verify_armour.gd" if args.armour else "verify_hud.gd"
    marker = "ARMOUR PASS" if args.armour else "HUD PASS"
    if args.atelier:
        script, marker = "verify_atelier.gd", "ATELIER PASS"
        if args.image:
            args.image.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT/"tools"/script, project/script)
    cmd = [godot, "--path", project, "--audio-driver", "Dummy"]
    if args.image:
        args.image.parent.mkdir(parents=True, exist_ok=True)
        cmd.extend(["--windowed", "--position", "-2400,0"])
    else:
        cmd.append("--headless")
    cmd.extend(["--script", "res://"+script])
    if args.image:
        cmd.extend(["--", args.image.resolve()])
    if args.poses:
        args.poses.mkdir(exist_ok=True, parents=True)
        if not args.image:
            cmd.append("--")
        cmd.extend(["--poses", args.poses.resolve()])
    if args.baseline:
        cmd.extend(["--baseline", args.baseline.resolve()])
    if args.frames:
        cmd.append("--frames")
    run = subprocess.run(cmd, timeout=260 if args.frames else 95, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         encoding="utf8", errors="replace")
    print(run.stdout)
    if run.returncode or "ERROR:" in run.stdout or marker not in run.stdout:
        raise SystemExit(1)
