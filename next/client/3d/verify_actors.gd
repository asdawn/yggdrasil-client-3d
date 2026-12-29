extends SceneTree

var releases := []
var tested := 0

func _initialize() -> void:
	create_timer(20).timeout.connect(func(): quit(1))
	run.call_deferred()

func check_stance(actor,id: String) -> void:
	var rig=actor.motion
	assert(rig.starter==id and rig.stance)
	var left: int=rig.socket.Foot_L
	var right: int=rig.socket.Foot_R
	actor.act("idle")
	rig.gait=0.
	rig.pose(actor.skeleton)
	var feet: Array=rig.globals.duplicate()
	assert(absf(feet[left].origin.z-feet[right].origin.z)>.12)
	for i in [left,right]:
		assert(is_equal_approx(feet[i].origin.y,rig.rest_world[i].origin.y))
		assert(feet[i].basis.y.is_equal_approx(Vector3.UP))
	for clip in ["idle","attack","skill"]:
		actor.act(clip)
		for frame in range(17):
			rig.clock=frame*.21
			rig.elapsed=rig.duration*frame/16.
			rig.pose(actor.skeleton)
			if clip=="idle":
				var palm: Transform3D=rig.globals[rig.socket.Hand_R]
				if id in ["paladin","swordswoman"]:
					var tip:=palm*(Vector3(-.42,-.57,.74).normalized()*.892)
					assert(tip.y>.14 and tip.y<.34)
				elif rig.role=="mage":
					var shaft:=palm.basis*Vector3(-.141,.98,.14).normalized()
					var fore: Vector3=rig.globals[rig.socket.Elbow_R].origin.direction_to(palm.origin)
					assert(absf(shaft.dot(fore))<.25)
			for i in [left,right]:
				assert(feet[i].is_equal_approx(rig.globals[i]),id+" moving foot during "+clip)
	actor.act("idle")
	rig.clock=0.
	rig.pose(actor.skeleton)

func check_guard(actor) -> void:
	var rig=actor.motion
	# Bound the curved plate in the palm's local coordinates. Sample
	# transitions too, while the previous running stride is still blending.
	var plate:=AABB(Vector3(-.25,-.405,.09),Vector3(.592,.736,.154))
	for clip in ["idle","walk","run","attack","skill","hurt","vault","brace"]:
		actor.act("idle")
		actor.act("run" if clip in ["vault","brace"] else clip)
		for frame in 17:
			var fraction:=frame/16.
			rig.elapsed=rig.duration*fraction
			rig.gait=1. if rig.moving else 0.
			if clip in ["attack","skill"]:
				rig.gait=maxf(0.,1.-7.*fraction)
			rig.stride=TAU*fraction
			rig.clock=fraction*2.
			rig.pose(actor.skeleton,1. if clip=="vault" else 0.,1. if clip=="brace" else 0.)
			var hand: Transform3D=rig.globals[rig.socket.Hand_L]
			var elbow: Transform3D=rig.globals[rig.socket.Elbow_L]
			var face: Vector3=rig.globals[rig.socket.Head]*Vector3(0,.066,.088)
			var near:=hand.affine_inverse()*face
			assert(hand.basis.z.z>.76 and hand.basis.y.y>.6)
			assert(hand.basis.z.dot(elbow.basis.z)>.88)
			assert(near.distance_to(near.clamp(plate.position,plate.end))>.17)
	actor.act("idle")
	rig.gait=0.
	rig.clock=0.
	rig.pose(actor.skeleton)

