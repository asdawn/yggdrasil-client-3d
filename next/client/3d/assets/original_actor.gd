extends Node3D
## Drive the original GLB in its own rest pose. Keep both skin weights and
## accessory bones, including the opposite bow hand of the original archer.
signal released(skill: int)
const Bow = preload("res://assets/ranger_bow.gd")
var armour := preload("res://assets/armour.gd").new()
var attire := preload("res://assets/attire_view.gd").new()
var foundation:MeshInstance3D
var fitted:Dictionary={}
var town_clothes:Dictionary={}
var field_clothes:Dictionary={}
var cuts:=preload("res://assets/outfit_cuts.gd").new()
var landing
var footing
var locomotion
var moving := false
var running := false
var skeleton: Skeleton3D
var motion = preload("res://assets/humanoid.gd").new()
var hand: int
var finishes := 0
var main_hand: MeshInstance3D
var off_default: MeshInstance3D
var off_seal: MeshInstance3D
var off_hand: MeshInstance3D:
	get: return off_seal if off_seal and off_seal.visible else off_default
var hands: MeshInstance3D
var sword_hand: MeshInstance3D
var grip_target := -1
var variants := {}
var span := 1.0
var fixed_armour: MeshInstance3D
const STOCK_SLOTS := {"StockTorso":4,"StockBracers":5,"StockTassets":6,"StockKnees":7}
var stock := {}
var styles: Dictionary:
	get: return armour.styles
var string_hand: MeshInstance3D
var longbow: MeshInstance3D
var string_parts: Array[MeshInstance3D] = []

func setup(visual: Node3D, role: String, native_steps:=false) -> bool:
	var rigs := visual.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1:
		return false
	skeleton = rigs[0]
	if not motion.bind(skeleton,[],role,1.0):
		return false
	for player in visual.find_children("*","AnimationPlayer",true,false):
		player.autoplay = ""
		player.stop()
	skeleton.reset_bone_poses()
	hand = motion.socket.get("BowGrip",motion.socket.Hand_L if motion.legend_id==38 else motion.socket.Hand_R)
	finishes = preload("res://assets/finish.gd").apply(visual)
	for part in visual.find_children("*","MeshInstance3D",true,false):
		if part.name=="Foundation":
			foundation=part
		elif part.name=="BattleHem":
			cuts.hem=part
			part.visible=false
		elif String(part.name).begins_with("Cut"):
			cuts.register(part)
		elif part.name in ["TownTunic","TownSkirt"]:
			town_clothes[4 if part.name=="TownTunic" else 6]=part
			part.visible=true
		elif part.name in ["FieldTunic","FieldSkirt"]:
			field_clothes[4 if part.name=="FieldTunic" else 6]=part
			part.visible=false
		elif part.name in ["SilkPlate","HipPlate"]:
			fitted[4 if part.name=="SilkPlate" else 6]=part
			part.visible=false
		elif STOCK_SLOTS.has(String(part.name)):
			stock[STOCK_SLOTS[String(part.name)]]=part
		elif part.name in ["Hands","BowHand"]:
			hands=part
			motion.gripping=true
			# The bow hand can cross its whole bind AABB in a single frame.
			if part.name=="BowHand":
				part.extra_cull_margin=.86
		elif part.name=="StringHand":
			string_hand=part
		elif part.name=="OffSeal":
			off_seal=part
			off_seal.visible=false
		elif part.name in ["OffHand","Quiver"]:
			off_default=part
			motion.supporting=true
		elif part.name=="MainHand" or (role=="lastiara" and part.name=="Longsword"):
			main_hand = part
		elif role=="lastiara" and part.name=="Costume":
			fixed_armour = part
		elif role=="lastiara" and part.name in ["Lastiara","SwordHand"]:
			# Earlier exports either share this morph with the face or lack it.
			var target: int=part.find_blend_shape_by_name("RelaxGrip")
			if target>=0:
				grip_target=target
				sword_hand=part
	if role=="lastiara" and main_hand and main_hand.name=="Longsword":
		motion.fitted_sword=not sword_axis(false).is_zero_approx()
		if motion.fitted_sword:
			var fall = preload("res://assets/lastiara_fall.gd").new()
			if fall.bind(visual,skeleton):
				landing = fall
				var boots = preload("res://assets/lastiara_boots.gd").new()
				if fall.face and boots.bind(fall.face,motion):
					footing = boots
					if native_steps:
						var steps=preload("res://assets/lastiara_motion.gd").new()
						if steps.bind(visual,skeleton):
							locomotion=steps
	armour.split_skirt=stock.has(6)
	if motion.socket.has("BowGrip"):
		setup_string(visual)
		main_hand = longbow
	add_child(visual)
	motion.pose(skeleton,get_meta("vault",0.),get_meta("brace",0.))
	return true

