"""From a fresh UE process, load the saved native asset and export LOD0 for parity tests."""
from pathlib import Path
import unreal as u

out = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))/"out"/"AquaRaw.glb"
mesh = u.load_asset("/Game/AquaV2/AquaSilk")
if not isinstance(mesh,u.SkeletalMesh):
    raise RuntimeError("Saved asset did not load as a skeletal mesh")
mat = mesh.materials[0].material_interface
print("READBACK",mesh.get_path_name(),mat.get_path_name(),mesh.get_editor_property("skeleton").get_path_name())
for t in mat.get_editor_property("texture_parameter_values"):
    print("MATERIAL_INPUT",t.parameter_info.name,t.parameter_value.get_path_name())
opt = u.GLTFExportOptions()
opt.export_vertex_skin_weights = True
opt.export_vertex_colors = True
opt.export_animation_sequences = False
opt.export_uniform_scale = .01
opt.use_mesh_quantization = False
opt.export_proxy_materials = False
opt.adjust_normalmaps = True
opt.export_texture_transforms = False
opt.bake_material_inputs = u.GLTFMaterialBakeMode.SIMPLE
opt.texture_image_format = u.GLTFTextureImageFormat.PNG
opt.default_material_bake_size = u.GLTFMaterialBakeSize(x=2048,y=2048)
opt.default_level_of_detail = 0
result = u.GLTFExporter.export_to_gltf(mesh,str(out),opt,set())
if not result or not out.is_file():
    raise RuntimeError("Missing GLB on readback")
print("READBACK_GLB",out.name,out.stat().st_size,result)
