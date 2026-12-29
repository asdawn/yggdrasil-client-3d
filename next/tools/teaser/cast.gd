extends SceneTree

const Stage=preload("res://cinema.gd")
const W=864
const H=1200
var vp=SubViewport.new()
var ink=Control.new()
var font=FontFile.new()
var song=FontFile.new()
var latin=FontFile.new()
var number=0
var title=""
var line=""
var subtitle=""
var ping=0
var root_path=ProjectSettings.globalize_path("res://../../").simplify_path()

func _initialize():
    ping=Time.get_ticks_msec()
    call_deferred("gallery")

func _process(_delta):
    if Time.get_ticks_msec()-ping>30000: quit(3)
    return false

func caption(f,s,y,px,color):
    ink.draw_string(f,Vector2(0,y),s,HORIZONTAL_ALIGNMENT_CENTER,W,px,Color(color))

func labels():
    for j in 100:
        ink.draw_rect(Rect2(0,880+3.2*j,W,3.4),Color(.016,.043,.061,.94*smoothstep(.0,.62,j*.01)))
    ink.draw_rect(Rect2(19,19,W-38,H-38),Color(.91,.78,.49,.53),false,1.25,true)
    ink.draw_string(latin,Vector2(50,81),"R E L I Q U I A     /     %02d"%number,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("ebcb8c"))
    ink.draw_string(song,Vector2(10,81),title,HORIZONTAL_ALIGNMENT_RIGHT,W-60,26,Color("ddc994"))
    caption(font,line,1091,72,"fff1d1")
    caption(song,subtitle,1153,35,"f4d399")
    for j in [-1.,1.]:
        var p=Vector2(432+j*206,1066)
        ink.draw_line(p,p+Vector2(j*113,0),Color("a9884c"),2.,true)
        ink.draw_circle(p,4,Color("ddb469"))

func gallery():
    var fonts=OS.get_environment("WINDIR").path_join("Fonts")
    font.load_dynamic_font(fonts.path_join("simkai.ttf"))
    song.load_dynamic_font(fonts.path_join("msyh.ttc"))
    latin.load_dynamic_font(fonts.path_join("pala.ttf"))
    var groups=JSON.parse_string(FileAccess.get_file_as_string("res://cast.json"))
    var out=root_path.path_join("doc/cast")
    DirAccess.make_dir_recursive_absolute(out.path_join("cards"))
    vp.size=Vector2i(W,H)
    vp.own_world_3d=true
    vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    vp.msaa_3d=Viewport.MSAA_4X
    root.add_child(vp)
    vp.add_child(ink)
    ink.size=vp.size
    ink.draw.connect(labels)
    var finish=load(root_path.path_join("client/3d/assets/finish.gd"))
    for group in groups:
        title=group[1]
        var col=int(group[2])
        var sheet=Image.create(432*col,600*ceili(float(group[3].size())/col),false,Image.FORMAT_RGB8)
        for i in group[3].size():
            var row=group[3][i]
            var key=row[0]
            number+=1
            if group[0]=="Places" and i==0:number=16
            if group[0]=="Places" and i==1:number=38
            if group[0]=="Places" and i==3:number=28
            line=row[1]
            subtitle=row[2]
            ink.queue_redraw()
            var stage=Stage.new()
            vp.add_child(stage)
            vp.move_child(stage,0)
            stage.init(5)
            stage.env.fog_density=.057
            stage.env.ambient_light_energy=.55
            stage.env.tonemap_exposure=1.03
            stage.env.background_mode=Environment.BG_COLOR
            stage.env.background_color=Color("0d1e29")
            stage.env.ssao_radius=.15
            var mat=stage.weathered("254353",.32,.51)
            stage.cone(stage,Vector3(0,-.09,0),2.1,2.1,.18,mat,128)
            for r in [.51,.555,.78,.84]:
                stage.hoop(stage,Vector3(0,.004,0),r,.004,stage.gold)
            var back=stage.grp(stage,Vector3(0,1.13,-1.12))
            for r in [.753,.81,1.04]:
                stage.hoop(back,Vector3.ZERO,r,.007,stage.brass,Vector3.BACK)
            for j in 32:
                var pivot=stage.grp(back)
                pivot.rotation.z=j*TAU/32.
                stage.box(pivot,Vector3(0,.89,0),Vector3(.01,.08 if j%4 else .16,.01),stage.gold)
            stage.omni(stage,Vector3(.21,1.62,-.61),"5ca6ce",1.57,2.18)
            stage.omni(stage,Vector3(-.61,1.41,1.27),"ffe6c8",.51,2.91)
            stage.direct(Vector3(.39,.5,-1.),"9ceeff",2.7)
            stage.dust(Vector3(0,1.,-.51),Vector3(.89,1.61,.59),298,.013,stage.paint("ffbf59",0.,1.,1.),.2)
            stage.tick(.4)
            var path="models/field/"+key+".glb"
            if key.begins_with("archer_") or key.begins_with("lastiara"):
                path="art/3d/"+key+"_field.glb"
            if group[0]=="Portraits":
                path="models/"+("sword_pair_v4/" if key.begins_with("Lastiara") else "elf_archers/")+key+".glb"
            var doc=GLTFDocument.new()
            var state=GLTFState.new()
            var err=doc.append_from_file(root_path.path_join(path),state)
            if err!=OK:
                push_error(path)
                quit(1)
                return
            var model=doc.generate_scene(state)
            var pivot=stage.grp(stage)
            pivot.add_child(model)
            if group[0]!="Portraits" and finish: finish.apply(model)
            for player in model.find_children("*","AnimationPlayer",true,false):
                player.stop()
            pivot.rotation.y=-.315 if not key.ends_with("Travel") else .654
            var rect=AABB()
            for mesh in model.find_children("*","MeshInstance3D",true,false):
                var box=mesh.global_transform*mesh.get_aabb()
                rect=box if not rect.has_volume() else rect.merge(box)
            var factor=minf(1.82/rect.size.y,1.455/rect.size.x)
            pivot.scale=Vector3.ONE*factor
            pivot.position=Vector3(-rect.get_center().x*factor,-rect.position.y*factor,-rect.get_center().z*factor)
            if rect.size.y*factor<1.45:
                stage.cone(stage,Vector3(0,.15,0),.98,.93,.3,mat)
                pivot.position.y+=.3
            stage.view(Vector3(0,1.55,5.41),Vector3(0,.816,0),25.8,-1.,.065,1.85)
            for j in 4:await RenderingServer.frame_post_draw
            var pic=vp.get_texture().get_image()
            pic.convert(Image.FORMAT_RGB8)
            if pic.save_jpg(out.path_join("cards/"+key+".jpg"),.967)!=OK:
                quit(2)
                return
            pic.resize(432,600,Image.INTERPOLATE_LANCZOS)
            sheet.blit_rect(pic,Rect2i(0,0,432,600),Vector2i(432*(i%col),600*(i/col)))
            stage.free()
            ping=Time.get_ticks_msec()
        sheet.save_jpg(out.path_join(group[0]+".jpg"),.964)
        print("Saved ",group[0]," at ",number)
    quit()
