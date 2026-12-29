extends Node3D
const Grove=preload("res://grove.gd")
var grove:=Grove.new()
var cam:=Camera3D.new()
var env:=Environment.new()
const HOME:=Vector3(0,0.82,-0.16)
const WIDTH:=20.2
const VIEW:=Vector3(0.284,0.574,0.768)
const LENS:=1.18

func _ready():
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("344958")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a2b4c2")
	env.ambient_light_energy=0.55
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_curve=1.53
	env.fog_light_color=Color("607784")
	env.fog_density=0.68
	var sky:=WorldEnvironment.new()
	sky.environment=env
	add_child(sky)
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.look_at(Vector3(.861,-1.212,.796),Vector3.UP)
	sun.light_color=Color("fce8cc")
	sun.light_energy=.659
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=68
	sun.shadow_bias=0.115
	sun.shadow_normal_bias=1.35
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.fov=rad_to_deg(2.0*atan(0.5/LENS))
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.near=0.28
	cam.far=64
	cam.position=HOME+VIEW*(LENS*WIDTH)
	cam.look_at(HOME)
	env.fog_depth_begin=LENS*WIDTH+.36
	env.fog_depth_end=env.fog_depth_begin+14.
	var grain:=Grove.patina()
	grove.weathered(grain,false)
	maker.weathered(grain,true)
	grove.build(self)
	populate()
	grove.spring.reflect_scene(self,cam,heroes+vendors+beasts+loot)
	init_play(grain)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			touring=true
			for i in 6: await RenderingServer.frame_post_draw
			var err:=get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit(err)

const Figures=preload("res://figures.gd")
var maker:=Figures.new()
var heroes: Array[Node3D]=[]
var vendors: Array[Node3D]=[]
var beasts: Array[Node3D]=[]
var loot: Array[Node3D]=[]
var origins: Dictionary={}
var walk_phase: Dictionary={}
const TEAM:=[Vector3(.03,0,1.32),Vector3(-2.66,0,-.15),Vector3(3.46,0,.991)]
const TOWN:=[Vector3(-7.01,0,.05),Vector3(-5.01,0,3.32),Vector3(-5.6,0,-2.08)]
const WILD:=[Vector3(6.35,0,-3.37),Vector3(5.23,0,-.408),Vector3(7.85,0,-.233),Vector3(3.67,0,-3.77)]
const TREASURE:=[Vector3(2.47,0,2.057),Vector3(1.342,0,-1.761),Vector3(-1.41,0,-4.47),Vector3(-2.64,0,2.7)]

func floor_at(p:Vector3) -> Vector3:
	var height:=.076
	if absf(p.x)<4 and p.z< -5.5:
		height=maxf(height,0.115+floorf((-5.5-p.z)/0.52)*0.11)
	return Vector3(p.x,height,p.z)

func place(model:Node3D,p:Vector3,yaw:float,size:float):
	add_child(model)
	model.position=floor_at(p)
	model.rotation.y=yaw
	model.scale=Vector3.ONE*size
	origins[model]=model.position
	walk_phase[model]=0.0

func populate():
	for j in 3:
		heroes.append(maker.figure(j))
		place(heroes[j],TEAM[j],[.012,.77,-.21][j],1.25)
		vendors.append(maker.figure(j+3))
		place(vendors[j],TOWN[j],[.89,1.05,.83][j],.99)
	for j in 4:
		beasts.append(maker.monster(j==0))
		place(beasts[j],WILD[j],[-0.67,-0.95,-1.37,-0.92][j],1.04)
		loot.append(maker.item(j))
		place(loot[j],TREASURE[j],0.3,1.0)
		loot[j].position.y+=[.188,.275,.179,.121][j]

const Effects=preload("res://effects.gd")
var fx:=Effects.new()
var hud
var touring:=false
var nav:=AStarGrid2D.new()
var active:=0
var seconds:=0.0
var path:=PackedVector2Array()
var target:Node3D
var hover:Node3D
var next_attack:=0.0
var strikes:={}
var life:={}
var return_at:={}
var message:=""
var message_until:=0.0
const VENDORS:=["药剂师 · 埃德温","铁匠 · 布兰","修女 · 伊芙"]
const GREET:=["这里的泉水能酿出最好的药。","挡住斧刃，等它露出破绽。","听见号角了吗？牛头人越过了东墙。"]
const THINGS:=["治疗药水","月光石","守夜人短剑","古金币"]
const JOBS:=["战士","法师","弓手"]

# Both manual movement and pathfinding are confined to the locked shot.
func in_frame(p:Vector3) -> bool:
	var size:=get_viewport().get_visible_rect().size
	var foot:=cam.unproject_position(p)/size
	var crown:=cam.unproject_position(p+Vector3.UP*2.96)/size
	return (minf(foot.x,crown.x)>.061 and maxf(foot.x,crown.x)<.939
		and crown.y>.041 and foot.y<(.862 if absf(foot.x-.5)<.21 else .947))

