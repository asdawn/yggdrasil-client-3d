"""Import a project GLB via Unreal Interchange. Use a fresh UE project."""
from pathlib import Path
import json
import unreal as u

project = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
dest = "/Game/AquaV2"
src = project / "inbound" / "AquaSilk.glb"
if not src.is_file():
    raise FileNotFoundError(src)
if u.EditorAssetLibrary.list_assets(dest, recursive=True):
    raise RuntimeError("Choose a new, empty import destination")
task = u.AssetImportTask()
for key, value in dict(filename=str(src), destination_path=dest, automated=True,
                       replace_existing=False, save=True).items():
    task.set_editor_property(key, value)
u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
paths = u.EditorAssetLibrary.list_assets(dest, recursive=True)
objects = [u.load_asset(path) for path in paths]
report = {"input":src.name,"version":u.SystemLibrary.get_engine_version(),"assets":{}}
for obj in objects:
    if not obj: continue
    name = obj.get_path_name()
    meta = {"class":obj.get_class().get_name()}
    if isinstance(obj, u.SkeletalMesh):
        meta["lods"] = u.get_editor_subsystem(u.SkeletalMeshEditorSubsystem).get_lod_count(obj)
        meta["materials"] = [m.material_interface.get_path_name() for m in obj.materials]
        meta["skeleton"] = obj.get_editor_property("skeleton").get_path_name()
    elif isinstance(obj, u.Texture2D):
        meta["dimensions"] = [obj.blueprint_get_size_x(), obj.blueprint_get_size_y()]
        meta["srgb"] = obj.get_editor_property("srgb")
        meta["compression"] = str(obj.get_editor_property("compression_settings"))
    report["assets"][name] = meta
    print("IMPORT_RESULT",name,meta)
(project/"out"/"ingest.json").write_text(json.dumps(report,indent=2)+"\n")
if not any(isinstance(obj,u.SkeletalMesh) for obj in objects):
    raise RuntimeError("No skinned mesh")
