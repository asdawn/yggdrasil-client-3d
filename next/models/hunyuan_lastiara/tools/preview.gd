extends SceneTree
## Independent GLB viewer. The game project and its save directory are not loaded.

const ACTIONS := ["idle", "walk", "run", "attack", "hit", "death"]
const FRAMES := [0.43, 0.26, 0.42, 0.42, 0.22, 0.95]
const DURATION := [2.0167, 1.2333, 0.7167, 1.3833, 4.1667, 4.1667]

var reference := ""
var shots := ""
var left: Node3D
var right: Node3D
var raw: AnimationPlayer
var player: AnimationPlayer
var skeleton: Skeleton3D
var weapon: MeshInstance3D
var camera: Camera3D
var label: Label
var selected := 0
var progress := 0.0
var held := true
var interactive := false
var angle := 0.0
var zoom := 2.2
var close_up := false
var detail_size := 0.86
var detail_cameras: Array[Camera3D] = []
var reference_skeleton: Skeleton3D


func _initialize() -> void:
    call_deferred("start")


func load_glb(path: String) -> Node3D:
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if doc.append_from_file(path, state) != OK:
        push_error("Cannot open " + path)
        return null
    return doc.generate_scene(state) as Node3D


func inspect() -> bool:
    var meshes := right.find_children("*", "MeshInstance3D", true, false)
    var bones := right.find_children("*", "Skeleton3D")
    var players := right.find_children("*", "AnimationPlayer")
    if meshes.size() not in [1, 3] or bones.size() != 1 or players.size() != 1:
        return false
    skeleton = bones[0]
    player = players[0]
    if skeleton.get_bone_count() != 24 or player.get_animation_list().size() != ACTIONS.size():
        return false
    for bone in ["Root", "Hips", "Head", "Crown", "Hand_R", "Hand_L", "Sword", "Grip_L"]:
        if skeleton.find_bone(bone) < 0:
            return false
    if skeleton.get_bone_parent(skeleton.find_bone("Sword")) != skeleton.find_bone("Hand_R"):
        return false
    if skeleton.get_bone_parent(skeleton.find_bone("Grip_L")) != skeleton.find_bone("Hand_L"):
        return false
    var triangles := 0
    var vertices := 0
    var body := right.find_child("Lastiara", true, false) as MeshInstance3D
    if not body:
        return false
    if meshes.size() == 3:
        weapon = right.find_child("Longsword", true, false) as MeshInstance3D
        var trim := right.find_child("Costume", true, false) as MeshInstance3D
        if not weapon or not trim or trim.mesh.surface_get_material(0).resource_name.to_lower() != "gold":
            return false
    for part in meshes:
        var surface: ArrayMesh = part.mesh
        if surface.get_surface_count() != 1 or not part.skin:
            return false
        if part.get_node(part.skeleton) != skeleton:
            return false
        triangles += surface.surface_get_array_index_len(0) / 3
        vertices += surface.surface_get_array_len(0)
    # Older comparisons predate the skirt, hair and earring repairs.
    if Vector2i(triangles, vertices) not in [Vector2i(23089, 17634), Vector2i(23095, 17644),
            Vector2i(23103, 17657), Vector2i(23311, 17784), Vector2i(23316, 17784),
            Vector2i(23316, 17799), Vector2i(23368, 17831), Vector2i(23368, 17843),
            Vector2i(23908, 18143), Vector2i(23908, 18167), Vector2i(23908, 18188)]:
        return false
    var mesh: ArrayMesh = body.mesh
    var box := mesh.get_aabb()
    if absf(box.size.y - 1.747) > 0.0005 or absf(box.position.y) > 0.0005:
        return false
    var material := mesh.surface_get_material(0) as StandardMaterial3D
    if not material or not material.normal_enabled or not material.albedo_texture:
        return false
    if triangles == 23908:
        if not material.vertex_color_use_as_albedo:
            return false
        var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
        if colors.size() != mesh.surface_get_array_len(0):
            return false
    var blinking := vertices in [18167, 18188]
    if blinking and (body.get_blend_shape_count() != 1 or mesh.get_blend_shape_name(0) != "Blink"):
        return false
    if not material.normal_texture or not material.roughness_texture or not material.metallic_texture:
        return false
    if material.normal_texture == material.metallic_texture or material.albedo_texture.get_width() != 4096:
        return false
    print("MESH height=", box.size.y, " joints=", skeleton.get_bone_count(),
          " faces=", triangles, " surfaces=", meshes.size(), " albedo=", material.albedo_texture.get_size())
    var guard: Array[Transform3D] = []
    for i in ACTIONS.size():
        var clip: String = ACTIONS[i]
        if not player.has_animation(clip):
            return false
        var anim := player.get_animation(clip)
        if absf(anim.length - DURATION[i]) > 0.001:
            return false
        player.play(clip)
        if blinking:
            var closed_at := {"idle": 1.335, "hit": .12, "death": 2.7}
            if closed_at.has(clip):
                player.seek(closed_at[clip], true)
                if body.get_blend_shape_value(0) < .98:
                    push_error("Missing blink in " + clip)
                    return false
        var grip := skeleton.find_bone("Sword")
        var hand := skeleton.find_bone("Hand_R")
        var pivot := skeleton.get_bone_rest(grip).origin
        var head := skeleton.find_bone("Head")
        var start_y := 0.0
        var start_grip := Vector3.ZERO
        var travel := 0.0
        var tail := Vector3.ZERO
        for n in 31:
            player.seek(anim.length * n / 30.0, true)
            if blinking:
                var amount := body.get_blend_shape_value(0)
                if not is_finite(amount) or amount < -.001 or amount > 1.001:
                    return false
                if (n == 0 or clip in ["walk", "run", "attack"]) and amount > .001:
                    return false
                if n == 30 and absf(amount - (1.0 if clip == "death" else 0.0)) > .001:
                    return false
            var sword := skeleton.get_bone_global_pose(grip)
            var palm := skeleton.get_bone_global_pose(hand)
            var expected := palm * pivot
            if not sword.is_finite() or sword.origin.distance_to(expected) > 0.0001:
                return false
            if not sword.basis.is_equal_approx(palm.basis):
                return false
            if n == 0:
                start_grip = sword.origin
                start_y = skeleton.get_bone_global_pose(head).origin.y
                if clip == "idle":
                    for bone in skeleton.get_bone_count():
                        guard.append(skeleton.get_bone_global_pose(bone))
            var entrance := n == 0 and clip in ["attack", "hit", "death"]
            var recovery := n == 30 and clip in ["attack", "hit"]
            if entrance or recovery:
                for bone in guard.size():
                    var current := skeleton.get_bone_global_pose(bone)
                    if not current.is_equal_approx(guard[bone]):
                        push_error("Guard mismatch %s %s" % [clip, skeleton.get_bone_name(bone)])
                        return false
            if n == 24:
                tail = sword.origin
            travel = maxf(travel, sword.origin.distance_to(start_grip))
        if travel < 0.005:
            return false
        if clip in ["idle", "walk", "run"]:
            if skeleton.get_bone_global_pose(grip).origin.distance_to(start_grip) > 0.0005:
                return false
        var end_y := skeleton.get_bone_global_pose(head).origin.y
        if clip == "hit":
            var recovered := skeleton.get_bone_global_pose(grip)
            if recovered.origin.distance_to(tail) < .002:
                return false
        if (clip == "death" and end_y > 0.38) or (clip == "hit" and absf(start_y - end_y) > 0.03):
            return false
        print("ANIM ", clip, " seconds=", anim.length, " tracks=", anim.get_track_count())
    player.stop()
    return true