func init_play(grain:Texture2D):
	fx.setup(self,grove.fires,heroes+vendors+beasts,loot,grain)
	for b in beasts: life[b]=max_life(b)
	for h in heroes: strikes[h]=-2.0
	nav.region=Rect2i(-22,-15,45,32)
	nav.cell_size=Vector2(0.5,0.5)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for i in range(-22,23):
		for j in range(-15,17):
			var p:=Vector2i(i,j)
			var center:=floor_at(Vector3(i*.5,0,j*.5))
			if not grove.clear(center.x,center.z) or not in_frame(center):
				nav.set_point_solid(p)
	var layer:=CanvasLayer.new()
	add_child(layer)
	var wash:=ColorRect.new()
	wash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grade:=ShaderMaterial.new()
	grade.shader=Shader.new()
	grade.shader.code="""
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex:hint_screen_texture,filter_linear;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 c=textureLod(screen_tex,uv,0.).rgb;
	float edge=smoothstep(.07,.48,dot(uv-.5,uv-.5));
	// A restrained halo around hot coals and the brightest plate highlights.
	vec3 flare=vec3(0.);
	for(int i=0;i<8;i++){
		float a=float(i)*.785398;
		vec2 r=vec2(cos(a),sin(a))*SCREEN_PIXEL_SIZE;
		flare += max(texture(screen_tex,uv+r*4.).rgb-.69,vec3(0.));
		flare += max(texture(screen_tex,uv+r*11.).rgb-.69,vec3(0.))*.5;
	}
	c=clamp((c-.28)*1.115+.271+flare*.041,0.,1.);
	c*=1.-edge*vec3(.61,.53,.41);
	c+=vec3(.014,.023,.039)*(1.-smoothstep(.0,.34,c.g));
	COLOR=vec4(c,1.);
}
"""
	wash.material=grade
	layer.add_child(wash)
	hud=load("res://overlay.gd").new()
	hud.game=self
	layer.add_child(hud)

func max_life(b:Node3D) -> int:
	return 5 if b==beasts[0] else 2

func label_for(node:Node3D) -> String:
	if node in vendors: return VENDORS[vendors.find(node)]
	if node in loot: return THINGS[loot.find(node)]
	if node in beasts: return "牛头人" if node==beasts[0] else "恐狼"
	if node in heroes: return JOBS[heroes.find(node)]
	return ""

func say(text:String, duration=1.85):
	message=text
	message_until=seconds+duration

func choose(i:int):
	active=i
	stop()
	next_attack=seconds

func stop():
	path.clear()
	target=null
	fx.waypoint.visible=false

