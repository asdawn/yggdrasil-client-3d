"""Build the same Godot project for source play and the Windows beta."""
from pathlib import Path
import json
import shutil
from sync_data import CORE, sync
from asset_scan import searchable

ROOT = Path(__file__).resolve().parents[1]
CLIENT_3D = ROOT / "client/3d"
PROJECT_FILES = {".godot", ".gd", ".gdshader", ".gdshaderinc", ".tscn", ".txt", ".cfg", ".json", ".toml"}


def stage_project(project, terrain=None):
    sync(check=True)
    for src in (ROOT/"src/client", CLIENT_3D):
        for path in src.rglob("*"):
            rel = path.relative_to(src)
            if path.is_file() and ".godot" not in rel.parts:
                verify_asset(path)
            material = (src == CLIENT_3D and rel.parent == Path("assets/surfaces")
                        and path.suffix in {".jpg", ".png"})
            if (not path.is_file() or ".godot" in rel.parts or (path.suffix not in PROJECT_FILES and not material)
                    or path.name == "snapshot_check.txt"
                    or ("tests" in rel.parts and path.name != "entrance.gd")):
                continue
            if path.is_symlink() or not path.resolve().is_relative_to(src):
                raise ValueError(path)
            dest = project/rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, dest)
    shutil.copyfile(CORE/"doc/careers/atlas.json", project/"maps/careers.json")
    shutil.copyfile(CORE/"src/server/internal/gate/encounters.json", project/"maps/encounters.json")
    shutil.copyfile(CLIENT_3D/"reliquia.png", project/"reliquia.png")
    config = project/"project.godot"
    content = config.read_text(encoding="utf8")
    if 'run/main_scene="res://plaza.tscn"' not in content or not (project/"online.tscn").is_file():
        raise ValueError("Missing the 3D project or online scene")
    content = content.replace('run/main_scene="res://plaza.tscn"', 'run/main_scene="res://online.tscn"')
    config.write_text(content, encoding="utf8")
    if terrain is not None and terrain != CLIENT_3D/"maps/royalia.json":
        shutil.copyfile(terrain, project/"maps/royalia.json")


def verify_asset(path, base=ROOT):
    if path.is_symlink() or not path.resolve().is_relative_to(base):
        raise ValueError(path)
    if path.suffix.lower() in {".bmd", ".ozj", ".ozt", ".ozb"}:
        raise ValueError(f"Retired model or texture: {path}")
    if path.suffix in PROJECT_FILES or path.suffix in {".glb", ".gltf", ".tres", ".toml", ".terrain"}:
        data = searchable(path.name, path.read_bytes()).lower().replace(b"\\", b"/")
        if any(token in data for token in (b"local_assets/", b".bmd", b".ozt", b".ozj", b".ozb", b"static_bmd.gd")):
            raise ValueError(f"Retired asset dependency: {path}")


def stage_models(folder, project=None):
    # Keep the full relief coins and catalogue renders out of the playable build.
    files = list((ROOT/"models/field").glob("*.glb"))
    files.extend(ROOT/"models/coins"/f"{metal}-aqua-lite.glb" for metal in ("gold", "silver", "copper"))
    for name in ("archer_fantasy", "archer_comic", "archer_gothic", "lastiara", "lastiara_festival", "lastiara_r99"):
        files.append(ROOT/"art/3d"/(name+"_field.glb"))
    for path in files:
        verify_asset(path)
        dest = folder/path.relative_to(ROOT)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, dest)
    assets = (project or folder/"src/client")/"assets"
    cast = json.loads((assets/"actors.json").read_text(encoding="utf8"))
    monsters = json.loads((assets/"bestiary.json").read_text(encoding="utf8"))
    for key in set(cast) | set(monsters.values()):
        path = cast.get(key, "res://../../models/field/"+key+".glb")
        if not path.startswith("res://../../") or not (folder/path.removeprefix("res://../../")).is_file():
            raise ValueError(f"Missing model for {key}: {path}")