func illuminate(direction: Vector3, color: Color, energy: float, shadows: bool) -> void:
    var light := DirectionalLight3D.new()
    light.light_color = color
    light.light_energy = energy
    light.shadow_enabled = shadows
    light.directional_shadow_max_distance = 14
    root.add_child(light)
    light.look_at(direction)


func studio() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("292937")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("dad9f5")
    env.ambient_light_energy = 0.31
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    world.environment = env
    root.add_child(world)
    illuminate(Vector3(0.45, -0.78, -0.68), Color("ffecd5"), 0.78, true)
    illuminate(Vector3(-0.58, -0.45, 0.6), Color("c4dfff"), 0.9, false)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(50, 50)
    var matte := StandardMaterial3D.new()
    matte.albedo_color = Color("342e39")
    plane.material = matte
    floor_mesh.mesh = plane
    floor_mesh.position.y = -0.003
    root.add_child(floor_mesh)
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    root.add_child(camera)
    frame()
    label = Label.new()
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 19)
    label.add_theme_color_override("font_color", Color("efdaba"))
    root.add_child(label)
    label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    label.offset_top = 10
    label.z_index = 1
    root.size_changed.connect(frame)


func portraits(enabled: bool) -> void:
    close_up = enabled
    frame()


func split_view(enabled: bool) -> void:
    # Keep both actors in place so the same lights, shadows, floor and
    # root motion apply at either scale. Reuse the two views on zoom.
    if enabled and detail_cameras.is_empty():
        for i in 2:
            var pane := SubViewportContainer.new()
            root.add_child(pane)
            pane.anchor_left = 0.5 * i
            pane.anchor_right = 0.5 * (i + 1)
            pane.anchor_bottom = 1.0
            pane.stretch = true
            pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
            var view := SubViewport.new()
            view.msaa_3d = root.msaa_3d
            pane.add_child(view)
            var detail := Camera3D.new()
            detail.projection = Camera3D.PROJECTION_ORTHOGONAL
            view.add_child(detail)
            detail.current = true
            detail_cameras.append(detail)
    for detail in detail_cameras:
        var view := detail.get_viewport() as SubViewport
        view.get_parent().visible = enabled
        view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
    root.disable_3d = enabled
    if enabled:
        focus_cameras()


