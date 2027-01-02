"""Exercise the actual staged model, equipment, sockets and contact poses."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from pc3d_project import CLIENT_3D, stage_models, stage_project


def verify(candidate=None):
    with tempfile.TemporaryDirectory(prefix="r99-") as temp:
        folder = Path(temp)
        project = folder / "src/client"
        stage_project(project)
        stage_models(folder)
        if candidate is not None:
            # Substitute only in the temporary game tree. Keep the shipped GLB intact.
            target = folder / "art/3d/lastiara_r99_field.glb"
            if not target.is_file() or not target.resolve().is_relative_to(folder.resolve()):
                raise RuntimeError("Missing staged R99 model")
            shutil.copyfile(candidate, target)
            print("R99 candidate:", candidate, flush=True)
        script = Path("tests/lastiara.gd")
        (project / script.parent).mkdir(exist_ok=True)
        shutil.copyfile(CLIENT_3D / script, project / script)
        godot = os.environ.get("GODOT_BIN") or "godot"
        result = subprocess.run(
            [godot, "--headless", "--path", project, "--script", "res://" + script.as_posix()],
            env=dict(os.environ, APPDATA=temp, XDG_DATA_HOME=temp),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90,
            text=True, encoding="utf8", errors="replace")
        print(result.stdout)
        result.check_returncode()
        if "ERROR:" in result.stdout or "R99 EQUIPMENT PASS" not in result.stdout:
            raise SystemExit("Lastiara check failed")
        review = CLIENT_3D / "tests/motion_review.gd"
        result = subprocess.run(
            [godot, "--headless", "--path", project, "--script", review],
            env=dict(os.environ, APPDATA=temp, XDG_DATA_HOME=temp),
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90,
            text=True, encoding="utf8", errors="replace")
        print(result.stdout)
        result.check_returncode()
        if "ERROR:" in result.stdout or "R99 1 walk=" not in result.stdout:
            raise SystemExit("Locomotion check failed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate", type=Path, help="Test a Blender GLB export in place of R99 in the temporary build")
    args = parser.parse_args()
    if args.candidate is not None and (args.candidate.suffix.lower() != ".glb" or not args.candidate.is_file()):
        parser.error("--candidate requires an existing .glb file")
    verify(args.candidate)
