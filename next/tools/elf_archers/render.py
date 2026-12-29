"""Render the actual exported skinned meshes in Blender, never a paint-over."""
from pathlib import Path
import sys, math, bpy
from mathutils import Vector

base=Path(__file__).resolve().parents[2]
out=base/'models'/'elf_archers'
scratch=base.parent/'.cache'
scratch.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=5 if 'draft' in sys.argv else 12
sc.cycles.max_bounces=4
sc.cycles.use_denoising=True
sc.render.image_settings.file_format='PNG'
sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=-.42
sc.render.fps=24
# A mild bloom on the actual emissive geometry of the moon archer.
graph=bpy.data.node_groups.new('Moonlight','CompositorNodeTree')
graph.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
source=graph.nodes.new('CompositorNodeRLayers')
source.location=(-320,0)
bloom=graph.nodes.new('CompositorNodeGlare')
for key,value in [('Type','Fog Glow'),('Strength',1.26),('Size',.49),('Threshold',1.65),('Saturation',1.21)]:
    bloom.inputs[key].default_value=value
finish=graph.nodes.new('NodeGroupOutput')
finish.location=(320,0)
graph.links.new(source.outputs['Image'],bloom.inputs['Image'])
graph.links.new(bloom.outputs['Image'],finish.inputs['Image'])
sc.compositing_node_group=graph
sc.frame_start=0
sc.frame_end=96
sc.frame_set(0)
def point(obj,tgt):obj.rotation_euler=(Vector(tgt)-obj.location).to_track_quat('-Z','Y').to_euler()
def area(name,pos,color,power,size,target=(0,0,1.05)):
    shape=bpy.data.lights.new(name,'AREA')
    shape.energy=power
    shape.color=color
    shape.shape='DISK'
    shape.size=size
    obj=bpy.data.objects.new(name,shape)
    sc.collection.objects.link(obj)
    obj.location=pos
    point(obj,target)
def camera(pos,target,scale,w,h):
    cam.location=pos
    point(cam,target)
    cam.data.ortho_scale=scale
    sc.render.resolution_x=w
    sc.render.resolution_y=h
def render(name):
    sc.render.filepath=str(name)
    bpy.ops.render.render(write_still=True)
bpy.ops.object.camera_add()
cam=sc.camera=bpy.context.object
cam.data.type='ORTHO'
world=sc.world=bpy.data.worlds.new("Midnight")
world.use_nodes=True
world.node_tree.nodes.get("Background").inputs[0].default_value=(.35,.42,.59,1)
world.node_tree.nodes.get("Background").inputs[1].default_value=.46
area('Sun',(-3.4,-3.5,4.7),(1,.82,.65),475,3.0)
area('Skylight',(3.6,-2,2.79),(.63,.81,1),260,3.2)
area('Catchlight',(0,-4,1.52),(1,.92,.86),91,2.4)
area('Moon edge',(-.6,2.4,3.6),(.63,.92,1),515,2.5)
area('Amber edge',(3.6,1.53,2.31),(1,.54,.22),262,2.1)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.004))
floor=bpy.context.object
mat=bpy.data.materials.new('Slate')
mat.use_nodes=True
node=mat.node_tree.nodes.get('Principled BSDF')
node.inputs[0].default_value=(.022,.037,.062,1)
node.inputs['Roughness'].default_value=.81
floor.data.materials.append(mat)
def load(path,offset):
    current=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path),bone_heuristic='TEMPERANCE')
    objs=set(bpy.data.objects)-current
    root=bpy.data.objects.new(path.stem+' · Origin',None)
    sc.collection.objects.link(root)
    for obj in objs:
        if obj.parent is None:obj.parent=root
    root.location.x=offset
    return root,objs
if 'test' in sys.argv:
    for i,f in enumerate(sorted(scratch.glob('elftest*.glb'))):
        load(f,(i-1)*.44)
    camera((0,-5,1.97),(0,0,1.64),1.34,1720,560)
    render(scratch/'portrait.png')
else:
    figures=[]
    for f,x in zip(sorted(out.glob('0*.glb')),[-1.27,.25,1.43]):
        figures.append(load(f,x))
    draft='draft' in sys.argv
    def lineup():
        camera((-.019,-7,1.78),(-.019,0,1.037),4.58,1780 if draft else 3056,932 if draft else 1600)
    lineup()
    if not draft:
        bpy.context.preferences.filepaths.save_version=0
        for screen in bpy.data.screens:
            for area_view in screen.areas:
                if area_view.type=='VIEW_3D':
                    space=area_view.spaces.active
                    space.overlay.show_overlays=False
                    space.region_3d.view_perspective='CAMERA'
                    space.shading.color_type='VERTEX'
                    space.shading.light='STUDIO'
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.wm.save_as_mainfile(filepath=str(out/'Forest_Oath.blend'),compress=True)
        if 'scene-only' in sys.argv:
            sys.exit(0)
        sc.render.resolution_percentage=50
        sc.cycles.samples=6
        render(out/'Preview.png')
        sc.render.resolution_percentage=100
        sc.cycles.samples=12
    if 'angles' in sys.argv:
        for root,items in figures:root.rotation_euler.z=.72
        render(scratch/'angles.png')
        for root,items in figures:root.rotation_euler.z=math.pi+.34
        render(scratch/'rear.png')
    else:
        render(scratch/'draft.png' if draft else out/'Lineup.png')
    if not draft:
        for i,(root,objs) in enumerate(figures):
            for j,(r,items) in enumerate(figures):
                for obj in items:obj.hide_render=i!=j
            x=root.location.x+.043
            camera((x+1.65,-6.8,2.1),(x,0,.968),2.21,1280,1728)
            if i==0:camera((x+.14,-7.6,1.84),(x-.043,0,1.042),2.38,1664,1952)
            render(out/(root.name[:2]+'_Front.png'))
        for root,items in figures:
            for obj in items:obj.hide_render=False
            root.rotation_euler.z=math.pi+.18
            root.location.x+=.095
        lineup()
        render(out/'Back.png')
        sc.render.resolution_percentage=50
        sc.cycles.samples=5
        render(scratch/'back-check.png')
