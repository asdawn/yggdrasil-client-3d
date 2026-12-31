extends SceneTree
## Run in a staged client with --headless --script res://tests/lastiara.gd

const Library := preload("res://assets/library.gd")
const Gems := preload("res://assets/gem_armour.gd")
const Weapon := preload("res://assets/weapon_light.gd")


func _initialize() -> void:
    call_deferred("run")


func check_mesh(mesh: Mesh, wide: Mesh, pivot: Vector3, fitted: bool) -> bool:
    var original := mesh.surface_get_arrays(0)
    var variant := wide.surface_get_arrays(0)
    if original[Mesh.ARRAY_INDEX] != variant[Mesh.ARRAY_INDEX]:
        return false
    if original[Mesh.ARRAY_BONES] != variant[Mesh.ARRAY_BONES]:
        return false
    if original[Mesh.ARRAY_WEIGHTS] != variant[Mesh.ARRAY_WEIGHTS]:
        return false
    var before: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
    var after: PackedVector3Array = variant[Mesh.ARRAY_VERTEX]
    if before.size() != after.size():
        return false
    var fixed := 0
    var extended := 0.0
    var tip := 0
    for i in before.size():
        if before[i].distance_squared_to(pivot) > before[tip].distance_squared_to(pivot):
            tip = i
        if before[i].distance_to(pivot) < 0.08:
            if not before[i].is_equal_approx(after[i]):
                return false
            fixed += 1
        extended = maxf(extended, after[i].distance_to(pivot) - before[i].distance_to(pivot))
    print("WEAPON grip vertices=", fixed, " extension=", extended)
    var axis := pivot.direction_to(before[tip])
    if fitted:
        var normals: PackedVector3Array = variant[Mesh.ARRAY_NORMAL]
        var tangents: PackedFloat32Array = variant[Mesh.ARRAY_TANGENT]
        if normals.size() != before.size() or tangents.size() != before.size() * 4:
            return false
        var error := 0.
        for i in before.size():
            var offset := before[i] - pivot
            var along := offset.dot(axis)
            if along < .105 and not before[i].is_equal_approx(after[i]):
                return false
            if along >= .105 and (along <= .18 or along >= .30):
                var expected := offset.slide(axis).length() * (1.18 if along <= .18 else 1.62)
                if absf((after[i] - pivot).slide(axis).length() - expected) > .00001:
                    return false
            var tangent := Vector3(tangents[4 * i], tangents[4 * i + 1], tangents[4 * i + 2])
            if not tangent.is_normalized() or not normals[i].is_normalized():
                return false
            error = maxf(error, absf(tangent.dot(normals[i])))
        print("WEAPON crossguard and edge widths, max tangent dot=", error)
        if error > .001:
            return false
    return fixed > 0 and extended > 0.05 and axis.dot(pivot.direction_to(after[tip])) > .99999


