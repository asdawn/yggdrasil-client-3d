extends "res://lastiara_preview.gd"
## Offline preview of the equipment export, on the same terrain as the PC game.

const Actor := preload("res://assets/original_actor.gd")
const Gems := preload("res://assets/gem_armour.gd")
const Weapon := preload("res://assets/weapon_light.gd")
const Finish := preload("res://assets/finish.gd")
const Lod := preload("res://assets/field_lod.gd")
const NAMES := ["待机", "步行", "奔跑", "挥剑", "受击", "倒地"]
const ITEMS := [1001001, 1021001, 0]
const ITEM_NAMES := ["佩剑", "宽剑", "空手"]
const STRIDE := {"walk": .76, "run": 1.36}
const CYCLES := {"walk": 4., "run": 2.}

var view
var hero
var blade := 0
var lit := false
var pair := false
var distance := 12.0
var colors := []
var home := Vector3.ZERO
var camera_yaw := 0.
var course := -1.  # Completed cycles, negative for stationary previews.
var course_clear := true


func silence(node: Node) -> void:
    if node.get_script() == preload("res://soundscape.gd"):
        node.playback_enabled = false


func start() -> void:
    var args := OS.get_cmdline_user_args()
    if args.size() < 2:
        quit(2)
        return
    # Initialise terrain and lighting only. The disabled tree never runs
    # client simulation, polling, login, controller or gameplay input.
    var scene := load("res://online.tscn").instantiate() as Node
    scene.process_mode = Node.PROCESS_MODE_DISABLED
    # AudioDriver Dummy only mutes the device. Disable track loading too,
    # before the map view selects its first track in _ready().
    node_added.connect(silence)
    root.add_child(scene)
    node_added.disconnect(silence)
    scene.shell.hide()
    view = scene.view
    view.visible = true
    view.hud.get_parent().visible = false
    view.camera.current = true
    var here := Vector2i(456, 31)
    scene.shell.map_view.open_at("grassland", here)
    view.climate.preview_hour = 12.
    scene.transfer(scene.shell.map_view)
    view.grid.pos = Vector2(here) + Vector2(.5, .5)
    view.player.position = scene.field_ground.world(view.grid.pos)
    home = view.player.position
    camera_yaw = view.camera.rotation.y
    # Keep the two comparison models on the same clear, level strip.
    var lane := Vector3.LEFT.rotated(Vector3.UP, camera_yaw)
    for sample in range(-12, 44):
        var point := home + lane * (sample * .1)
        var cell := Vector2(point.x, -point.z)
        if not scene.shell.map_view.walkable(floori(cell.x), floori(cell.y)) or not is_equal_approx(
                home.y, scene.field_ground.world(cell).y):
            course_clear = false
            break
    view.simple.hide()
    right = load_glb(args[0])
    if not right:
        quit(1)
        return
    view.player.add_child(right)
    if not inspect() or not weapon:
        push_error("Field preview requires a model built with --equipment")
        quit(1)
        return
    view.player.remove_child(right)
    Lod.prepare(right)
    Finish.apply(right)
    # Share the default outfit unless an earlier export was supplied.
    if args[1].get_extension().to_lower() == "glb":
        left = load_glb(args[1])
        if not left:
            quit(1)
            return
        Lod.prepare(left)
        Finish.apply(left)
        pair = true
    else:
        left = right.duplicate() as Node3D
    view.player.add_child(left)
    var players := left.find_children("*", "AnimationPlayer", true, false)
    if players.size() != 1:
        push_error("Reference needs a single animation player")
        quit(1)
        return
    raw = players[0]
    hero = Actor.new()
    if not hero.setup(right, "lastiara"):
        hero.free()
        quit(1)
        return
    view.player.add_child(hero)
    view.detail = hero
    hero.set_process(false)
    for i in 16:
        colors.append(Color.from_hsv(i / 16., .5, 1.))
    angle = deg_to_rad(28)
    label = panel(Vector2(24, 22), 18)
    var help := panel(Vector2(24, 645), 16)
    help.text = "1–6 动作    M 实走    空格 暂停    ← → 逐帧    A D 转向或环视    滚轮 远近    W 换剑    G 强化    Tab 对照    Esc 退出"
    root.title = "拉丝媞雅拉 · 野外试装"
    if not select_clip(0):
        quit(1)
        return
    equip()
    interactive = true
    if args.size() > 2:
        shots = args[2]
        DirAccess.make_dir_recursive_absolute(shots)
        await examples()
        return
    root.window_input.connect(_input)
    held = false


