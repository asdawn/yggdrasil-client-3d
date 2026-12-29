"""Render the actual exported skinned meshes in Blender, never a paint-over."""
from pathlib import Path
import sys, math, bpy
from mathutils import Vector

base=Path(__file__).resolve().parents[2]
v2='--v2' in sys.argv
out=base/'models'/('sword_pair_v2' if v2 else 'sword_pair')
scratch=base.parent/'.cache'
scratch.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=3 if 'draft' in sys.argv else 12
sc.cycles.max_bounces=3
sc.cycles.use_auto_tile=True
sc.cycles.tile_size=512
sc.render.threads_mode='FIXED'
sc.render.threads=6
sc.cycles.use_denoising=True
sc.render.image_settings.file_format='PNG'
sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=-.43
sc.render.fps=24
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
world.node_tree.nodes.get("Background").inputs[1].default_value=.61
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
node.inputs[0].default_value=(.205,.238,.285,1)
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

def wardrobe():
    sc.cycles.samples=3 if 'draft' in sys.argv else 8
    silk='--silk' in sys.argv
    if silk and '--gpu' in sys.argv:
        settings=bpy.context.preferences.addons['cycles'].preferences
        settings.compute_device_type='OPTIX'
        settings.refresh_devices()
        for d in settings.devices:d.use=d.type=='OPTIX'
        if any(d.use for d in settings.devices):
            sc.cycles.device='GPU'
            sc.cycles.use_auto_tile=False
    out=base/'models'/('sword_pair_v4' if silk else 'sword_pair_v3')
    draft='draft' in sys.argv
    guard='guard' in sys.argv
    pose='Guard' if guard else 'Travel'
    models=[]
    for i,key in enumerate(['Jade','Garnet','Iris']):
        path=out/('Lastiara_'+key+'_'+pose+'.glb')
        root,_=load(path,(i-1)*(1.406 if silk else 1.156))
        models.append(root)
    def view(angle,center,scale,w,h):
        for obj in models:
            obj.rotation_euler.z=math.radians(angle)
        pan={-25:.082,42:-.005,162:-.085}.get(angle,0.)
        if silk:pan={-25:.104,42:-.164,162:-.088}.get(angle,0.)
        camera((pan,-8,center+.43),(pan,0,center),scale,w,h)
    view(42 if guard else -25,.856,4.64 if silk else 3.79,2580 if silk else 2130,1080)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    if not draft:
        for screen in bpy.data.screens:
            for area_view in screen.areas:
                if area_view.type=='VIEW_3D':
                    space=area_view.spaces.active
                    space.overlay.show_overlays=False
                    space.region_3d.view_perspective='CAMERA'
                    space.shading.color_type='VERTEX'
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.wm.save_as_mainfile(filepath=str(out/(pose+'.blend')),compress=True)
    sc.render.resolution_percentage=68 if draft else 100
    render(scratch/'wardrobe.png' if draft else out/(pose+'.png'))
    if not guard:
        view(162,.856,4.52 if silk else 3.72,2230 if silk else 1850,966)
        render(scratch/'wardrobe-back.png' if draft else out/'Back.png')
        for i,obj in enumerate(models):
            obj.location.x=(i-1)*.65
        view(-12,1.303,2.05,1920,864)
        render(scratch/'wardrobe-detail.png' if draft else out/'Details.png')
        if silk:
            for i,obj in enumerate(models):obj.location.x=(i-1)*.91
            view(-26,.301,2.68,1920,610)
            render(scratch/'wardrobe-boots.png' if draft else out/'Footwear.png')

if '--wardrobe' in sys.argv:
    wardrobe()
    sys.exit(0)

draft='draft' in sys.argv
figures=[]
for f,x in zip(sorted(out.glob('0*.glb')),[-2.39,-.57,.43,2.21]):
    figures.append(load(f,x))
assert len(figures)==4
def pose(angles):
    for (root,objs),a in zip(figures,angles):
        root.rotation_euler.z=math.radians(a)
def line():
    for (root,objs),x in zip(figures,[-2.39,-.57,.43,2.21]):
        root.location.x=x
        root.location.z=0
    pose([-63,54,-61,52])
    camera((0,-8,1.39),(0,0,.907),6.08,3220,1080)
line()
def portrait():
    for (root,objs),x,h in zip(figures,[-.77,3,.48,4],[0,0,.079,0]):
        root.location.x=x
        root.location.z=h
    pose([-22,0,34,0])
    camera((-.15,-5,1.84),(-.15,0,1.566),1.268,1640,816)
    # Move the two travel figures into the portrait frame.
    figures[0][0].location.x=-.471
    figures[2][0].location.x=.103
    sc.render.resolution_percentage=74 if draft else 100
    render(scratch/'pair-v2-face.png' if draft else out/'Portraits.png')
    line()

if draft:
    if v2:portrait()
    sc.render.resolution_percentage=56
    render(scratch/'pair-draft.png')
else:
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    for screen in bpy.data.screens:
        for area_view in screen.areas:
            if area_view.type=='VIEW_3D':
                space=area_view.spaces.active
                space.overlay.show_overlays=False
                space.region_3d.view_perspective='CAMERA'
                space.shading.color_type='VERTEX'
                space.shading.light='STUDIO'
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Sword_Study.blend'),compress=True)
    sc.render.resolution_percentage=65
    render(out/'Preview.png')
    for i,(root,objs) in enumerate(figures):
        root.location.x=[-.97,.85,-.97,.85][i]
        root.location.z=0 if i>=2 else 2.04
    camera((0,-8,1.934),(0,0,1.934),4.071,1870,2080)
    render(out/'Study.png')
    line()
    if v2:portrait()
if 'angles' in sys.argv:
    pose([0,155,0,155])
    camera((0,-8,1.29),(0,0,.91),5.24,1800,710)
    sc.render.resolution_percentage=100
    sc.cycles.samples=5
    render(scratch/'pair-front.png')
    pose([-20,64,-23,60])
    for (root,objs),x in zip(figures,[-.74,-.18,.23,.72]):
        root.location.x=x
    camera((0,-6,1.685),(0,0,1.57),1.981,1570,494)
    render(scratch/'pair-heads.png')