func check_controller(actor, sword: int, bind: Transform3D) -> bool:
    # Gameplay owns the pose and releases once at server windup, independently
    # of the GLB's longer two-cut animation. The character faces local +Z.
    var releases: Array[int] = []
    actor.released.connect(func(skill: int): releases.append(skill))
    for item in [1001001, 1021001]:
        actor.set_weapon(item)
        var vertices: PackedVector3Array = actor.main_hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        var pivot: Vector3 = actor.motion.rest_world[actor.hand].origin
        var tip := vertices[0]
        for vertex in vertices:
            if vertex.distance_squared_to(pivot) > tip.distance_squared_to(pivot):
                tip = vertex
        var clearance := INF
        actor.act("run")
        for frame in 151:
            actor._process(1. / 120.)
            var pose: Transform3D = actor.skeleton.get_bone_global_pose(sword) * bind
            for vertex in vertices:
                clearance = minf(clearance, (pose * vertex).y)
        print("CONTROLLER run ", item, " clearance=", clearance)
        if not is_finite(clearance) or clearance < .05:
            return false
        for action in ["attack", "skill"]:
            releases.clear()
            actor.act(action, .24, 606)
            actor._process(.239)
            if not releases.is_empty():
                return false
            actor._process(.0011)
            var point: Vector3 = actor.skeleton.get_bone_global_pose(sword) * bind * tip
            var head: int = actor.motion.socket.Head
            var rest: Basis = actor.motion.rest_world[head].basis
            var look: Vector3 = (actor.skeleton.get_bone_global_pose(head).basis * rest.transposed()).z
            print("CONTROLLER ", action, " ", item, " tip=", point, " facing=", look)
            if not look.is_finite() or absf(look.x) > .09 or look.z < .975:
                return false
            if releases != [606] or not point.is_finite() or absf(point.x) > .05:
                return false
            if point.z < 1.15 or point.y < .85 or point.y > 1.5:
                return false
            # The free hand guards above the elbow for a low cut, then drops
            # clear of the blade on a high skill strike.
            var elbow: Vector3 = actor.skeleton.get_bone_global_pose(actor.motion.socket.Elbow_L).origin
            var wrist: Vector3 = actor.skeleton.get_bone_global_pose(actor.motion.socket.Hand_L).origin
            if not wrist.is_finite() or wrist.z > .35 or wrist.z < .17:
                return false
            if (wrist.y - elbow.y if action == "attack" else elbow.y - wrist.y) < .03:
                return false
            actor._process(.35)
            if releases != [606]:
                return false
    return true


func check_expression(actor, body: MeshInstance3D) -> bool:
    var blink := body.find_blend_shape_by_name("Blink")
    if blink < 0:
        return true
    actor.act("idle")
    actor.motion.clock = 0.
    actor._process(1.34)
    if body.get_blend_shape_value(blink) < .95:
        return false
    # Interrupt the blink without snapping the eyes open on the same frame.
    actor.act("hurt")
    actor._process(0.)
    if body.get_blend_shape_value(blink) < .95:
        return false
    actor._process(.285)
    if body.get_blend_shape_value(blink) > .02:
        return false
    actor.act("hurt")
    actor._process(.11)
    if body.get_blend_shape_value(blink) < .95:
        return false
    actor.act("attack", .24, 609)
    actor._process(.2401)
    if body.get_blend_shape_value(blink) > .001 or not actor.motion.release_now:
        return false
    actor.act("idle")
    actor.motion.clock = .84
    actor.act("attack", .24, 610)
    actor._process(.5)
    return body.get_blend_shape_value(blink) <= .001 and actor.motion.release_now


func grip_mesh(actor, body: MeshInstance3D) -> MeshInstance3D:
    var hand := actor.find_child("SwordHand", true, false) as MeshInstance3D
    return hand if hand else body


