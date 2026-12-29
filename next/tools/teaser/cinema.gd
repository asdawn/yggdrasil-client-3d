extends Node3D

const Y = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const O = Vector3.ZERO
var cam = Camera3D.new()
var lens = CameraAttributesPractical.new()
var env = Environment.new()
var sk = ShaderMaterial.new()
var sea
var torch
var glow_at
var timer = []
var colors = {}
var rng = RandomNumberGenerator.new()
var sun
var figs = {}
var flock = []
var motes = []
var wall = []
var mint
var fire
var ivory
var gold
var brass
var night
var slab
var charcoal
var rubble
var wood
var stone
var world
var hues
var rune_font = FontFile.new()
var root_path = ProjectSettings.globalize_path("res://../../").simplify_path()

func r(a,b): return rng.randf_range(a,b)
func v(x,y,z): return Vector3(x,y,z)
func c(hex): return Color(hex)
func ramp(a,b,t): return smoothstep(0.,1.,clampf((t-a)/(b-a),0.,1.))
func grp(parent,at=O):
    var n=Node3D.new()
    parent.add_child(n)
    n.position=at
    return n

func paint(color,metal=0.,rough=.6,shine=0.):
    var k=str([color,metal,rough,shine])
    if colors.has(k): return colors[k]
    var m=StandardMaterial3D.new()
    m.albedo_color=c(color)
    m.metallic=metal
    m.roughness=rough
    if shine>0.:
        m.emission_enabled=true
        m.emission=c(color)
        m.emission_energy_multiplier=shine
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    colors[k]=m
    return m

func weathered(col,metal=0.,sc=1.):
    var m=ShaderMaterial.new()
    m.shader=preload("res://rock.gdshader")
    m.set_shader_parameter("stone",c(col))
    m.set_shader_parameter("gild",float(metal))
    m.set_shader_parameter("scale",float(sc))
    return m

func piece(parent,m,p,mat):
    var n=MeshInstance3D.new()
    n.mesh=m
    n.material_override=mat
    if mat is StandardMaterial3D and mat.emission_enabled:n.cast_shadow=0
    parent.add_child(n)
    n.position=p
    return n

func box(parent,p,s,mat):
    var b=BoxMesh.new()
    b.size=s
    return piece(parent,b,p,mat)

func orb(parent,p,s,mat,div=14):
    var m=SphereMesh.new()
    m.radial_segments=div
    m.rings=maxi(4,div/2)
    var n=piece(parent,m,p,mat)
    n.scale=s*2.
    return n

func cone(parent,p,low,high,height,mat,steps=24):
    var m=CylinderMesh.new()
    m.bottom_radius=low
    m.top_radius=high
    m.height=height
    m.radial_segments=steps
    return piece(parent,m,p,mat)

func between(n,a,b):
    var delta=b-a
    n.position=(a+b)*.5
    n.scale.y=maxf(.000001,delta.length())
    if delta.length()>.000001:
        n.quaternion=Quaternion(Y,delta.normalized())
    return n

func rod(parent,a,b,rad,mat,top=-1.,steps=10):
    var n=cone(parent,O,rad,rad if top<0. else top,1.,mat,steps)
    return between(n,a,b)

func hoop(parent,p,radius,width,mat,normal=Y,detail=80):
    var m=TorusMesh.new()
    m.inner_radius=radius-width
    m.outer_radius=radius+width
    m.rings=detail
    m.ring_segments=8
    var n=piece(parent,m,p,mat)
    n.quaternion=Quaternion(Y,normal.normalized())
    return n

func sigil(parent,id,p,height,mat):
    var m=TextMesh.new()
    m.font=rune_font
    m.font_size=110
    m.text=String.chr([0xe00b,0xe017,0xe006,0xe014,0xe008,0xe009][id%6])
    m.pixel_size=height/110.
    m.depth=height*.032
    var n=piece(parent,m,p,mat)
    return n

func omni(parent,p,tint,power,d):
    var l=OmniLight3D.new()
    parent.add_child(l)
    l.position=p
    l.light_color=c(tint)
    l.light_energy=power
    l.omni_range=d
    l.omni_attenuation=1.4
    return l

