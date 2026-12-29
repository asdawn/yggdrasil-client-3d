extends SceneTree

const Stage=preload("res://action.gd")
const CUTS=[0,120,240,330,420,480,590,630,720,780,840,900,960,1080,1260]
var heartbeat=0

func _initialize():
    heartbeat=Time.get_ticks_msec()
    call_deferred("capture")

func _process(_dt):
    if Time.get_ticks_msec()-heartbeat>45000: quit(3)
    return false

func capture():
    var args=OS.get_cmdline_user_args()
    var preview=args[0]=="test"
    var full=args[0]=="render"
    var width=960 if preview else 1920
    var batch=[]
    if full:
        batch=range(int(args[1]),int(args[2]))
    else:
        for i in range(1,args.size()):batch.append(int(args[i]))
    var path=ProjectSettings.globalize_path("res://../../../.cache/teaser/").simplify_path()
    DirAccess.make_dir_recursive_absolute(path)
    var vp=SubViewport.new()
    vp.own_world_3d=true
    vp.size=Vector2i(width,width/2)
    vp.msaa_3d=Viewport.MSAA_4X
    vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    root.add_child(vp)
    var finish=ColorRect.new()
    finish.size=vp.size
    var grade=ShaderMaterial.new()
    grade.shader=preload("res://finish.gdshader")
    finish.material=grade
    var card=preload("res://cards.gd").new()
    vp.add_child(card)
    card.init(width)
    vp.add_child(finish)
    var stage
    var old=-1
    var start=Time.get_ticks_msec()
    for f in batch:
        var n=0
        while f>=CUTS[n+1]:n+=1
        var changed=old!=n
        if changed:
            if stage:stage.free()
            stage=Stage.new()
            vp.add_child(stage)
            vp.move_child(stage,0)
            stage.setup(n)
            old=n
        var t=(f-CUTS[n])/30.
        var u=(f-CUTS[n])/float(CUTS[n+1]-1-CUTS[n])
        stage.sample(t,u)
        card.update_frame(n,t,u)
        var fade=smoothstep(0.,24.,f)*(1.-smoothstep(1224.,1259.,f))
        if n==2:fade*=1.-smoothstep(310.,329.,f)
        if n==3:fade*=smoothstep(330.,339.,f)
        if n==12:fade*=1.-smoothstep(1052.,1079.,f)
        if n==13:fade*=smoothstep(1080.,1100.,f)
        grade.set_shader_parameter("stamp",f/30.)
        grade.set_shader_parameter("fade",fade)
        grade.set_shader_parameter("flash",stage.flash)
        grade.set_shader_parameter("lift",Color(stage.hue))
        grade.set_shader_parameter("kick",minf(stage.shake*4.,1.))
        for _i in (4 if changed else 1):await RenderingServer.frame_post_draw
        var file=("f%04d.jpg" if full else "p%04d.jpg")%f
        var err=vp.get_texture().get_image().save_jpg(path.path_join(file),.99 if full else .963)
        if err!=OK:
            push_error(file)
            quit(1)
            return
        heartbeat=Time.get_ticks_msec()
        if changed or f%30==0:print(file,"  ",heartbeat-start," ms")
    print("Done ",batch.size()," frames ",Time.get_ticks_msec()-start," ms")
    quit()