func panel(position: Vector2, size: int) -> Label:
    var text := Label.new()
    var mat := StyleBoxFlat.new()
    mat.bg_color = Color("10171fe8")
    mat.border_color = Color("cead72")
    mat.border_width_left = 3
    mat.set_content_margin_all(12)
    text.add_theme_stylebox_override("normal", mat)
    text.add_theme_font_override("font", view.hud.get_theme_font("font"))
    text.add_theme_font_size_override("font_size", size)
    text.add_theme_color_override("font_color", Color("f5e5c6"))
    text.position = position
    root.add_child(text)
    return text


func frame() -> void:
    var offset := Vector3.RIGHT.rotated(Vector3.UP, camera_yaw) * (1.2 if pair else 0.)
    left.visible = pair
    left.position = -offset
    hero.position = offset
    var facing := camera_yaw - PI * .5 if course >= 0 else angle
    hero.rotation.y = facing
    left.rotation.y = facing
    view.camera_distance = distance
    view.follow_player()


func select_clip(index: int) -> bool:
    reset_course()
    selected = posmod(index, ACTIONS.size())
    var action: String = ACTIONS[selected]
    if not raw.has_animation(action):
        push_error("Reference lacks " + action)
        return false
    for anim in [raw, player]:
        anim.play(action)
        anim.pause()
    frame()
    pose(0)
    return true


func pose(fraction: float) -> void:
    progress = clampf(fraction, 0, 1)
    for anim in [raw, player]:
        anim.seek(progress * anim.current_animation_length, true)
    label.text = "拉丝媞雅拉    %s  %03d%%    %s%s%s" % [
        NAMES[selected], roundi(progress * 100), ITEM_NAMES[blade],
        " · 强化" if lit else "", "    左侧为对照" if pair else ""]
    if course >= 0:
        var action: String = ACTIONS[selected]
        label.text += "    实走 %.2f / %.2f 米" % [course * STRIDE[action], CYCLES[action] * STRIDE[action]]
        if course == CYCLES[action]:
            label.text += "    空格重播"


func reset_course() -> void:
    course = -1.
    view.player.position = home
    view.grid.pos = Vector2(home.x, -home.z)
    view.camera.rotation.y = camera_yaw


func travel(cycles: float) -> void:
    # A bounded straight pass on the level clearing. Seek by absolute
    # distance so pausing, equipping or scrubbing never integrates twice.
    var action: String = ACTIONS[selected]
    var end: float = CYCLES[action]
    course = clampf(cycles, 0., end)
    var forward := Vector3.LEFT.rotated(Vector3.UP, camera_yaw)
    var position: Vector3 = home + forward * (course * STRIDE[action])
    view.player.position = position
    view.grid.pos = Vector2(position.x, -position.z)
    frame()
    if course == end:
        held = true
    pose(1. if course == end else fposmod(course, 1.))


func _process(delta: float) -> bool:
    if course < 0:
        return super._process(delta)
    if interactive and not held:
        travel(course + delta / player.current_animation_length)
    return false


func equip() -> void:
    hero.set_weapon(ITEMS[blade])
    Weapon.apply(weapon, 4 if lit else 1, 11 if lit else 0, Color("64a8db"), Color("ffd58b"), false)
    Gems.apply(hero, [0, 12 if lit else 0, 0, 0, 0, 0], colors, false)
    pose(progress)


