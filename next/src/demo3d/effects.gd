extends "res://sculpt.gd"

const AMBER:=Color("daac63")
const AQUA:=Color("89f5ff")
const MINT:=Color("aabe8d")
const TONES:=[AMBER,AQUA,MINT]
const GEMS:=[Color("e7582d"),Color("83bcce"),Color("efdca8"),Color("d5a657")]
var plain:=StandardMaterial3D.new()
var root:Node3D
var halos:=[]
var fires:= []
var circle_node:Node3D
var waypoint:Node3D
var dots:MeshInstance3D
var blob_tex: GradientTexture2D

func _init():
	rng.seed=2026
	plain.vertex_color_use_as_albedo=true
	plain.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.cull_mode=BaseMaterial3D.CULL_DISABLED
	blob_tex=GradientTexture2D.new()
	blob_tex.width=96
	blob_tex.height=96
	blob_tex.fill=GradientTexture2D.FILL_RADIAL
	blob_tex.fill_from=Vector2(0.5,0.5)
	blob_tex.fill_to=Vector2(1,0.5)
	var ramp:=Gradient.new()
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.48),Color(1,1,1,0.11),Color(1,1,1,0)])
	ramp.offsets=PackedFloat32Array([0,0.26,0.61,1])
	blob_tex.gradient=ramp

func glow(parent:Node3D, where:Vector3, size:float, tint:Color, ground=false) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh2:=QuadMesh.new()
	mesh2.size=Vector2.ONE*size
	node.mesh=mesh2
	node.position=where
	parent.add_child(node)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test=false
	mat.albedo_texture=blob_tex
	mat.albedo_color=tint
	if ground:
		node.rotation.x=-PI/2
	else:
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func lit(node:Node3D,title:String) -> MeshInstance3D:
	var result:=bake(node,title,plain)
	result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result

func spark(p:Vector3,s:float):
	gem(p,Vector3(s,s*2.,s),Color.WHITE,4,2)