func check_landing(actor, sword: int, bind: Transform3D, body: MeshInstance3D) -> bool:
    if not actor.landing:
        return false
    var sk: Skeleton3D = actor.skeleton
    var head := sk.find_bone("Head")
    var blink := body.find_blend_shape_by_name("Blink")
    var vertices: PackedVector3Array = actor.main_hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    actor.act("run")
    actor._process(.31)
    var prior := sk.get_bone_global_pose(head).origin
    var gap := INF
    var peak := 0.
    actor.act("death")
    for frame in 105:
        actor._process(0. if frame == 0 else 1. / 120.)
        var current := sk.get_bone_global_pose(head).origin
        peak = maxf(peak, prior.distance_to(current))
        prior = current
        var pose := sk.get_bone_global_pose(sword) * bind
        for vertex in vertices:
            gap = minf(gap, (pose * vertex).y)
    if blink >= 0 and body.get_blend_shape_value(blink) < .99:
        return false
    var grip := grip_mesh(actor, body)
    var free := grip.find_blend_shape_by_name("RelaxGrip")
    if free >= 0:
        for item in [0, 1001001, 0, 1021001]:
            actor.set_weapon(item)
            actor._process(0.)
            if not is_equal_approx(grip.get_blend_shape_value(free), 1. if item == 0 else 0.):
                return false
            if body.get_blend_shape_value(blink) < .99 or actor.main_hand.visible != (item > 0):
                return false
        print("CONTROLLER grip switches while prone, eyes closed")
    var still := sk.get_bone_global_pose(head)
    actor._process(.7)
    if still.origin.y > .23 or not still.is_equal_approx(sk.get_bone_global_pose(head)):
        return false
    if actor.release_point().y > .18 or not is_finite(gap) or gap < .03:
        return false
    var wrist := sk.find_bone("Hand_L")
    var anchor := sk.get_bone_global_pose(wrist).origin
    var frames := ceili(actor.landing.RECOVERY * 120.)
    actor.act("idle")
    for frame in frames + 5:
        actor._process(1. / 120.)
        var current := sk.get_bone_global_pose(head).origin
        peak = maxf(peak, prior.distance_to(current))
        prior = current
        if frame == 24:
            var wrist_pose := sk.get_bone_global_pose(wrist).origin
            if wrist_pose.y < .035 or wrist_pose.y > .05 or (anchor - wrist_pose).slide(Vector3.UP).length() > .005:
                return false
        if frame == frames / 2:
            var left := sk.get_bone_global_pose(sk.find_bone("Foot_L")).origin
            var right := sk.get_bone_global_pose(sk.find_bone("Foot_R")).origin
            if left.z - right.z < .02:
                return false
    print("CONTROLLER landing gap=", gap, " peak head step=", peak, " held=", still.origin.y)
    if blink >= 0 and body.get_blend_shape_value(blink) > .01:
        return false
    if not is_finite(peak) or peak > .055 or prior.y < 1.35:
        return false
    # Do not delay a new attack if the server confirms it during recovery.
    var fired: Array[int] = []
    actor.released.connect(func(skill: int): fired.append(skill))
    actor.act("death")
    actor._process(1.)
    actor.act("idle")
    actor.act("attack", .24, 607)
    actor._process(.239)
    if not fired.is_empty():
        return false
    actor._process(.0011)
    if fired != [607] or sk.get_bone_global_pose(head).origin.y <= 1.35:
        return false
    # A second fall or attack can interrupt the kneeling pose.
    for action in ["death", "attack"]:
        actor.act("death")
        actor._process(1.)
        actor.act("idle")
        actor._process(.48)
        var supported := sk.get_bone_global_pose(wrist).origin
        if sk.get_bone_pose_scale(sk.find_bone("Train")).y >= .8:
            return false
        if action == "death":
            actor.act("death")
            actor._process(0.)
            if sk.get_bone_global_pose(wrist).origin.distance_to(supported) > .001:
                return false
            actor._process(1.)
        else:
            actor.act("attack", .24, 608)
            actor._process(.239)
            if fired != [607]:
                return false
            actor._process(.0011)
        for name in ["Train", "Hem"]:
            if not sk.get_bone_pose_scale(sk.find_bone(name)).is_equal_approx(Vector3.ONE):
                return false
    return fired == [607, 608]


func check_planted(actor, soles: Dictionary) -> bool:
    var sk: Skeleton3D = actor.skeleton
    var hip := sk.find_bone("Hips")
    actor.act("idle")
    actor._process(.4)
    var upright := sk.get_bone_global_pose(hip).origin.y
    var anchors := {}
    for bone in soles:
        anchors[bone] = sk.get_bone_global_pose(bone)
    for clip in ["attack", "skill", "hurt"]:
        actor.act(clip)
        var slide := 0.
        var sink := 0.
        for frame in 121:
            actor._process(1. / 120.)
            sink = maxf(sink, upright - sk.get_bone_global_pose(hip).origin.y)
            for bone in soles:
                var foot := sk.get_bone_global_pose(bone)
                var anchor: Transform3D = anchors[bone]
                for vertex in soles[bone]:
                    var offset: Vector3 = foot * vertex - anchor * vertex
                    slide = maxf(slide, offset.slide(Vector3.UP).length())
        print("CONTROLLER planted ", clip, " slide=", slide, " hip drop=", sink)
        if not is_finite(slide) or slide > .001 or not is_finite(sink) or sink < .012 or sink > .055:
            return false
    return true