func direct(dir,tint,e,shadow=false):
    var l=DirectionalLight3D.new()
    add_child(l)
    l.light_color=c(tint)
    l.light_energy=e
    l.look_at(-dir,Y)
    l.shadow_enabled=shadow
    l.directional_shadow_max_distance=38.
    l.shadow_bias=.035
    l.shadow_normal_bias=1.
    l.light_angular_distance=.55
    return l

func init(palette):
    rng.seed=839214
    world=grp(self)
    add_child(cam)
    cam.attributes=lens
    cam.near=.018
    cam.far=260.
    cam.current=true
    cam.environment=env
    env.background_mode=Environment.BG_SKY
    env.sky=Sky.new()
    env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
    sk.shader=preload("res://sky.gdshader")
    env.sky.sky_material=sk
    hues=[
        ["031326","17506c","b2e9ff",Vector3(.2,.41,-1),.028,"6198ba",.54,"b8edff",1.65,"f9ba6a",1.1,"163545",.19,.1],
        ["245374","ffd09a","ffe092",Vector3(.38,.18,-1),.076,"c4d5e2",.48,"ffdab0",1.25,"ffdda0",2.4,"be9478",.018,.025],
        ["100d24","bd5138","ff802a",Vector3(-.43,.46,-1),.165,"9ca9cf",.43,"c9e9ff",1.25,"ff7a38",4.1,"77272c",.038,.018],
        ["03202c","66ae8e","ffefaa",Vector3(-.5,.53,-1),.08,"a7ddf6",.42,"ffdfb4",1.75,"ffe5a0",3.2,"61ab90",.081,.07],
        ["070f20","355475","76dce4",Vector3(.16,.12,-1),.03,"c5deff",.47,"cee4f1",1.32,"82ece7",3.6,"1b4856",.15,.06],
        ["020914","0e2434","bf9c63",Vector3(0.,-.8,-1),.0,"b5daeb",.28,"cbd6ec",1.45,"ffc977",2.,"122836",.09,.025]
    ][palette]
    sun=hues[3].normalized()
    for pair in [["zen",0],["rim",1],["sun",2]]: sk.set_shader_parameter(pair[0],c(hues[pair[1]]))
    sk.set_shader_parameter("dir",sun)
    sk.set_shader_parameter("phase",hues[4])
    sk.set_shader_parameter("eclipse",1. if palette==2 else 0.)
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=c(hues[5])
    env.ambient_light_energy=hues[6]
    env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_exposure=[.81,.69,.93,.75,.84,.92][palette]
    env.tonemap_white=5.
    env.glow_enabled=true
    env.glow_intensity=.25
    env.glow_strength=.68
    env.glow_bloom=.0
    env.glow_hdr_threshold=.95
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SCREEN
    env.ssao_enabled=true
    env.ssao_radius=.32
    env.ssao_intensity=1.1
    env.fog_enabled=true
    env.fog_density=hues[12]
    env.fog_light_color=c(hues[11])
    env.fog_light_energy=.83
    env.fog_sky_affect=.07
    env.fog_sun_scatter=.0
    direct(Vector3(-.56,.84,.48),hues[7],hues[8],true)
    direct(sun,hues[9],hues[10])
    direct(Vector3(.91,.11,.38),"89c8ff",.47)
    rune_font.load_dynamic_font(root_path.path_join("art/runes/AlcarinTengwar-Bold.ttf"))
    mint=paint("5dfff4",0.,1.,3.7)
    fire=paint("ff6617",0.,1.,5.6)
    ivory=paint("fff6c9",0.,1.,4.)
    brass=weathered("ba7031",.92,4.)
    gold=paint("edbd62",.74,.28)
    stone=weathered(["5a706e","d9c4ac","634a4f","71877b","5a7689","635d5d"][palette])
    slab=weathered(["364357","ae957a","453139","4e5948","283d45","444444"][palette])
    charcoal=weathered("232032",.41,1.2)
    rubble=weathered("423744",.38,1.4)
    wood=weathered("523123")
    night=paint("110f18",.31,.53)

func view(from,target,fov,focus=-1.,blur=.12,span=1.):
    cam.position=from
    cam.look_at(target,Y)
    cam.fov=fov
    if focus<0.:focus=from.distance_to(target)
    lens.dof_blur_far_enabled=blur>0.
    lens.dof_blur_near_enabled=blur>0.
    lens.dof_blur_far_distance=focus+span*.24
    lens.dof_blur_far_transition=span*1.35
    lens.dof_blur_near_distance=maxf(.01,focus-span*.36)
    lens.dof_blur_near_transition=span*.63
    lens.dof_blur_amount=blur