# Replace only the taut string of the original skinned longbow. Its two
# endpoints remain on the limbs, while the nocking point follows the fingers.
func setup_string(visual: Node3D) -> void:
	for model in visual.find_children("*","MeshInstance3D",true,false):
		if not "longbow" in model.name.to_lower() and not "longbow" in model.mesh.resource_name.to_lower():
			continue
		for i in model.mesh.get_surface_count():
			var base = model.get_active_material(i)
			if base==null or base.resource_name.to_lower()!="silk":
				continue
			longbow = model
			longbow.mesh=Bow.flexible(longbow.mesh,motion.rest_world[hand].origin,1.)
			var hidden := StandardMaterial3D.new()
			hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hidden.albedo_color = Color.TRANSPARENT
			model.set_surface_override_material(i,hidden)
			for k in 3:
				var part := MeshInstance3D.new()
				if k==2:
					part.mesh=Bow.shaft()
					part.visible=false
				else:
					var shape := CylinderMesh.new()
					shape.radial_segments = 6
					shape.top_radius = .002
					shape.bottom_radius = shape.top_radius
					shape.height = 1
					var mat := StandardMaterial3D.new()
					mat.albedo_color = Color("ecce95")
					shape.material = mat
					part.mesh = shape
				skeleton.add_child(part)
				string_parts.append(part)
			return

func segment(part: MeshInstance3D,a: Vector3,b: Vector3) -> void:
	part.position = (a+b)*.5
	part.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	part.scale = Vector3(1,maxf(.001,a.distance_to(b)),1)

func weapon_mesh() -> MeshInstance3D:
	return main_hand

# A sword may carry its rest-space direction from the hand to the tip.
# Resizing along a different axis bends the blade away from the guard.
func sword_axis(use_default:=true) -> Vector3:
	var standard:=Vector3(-.42,-.57,.74).normalized() if use_default else Vector3.ZERO
	var extra: Variant=main_hand.get_meta("extras",{})
	if not extra is Dictionary or not extra.get("blade_axis") is Array:
		return standard
	var xyz: Array=extra.blade_axis
	if xyz.size()!=3:
		return standard
	for value in xyz:
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT]:
			return standard
	var axis:=Vector3(xyz[0],xyz[1],xyz[2]).normalized()
	return axis if axis.is_finite() and not axis.is_zero_approx() else standard

# Keep the original skin, material order and hand pivot. Variants are built
# once per actor, never by editing the shared GLB.
func weapon_variant(family: int) -> Mesh:
	if variants.is_empty():
		variants[0]=main_hand.mesh
	if variants.has(family):
		return variants[family]
	var original: Mesh=variants[0]
	var axis: Vector3=motion.DOWN.normalized() if longbow else sword_axis()
	var grip: Vector3=motion.rest_world[hand].origin
	var length_scale := span if longbow else 1.18
	var width_scale := 1. if longbow else 1.62
	var fitted: bool=motion.fitted_sword and not longbow
	var shaped := ArrayMesh.new()
	for i in original.get_surface_count():
		var arrays := original.surface_get_arrays(i)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var tangents := PackedFloat32Array()
		if fitted and arrays[Mesh.ARRAY_TANGENT]!=null:
			tangents=arrays[Mesh.ARRAY_TANGENT]
		for j in vertices.size():
			var offset := vertices[j]-grip
			var along := offset.dot(axis)
			if not longbow and along<.105:
				continue
			var pivot := 0. if longbow else .105
			var radial := offset-axis*along
			var width := width_scale
			var slope := 0.
			if fitted:
				# Keep the inset stones and crossguard in proportion. Flare
				# the blade from the end of the guard to the cutting edge.
				var phase := clampf((along-.18)/.12,0.,1.)
				width=lerpf(length_scale,width_scale,smoothstep(0.,1.,phase))
				slope=(width_scale-length_scale)*6.*phase*(1.-phase)/.12
			vertices[j]=grip+axis*(pivot+(along-pivot)*length_scale)+radial*width
			if j<normals.size():
				var n := normals[j]
				var axial := axis*n.dot(axis)
				var across := (n-axial)/width
				# Normals take the inverse transpose of the taper. Tangents
				# follow the surface, retaining the original UV handedness.
				if slope!=0.:
					axial-=axis*(slope*radial.dot(across))
				normals[j]=(axial/length_scale+across).normalized()
			var k := j*4
			if k+3<tangents.size():
				var tangent := Vector3(tangents[k],tangents[k+1],tangents[k+2])
				var rise := tangent.dot(axis)
				tangent=((tangent-axis*rise)*width+(axis*length_scale+radial*slope)*rise).normalized()
				for component in 3:
					tangents[k+component]=tangent[component]
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		if not tangents.is_empty():
			arrays[Mesh.ARRAY_TANGENT]=tangents
		shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		shaped.surface_set_material(i,original.surface_get_material(i))
	if longbow:
		shaped=Bow.flexible(shaped,grip,span)
	variants[family]=shaped
	return shaped