func check_boots(actor, body: MeshInstance3D) -> bool:
    if not actor.footing:
        return false
    # Check every rigid sole vertex, independently of the runtime subset.
    var arrays := body.mesh.surface_get_arrays(0)
    var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
    var soles := {}
    for i in points.size():
        if points[i].y >= .025:
            continue
        var slot := bones[4 * i]
        var joint := body.skin.get_bind_bone(slot)
        if joint < 0:
            joint = actor.skeleton.find_bone(body.skin.get_bind_name(slot))
        if joint not in [actor.motion.socket.Foot_R, actor.motion.socket.Foot_L] or weights[4 * i] < .9999:
            return false
        if not soles.has(joint):
            soles[joint] = []
        soles[joint].append(body.skin.get_bind_pose(slot) * points[i])
    if soles.size() != 2:
        return false
    for clip in ["idle", "walk", "run", "hurt", "attack", "skill"]:
        actor.act(clip)
        var low := INF
        var high := -INF
        for frame in (241 if clip == "idle" else 121):
            actor._process(1. / 120.)
            var height := INF
            for bone in soles:
                var foot: Transform3D = actor.skeleton.get_bone_global_pose(bone)
                for vertex in soles[bone]:
                    height = minf(height, (foot * vertex).y)
            low = minf(low, height)
            high = maxf(high, height)
            var grip: Transform3D = actor.skeleton.get_bone_global_pose(actor.hand)
            if not actor.skeleton.to_global(grip.origin).is_equal_approx(actor.release_point()):
                return false
        print("CONTROLLER soles ", clip, " ", low, "..", high)
        if not is_finite(low) or low < -.0005 or high > .0015:
            return false
    return check_planted(actor, soles)


