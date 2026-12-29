extends SceneTree
# Run with --path next/client/3d --script ../../tools/careers/studio.gd
const Actor = preload("res://assets/original_actor.gd")
const Art = preload("res://art.gd")
const GOLD := Color("e8c484")
const PAPER := Color("fff3dc")
const MIST := Color("b1c9cf")
const RULE := Color("58748480")
const OUT := "res://../../doc/careers/"
const W := 2000
const H := 1580
const SCALE := 240.0
const TINT := ["ea9378","b79fff","99dfc0","f3ce78","7cd2dc"]
var stage := Node3D.new()
var hud := CanvasLayer.new()
var font := SystemFont.new()
var serif := SystemFont.new()
var camera := Camera3D.new()
var data: Dictionary
var models := {}
var selected := 0
var level := 1
var facing := -.23
var zoom := 1.0
var actor
var drag := false
var mode := "idle"
var interactive := false

func _initialize():
	run.call_deferred()

func title(t, x, y, size, color, width=0, literary=false):
	var l := Label.new()
	l.text = t
	l.position = Vector2(x,y)
	l.add_theme_font_override("font",serif if literary else font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	if width:
		l.size.x = width
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(l)
	return l

func line(x,y,w,h,col):
	var p := ColorRect.new()
	p.position = Vector2(x,y)
	p.size = Vector2(w,h)
	p.color = col
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(p)

func light(rot,power,shade):
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = rot
	sun.light_energy = power
	sun.light_color = Color(shade)
	root.add_child(sun)

func setup():
	root.msaa_3d=Viewport.MSAA_4X
	font.font_names=["Microsoft YaHei","Noto Sans SC"]
	serif.font_names=["Noto Serif SC","SimSun","Microsoft YaHei"]
	serif.font_weight=700
	root.add_child(stage)
	root.add_child(hud)
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 900.0/346 if interactive else H/SCALE
	camera.position = Vector3(0,0,12)
	var env := Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("edefff")
	env.ambient_light_energy=.83
	camera.environment=env
	light(Vector3(-28,-33,0),.93,"ffead0")
	light(Vector3(-32,148,0),1.44,"bce9ff")
	light(Vector3(8,28,0),.37,"e4f2ff")
	var bg:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(camera.size*16/9 if interactive else W/SCALE,camera.size)
	bg.mesh=quad
	bg.position.z=-4
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""shader_type spatial;
	render_mode unshaded, cull_disabled;
	uniform bool cards;
	void fragment(){
		vec2 p=UV;
		vec2 q=cards?vec2(fract(p.x*5.)-.5,fract((p.y-.1)*2.32)-.475):vec2(p.x-.244,p.y-.51);
		float light=exp(-dot(q*q,cards?vec2(4.6,6.8):vec2(34.,6.8)));
		float vig=smoothstep(.0,.12,p.y)*smoothstep(.0,.095,1.-p.y);
		vec3 c=mix(vec3(.034,.069,.107),vec3(.176,.27,.31),light*vig);
		float noise=fract(sin(dot(FRAGCOORD.xy,vec2(5.178,53.21)))*4375.);
		ALBEDO=c+(.5-noise)*.012;
	}"""
	mat.set_shader_parameter("cards",not interactive)
	bg.material_override=mat
	root.add_child(bg)

func make_actor(m,sex):
	var file = "res://../../models/careers/"+m.Key+("_m" if sex==1 else "_f")+".glb"
	var visual = Art.detailed(file)
	if visual==null:
		push_error("Cannot read "+file)
		return null
	var a=Actor.new()
	var role:String={"monk":"mage","assassin":"warrior"}.get(m.Base,m.Base)
	if not a.setup(visual,role):
		push_error("Cannot bind "+file)
		visual.free()
		a.free()
		return null
	stage.add_child(a)
	return a

func clear_stage():
	for group in [stage,hud]:
		for child in group.get_children(): child.free()

func pedestal(pos,r):
	for j in 3:
		var plinth:=MeshInstance3D.new()
		var disk:=CylinderMesh.new()
		disk.radial_segments=80
		disk.top_radius=r-[0,.008,.026][j]
		disk.bottom_radius=disk.top_radius
		disk.height=.012
		plinth.mesh=disk
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(["1c2935","a08153","344858"][j])
		mat.metallic=.36
		mat.roughness=.64
		plinth.material_override=mat
		plinth.position=pos+Vector3(0,-.036+.012*j,0)
		plinth.rotation_degrees.x=9
		stage.add_child(plinth)

func plate(index):
	clear_stage()
	var tier:int=(index+1)/2
	var sex:int=2-index%2
	var top=["初始职业","一转职业","二转职业"][tier]
	line(60,36,38,3,GOLD)
	title("R E L I Q U I A     /     C H A R A C T E R    A T L A S",116,21,19,GOLD)
	title("遗迹传说    ·    "+top,56,55,54,PAPER,0,true)
	title(["男女初始造型","男性  /  Lv.80","女性  /  Lv.80","男性  /  Lv.140","女性  /  Lv.140"][index],1450,73,28,MIST,485)
	line(52,150,1896,1,RULE)
	for j in 4:line(400*(j+1),189,1,1274,Color("71899439"))
	for row in 2:
		for col in 5:
			var card=data.Cards[col*4+row*2]
			var m=models[card.Path.Stages[tier]]
			var gender=row+1 if tier==0 else sex
			var cx=200+400*col
			var cy=710+677*row
			var base=models[card.Path.Stages[0]]
			var tint=Color(TINT[col])
			var where=Vector3((cx-W*.5)/SCALE,(H*.5-cy)/SCALE,0)
			if tier==1 and row==1 and col==3:
				title("神官",cx-145,cy-362,36,PAPER,290,true)
				title("日耀与月辉共用一转",cx-176,cy-294,24,MIST,352)
				title("Lv.140  选择信仰",cx-156,cy-240,22,GOLD,312)
				continue
			pedestal(where,.52)
			var a=make_actor(m,gender)
			if not a:return false
			a.position=where
			a.rotation_degrees.y=12 if col<2 else -12 if col>2 else -5
			a.set_process(false)
			a._process(.14)
			var caption=("男" if gender==1 else "女")+"   /   "+base.Name
			if tier==2: caption=base.Name+"   /   "+models[card.Path.Stages[1]].Name
			if tier==0: caption="M A L E" if gender==1 else "F E M A L E"
			title(m.Name,cx-194,cy+33,32,PAPER,388,true)
			title(caption,cx-184,cy+83,18,tint,368)
	line(52,1514,1896,1,RULE)
	title("迈锡尼    /    奥瑟兰    /    艾露森",54,1527,19,MIST)
	title("GLB    •    BIP01        /        %02d    —    05"%(index+1),1570,1527,19,GOLD,370)
	return true

func verify():
	var count=0
	for m in data.Models:
		for sex in [1,2]:
			var a=make_actor(m,sex)
			if not a or not a.main_hand or a.skeleton.get_bone_count()!=24:
				push_error("Mesh / rig: "+m.Key)
				quit(1)
				return
			a.set_process(false)
			for clip in ["idle","walk","run","attack","skill"]:
				a.act(clip,.4,1)
				var start=a.release_point()
				for step in 8:
					a._process(.055)
					for i in a.skeleton.get_bone_count():
						if not a.skeleton.get_bone_global_pose(i).is_finite():
							push_error("Invalid pose "+m.Key)
							quit(1)
							return
				if start.distance_to(a.release_point())<.00001:
					push_error("No motion "+m.Key+" "+clip)
					quit(1)
					return
			a.free()
			count+=1
	print("CAREERS PASS ",count," GLB | 24 joints | idle, walk, run, attack, skill")
	quit(0 if count==48 else 1)

func run():
	var args=OS.get_cmdline_user_args()
	var path=ProjectSettings.globalize_path(OUT).simplify_path()
	data=JSON.parse_string(FileAccess.get_file_as_string(path.path_join("atlas.json")))
	for m in data.Models: models[m.Key]=m
	interactive=not ("--sheets" in args or "--check" in args)
	if "--check" in args:
		root.add_child(stage)
		root.add_child(camera)
		root.add_child(hud)
		verify()
		return
	if interactive:
		root.title="遗迹传说  ·  职业图鉴"
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_size=Vector2i(1600,900)
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
		root.size=Vector2i(1280,720)
		setup()
		gallery()
		if "--exercise" in args:
			for id in 20:
				change_card(id)
				for lv in [1,79,80,139,140,200]:
					change_level(lv)
					inspect_slot(5)
					if not is_instance_valid(actor) or readout.text.is_empty():
						quit(1)
						return
			print("GALLERY PASS 20 builds x 6 levels")
			quit()
		elif "--sample" in args:
			change_card(11)
			change_level(140)
			inspect_slot(5)
			for frame in 6: await RenderingServer.frame_post_draw
			quit(0 if root.get_texture().get_image().save_png(path.path_join("gallery.png"))==OK else 1)
		return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(W,H)
	setup()
	for i in 5:
		if not plate(i):
			quit(1)
			return
		for frame in 4:await RenderingServer.frame_post_draw
		var file=path.path_join(["base","first_m","first_f","final_m","final_f"][i]+".png")
		var img=root.get_texture().get_image()
		if img.get_size()!=Vector2i(W,H) or img.save_png(file)!=OK:
			push_error("Cannot render "+str(img.get_size()))
			quit(1)
			return
		print(file)
	quit()

var picked := 0
var portrait
var readout
var slider

func button(caption,x,y,w,h,cb,active=false):
	var b:=Button.new()
	b.text=caption
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",PAPER if active else MIST)
	b.add_theme_color_override("font_hover_color",GOLD)
	for key in ["normal","hover","pressed"]:
		var st:=StyleBoxFlat.new()
		st.bg_color=Color("30434e") if active or key!="normal" else Color("142432")
		st.border_width_bottom=2
		st.border_color=GOLD if active or key=="pressed" else Color("446777")
		st.set_corner_radius_all(4)
		b.add_theme_stylebox_override(key,st)
	b.pressed.connect(cb,CONNECT_DEFERRED)
	hud.add_child(b)
	return b

func change_card(id):
	selected=id
	picked=0
	zoom=1.
	facing=-.23
	gallery()

func change_level(lv):
	level=int(lv)
	gallery()

func move_model():
	if not is_instance_valid(actor): return
	actor.rotation.y=facing
	actor.scale=Vector3.ONE*zoom
	actor.position.y=-.795-(zoom-1.)*1.38

func set_action(clip):
	mode=clip if clip in ["idle","walk","run"] else "idle"
	actor.act(clip,.42,1)
	for n in hud.get_children():
		if n.has_meta("clip"):
			n.add_theme_color_override("font_color",GOLD if n.get_meta("clip")==mode else MIST)

func handle(event):
	if not interactive:return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			drag=event.pressed and root.get_mouse_position().x<655 and root.get_mouse_position().y<775
		if event.pressed and root.get_mouse_position().x<655:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: zoom=minf(2.5,zoom+.12)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom=maxf(.69,zoom-.12)
			move_model()
	if event is InputEventMouseMotion and drag:
		facing+=event.relative.x*.009
		move_model()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:quit()
			KEY_LEFT:change_card(posmod(selected-2,20))
			KEY_RIGHT:change_card(posmod(selected+2,20))
			KEY_TAB:change_card(selected^1)
			KEY_SPACE:set_action("attack")
			KEY_1:change_level(1)
			KEY_2:change_level(80)
			KEY_3:change_level(140)
			KEY_HOME:
				facing=-.23
				zoom=1.
				move_model()

func inspect_slot(i):
	picked=i
	var skill=data.Cards[selected].Skills[i]
	var hits=[]
	for time in skill.Segs:hits.append("%.2f"%(time*.05))
	readout.text="%s    ·    %s\n前摇 %.2fs    后摇 %.2fs    命中 %ss    上限 %d 个目标"%[
		skill.Name,skill.Effect,skill.Wind*.05,skill.Rec*.05," / ".join(hits),skill.Cap]
	for child in hud.get_children():
		if child.has_meta("slot"):
			child.add_theme_color_override("font_color",GOLD if child.get_meta("slot")==i else PAPER)

func gallery():
	if not root.window_input.is_connected(handle):root.window_input.connect(handle)
	clear_stage()
	var c=data.Cards[selected]
	var row=c.Rows[level-1]
	var tier=2 if level>=140 else 1 if level>=80 else 0
	var job=int(c.Job)-1
	var tint=Color(TINT[job])
	var sex=int(c.Sex)
	var m=models[c.Path.Stages[tier]]
	var current=selected/4*4
	actor=make_actor(m,sex)
	if not actor:
		quit(1)
		return
	actor.position.x=-1.336
	move_model()
	pedestal(Vector3(-1.336,-.795,0),.605)
	title("R E L I Q U I A     /     遗 迹 传 说",42,24,17,GOLD)
	title("拖动旋转   ·   滚轮缩放   ·   Home 复位",164,776,17,MIST,355)
	for k in 5:
		var b=button(["待机","行走","奔跑","普攻","施法"][k],59+k*112,816,101,44,
			set_action.bind(["idle","walk","run","attack","skill"][k]))
		b.set_meta("clip",["idle","walk","run","attack","skill"][k])
	set_action(mode)
	line(660,40,1,819,RULE)
	for j in 5:
		var key=data.Cards[j*4].Path.Stages[0]
		button(models[key].Name,704+j*113,30,103,43,change_card.bind(j*4+sex-1),job==j)
	for j in 2:button(["男性","女性"][j],1347+j*101,30,92,43,change_card.bind(selected-selected%2+j),sex==j+1)
	for j in 2:
		var p=data.Cards[current+j*2].Path.Stages
		button(models[p[0]].Name+"    ›    "+models[p[1]].Name+"    ›    "+models[p[2]].Name,
			704+j*423,90,413,43,change_card.bind(current+j*2+sex-1),selected%4/2==j)
	title(m.Name,703,148,39,PAPER,0,true)
	var live=title("Lv. %d"%level,967,163,25,tint)
	for j in 4:
		var lv=[1,80,140,200][j]
		button(["初始","一转","二转","满级"][j],1192+j*89,159,81,38,change_level.bind(lv),level==lv)
	title("等级",706,208,17,MIST)
	slider=HSlider.new()
	slider.position=Vector2(762,213)
	slider.size=Vector2(772,22)
	slider.min_value=1
	slider.max_value=200
	slider.step=1
	slider.value=level
	slider.scrollable=false
	slider.focus_mode=Control.FOCUS_NONE
	slider.value_changed.connect(func(v): live.text="Lv. %d"%v)
	slider.drag_ended.connect(func(_v): change_level(slider.value),CONNECT_DEFERRED)
	hud.add_child(slider)
	title("%s    /    %s  ·  %s    /    %s"%[c.City,c.Weapon,c.Extra,c.Resource],705,245,18,tint)
	var a=row.Axes
	var values=[a[0],a[1],a[2],a[3],row.Luck,row.HP,row.MP,row.Attack,row.Armor]
	for j in 9:
		var x=704+j*93
		title(["力量","敏捷","体力","精神","幸运","生命","法力","攻击","护甲"][j],x,284,17,MIST,84)
		title(str(int(values[j])),x,312,25,tint if j==int(c.MainAxis) else PAPER,84)
	var aff=c.Skills[int(c.Origin.Skill)%100-1].Name+(" 伤害 +8%" if c.Origin.Bonus>0 else " 冷却 −12%")
	var bio="专长  "+aff+"     /     成长  %d·%d·%d·%d     /     每级加点  %d·%d·%d·%d"%[c.Growth[0],c.Growth[1],c.Growth[2],c.Growth[3],c.Plans[tier][0],c.Plans[tier][1],c.Plans[tier][2],c.Plans[tier][3]]
	title(bio,706,356,18,GOLD)
	var bonus=[]
	for i in range(1,tier+1):
		var stage_model=models[c.Path.Stages[i]]
		var attrs=[]
		for j in 4:
			if stage_model.Bonus[j]>0:attrs.append(["攻","血","蓝","甲"][j]+"+%d%%"%stage_model.Bonus[j])
		bonus.append(stage_model.Passive+"  "+" ".join(attrs))
	title("    /    ".join(bonus) if tier else "Lv.80 哨所解围    /    Lv.140 深海守卫    ·    预览假定已完成同级任务",706,386,17,MIST)
	line(704,424,838,1,RULE)
	for j in 6:
		title(["技能  ·  点击查看详情","解锁","每段 × 段数","射程","法力","冷却"][j],[706,922,1013,1198,1323,1436][j],440,17,MIST)
	for j in 6:
		var s=c.Skills[j]
		var y=476+j*44
		var b=button("%02d     %s"%[j+1,s.Name],704,y,190,37,inspect_slot.bind(j))
		b.set_meta("slot",j)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		var visible_color=MIST if level<s.Level else PAPER
		var parts=["Lv.%d"%s.Level,"%.2f%% × %d"%[s.Coeff/100.,s.Segs.size()],"%.2f 格"%(s.Reach/1000.),str(ceili(row.MP*s.MP/10000.)),"%.2f s"%(s.CD*.05)]
		for k in 5:title(parts[k],[922,1013,1198,1323,1436][k],y+3,18,visible_color)
	readout=title("",706,751,17,tint)
	inspect_slot(picked)
	title(c.Path.Tactic,706,820,20,GOLD)
	title("推荐加点  ·  无装备及符文加成      /      ← → 切换路线     Tab 切换性别     1 / 2 / 3 切换阶段",706,858,15,MIST)