func setup(world:Node3D, braziers:Array, actors:Array, drops:Array, grain:Texture2D):
	root=world
	for player in actors:
		glow(player,Y*0.035,2.20 if player==actors[6] else 1.64,Color(0.06,0.028,0.061,0.85),true)
	for j in drops.size():
		var item:Node3D=drops[j]
		var color:Color=GEMS[j]
		var halo:=glow(item,Z*.03,.96,Color(color,.37))
		halos.append(halo)
		glow(item,Y*.081+Z*.128,.33,Color(color,.33))
	var orb:=preload("res://figures.gd").STAFF_LIGHT
	glow(actors[1].get_node("Torso/Weapon"),orb+Z*.08,.962,Color(AQUA,.633))
	var hand:=Vector3(.206,-.114,.322)
	gem(hand,Vector3(.034,.052,.034),Color("baddee"),7,3)
	for j in 8:
		var a:float=j*TAU/8
		spark(hand+Vector3(.113*cos(a),.062*sin(2*a),.114*sin(a)),.008)
	lit(actors[1].get_node("Torso/Offhand"),"Frost")
	glow(actors[1].get_node("Torso/Offhand"),hand,.69,Color(.25,.49,.8,.71))
	for j in range(7,actors.size()):
		for d in [-1,1]:
			glow(actors[j].get_node("Torso"),Vector3(.113*d,.35,.89),.185,Color(1.,.275,.039,.48))
	var flame:=ShaderMaterial.new()
	flame.shader=preload("res://ember.gdshader")
	flame.set_shader_parameter("grain",grain)
	for p in braziers:
		var fire:=Node3D.new()
		root.add_child(fire)
		fire.position=p
		var tongue:=glow(fire,Y*.51,1.19,Color.WHITE)
		tongue.material_override=flame
		glow(fire,Y*.29+Z*.12,3.41,Color(1,.324,.046,.74))
		var light:=OmniLight3D.new()
		light.omni_range=5.23
		light.omni_attenuation=1.43
		light.light_color=Color("ff8133")
		light.light_energy=3.04
		fire.add_child(light)
		light.position=Y*.04+Z*.28
		fires.append(fire)
	# Cool spill from the gate contrasts with firelight in the courtyard.
	glow(root,Vector3(0,1.79,-9.731),7.138,Color(.16,.46,.64,.446))
	glow(root,Vector3(0,.762,-8.3),5.32,Color(.211,.53,.719,.221))
	# Fine, open-work seal under the selected actor.
	ring(O,.732,.013,Color.WHITE,72)
	ring(O,.613,.009,Color.WHITE,72)
	for j in 24:
		var d:=Vector3(cos(PI*j/12),0,sin(PI*j/12))
		var perp:=d.cross(Y)
		tri(d*.684-perp*.024,d*.684+perp*.024,d*(.841 if j%6==0 else .632),Color.WHITE)
	circle_node=lit(root,"Compass")
	circle_node.material_override=plain.duplicate()
	ring(O,0.36,0.042,Color("fffac0"))
	ring(O,0.23,0.034,Color("fffac0"))
	waypoint=lit(root,"Destination")
	waypoint.visible=false
	# Batched motes animated in the vertex shader.
	for j in 260:
		var pos:=Vector3(rand(-14,14),rand(0.3,4.6),rand(-9,10))
		var r:=rand(.005,.018)
		gem(pos,Vector3(r,r*1.6,r),Color("ffe88a"),4,2)
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex(){
	float p = float(VERTEX_ID/24)*0.17;
	VERTEX.xz += vec2(0.54*sin(TIME*0.78+p),0.31*cos(TIME+p));
	VERTEX.y += 0.52*sin(TIME*0.94+2.1*p);
	COLOR.a = pow(0.5 + 0.5*sin(TIME*1.85+p*7.3),3.0);
}
void fragment(){ALBEDO=vec3(1.,.72,.39); ALPHA=COLOR.a;}
"""
	dots=bake(root,"Drifting embers",mat)
	dots.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update(time:float, hero:Node3D, job:int):
	circle_node.position=hero.position+Y*0.043
	circle_node.material_override.albedo_color=TONES[job]*(.76+.108*sin(time*3))
	circle_node.rotation.y=time*0.33
	waypoint.scale=Vector3.ONE*(0.88+0.16*sin(time*8))
	for j in fires.size():
		fires[j].scale.y=0.98+0.14*sin(time*11+j)+0.1*cos(time*17+j)
	for j in halos.size():
		halos[j].scale=Vector3.ONE*(0.94+0.18*sin(time*3.8+j))

func burst(where:Vector3, tint:Color, magnitude:float):
	var flash:=glow(root,where,2.7*magnitude,Color(tint,0.96))
	var tw:=root.create_tween()
	tw.tween_property(flash,"scale",Vector3.ZERO,0.42)
	tw.tween_callback(flash.queue_free)
	for j in 16:
		var p:=Vector3(rand(-1,1),rand(-0.65,1.2),rand(-1,1)).normalized()
		rod(p*0.6,p*rand(0.9,1.75),rand(0.027,0.071),0,tint.lerp(Color.WHITE,rand(0.0,0.75)),4)
	var shards:=lit(root,"Sparks")
	shards.position=where
	shards.scale=Vector3.ONE*0.11
	tw=root.create_tween()
	tw.tween_property(shards,"scale",Vector3.ONE*magnitude,0.126)
	tw.tween_property(shards,"scale",Vector3.ZERO,0.154)
	tw.tween_callback(shards.queue_free)

func cast(job:int, origin:Vector3, target:Vector3, impact:Callable):
	var shade:Color=TONES[job]
	if job==0:
		# Crescent and its hot edge, in the horizontal swing plane.
		for j in 28:
			var a:=float(j)/28
			var b:=(j+1.0)/28
			var dir1:=Z.rotated(Y,a*2.84-1.45)
			var dir2:=Z.rotated(Y,b*2.84-1.45)
			var radius:=1.916
			var w1:=0.118*sin(a*PI)
			var w2:=0.118*sin(b*PI)
			quad(dir1*radius,dir1*(radius-w1),dir2*(radius-w2),dir2*radius,shade)
			rod(dir1*radius,dir2*radius,0.013,0.013,Color.WHITE,4)
		var slash:=lit(root,"Solar slash")
		slash.position=origin
		slash.rotation.y=atan2(target.x-origin.x,target.z-origin.z)
		slash.rotation.z=-0.36
		slash.scale=Vector3.ONE*0.36
		var tw:=root.create_tween()
		tw.tween_property(slash,"scale",Vector3.ONE,0.108)
		tw.tween_callback(impact)
		tw.tween_property(slash,"scale",Vector3.ONE*0.03,0.16)
		tw.tween_callback(slash.queue_free)
	else:
		var dir:=(target-origin).normalized()
		if job==1:
			rod(O,-dir*.75,.146,0,shade)
			gem(O,Vector3.ONE*0.16,Color.WHITE)
			for d in [-1,1]:
				rod(Y*d*0.12,Y*d*0.22-dir*0.62,0.044,0,AQUA,4)
		else:
			rod(O,dir*.122,.042,0,Color.WHITE,4)
			rod(O,-dir*.97,.014,.014,Color("c0935c"),6)
			rod(-dir*.81,-dir*.974,.034,.025,Color("eacc9d"),4)
		var bolt:=lit(root,"Bolt")
		bolt.position=origin
		glow(bolt,O,1.86 if job==1 else .63,Color(shade,.813))
		var tw:=root.create_tween()
		tw.tween_property(bolt,"position",target,clampf(target.distance_to(origin)/17.0,0.16,0.55))
		tw.tween_callback(impact)
		tw.tween_callback(bolt.queue_free)