func focus_cameras() -> void:
    for i in 2:
        var detail := detail_cameras[i]
        var size := detail.get_viewport().get_visible_rect().size
        var margin := maxf(1, 0.92 * size.y / maxf(size.x, 1))
        if not close_up:
            detail.size = zoom * margin
            detail.transform = camera.transform
            detail.position.x += left.position.x if i == 0 else right.position.x
            continue
        var rig := reference_skeleton if i == 0 else skeleton
        var joint := rig.get_bone_global_pose(rig.find_bone("Head"))
        var height := lerpf(0.043, -0.012, smoothstep(0.60, 0.86, detail_size))
        var target := rig.to_global(joint.origin) + Vector3.UP * height
        detail.size = detail_size * margin
        detail.position = target + Vector3(0, 0.4, 4)
        detail.look_at(target)


func frame() -> void:
    camera.size = zoom
    # Leave room on the leading side of profile views for the extended tip.
    var center := (0.34 if ACTIONS[selected] == "attack" else 0.11) * sin(angle)
    camera.position = Vector3(center, 1.72, 5)
    camera.look_at(Vector3(center, 0.87, 0))
    if left:
        left.rotation.y = angle
    right.rotation.y = angle
    if left:
        # Switch just as each actor reaches the centre of its own half.
        var width := zoom * root.size.x / maxf(1, root.size.y)
        split_view(close_up or width < 2 * absf(right.position.x - left.position.x))


func select_clip(index: int) -> bool:
    selected = posmod(index, ACTIONS.size())
    var clip: String = ACTIONS[selected]
    var previous := reference.get_extension().to_lower() == "glb"
    if not previous or not left:
        if left:
            left.free()
        var path := reference if previous else reference.path_join("lastiara_rig_" + clip + "_from_fbx.glb")
        left = load_glb(path)
        if not left:
            return false
        root.add_child(left)
        left.position.x = -0.94
        if not previous:
            left.scale *= 1.747 / 2.002
        var players := left.find_children("*", "AnimationPlayer")
        if players.size() != 1:
            return false
        raw = players[0]
        var rigs := left.find_children("*", "Skeleton3D")
        reference_skeleton = rigs[0] if rigs.size() == 1 and rigs[0].find_bone("Head") >= 0 else null
        if close_up and not reference_skeleton:
            portraits(false)
    right.position.x = 0.94
    if previous and not raw.has_animation(clip):
        push_error("Missing reference clip " + clip)
        return false
    raw.play(clip if previous else raw.get_animation_list()[0])
    player.play(clip)
    raw.pause()
    player.pause()
    progress = 0
    frame()
    return true