func check_actors(a, b) -> bool:
    if not a.main_hand or not a.fixed_armour or not b.main_hand or not b.fixed_armour:
        return false
    if a.main_hand.name != "Longsword" or a.fixed_armour.name != "Costume":
        return false
    var body := a.find_child("Lastiara", true, false) as MeshInstance3D
    if not body:
        return false
    var original: Mesh = a.main_hand.mesh
    if b.main_hand.mesh != original:
        return false
    var extras: Variant = b.main_hand.get_meta("extras", {})
    var standard := Vector3(-.42, -.57, .74).normalized()
    for data in [{}, {"blade_axis": [0, 0, 0]}, {"blade_axis": ["x", 1, 0]}]:
        b.main_hand.set_meta("extras", data)
        if not b.sword_axis().is_equal_approx(standard) or not b.sword_axis(false).is_zero_approx():
            return false
    b.main_hand.set_meta("extras", extras)
    a.set_weapon(0)
    if a.main_hand.visible or not b.main_hand.visible or not a.fixed_armour.visible or not body.visible:
        return false
    var grip := grip_mesh(a, body)
    var free := grip.find_blend_shape_by_name("RelaxGrip")
    if grip != body:
        var topology := Vector2i(grip.mesh.surface_get_array_len(0), grip.mesh.surface_get_array_index_len(0) / 3)
        if free != 0 or topology not in [Vector2i(329, 492), Vector2i(1012, 1728)]:
            return false
    if free >= 0:
        if a.sword_hand != grip or not b.sword_hand or not is_equal_approx(grip.get_blend_shape_value(free), 1.):
            return false
        if not is_zero_approx(b.sword_hand.get_blend_shape_value(free)):
            return false
    a.set_weapon(1021001)
    if free >= 0 and not is_zero_approx(grip.get_blend_shape_value(free)):
        return false
    var wide: Mesh = a.main_hand.mesh
    if not a.main_hand.visible or wide == original or b.main_hand.mesh != original:
        return false
    if not check_mesh(original, wide, a.motion.rest_world[a.hand].origin, a.motion.fitted_sword):
        return false
    var colors := []
    for i in 16:
        colors.append(Color.from_hsv(i / 16.0, .5, 1.))
    Weapon.apply(a.main_hand, 3, 9, Color.WHITE, colors[9], false)
    Gems.apply(a, [0, 6, 0, 0, 0, 0], colors, false)
    if not a.main_hand.material_overlay or not a.fixed_armour.get_active_material(0).next_pass:
        return false
    if b.main_hand.material_overlay or b.fixed_armour.get_active_material(0).next_pass:
        return false
    if body.material_overlay or body.get_active_material(0).next_pass:
        return false
    Weapon.apply(a.main_hand, 1, 0, Color.WHITE, colors[0], true)
    Gems.apply(a, [0, 0, 0, 0, 0, 0], colors, true)
    a.set_weapon(1001001)
    if a.main_hand.mesh != original or a.main_hand.material_overlay or a.fixed_armour.get_active_material(0).next_pass:
        return false
    # Exercise the existing controller independently. It owns the bones
    # during play, so do not advance imported clips at the same time.
    var palm: Transform3D = a.skeleton.get_bone_global_pose(a.hand)
    a.strike()
    a._process(.25)
    var moved: Transform3D = a.skeleton.get_bone_global_pose(a.hand)
    if not moved.is_finite() or moved.is_equal_approx(palm):
        return false
    var player := a.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
    if player.is_playing():
        return false
    a.set_weapon(1021001)
    var sword: int = a.skeleton.find_bone("Sword")
    if sword < 0 or not a.main_hand.skin:
        return false
    var rest: Transform3D = a.skeleton.get_bone_rest(sword)
    var arrays := wide.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
    var index := bones[0]
    var skin: Skin = a.main_hand.skin
    if skin.get_bind_bone(index) != sword and skin.get_bind_name(index) != "Sword":
        return false
    var bind := skin.get_bind_pose(index)
    for i in vertices.size():
        if bones[4 * i] != index or not is_equal_approx(weights[4 * i], 1.):
            return false
    if not a.sword_axis(false).is_zero_approx():
        if not a.motion.fitted_sword or not check_controller(a, sword, bind):
            return false
        if not check_landing(a, sword, bind, body) or player.is_playing():
            return false
        if not check_boots(a, body) or not check_expression(a, body) or player.is_playing():
            return false
    for clip in ["idle", "walk", "run", "attack", "hit", "death"]:
        player.play(clip)
        var samples := roundi(player.current_animation_length * 120.)
        if samples < 1:
            return false
        var gap := INF
        for frame in samples + 1:
            player.seek(player.current_animation_length * frame / samples, true)
            var hold: Transform3D = a.skeleton.get_bone_global_pose(a.hand) * rest
            if not hold.is_equal_approx(a.skeleton.get_bone_global_pose(sword)):
                return false
            if a.main_hand.mesh != wide or b.main_hand.mesh != original:
                return false
            # All blade vertices have a single rigid Sword influence.
            var pose := hold * bind
            for point in vertices:
                gap = minf(gap, (pose * point).y)
        print("WIDE ", clip, " samples=", samples + 1, " clearance=", gap)
        if not is_finite(gap) or gap < .03:
            return false
    return true


func run() -> void:
    var library := Library.new()
    var actors := []
    for i in 2:
        var actor = library.make(library.player_key(90, 2))
        if not actor or not actor.has_method("set_weapon") or not actor.motion.fitted_sword or not actor.sword_hand or not actor.locomotion:
            push_error("R99 is not the active default")
            quit(1)
            return
        root.add_child(actor)
        actor.set_process(false)
        actors.append(actor)
    if not check_actors(actors[0], actors[1]):
        push_error("Equipment check failed")
        quit(1)
        return
    print("R99 EQUIPMENT PASS")
    quit()
