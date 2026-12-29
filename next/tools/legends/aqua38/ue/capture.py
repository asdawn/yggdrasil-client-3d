"""Offscreen reference frame. Only spawn temporary actors. Never save the map."""
from pathlib import Path
import unreal as u

out = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))/"out"
world = u.get_editor_subsystem(u.UnrealEditorSubsystem).get_editor_world()
actors = u.get_editor_subsystem(u.EditorActorSubsystem)
print("CAP_WORLD",world)
if not world: raise RuntimeError("No editor world")
mesh = u.load_asset("/Game/AquaV2/AquaSilk")
def spawn(cls,xyz,pitch=0,yaw=0):
    return actors.spawn_actor_from_class(cls,u.Vector(*xyz),u.Rotator(roll=0,pitch=pitch,yaw=yaw),True)
body = spawn(u.SkeletalMeshActor,(0,0,0))
component = body.get_editor_property("skeletal_mesh_component")
component.set_skeletal_mesh_asset(mesh)
print("CAP_BOUNDS",body.get_actor_bounds(False))
for pitch,yaw,strength in [(-32,-58,5.2),(-22,115,3.5),(13,-140,1.72)]:
    sun = spawn(u.DirectionalLight,(0,0,400),pitch,yaw)
    light = sun.get_component_by_class(u.DirectionalLightComponent)
    light.set_mobility(u.ComponentMobility.MOVABLE)
    light.set_intensity(strength)
    light.set_cast_shadows(False)
if hasattr(u,"AutomationLibrary") and hasattr(u.AutomationLibrary,"finish_loading_before_screenshot"):
    u.AutomationLibrary.finish_loading_before_screenshot()
else:
    u.SystemLibrary.execute_console_command(world,"Editor.AsyncAssetCompilationFinishAll")
import math
for label,yaw,height,fov in [("Front",-90,89,22.5),("Back",90,89,22.5),("Portrait",-113,150.5,7.0),("Profile",-180,89,22.5)]:
    cam = spawn(u.SceneCapture2D, (-400*math.cos(math.radians(yaw)),-400*math.sin(math.radians(yaw)),height),0,yaw)
    cap = cam.get_component_by_class(u.SceneCaptureComponent2D)
    rt = u.RenderingLibrary.create_render_target2d(world,900,1200,getattr(u.TextureRenderTargetFormat,"RTF_RGBA8_SRGB", u.TextureRenderTargetFormat.RTF_RGBA8))
    cap.set_editor_property("texture_target",rt)
    cap.set_editor_property("capture_source",u.SceneCaptureSource.SCS_FINAL_COLOR_LDR)
    cap.set_editor_property("fov_angle",fov)
    cap.set_editor_property("capture_every_frame",False)
    for i in range(3): cap.capture_scene()
    u.RenderingLibrary.export_render_target(world,rt,str(out),"Aqua"+label+".png")
    print("CAP_RESULT",label,(out/("Aqua"+label+".png")).stat().st_size)