func check_apron(actor,robe: bool) -> void:
	var rig=actor.motion
	assert(rig.socket.has("Overskirt")==robe)
	var idle: Array=rig.globals.duplicate()
	actor.act("run")
	rig.gait=1.
	for style in [1,2,3]:
		assert(actor.dress(6,style))
		for phase in range(24):
			rig.stride=TAU*phase/24.
			var vault:=1. if style==2 else 0.
			var brace:=1. if style==3 else 0.
			rig.pose(actor.skeleton,vault,brace)
			actor.armour.update(rig)
			for side in ["L","R"]:
				var fold: Transform3D=rig.globals[rig.socket["Apron_"+side]]
				var guard: Transform3D=actor.armour.mounts["Thigh_"+side].transform
				assert(guard.origin.is_equal_approx(fold.origin))
				assert(guard.basis.orthonormalized().is_equal_approx(fold.basis))
				var knee: Vector3=rig.globals[rig.socket["Knee_"+side]].origin
				# The leading knee stays behind the plane of the front panel.
				assert((fold.affine_inverse()*knee).z<.045*rig.unit)
				assert(knee.y<fold.origin.y-.17*rig.unit)
			if robe:
				assert(rig.globals[rig.socket.Overskirt].basis.y.z>0.)
	assert(actor.dress(6,0))
	assert(actor.armour.mounts.is_empty())
	actor.act("idle")
	rig.gait=0.
	rig.pose(actor.skeleton)
	for side in ["L","R"]:
		var i: int=rig.socket["Apron_"+side]
		assert(rig.globals[i].is_equal_approx(idle[i]))

func check_streamers(actor) -> void:
	var rig=actor.motion
	for clip in ["idle","run","attack","skill","hurt"]:
		actor.act(clip)
		for frame in range(16):
			rig.gait=1. if rig.moving and clip=="run" else 0.
			rig.elapsed=rig.duration*frame/16.
			rig.clock=frame*.15
			rig.stride=TAU*frame/16.
			rig.pose(actor.skeleton,1. if clip=="run" and frame>=8 else 0.)
			for side in ["L","R"]:
				var arm: Transform3D=rig.globals[rig.socket["Arm_"+side]]
				var sleeve: int=rig.socket["Sleeve_"+side]
				var top: Transform3D=rig.globals[sleeve]
				var hem: Transform3D=rig.globals[rig.socket["Fold_"+side]]
				assert(top.origin.is_equal_approx((arm*rig.rest[sleeve]).origin))
				var delta:=hem.origin-top.origin
				assert(delta.y<-.115 and delta.z<-.024)
				assert(hem.basis.is_finite() and hem.basis.y.y>.7)
	actor.act("idle")
	rig.gait=0.
	rig.clock=0.
	rig.pose(actor.skeleton)

func check_relic(actor,peer) -> void:
	var rig=actor.motion
	var book:bool=rig.starter=="moon"
	var variants: Array=[1014001] if book else [1013001,1016200]
	var hand:int=rig.socket.Hand_L
	for tpl in variants:
		var seal:bool=tpl==1016200
		var mount:int=rig.socket.ArcaneSeal if seal else rig.socket.HandRelic
		assert(rig.parents[mount]==hand)
		actor.set_offhand(tpl)
		assert(actor.off_hand.visible and actor.off_default.visible!=seal and (book or actor.off_seal.visible==seal))
		assert(peer.off_hand.visible and (book or not peer.off_seal.visible))
		for clip in ["idle","walk","run","attack","skill","hurt","vault","brace","death"]:
			actor.act("idle")
			actor.act("run" if clip in ["vault","brace"] else clip)
			for i in 17:
				var phase:=i/16.
				rig.elapsed=rig.duration*phase
				rig.gait=1. if rig.moving else 0.
				rig.stride=TAU*phase
				rig.clock=phase*2.
				var jump:=1. if clip=="vault" else 0.
				var block:=1. if clip=="brace" else 0.
				rig.pose(actor.skeleton,jump,block)
				var origin:Vector3=actor.release_point()
				var palm:Transform3D=rig.globals[hand]
				var prop:Transform3D=rig.globals[mount]
				assert(prop.is_finite() and absf(prop.basis.determinant()-1.)<.0001)
				var offset:Vector3=palm.affine_inverse()*prop.origin
				assert(absf(offset.y+.041)<.001 and absf(offset.z-.004)<.001)
				if book:
					assert(absf(offset.x+.073)<.001)
				else:
					assert(-offset.x>.17 and -offset.x<.22)
				if clip!="death":
					var face:Vector3=rig.globals[rig.socket.Head]*Vector3(0,.066,.088)
					assert(prop.origin.distance_to(face)>.32)
				actor.set_offhand(0)
				assert(not actor.off_hand.visible and (book or not actor.off_seal.visible))
				rig.pose(actor.skeleton,jump,block)
				assert(actor.release_point().distance_to(origin)<.001)
				actor.set_offhand(tpl)
	actor.act("idle")
	actor.set_offhand(variants[0])
	rig.gait=0.
	rig.clock=0.
	rig.pose(actor.skeleton)