func flat(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func cell(p:Vector3) -> Vector2i:
	return Vector2i((flat(p)*2).round())

func move_to(p:Vector3):
	path.clear()
	fx.waypoint.visible=false
	var dest:=cell(p)
	var from:=cell(heroes[active].position)
	if not nav.is_in_boundsv(dest): return
	# Round interaction destinations away from the solid footprint of a prop.
	if nav.is_point_solid(dest):
		if target==null: return
		var best:=INF
		var around:=dest
		for x in range(-2,3):
			for y in range(-2,3):
				var cand:=dest+Vector2i(x,y)
				if not nav.is_in_boundsv(cand) or nav.is_point_solid(cand): continue
				var score:=Vector2(cand).distance_to(flat(p)*2)
				if score<best:
					around=cand
					best=score
		if best>2.5: return
		dest=around
	path=nav.get_point_path(from,dest)
	if not path.is_empty():
		path.remove_at(0)
		if target==null:
			fx.waypoint.position=floor_at(Vector3(dest.x*0.5,0,dest.y*0.5))+Vector3.UP*0.05
			fx.waypoint.visible=true

func pick_actor(screen:Vector2) -> Node3D:
	var pick:Node3D
	var best:=1.0
	for node in loot+beasts+vendors+heroes:
		if not node.visible: continue
		var size:=Vector2(0.63,1.13)
		var height:=1.18
		if node in loot:
			size=Vector2(0.51,0.59)
			height=0.0
		if node in beasts:
			size=Vector2(1.1,0.79)
			height=0.63
			if node==beasts[0]:
				size=Vector2(1.31,1.34)
				height=1.33
		var offset:Vector2=screen-cam.unproject_position(node.position+Vector3.UP*height)
		var depth:float=-cam.to_local(node.position+Vector3.UP*height).z
		var score:float=(offset*depth/(LENS*get_viewport().get_visible_rect().size.x)/size).length_squared()
		if score<best:
			best=score
			pick=node
	return pick

func ground_point(screen:Vector2) -> Vector3:
	var p:=cam.project_ray_origin(screen)
	var ray:=cam.project_ray_normal(screen)
	var point:=p-ray*(p.y/ray.y)
	return p-ray*((p.y-floor_at(point).y)/ray.y)

func _unhandled_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1,KEY_2,KEY_3: choose(event.keycode-KEY_1)
			KEY_SPACE: auto_attack()
			KEY_H: hud.visible=not hud.visible
			KEY_R: get_tree().reload_current_scene()
			KEY_ESCAPE: get_tree().quit()
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:
				var at:Vector2=event.position
				var selected:int=hud.slot_at(at) if hud.visible else -1
				if selected>=0:
					choose(selected)
					return
				var node:=pick_actor(at)
				if event.button_index==MOUSE_BUTTON_RIGHT:
					if node in beasts: engage(node)
					else: auto_attack()
				elif node in heroes:
					choose(heroes.find(node))
				elif node:
					engage(node)
				else:
					stop()
					move_to(ground_point(at))

func auto_attack():
	var best:=INF
	var nearest:Node3D
	for b in beasts:
		if not b.visible: continue
		var d:=heroes[active].position.distance_squared_to(b.position)
		if d<best:
			best=d
			nearest=b
	if nearest: engage(nearest)

# Stop beside a speaker in screen space, leaving both silhouettes visible.
func conversation_spot(npc:Node3D) -> Vector3:
	var best:=INF
	var result:=npc.position
	for x in range(-4,5):
		for z in range(-4,5):
			var tile:=cell(npc.position)+Vector2i(x,z)
			if not nav.is_in_boundsv(tile) or nav.is_point_solid(tile): continue
			var p:=floor_at(Vector3(.5*tile.x,0,.5*tile.y))
			var distance:=p.distance_to(npc.position)
			if distance<1.38 or distance>1.93: continue
			var offset:=cam.unproject_position(p)-cam.unproject_position(npc.position)
			if absf(offset.x)<get_viewport().get_visible_rect().size.x*.057: continue
			var score:=heroes[active].position.distance_to(p)+4.*absf(offset.y/offset.x)
			if score<best:
				result=p
				best=score
	return result

func engage(node:Node3D):
	stop()
	target=node
	move_to(conversation_spot(node) if node in vendors else node.position)

func react(player:Node3D):
	if not is_instance_valid(target) or not target.visible:
		stop()
		return
	var reach:float=[1.87,8.72,8.8][active] if target in beasts else 1.30
	if target in vendors:
		if not path.is_empty(): return
		reach=1.97
	var d:=target.position-player.position
	if flat(d).length()>reach:
		if path.is_empty(): move_to(target.position)
		return
	var subject:=target
	stop()
	player.rotation.y=atan2(d.x,d.z)
	if subject in vendors:
		say(VENDORS[vendors.find(subject)]+"   「"+GREET[vendors.find(subject)]+"」",3.2)
	elif subject in loot:
		collect(subject)
	elif seconds>=next_attack:
		var id:=active
		strikes[player]=seconds
		next_attack=seconds+0.49
		# Delay release until the hand has reached the casting or striking pose.
		var windup:float=[.119,.19,.245][id]
		create_tween().tween_callback(release.bind(player,subject,id)).set_delay(windup)

func release(player:Node3D,subject:Node3D,id:int):
	if not subject.visible or not player.is_inside_tree(): return
	var origin:=player.position+Vector3.UP*1.42
	if id==1:
		origin=player.get_node("Torso/Weapon").to_global(Figures.STAFF_LIGHT)
	if id==2:
		origin=player.get_node("Torso/Weapon").to_global(Figures.BOW_HAND)
	var aim:=subject.position+Vector3.UP*(1.724 if subject==beasts[0] else .701)
	fx.cast(id,origin,aim,hit.bind(subject,id))

func collect(subject:Node3D):
	say("拾取   "+label_for(subject))
	subject.hide()
	return_at[subject]=seconds+6.0
	fx.burst(subject.position,Effects.GEMS[loot.find(subject)],0.57)
	if subject==target: stop()

func hit(beast:Node3D,id:int):
	if not beast.visible: return
	fx.burst(beast.position+Vector3.UP*0.9,Effects.TONES[id],1.0)
	life[beast]-=1
	if life[beast]==0:
		beast.hide()
		return_at[beast]=seconds+5
	else:
		var body:=beast.get_node("Torso")
		body.rotation.x= -0.48
		create_tween().tween_property(body,"rotation:x",0.0,0.26)

func pose_figure(node:Node3D,index:int,distance:float):
	var t:=seconds*2.7+index*1.4
	var torso:Node3D=node.get_node("Torso")
	var stride:=0.0
	if distance>0:
		walk_phase[node]+=distance*3.56
		stride=sin(walk_phase[node])
	for leg_name in ["LeftLeg","RightLeg"]:
		var leg:Node3D=node.get_node(leg_name)
		var phase:float=walk_phase[node]+(PI if leg_name=="RightLeg" else 0.)
		var lift:=maxf(0.,cos(phase)) if distance>0 else 0.
		leg.rotation.x=-.391*sin(phase)-.363*lift if distance>0 else 0.
		leg.get_node("Knee").rotation.x=.753*lift
	torso.position.y=0.985+sin(t)*0.011+0.048*absf(stride)
	var swing:=clampf((seconds-strikes.get(node,-2.0))*2.1,0,1)
	var attack:=sin(PI*swing)
	var main:Node3D=torso.get_node("Weapon")
	var off:Node3D=torso.get_node("Offhand")
	main.rotation=Vector3(-.169*stride+.028*sin(t),0,.018*sin(t))
	off.rotation=Vector3(.251*stride+.029*cos(t),0,0)
	torso.rotation.y=.043*sin(t*.67)-.135*stride
	torso.rotation.x=.018*cos(t*.55)+absf(stride)*.069
	match index:
		0:
			# Lift the blade and sweep it forward past the shield.
			var lift:=sin(PI*minf(1.,swing*1.86))
			main.rotation.z-=.976*lift
			main.rotation.y+=1.22*attack
			torso.rotation.y+=.669*attack-.316*lift
			off.rotation.y+=.578*attack
		1:
			main.rotation.x+=.793*attack
			off.rotation.z+=.721*attack
			torso.rotation.y+=.29*attack
		2:
			# The longbow faces left in the local rest pose. Turn the bow
			# side toward the target, pull the string back and release.
			var draw:=smoothstep(.04,.514,swing)*(1.-smoothstep(.514,.602,swing))
			torso.rotation.y+=1.337*attack
			main.rotation=main.rotation.lerp(Vector3(.041,.234,-.324),attack)
			var string:Node3D=main.get_node("Bowstring")
			string.scale.x=1.+draw*6.71
			var arrow:Node3D=main.get_node("Arrow")
			arrow.visible=swing>.109 and swing<.517
			arrow.position=string.transform*(Vector3.RIGHT*Figures.NOCK)
			var pull:=main.transform*arrow.position-off.position
			var rotation_to_string:=Quaternion(Figures.DRAW_HAND.normalized(),pull.normalized())
			off.quaternion=off.quaternion.slerp(rotation_to_string,attack)
		4:
			main.rotation.x+=.327*(.4+.6*sin(t*.7))

func _process(delta:float):
	delta=minf(delta,0.08)
	seconds+=delta
	for node in return_at.keys():
		if return_at[node]<=seconds:
			node.show()
			if node in beasts: life[node]=max_life(node)
			return_at.erase(node)
	var player:=heroes[active]
	if target: react(player)
	var before:=flat(player.position)
	var stride:=0.0
	var intent:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	intent+=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var dest:=before
	if intent.length()>0.1:
		stop()
		var wanted:=before+intent.normalized().rotated(-atan2(VIEW.x,VIEW.z))*delta*4.3
		if grove.clear(wanted.x,wanted.y) and in_frame(floor_at(Vector3(wanted.x,0,wanted.y))) and not nav.is_point_solid(Vector2i((wanted*2).round())):
			dest=wanted
	elif path.size()>0:
		dest=before.move_toward(path[0],delta*4.3)
		if dest.distance_to(path[0])<0.001:
			path.remove_at(0)
			if path.is_empty(): fx.waypoint.visible=false
	if dest!=before:
		stride=dest.distance_to(before)
		player.position=floor_at(Vector3(dest.x,0,dest.y))
		player.rotation.y=lerp_angle(player.rotation.y,atan2(dest.x-before.x,dest.y-before.y),minf(delta*24,1.0))
	for j in 3:
		pose_figure(heroes[j],j,stride if j==active else 0)
		pose_figure(vendors[j],3+j,0)
	for j in 4:
		var b:=beasts[j]
		var t:=seconds*1.19+j*1.8
		b.get_node("Torso").position.y=(0.85 if j==0 else 0.51)+sin(2*t)*0.045
		if j!=0:
			b.position=origins[b]+Vector3(0.31*sin(t),0,0.207*cos(t))
			b.rotation.y=-1.0+0.265*cos(t)
			b.get_node("LeftLeg").rotation.x=0.23*sin(t*3)
			b.get_node("RightLeg").rotation.x=-0.23*sin(t*3)
		if player.position.distance_to(loot[j].position)<0.76 and loot[j].visible:
			collect(loot[j])
	grove.spring.update(seconds)
	fx.update(seconds,player,active)
	hover=pick_actor(get_viewport().get_mouse_position()) if hud.visible and not touring else null
	hud.queue_redraw()