func water(h=0.):
    sea=ShaderMaterial.new()
    sea.shader=preload("res://water.gdshader")
    sea.set_shader_parameter("ink",c("0d2631"))
    sea.set_shader_parameter("horizon",c(hues[1]))
    sea.set_shader_parameter("tint",c(hues[2]))
    sea.set_shader_parameter("dir",sun)
    sea.set_shader_parameter("ripple",-1.)
    var m=PlaneMesh.new()
    m.size=Vector2(330,330)
    var n=piece(world,m,Y*h,sea)
    n.cast_shadow=0
    timer.append(sea)

func banner(parent,p,w,h,clr):
    var f=PlaneMesh.new()
    f.orientation=PlaneMesh.FACE_Z
    f.size=Vector2(w,h)
    f.subdivide_width=16
    f.subdivide_depth=32
    var m=ShaderMaterial.new()
    m.shader=preload("res://flag.gdshader")
    m.set_shader_parameter("dye",c(clr))
    m.set_shader_parameter("sway",w*.8)
    piece(parent,f,p-Y*h*.5,m)
    rod(parent,p-X*w*.67,p+X*w*.67,w*.036,brass)
    timer.append(m)

func column(parent,p,h,broken=false,flag=""):
    var n=grp(parent,p)
    n.scale=Vector3.ONE*(h/6.)
    box(n,Y*.16,Vector3(1.33,.32,1.33),slab)
    for d in [[.37,.65,.12],[.5,.56,.16],[.6,.54,.08],[.69,.49,.06]]:
        cone(n,Y*d[0],d[1],d[1],d[2],stone)
    var top=5.43 if not broken else r(1.,4.6)
    cone(n,Y*(top+.72)*.5,.47,.4,top-.68,stone,30)
    for i in 14:
        var a=Vector3(cos(TAU*i/14.),0,sin(TAU*i/14.))
        rod(n,Y*.7+a*.439,Y*top+a*.377,.06,stone,.051,7)
    for k in range(1,int(top)):
        cone(n,Y*k,.488-.013*k,.488-.013*k,.023,slab,28)
    if not broken:
        cone(n,Y*5.39,.455,.47,.21,brass)
        cone(n,Y*5.55,.46,.67,.25,stone)
        box(n,Y*5.78,Vector3(1.32,.22,1.32),slab)
        box(n,Y*5.94,Vector3(1.45,.12,1.45),stone)
        if flag!="":banner(n,Vector3(0,5.49,.6),1.18,3.64,flag)

func dust(center,extent,count,s,mat,wind=1.,leaves=false):
    var mm=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    var m=SphereMesh.new()
    m.radial_segments=6
    m.rings=3
    m.material=mat
    mm.mesh=m
    mm.instance_count=count
    var inst=MultiMeshInstance3D.new()
    inst.multimesh=mm
    inst.cast_shadow=0
    add_child(inst)
    var pts=[]
    for i in count:
        pts.append([Vector3(r(-1,1),r(-1,1),r(-1,1))*extent,s*pow(r(.34,1.),2.),r(.25,1.)])
    motes.append([mm,pts,center,wind,leaves,extent])

func tick(t):
    sk.set_shader_parameter("stamp",t)
    for i in timer.size():timer[i].set_shader_parameter("stamp",t+i*.76)
    for d in motes:
        var wind=d[3]
        for i in d[1].size():
            var f=d[1][i]
            var phase=t*f[2]*wind
            var p=f[0]+Vector3(.31*phase+.09*sin(2.*phase+i),.38*phase+.07*sin(i+phase*3.),.09*cos(i+phase*2.))
            if d[4]: p.y=f[0].y-.29*phase+.13*cos(i+phase*3.)
            for k in 3:p[k]=wrapf(p[k],-d[5][k],d[5][k])
            var b=Basis.from_euler(Vector3(phase*3.+i,phase*2.2+i,phase*1.9)) if d[4] else Basis.IDENTITY
            if d[4]:b=b*Basis.from_scale(Vector3(1.,.16,.45))
            d[0].set_instance_transform(i,Transform3D(b.scaled(Vector3.ONE*f[1]),d[2]+p))