func check_staff(actor) -> void:
	var rig=actor.motion
	var focus: int=rig.socket.SpellFocus
	assert(rig.parents[focus]==rig.socket.Hand_R)
	var offset: Vector3=rig.rest[focus].origin
	assert(offset.length()>.58 and offset.length()<.65)
	var previous: Transform3D=actor.transform
	actor.transform=Transform3D(Basis(Vector3.UP,.71),Vector3(.4,0.,-.9))*previous
	for clip in ["attack","skill"]:
		actor.act(clip)
		for i in range(13,31):
			rig.elapsed=rig.duration*i/40.
			rig.pose(actor.skeleton)
			var palm: Transform3D=rig.globals[rig.socket.Hand_R]
			var shaft:=palm.basis*offset.normalized()
			var point: Vector3=actor.skeleton.to_global(palm*offset)
			assert(actor.release_point().distance_to(point)<.001)
			var fore: Vector3=rig.globals[rig.socket.Elbow_R].origin.direction_to(palm.origin)
			var tilt:=absf(shaft.dot(fore))
			assert(tilt<.51, "staff crossed cuff at %.3f, dot %.3f" % [i/40.,tilt])
	actor.set_weapon(0)
	var wrist: Vector3=actor.skeleton.to_global(rig.globals[rig.socket.Hand_R].origin)
	assert(actor.release_point().distance_to(wrist)<.001)
	actor.set_weapon(1)
	assert(actor.release_point().distance_to(wrist)>.5)
	actor.transform=previous
	actor.act("idle")

func check_bow(actor) -> void:
	var rig=actor.motion
	if not rig.socket.has("BowGrip"):
		return
	var fingers: MeshInstance3D=actor.string_hand
	assert(fingers and fingers.skin and fingers.find_blend_shape_by_name("Hook")==0)
	var bow_hand:MeshInstance3D=actor.hands
	assert(bow_hand and bow_hand!=fingers and bow_hand.find_blend_shape_by_name("Relax")==0)
	assert(actor.stock.has(4) and actor.stock[4].mesh.get_surface_count()==3)
	for template in [1022001,1023001,1002001]:
		actor.set_weapon(0)
		assert(is_equal_approx(bow_hand.get_blend_shape_value(0),1.) and not actor.longbow.visible)
		actor.set_weapon(template)
		assert(is_zero_approx(bow_hand.get_blend_shape_value(0)) and actor.longbow.visible)
		assert(actor.longbow.get_blend_shape_count()==1)
		actor.act("attack",.40)
		var shaft: MeshInstance3D=actor.string_parts[2]
		actor._process(.15)
		assert(not shaft.visible and fingers.get_blend_shape_value(0)>0. and fingers.get_blend_shape_value(0)<1.)
		for delta in [.14,.10]:
			actor._process(delta)
			assert(is_equal_approx(fingers.get_blend_shape_value(0),1.))
			var grip: Transform3D=rig.globals[rig.socket.BowGrip]
			var wrist: Transform3D=rig.globals[rig.socket.Hand_R]
			assert(grip.is_equal_approx(wrist*rig.rest[rig.socket.BowGrip]))
			assert(shaft.visible and is_equal_approx(shaft.basis.y.length(),actor.Bow.LENGTH))
			var tail:=shaft.position-shaft.basis.y*.5
			var pin: Vector3=rig.globals[rig.socket.Hand_L]*rig.pinch(rig.draw)
			assert(pin.distance_to(tail)<.001)
			var length:=0.
			for i in 2:
				var string: Node3D=actor.string_parts[i]
				assert((string.position+string.basis.y*.5).distance_to(tail)<.001)
				length+=string.basis.y.length()
			if delta==.10:
				assert(is_equal_approx(actor.longbow.get_blend_shape_value(0),1.))
				assert(absf(length-2.*actor.Bow.TIP*actor.span)<.001)
				assert(actor.release_point().distance_to(shaft.global_position)<.001)
		actor._process(.011)
		assert(rig.release_now and not shaft.visible)
		actor._process(.025)
		assert(fingers.get_blend_shape_value(0)<.5)
		actor._process(.375)
		assert(is_zero_approx(fingers.get_blend_shape_value(0)))
		assert(not rig.release_now and is_zero_approx(actor.longbow.get_blend_shape_value(0)))