func pose(fraction: float) -> void:
    progress = clampf(fraction, 0, 1)
    raw.seek(progress * raw.current_animation_length, true)
    player.seek(progress * player.current_animation_length, true)
    if close_up:
        focus_cameras()
    var previous := reference.get_extension().to_lower() == "glb"
    label.text = "%s     /     %s     %03d%%     /     %s" % [
        "EARLIER" if previous else "SOURCE", ACTIONS[selected].to_upper(),
        roundi(progress * 100), "CURRENT" if previous else "RETARGET"]


func capture(name: String) -> void:
    await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.save_webp(shots.path_join(name + ".webp"), true, .93) != OK:
        push_error("Cannot save " + name)
        quit(1)


func start() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() < 2:
        printerr("Pass absolute paths to merged GLB, source rig directory and optional shot directory")
        quit(2)
        return
    reference = args[1]
    right = load_glb(args[0])
    if not right:
        quit(1)
        return
    root.add_child(right)
    if not inspect():
        push_error("Merged asset contract failed")
        quit(1)
        return
    if DisplayServer.get_name() == "headless":
        print("PREVIEW PASS")
        quit()
        return
    studio()
    if args.size() > 2:
        shots = args[2]
        DirAccess.make_dir_recursive_absolute(shots)
        for i in ACTIONS.size():
            if not select_clip(i):
                quit(1)
                return
            pose(FRAMES[i])
            await capture(ACTIONS[i])
            if i == 3:
                for n in [0.0, 0.02, 0.10, 0.24, 0.49, 0.65, 0.93, 1.0]:
                    pose(n)
                    await capture("attack_%02d" % roundi(n * 100))
            angle = deg_to_rad(54)
            frame()
            pose(FRAMES[i])
            await capture(ACTIONS[i] + "_side")
            if i in [1, 2, 3]:
                angle = deg_to_rad(90)
                frame()
                for n in [0.18, 0.39, 0.54, 0.78]:
                    pose(n)
                    await capture(ACTIONS[i] + "_profile_%02d" % roundi(n * 100))
            elif i in [4, 5]:
                var samples := [0.05, 0.37, 0.83] if i == 4 else [0.64, 0.75, 0.79, 1.]
                angle = deg_to_rad(90)
                frame()
                for n in samples:
                    pose(n)
                    await capture(ACTIONS[i] + "_profile_%02d" % roundi(n * 100))
            angle = 0
            if not reference_skeleton:
                continue
            portraits(true)
            pose(FRAMES[i])
            await capture(ACTIONS[i] + "_portrait")
            angle = deg_to_rad(-70)
            frame()
            await capture(ACTIONS[i] + "_portrait_side")
            portraits(false)
            angle = 0
        print("PREVIEW PASS")
        quit()
        return
    if not select_clip(0):
        quit(1)
        return
    interactive = true
    held = false
    root.window_input.connect(_input)
    root.title = "Lastiara  |  1-6 action   Space pause   A/D rotate   Arrows step   Wheel zoom   H portrait"
    if weapon:
        root.title += "   W sword"


func _process(delta: float) -> bool:
    if interactive and not held:
        pose(fposmod(progress + delta / player.current_animation_length, 1))
    return false


func _input(event: InputEvent) -> void:
    if not interactive:
        return
    if event is InputEventKey and event.pressed:
        if event.keycode >= KEY_1 and event.keycode <= KEY_6:
            if not select_clip(event.keycode - KEY_1):
                quit(1)
            pose(0)
        match event.keycode:
            KEY_ESCAPE:
                quit()
            KEY_SPACE:
                held = not held
            KEY_H:
                if reference_skeleton and not event.echo:
                    portraits(not close_up)
            KEY_W:
                if weapon and not event.echo:
                    weapon.visible = not weapon.visible
            KEY_A, KEY_D:
                angle += deg_to_rad(10 if event.keycode == KEY_A else -10)
                frame()
            KEY_LEFT, KEY_RIGHT:
                held = true
                pose(progress + (-1 if event.keycode == KEY_LEFT else 1) /
                      (60.0 * player.current_animation_length))
    if event is InputEventMouseButton and event.pressed:
        if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            var direction := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
            if close_up:
                detail_size = clampf(detail_size + direction * .05, .60, 1.45)
            else:
                zoom = clampf(zoom + direction * .1, 1, 4)
            frame()