func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            distance = clampf(distance + (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 7., 24.)
            frame()
        return
    if event is InputEventKey and event.pressed and course >= 0:
        match event.keycode:
            KEY_A, KEY_D:
                view.camera.rotation.y += deg_to_rad(-10 if event.keycode == KEY_A else 10)
                frame()
                return
            KEY_LEFT, KEY_RIGHT:
                held = true
                travel(course + (-1 if event.keycode == KEY_LEFT else 1) / (60. * player.current_animation_length))
                return
            KEY_SPACE:
                if event.echo:
                    return
                if course == CYCLES[ACTIONS[selected]]:
                    travel(0.)
                held = not held
                return
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_M:
                if not course_clear:
                    pose(progress)
                    label.text += "    草地路线受阻"
                    return
                if course >= 0:
                    reset_course()
                    frame()
                    pose(progress)
                else:
                    if not STRIDE.has(ACTIONS[selected]) and not select_clip(1):
                        quit(1)
                        return
                    travel(0.)
                    held = false
                return
            KEY_W:
                blade = (blade + 1) % ITEMS.size()
                equip()
                return
            KEY_G:
                lit = not lit
                equip()
                return
            KEY_TAB:
                pair = not pair
                frame()
                pose(progress)
                return
    if not event is InputEventKey or event.keycode != KEY_W:
        super._input(event)


func press(key: Key) -> void:
    var event := InputEventKey.new()
    event.pressed = true
    event.keycode = key
    _input(event)


func check_course() -> bool:
    angle = deg_to_rad(28)
    distance = 8.
    for i in [1, 2]:
        var clip: String = ACTIONS[i]
        var stride: float = STRIDE[clip]
        press(KEY_1 if i == 1 else KEY_3)
        press(KEY_M)
        if selected != i or held or course != 0:
            return false
        _process(player.current_animation_length * 1.25)
        press(KEY_SPACE)
        var spot: Vector3 = view.player.position
        var aligned: bool = hero.global_basis.z.dot(home.direction_to(spot)) > .99999
        if not held or not aligned or absf(spot.distance_to(home) - 1.25 * stride) > .0001:
            return false
        if not view.grid.pos.is_equal_approx(Vector2(spot.x, -spot.z)):
            return false
        press(KEY_TAB)
        var where: Vector3 = hero.global_position
        press(KEY_A)
        press(KEY_W)
        _process(.5)
        if where.distance_to(hero.global_position) > .0001 or not is_equal_approx(progress, .25):
            return false
        await capture(clip + "_course")
        press(KEY_D)
        press(KEY_W)
        press(KEY_W)
        press(KEY_TAB)
        press(KEY_LEFT)
        if view.player.position.distance_to(home) >= spot.distance_to(home):
            return false
        press(KEY_RIGHT)
        if view.player.position.distance_to(spot) > .0001:
            return false
        press(KEY_SPACE)
        _process(player.current_animation_length * 5.)
        var length_m: float = CYCLES[clip] * stride
        if not held or progress != 1. or absf(view.player.position.distance_to(home) - length_m) > .0001:
            return false
        print("COURSE ", clip, " metres=", length_m)
        await capture(clip + "_finish")
        press(KEY_SPACE)
        if held or course != 0 or view.player.position != home:
            return false
        press(KEY_SPACE)
        press(KEY_M)
        if course >= 0 or view.camera.rotation.y != camera_yaw or view.player.position != home:
            return false
    return true


func examples() -> void:
    pair = false
    var original := angle
    press(KEY_A)
    press(KEY_D)
    press(KEY_SPACE)
    var running := not held
    press(KEY_SPACE)
    press(KEY_4)
    press(KEY_RIGHT)
    var stepped := progress > 0 and selected == 3
    press(KEY_LEFT)
    var wheel := InputEventMouseButton.new()
    wheel.button_index = MOUSE_BUTTON_WHEEL_UP
    wheel.pressed = true
    _input(wheel)
    if not (running and held and stepped and is_zero_approx(progress)
            and is_equal_approx(angle, original) and distance == 11.):
        push_error("Preview controls failed")
        quit(1)
        return
    for i in ACTIONS.size():
        if not select_clip(i):
            quit(1)
            return
        angle = deg_to_rad(92 if i in [1, 2, 3, 5] else 28)
        distance = 8. if i in [0, 5] else 12.
        frame()
        pose(FRAMES[i])
        await capture(ACTIONS[i])
    select_clip(0)
    angle = deg_to_rad(28)
    distance = 9.
    for key in [KEY_TAB, KEY_W, KEY_G, KEY_W, KEY_W, KEY_G, KEY_TAB]:
        press(key)
        if weapon.visible != (blade != 2) or left.visible != pair:
            push_error("Equipment or comparison toggle failed")
            quit(1)
            return
        if pair:
            await capture("pair_%d_%d" % [blade, int(lit)])
            if blade == 1 and lit:
                press(KEY_4)
                pose(FRAMES[3])
                await capture("pair_attack")
                press(KEY_1)
    if pair or lit or blade:
        quit(1)
        return
    distance = 24.
    frame()
    await capture("far")
    if not await check_course():
        push_error("Stride or course controls failed")
        quit(1)
        return
    print("PREVIEW PASS")
    quit()