func check_actions(actor) -> void:
	actor.set_process(false)
	check_bow(actor)
	actor.released.connect(func(id): releases.append(id))
	actor.act("idle")
	actor._process(.1)
	var origin: Vector3 = actor.global_position
	var hand: Vector3 = actor.release_point()
	assert(hand.is_finite())
	for clip in ["walk","run","hurt","idle"]:
		actor.act(clip)
		actor._process(.13)
		assert(actor.motion.state==clip)
		assert(actor.release_point().distance_to(hand)>.001)
	for skill in [0,12]:
		releases.clear()
		actor.act("skill" if skill else "attack",.4,skill)
		actor._process(.39)
		assert(actor.release_point().distance_to(hand)>.09)
		assert(releases.is_empty())
		if actor.motion.role=="archer":
			var hold: int = actor.motion.socket.Hand_R
			var pull: int = actor.motion.socket.Hand_L
			var line: Vector3 = (actor.motion.globals[hold].origin-actor.motion.globals[pull].origin)/actor.motion.unit
			assert(line.z>.45 and absf(line.x)<.12 and absf(line.y)<.12)
			assert(actor.string_parts.size()==3 and actor.string_parts[2].visible)
		actor._process(.011)
		assert(releases==[skill])
		actor._process(.4)
		assert(releases==[skill] and actor.motion.state=="idle")
	actor.act("attack")
	actor.act("death")
	actor._process(2.0)
	actor.act("walk")
	assert(releases.size()==1 and actor.motion.state=="death")
	for joint in actor.motion.globals:
		assert(joint.is_finite())
	actor.act("idle")
	actor._process(.01)
	assert(actor.motion.state=="idle" and actor.global_position==origin)
	tested += 1

