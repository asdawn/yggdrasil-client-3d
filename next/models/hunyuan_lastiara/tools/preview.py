"""Run the Lastiara viewer with its own temporary project and profile."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
BASE = HERE.parent
PROJECT = """config_version=5
[application]
config/name="LastiaraPreview"
[rendering]
renderer/rendering_method="gl_compatibility"
anti_aliasing/quality/msaa_3d=2
shader_compiler/shader_cache/enabled=false
"""


def launch(args):
    model = args.model.resolve(strict=True)
    if args.shots and args.shots.resolve().is_relative_to(BASE.parents[2]):
        raise ValueError("Choose a capture directory outside the client repository")
    with tempfile.TemporaryDirectory(prefix="lastiara-preview-", dir=model.parent) as folder:
        project = Path(folder)
        script = HERE / "preview.gd"
        if args.equipment_check or args.field:
            sys.path.insert(0, str(BASE.parents[1] / "tools"))
        if args.field:
            from package_pc import stage_runtime
            stage_runtime(project)
            project = project / "client/3d"
            shutil.copyfile(script, project / "lastiara_preview.gd")
            script = HERE / "field_preview.gd"
        elif args.equipment_check:
            from pc3d_project import stage_project
            stage_project(project)
            script = HERE / "equipment_check.gd"
        else:
            (Path(folder) / "project.godot").write_text(PROJECT, encoding="utf-8")
        command = [args.godot, "--path", str(project), "--audio-driver", "Dummy"]
        checking = args.check or args.equipment_check
        if checking:
            command += ["--headless"]
        else:
            command += ["--windowed", "--resolution", "1280x720" if args.field else "1260x640"]
        if args.shots:
            command += ["--fixed-fps", "60", "--disable-vsync", "--position", "-2400,0"]
        if args.shots or checking:
            command += ["--quit-after", "360"]
        reference = args.against.resolve(strict=True) if args.against else BASE / "stages/rig"
        command += ["--script", str(script), "--", str(model), str(reference)]
        if args.shots:
            command.append(str(args.shots.resolve()))
        env = dict(os.environ, APPDATA=folder, XDG_DATA_HOME=folder, XDG_CONFIG_HOME=folder)
        if not args.shots and not checking:
            return subprocess.call(command, env=env)
        run = subprocess.run(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf8", errors="replace", timeout=360)
        print(run.stdout, end="")
        marker = "EQUIPMENT PASS" if args.equipment_check else "PREVIEW PASS"
        if run.returncode or "ERROR:" in run.stdout or marker not in run.stdout:
            return 1
        return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--against", type=Path, help="Show an earlier unified GLB on the left")
    parser.add_argument("--field", action="store_true", help="Try the equipment model in a staged PC field")
    parser.add_argument("--godot", default="godot", help="Godot 4.4 executable (console build on Windows)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Validate the merged character headlessly")
    mode.add_argument("--equipment-check", action="store_true", help="Exercise PC equipment in a staged client")
    mode.add_argument("--shots", type=Path, help="Capture matching source and retarget poses")
    options = parser.parse_args()
    if options.field and (options.check or options.equipment_check):
        parser.error("Use --field alone or combine it with --shots")
    raise SystemExit(launch(options))
