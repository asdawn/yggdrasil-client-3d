"""Exercise the actual staged model, equipment, sockets and contact poses."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from pc3d_project import CLIENT_3D, stage_models, stage_project


def verify():
    with tempfile.TemporaryDirectory(prefix="r99-") as temp:
        folder = Path(temp)
        project = folder / "src/client"
        stage_project(project)
        stage_models(folder)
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
    verify()