func actor(id,path):
    var doc=GLTFDocument.new()
    var st=GLTFState.new()
    var result=doc.append_from_file(root_path.path_join("models/"+path+".glb"),st)
    assert(result==OK)
    var node=doc.generate_scene(st)
    add_child(node)
    var rig=node.find_children("*","Skeleton3D",true,false)[0]
    var player=node.find_children("*","AnimationPlayer",true,false)[0]
    player.play("Idle")
    player.pause()
    figs[id]=[node,rig,player]
    return node

func pose(id,t):
    var a=figs[id]
    a[1].reset_bone_poses()
    a[2].seek(fposmod(t,4.),true)
    return a[1]

func turn(s,b,angles):
    var i=s.find_bone(b)
    var q=s.get_bone_pose_rotation(i)
    s.set_bone_pose_rotation(i,Quaternion.from_euler(angles*PI/180.)*q)

func bone(s,b):return s.global_transform*s.get_bone_global_pose(s.find_bone(b))

func line_of_ruins(len_,w,h,step,flags=false):
    for i in len_:
        for sign_ in [-1.,1.]:
            var ruined=not flags and rng.randf()<.45
            var p=Vector3(w*sign_,0,-step*i)
            column(world,p,h,ruined,("8e1d31" if sign_>0. else "192f52") if flags and i%2==0 else "")
            if not ruined and i>0 and flags:box(world,p+Vector3(0,h+.18,step*.5),Vector3(1.,.4,step),stone)

func hills(size_):
    for layer in 4:
        var mat=weathered("395464" if layer>1 else "284049",.06,.22)
        var mesh=SurfaceTool.new()
        mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
        var noise=FastNoiseLite.new()
        noise.seed=1352+layer
        noise.frequency=.72
        noise.fractal_octaves=6
        var grid=[]
        for iz in 28:
            for ix in 261:
                var x=(ix-130)*1.02
                var z=-float(iz)-32.-layer*22.
                var ridge=(.51+.35*sin(.105*x+layer*3.)+.18*sin(.28*x))*(7.+layer*3.)
                var t=iz/27.
                var ht=(ridge*(.94+.48*noise.get_noise_2d(x*.26,z*.54))+noise.get_noise_2d(x*.087,z*.26)*5.)*sin(t*PI)-4.
                grid.append(Vector3(x,ht,z)*size_)
                var k=grid.size()-1
                if ix>0 and iz>0:
                    for j in [k-262,k-1,k,k-262,k,k-261]: mesh.add_vertex(grid[j])
        mesh.generate_normals()
        piece(world,mesh.commit(),O,mat)

func plaza(w,d):
    for i in range(-w,w+1):
        for j in range(-d,3):
            var n=box(world,Vector3(1.69*i+(.85 if j%2==0 else 0.),r(-.135,-.124),1.25*j),Vector3(1.68,.25,1.244),stone if rng.randf()<.37 else slab)
            n.rotation.y=r(-.004,.004)
    for x in [-1,1]:
        for dx in [1.91,2.07]:
            box(world,Vector3(x*dx,.01,-d*.62+1.),Vector3(.038,.025,1.25*(d+2)),brass)
    for i in 170:
        var x=r(-w*1.6,w*1.6)
        if abs(x)<1.6: continue
        var n=box(world,Vector3(x,0.,r(-d*1.23,2.)),Vector3.ONE*pow(r(.15,.72),3.),slab)
        n.rotation=Vector3(r(0,2),r(0,2),r(0,2))

func altar(parent,p,radius):
    var disk=grp(parent,p)
    disk.scale=Vector3.ONE*radius
    for dd in [[1.22,-.26,.14],[1.11,-.145,.092],[1.025,-.05,.11]]:
        cone(disk,Vector3(0,dd[1],0),dd[0],dd[0]-.018,dd[2],stone,80)
    for a in [.38,.41,.78,.84,.94]:
        hoop(disk,Y*.008,a,.007,brass)
    for i in 48:
        var pivot=grp(disk)
        pivot.rotation.y=TAU*i/48.
        box(pivot,Vector3(0,.008,.887),Vector3(.013,.006,.088 if i%4==0 else .04),gold)
        if i%4==0:
            var rune=sigil(pivot,i/4,Vector3(0,.02,.61),.24,brass)
            rune.rotation.x=-PI*.5
    return disk
