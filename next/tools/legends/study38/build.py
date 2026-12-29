"""Run using Blender 5, --python build.py -- path/to/38.glb output_directory."""
from pathlib import Path
import sys
import json
import struct
import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
from atlas import atlas
from bind import rig, weights
from surface import read_source, collect


def z_up(xyz):
    return np.asarray(xyz)[...,[0,2,1]] * [1,-1,1]


def make_armature(joints):
    arm = bpy.data.armatures.new('StudyRig')
    obj = bpy.data.objects.new('Rig38',arm)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    for name,(parent,start,tip) in joints.items():
        bone = arm.edit_bones.new(name)
        bone.head, bone.tail = z_up(start), z_up(tip)
        if parent:
            bone.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    return obj


def build_object(lod, parts, joints, arm):
    data,faces,groups = collect(parts, lod==0)
    mesh = bpy.data.meshes.new(f'Study38_LOD{lod}')
    mesh.from_pydata(z_up(data[:,:3]).tolist(),[],faces.tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth', np.ones(len(faces),dtype=bool))
    mesh.normals_split_custom_set_from_vertices(z_up(data[:,3:6]).tolist())
    uv = mesh.uv_layers.new(name='Fabric')
    texels = data[:,6:8].copy()
    texels[:,1]=1-texels[:,1]
    uv.uv.foreach_set('vector',texels[faces.ravel()].astype('f').ravel())
    attr = mesh.color_attributes.new(name='Tint', type='FLOAT_COLOR', domain='POINT')
    attr.data.foreach_set('color',np.column_stack((data[:,8:11],np.ones(len(data)))).astype('f').ravel())
    mesh.color_attributes.active_color = attr
    obj = bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    vgroups = {name:obj.vertex_groups.new(name=name) for name in joints}
    for name,index in groups:
        influences = weights(name,data[index,:3],joints)
        assert np.allclose(sum(influences.values()),1)
        for key,factors in influences.items():
            assert min(factors)>=-1e-6
            for i in np.flatnonzero(factors>1.e-6):
                vgroups[key].add([index.start+int(i)],float(factors[i]),'REPLACE')
    if lod==2:
        # Preserve the tiny eye patches and mouth. The cloth and long locks
        # tolerate more simplification at the default game camera distance.
        mask = obj.vertex_groups.new(name='Reduce')
        for name, span in groups:
            if name not in ('Eyes', 'Lips'):
                mask.add(list(range(span.start,span.stop)),1.,'REPLACE')
        dec = obj.modifiers.new('Field reduction','DECIMATE')
        dec.vertex_group = mask.name
        dec.vertex_group_factor = 20.
        dec.ratio = .50
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=dec.name)
        obj.vertex_groups.remove(obj.vertex_groups['Reduce'])
        # Collapse can average weights across an elbow. Renormalize the result.
        bpy.ops.object.vertex_group_limit_total(limit=4,group_select_mode='ALL')
        bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    obj.parent = arm
    mod = obj.modifiers.new('StudyRig','ARMATURE')
    mod.object = arm
    return obj


def image(name,pixels,srgb,folder):
    size = pixels.shape[0]
    im = bpy.data.images.new(name,width=size,height=size,alpha=False)
    im.colorspace_settings.name = 'sRGB' if srgb else 'Non-Color'
    floats = pixels[::-1].astype(np.float32)/255.
    rgba = np.ones((size,size,4),dtype='f')
    rgba[:,:,:3] = floats
    im.pixels.foreach_set(rgba.ravel())
    im.update()
    im.filepath_raw = str(folder/(name+'.png'))
    im.file_format = 'PNG'
    im.save()
    im.pack()
    im.filepath_raw = '//maps/' + name + '.png'
    return im


def make_material(lod, folder):
    mat = bpy.data.materials.new('Tide_'+str(lod))
    if not mat.node_tree:
        mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bsdf = nodes.get('Principled BSDF')
    def node(kind, x, y):
        obj = nodes.new('ShaderNode'+kind)
        obj.location = (x,y)
        return obj
    textures = []
    for i,(name,pixels) in enumerate(zip(('BaseColor','ORM','Normal'),atlas(2048>>lod))):
        tex = node('TexImage',-1180,340-420*i)
        tex.image = image(name+'_L'+str(lod),pixels,i==0,folder)
        textures.append(tex.outputs['Color'])
    tint = node('VertexColor',-825,490)
    tint.layer_name = 'Tint'
    mix = node('MixRGB',-510,350)
    mix.blend_type = 'MULTIPLY'
    mix.inputs[0].default_value = 1.
    link(textures[0],mix.inputs[1])
    link(tint.outputs[0],mix.inputs[2])
    link(mix.outputs[0],bsdf.inputs['Base Color'])
    split = node('SeparateColor',-480,25)
    link(textures[1],split.inputs[0])
    link(split.outputs[1],bsdf.inputs['Roughness'])
    link(split.outputs[2],bsdf.inputs['Metallic'])
    normal = node('NormalMap',-430,-360)
    link(textures[2],normal.inputs['Color'])
    link(normal.outputs[0],bsdf.inputs['Normal'])
    return mat


def preserve_credit(target, extras):
    src = target.read_bytes()
    n = struct.unpack_from('<I',src,12)[0]
    record = json.loads(src[20:20+n])
    record['asset']['extras'] = extras
    raw = json.dumps(record,separators=(',',':')).encode()
    raw += b' '*(-len(raw)%4)
    binary = src[20+n:]
    target.write_bytes(struct.pack('<4sIII4s',b'glTF',2,20+len(raw)+len(binary),len(raw),b'JSON')+raw+binary)
    p = record['meshes'][0]['primitives'][0]
    print(target, record['accessors'][p['indices']]['count']//3, 'triangles', p['attributes'],
          len(record['images']), 'images', len(record['skins'][0]['joints']), 'bones')
    if len(record['images']) != 3 or len(record['skins'][0]['joints']) != 21:
        raise RuntimeError('Missing embedded textures or skin')
    if not {'COLOR_0','TEXCOORD_0','TANGENT','JOINTS_0','WEIGHTS_0'} <= p['attributes'].keys():
        raise RuntimeError('Missing vertex attributes')


def main():
    if not bpy.app.background or '--' not in sys.argv:
        raise SystemExit('Run in a new background Blender process with -- source.glb outdir')
    args = sys.argv[sys.argv.index('--')+1:]
    if len(args)<2 or any(level not in ('0','1','2') for level in args[2:]):
        raise ValueError('Expected source.glb outdir [0 1 2]')
    source,folder = [Path(x).resolve() for x in args[:2]]
    folder.mkdir(exist_ok=True,parents=True)
    maps = folder/'maps'
    maps.mkdir(exist_ok=True)
    parts,extras = read_source(source)
    joints = rig()
    for lod in (list(map(int,args[2:])) or [0,1,2]):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        arm = make_armature(joints)
        obj = build_object(lod,parts,joints,arm)
        obj.data.materials.append(make_material(lod,maps))
        if lod==0:
            bpy.context.preferences.filepaths.save_version = 0
            bpy.ops.wm.save_as_mainfile(filepath=str(folder/'Study38.blend'),compress=True,relative_remap=False)
        target = folder/f'Study38_L{lod}.glb'
        bpy.ops.export_scene.gltf(filepath=str(target), export_format='GLB',export_animations=False,
            export_vertex_color='ACTIVE',export_image_format='AUTO',export_tangents=True,
            export_skins=True,export_def_bones=False,export_yup=True)
        preserve_credit(target,extras)


if __name__=='__main__':
    main()