func set_weapon(tpl: int) -> void:
	if hands:
		motion.gripping=tpl>0
		hands.set_blend_shape_value(0,0. if tpl>0 else 1.)
	if sword_hand:
		sword_hand.set_blend_shape_value(grip_target,0. if tpl>0 else 1.)
	if main_hand:
		if motion.legend_id:
			motion.gripping=tpl>0
		main_hand.visible = tpl>0
		var family := 1023 if tpl==1074040 else int({1201:1002,1203:1003,1204:1021,1205:1022,1206:1004,1207:1003,1210:1001,1211:1005,1212:1001}.get(tpl/1000,tpl/1000))
		if longbow:
			span=1.16 if family==1023 else (.78 if family==1022 else 1.)
			main_hand.mesh=weapon_variant(family if family in [1022,1023] else 0)
		elif family==1021 or not variants.is_empty():
			main_hand.mesh=weapon_variant(1021 if family==1021 else 0)
	if longbow:
		longbow.visible = tpl>0
		for part in string_parts:
			part.visible = tpl>0
		draw_string()

func set_offhand(tpl: int) -> void:
	if not off_default:
		return
	motion.supporting=tpl>0
	if off_seal:
		off_seal.visible=tpl/1000==1016
	off_default.visible=motion.supporting and not (off_seal and off_seal.visible)
	if hands and hands.get_blend_shape_count()>1:
		hands.set_blend_shape_value(1,0. if motion.supporting else 1.)

func draw_string() -> void:
	if string_hand:
		var hook:=0.
		if longbow and longbow.visible and motion.state in ["attack","skill"]:
			var phase: float=motion.progress()
			hook=smoothstep(.19,.30,phase)*(1.-smoothstep(motion.LOOSE,.69,phase))
		if not is_equal_approx(string_hand.get_blend_shape_value(0),hook):
			string_hand.set_blend_shape_value(0,hook)
	if not longbow or not longbow.visible:
		return
	var grip: Transform3D = motion.globals[hand]
	var axes: Basis = grip.basis*motion.bow_axes()
	longbow.set_blend_shape_value(0,motion.draw)
	var nock: Vector3 = grip.origin+axes*motion.nock_offset(motion.draw)
	for i in 2:
		var tip: Vector3=grip.origin+axes*Bow.tip(span,1. if i else -1.,motion.draw)
		segment(string_parts[i],tip,nock)
	var arrow := string_parts[2]
	arrow.visible = motion.progress()>=.30 and motion.pending_release
	if arrow.visible:
		var shelf: Vector3 = grip.origin+axes*motion.arrow_rest()
		segment(arrow,nock,nock+nock.direction_to(shelf)*Bow.LENGTH)

var cloth_ready:=false

func dress(slot: int,style: int) -> bool:
	var changed:bool=styles.get(slot,-1)!=style
	if not armour.equip(skeleton,motion,slot,style):
		return false
	# Ordinary clothes and the close-fitting support fabric share the same rig.
	# Chest and leg equipment replace only their own portion of the outfit.
	if town_clothes.has(slot) and field_clothes.has(slot):
		town_clothes[slot].visible=style==0
		field_clothes[slot].visible=style>0
	if fitted.has(slot):
		if changed:
			cuts.remove(slot)
			if slot==6 and cuts.hem:
				cuts.hem.visible=style>0
			fitted[slot].material_override=null
			attire.signature.clear()
		fitted[slot].visible=style>0
		if style>0:
			for joint in armour.JOINTS[slot]:
				if joint not in ["Arm_L","Arm_R"]:
					armour.mounts[joint].visible=false
	if stock.has(slot):
		stock[slot].visible=false
	if slot==4:
		if foundation and is_instance_valid(armour.underlayer):
			# The fitted layer is already skinned.
			armour.underlayer.get_child(0).visible=false
		if not cloth_ready:
			armour.Cloth.prepare(self,armour.wearer)
			cloth_ready=true
		if fixed_armour:
			fixed_armour.visible=false
	return true

func strike() -> void:
	act("attack")

func act(clip: String, windup := 0.0, skill := 0) -> void:
	motion.play(clip,windup,skill)
	if clip in ["idle","walk","run"]:
		moving = motion.moving
		running = motion.running

func release_point() -> Vector3:
	if longbow and longbow.visible:
		var grip: Transform3D=motion.globals[hand]
		var center: Vector3=motion.arrow_rest()
		center.y=Bow.LENGTH*.5-motion.BRACE_HEIGHT-motion.PULL
		return skeleton.to_global(grip.origin+grip.basis*motion.bow_axes()*center)
	if main_hand and main_hand.visible and motion.socket.has("SpellFocus"):
		return skeleton.to_global(motion.globals[motion.socket.SpellFocus].origin)
	return skeleton.to_global(motion.globals[hand].origin)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	motion.moving = moving
	motion.running = running
	motion.advance(delta)
	# Traversal changes each frame, after setup. Update the rig before its gear.
	var vault: float = get_meta("vault",0.)
	var brace: float = get_meta("brace",0.)
	if landing and landing.pose(self,delta,vault,brace):
		if locomotion:
			locomotion.reset()
	elif locomotion:
		locomotion.pose(self,delta,vault,brace)
	else:
		motion.pose(skeleton,vault,brace)
	if footing:
		footing.apply(skeleton,motion,maxf(vault,brace),landing,locomotion!=null and (locomotion.amount>0. or not locomotion.source.is_empty()))
	armour.update(motion)
	attire.update(self,delta)
	draw_string()
	if motion.release_now:
		released.emit(motion.skill_id)
