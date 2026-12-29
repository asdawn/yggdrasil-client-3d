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
args = parser.parse_args()
bundled = ROOT.parent/"builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
godot = os.getenv("GODOT_BIN") or shutil.which("godot") or bundled
with tempfile.TemporaryDirectory(prefix=".hud-", dir=ROOT/"src") as tmp:
    project = Path(tmp)
    stage_project(project)
    script = "verify_armour.gd" if args.armour else "verify_hud.gd"
    marker = "ARMOUR PASS" if args.armour else "HUD PASS"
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
    run = subprocess.run(cmd, timeout=45, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         encoding="utf8", errors="replace")
    print(run.stdout)
    if run.returncode or "ERROR:" in run.stdout or marker not in run.stdout:
        raise SystemExit(1)