func run() -> void:
	var scene := preload("res://plaza.gd").new()
	root.add_child(scene)
	scene.set_physics_process(false)
	var panel = scene.wardrobe
	for role in 3:
		scene.preview(role)
		var actor = scene.simple
		assert(actor.skeleton.get_bone_count()>=24 and actor.main_hand)
		actor.set_weapon(0)
		assert(not actor.main_hand.visible)
		actor.set_weapon(1)
		assert(actor.main_hand.visible)
		for slot in range(3,8):
			for style in [1,2,3,0]:
				assert(actor.dress(slot,style))
				assert(actor.styles.get(slot,0)==style)
				for joint in actor.armour.JOINTS[slot]:
					assert(actor.armour.mounts.has(joint)==(style>0))
		assert(actor.armour.mounts.is_empty())
		assert(not actor.dress(2,1) and not actor.dress(3,4))
		check_actions(actor)
		panel.open_or_close()
		panel.cycle(4)
		panel.preview_action("run")
		panel.model._process(.1)
		assert(panel.model.motion.state=="run" and panel.model!=actor)
		assert(actor.styles.get(4,0)==0)
		print("OK ",actor.motion.role," | ",actor.skeleton.get_bone_count()," joints, 5 slots, 7 actions")
		panel.use_look.pressed.emit()
		assert(scene.simple.styles[4]==1)
		panel.close()
	for role in [2,3]:
		if role==3:
			assert(scene.swap())
		panel.open_or_close()
		var count: int = panel.LOOK_NAMES[panel.role].size()
		for i in count:
			if i>0:
				panel.change_preset()
			if role==2 and i==0:
				continue
			var model = panel.model
			assert(model.has_method("act"))
			print("OK ",panel.role," look ",i," | ",model.skeleton.get_bone_count()," joints, ",model.finishes," surfaces")
			assert(model.finishes>=4)
			for slot in range(3,8):
				for style in [1,2,3]:
					assert(model.dress(slot,style))
			assert(model.armour.mounts.size()==10)
			check_actions(model)
			for mount in model.armour.mounts.values():
				assert(mount.transform.is_finite())
			for slot in range(3,8):
				assert(model.dress(slot,0))
			assert(model.armour.mounts.is_empty())
			panel.use_look.pressed.emit()
			var field = scene.simple if role==2 else scene.detail
			assert(field.get_meta("look")==i and field!=model and field.visible)
			assert(field.skeleton.get_bone_count()==model.skeleton.get_bone_count())
		panel.close()
	assert(tested==7)
	var mentor=scene.library.make("mentor")
	assert(mentor.motion.starter=="wizard" and mentor.off_seal.visible and not mentor.off_default.visible)
	var mentor_body:=mentor.find_child("Body",true,false) as MeshInstance3D
	for key in scene.library.STARTERS.keys()+["archer","lastiara"]:
		var model = scene.library.make(key)
		var peer = scene.library.make(key)
		assert(model.skeleton!=peer.skeleton and model.main_hand.mesh==peer.main_hand.mesh,key)
		root.add_child(model)
		if key=="wizard":
			var body:=model.find_child("Body",true,false) as MeshInstance3D
			assert(body.mesh==mentor_body.mesh and model.skeleton!=mentor.skeleton)
			assert(model.off_default.visible and not model.off_seal.visible)
			for i in body.mesh.get_surface_count():
				var base:=body.get_active_material(i)
				var override:=mentor_body.get_active_material(i)
				if base.resource_name in ["linen","velvet","silk","brocade","gem"]:
					assert(base!=override and base.albedo_color!=override.albedo_color)
					assert(base.albedo_texture==override.albedo_texture)
				else:
					assert(base==override)
		if key in scene.library.STARTERS:
			assert(model.hands and model.hands.mesh==peer.hands.mesh,key)
			var dual: bool=key in ["paladin","swordswoman","assassin"]
			assert(model.hands.get_blend_shape_count()==(2 if dual else 1) and model.hands.mesh.get_blend_shape_name(0)=="Relax",key)
			if dual:
				assert(model.hands.mesh.get_blend_shape_name(1)=="RelaxLeft",key)
			model.set_weapon(0)
			assert(is_equal_approx(model.hands.get_blend_shape_value(0),1.) and not model.main_hand.visible,key)
			assert(is_zero_approx(peer.hands.get_blend_shape_value(0)),key)
			model.set_weapon(1)
			assert(is_zero_approx(model.hands.get_blend_shape_value(0)) and model.main_hand.visible,key)
			check_stance(model,key)
			if key in ["paladin","swordswoman"]:
				check_guard(model)
			if key=="moon":
				check_streamers(model)
			if key in ["wizard","moon","assassin"]:
				check_apron(model,key!="assassin")
			if key in ["wizard","moon"]:
				check_relic(model,peer)
				check_staff(model)
		if key in ["paladin","swordswoman","assassin","archer"]:
			for main in [0,1]:
				model.set_weapon(main)
				for off in [0,1]:
					model.set_offhand(off)
					assert(model.main_hand.visible==(main>0) and model.off_hand.visible==(off>0))
					if model.hands:
						assert(model.hands.get_blend_shape_value(0)==1-main)
						if key=="archer":
							assert(model.hands.get_blend_shape_count()==1 and model.string_hand!=model.hands)
						else:
							assert(model.hands.get_blend_shape_value(1)==1-off)
					assert(peer.off_hand.visible and peer.main_hand.visible)
		check_actions(model)
		var textured := false
		for part in model.find_children("*","MeshInstance3D",true,false):
			if not part.mesh is ArrayMesh:
				continue
			for i in part.mesh.get_surface_count():
				var mat = part.mesh.surface_get_material(i)
				if mat.resource_name=="brocade":
					assert(mat.albedo_texture and part.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV,key)
					textured=true
		assert(textured or not scene.library.STARTERS.has(key),key)
		model.free()
		peer.free()
	mentor.free()
	print("3D ACTORS PASS")
	quit()
