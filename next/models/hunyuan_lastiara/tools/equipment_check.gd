extends SceneTree
## Run only in a staged 3D client project with the optional equipment GLB.

const Actor := preload("res://assets/original_actor.gd")
const Gems := preload("res://assets/gem_armour.gd")
const Weapon := preload("res://assets/weapon_light.gd")
const Lod := preload("res://assets/field_lod.gd")


func _initialize() -> void:
    call_deferred("run")


func check_mesh(mesh: Mesh, wide: Mesh, pivot: Vector3) -> bool:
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
    return fixed > 0 and extended > 0.05 and axis.dot(pivot.direction_to(after[tip])) > .99999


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
        if not b.sword_axis().is_equal_approx(standard):
            return false
    b.main_hand.set_meta("extras", extras)
    a.set_weapon(0)
    if a.main_hand.visible or not b.main_hand.visible or not a.fixed_armour.visible or not body.visible:
        return false
    a.set_weapon(1021001)
    var wide: Mesh = a.main_hand.mesh
    if not a.main_hand.visible or wide == original or b.main_hand.mesh != original:
        return false
    if not check_mesh(original, wide, a.motion.rest_world[a.hand].origin):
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
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if doc.append_from_file(OS.get_cmdline_user_args()[0], state) != OK:
        quit(1)
        return
    var scene := doc.generate_scene(state)
    Lod.prepare(scene)
    var packed := PackedScene.new()
    var status := packed.pack(scene)
    scene.free()
    if status != OK:
        quit(1)
        return
    var actors := []
    for i in 2:
        var actor := Actor.new()
        if not actor.setup(packed.instantiate(), "lastiara"):
            actor.free()
            quit(1)
            return
        root.add_child(actor)
        actor.set_process(false)
        actors.append(actor)
    if not check_actors(actors[0], actors[1]):
        push_error("Equipment check failed")
        quit(1)
        return
    print("EQUIPMENT PASS")
    quit()
