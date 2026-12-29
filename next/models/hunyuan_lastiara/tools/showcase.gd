extends "res://lastiara_preview.gd"
## Offline, single-character studio. The field viewer uses its own scene.

const CLIPS := ["待机", "步行", "奔跑", "挥剑", "受击", "倒地"]
const GOLD := Color("edd39a")
const IVORY := Color("efe6d9")
var face := SystemFont.new()
var choices: Array[Button] = []
var playback: Button
var portrait: Button
var blade: Button
var timeline := HSlider.new()
var turning := false


func start() -> void:
    var args := OS.get_cmdline_user_args()
    if args.is_empty():
        quit(2)
        return
    right = load_glb(args[0])
    if not right:
        quit(1)
        return
    root.add_child(right)
    if not inspect() or not weapon:
        push_error("The offline studio needs an equipment export")
        quit(1)
        return
    # On a cut from prone to portrait the previous frame's skinned AABB
    # can reject just the body, leaving its belt visible for a frame.
    for part in right.find_children("*", "MeshInstance3D"):
        part.custom_aabb = AABB(Vector3(-2, -.5, -2), Vector3(4, 3, 4))
    root.title = "遗迹传说 · 拉丝媞雅拉"
    studio()
    for part in root.get_children():
        if part is MeshInstance3D and part.mesh is PlaneMesh:
            part.mesh.size = Vector2(90, 90)
            # Confine the studio light to the subject. The plane still
            # receives the two real lights and the character's shadow.
            var floor_light := Shader.new()
            floor_light.code = """
shader_type spatial;
render_mode specular_disabled;
void fragment() {
    vec2 uv = (SCREEN_UV - vec2(.5, .46)) * vec2(1.6, 1.);
    float falloff = smoothstep(.08, .88, length(uv));
    ALBEDO = mix(vec3(.21, .23, .29), vec3(.045, .052, .078), falloff);
    ROUGHNESS = 1.;
}
"""
            part.mesh.material = ShaderMaterial.new()
            part.mesh.material.shader = floor_light
    detail_size = .71
    face.font_names = ["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"]
    label.queue_free()
    var bar := Panel.new()
    bar.position = Vector2(235, 630)
    bar.size = Vector2(997, 44)
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_theme_stylebox_override("panel", strip(Color("181821bf"), 0))
    root.add_child(bar)
    label = caption("", Vector2(1056, 641), 17, IVORY)
    caption("遗 迹 传 说", Vector2(49, 56), 16, GOLD)
    caption("拉丝媞雅拉", Vector2(46, 86), 32, IVORY)
    caption("拖动旋转    滚轮缩放", Vector2(1049, 56), 16, IVORY)
    for i in CLIPS.size():
        var item := button("%d      %s" % [i + 1, CLIPS[i]], Vector2(48, 177 + i * 58))
        item.pressed.connect(select_clip.bind(i))
        choices.append(item)
    portrait = button("", Vector2(1048, 104))
    portrait.pressed.connect(key.bind(KEY_H))
    blade = button("", Vector2(1048, 162))
    blade.pressed.connect(key.bind(KEY_W))
    playback = button("", Vector2(48, 630))
    playback.pressed.connect(key.bind(KEY_SPACE))
    timeline.position = Vector2(254, 640)
    timeline.size = Vector2(765, 22)
    timeline.max_value = 1.
    timeline.step = .0001
    timeline.focus_mode = Control.FOCUS_NONE
    timeline.scrollable = false
    timeline.add_theme_stylebox_override("slider", strip(Color("4b4451"), 4))
    timeline.add_theme_stylebox_override("grabber_area", strip(GOLD, 4))
    timeline.add_theme_stylebox_override("grabber_area_highlight", strip(IVORY, 4))
    timeline.value_changed.connect(scrub)
    root.add_child(timeline)
    angle = deg_to_rad(-18)
    zoom = 2.37
    interactive = true
    select_clip(0)
    if args.size() > 1:
        shots = args[1]
        DirAccess.make_dir_recursive_absolute(shots)
        await examples()
        return
    root.window_input.connect(_input)


func caption(title: String, position: Vector2, size: int, tint: Color) -> Label:
    var text := Label.new()
    text.text = title
    text.position = position
    text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    text.add_theme_font_override("font", face)
    text.add_theme_font_size_override("font_size", size)
    text.add_theme_color_override("font_color", tint)
    root.add_child(text)
    return text


func strip(color: Color, height: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.content_margin_top = height * .5
    style.content_margin_bottom = height * .5
    return style


func button(title: String, position: Vector2) -> Button:
    var item := Button.new()
    item.text = title
    item.position = position
    item.size = Vector2(184, 44)
    item.focus_mode = Control.FOCUS_NONE
    item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    item.add_theme_font_override("font", face)
    item.add_theme_font_size_override("font_size", 18)
    item.add_theme_color_override("font_color", IVORY)
    item.add_theme_color_override("font_hover_color", GOLD)
    item.add_theme_color_override("font_disabled_color", GOLD)
    item.add_theme_stylebox_override("normal", strip(Color("181821bf"), 0))
    item.add_theme_stylebox_override("hover", strip(Color("453b40"), 0))
    item.add_theme_stylebox_override("pressed", strip(Color("29222a"), 0))
    var active := strip(Color("4d3e40"), 0)
    active.border_width_left = 3
    active.border_color = GOLD
    item.add_theme_stylebox_override("disabled", active)
    root.add_child(item)
    return item


func select_clip(index: int) -> bool:
    selected = posmod(index, ACTIONS.size())
    for i in choices.size():
        choices[i].disabled = selected == i
    player.play(ACTIONS[selected])
    player.pause()
    held = false
    pose(0.)
    return true


func frame() -> void:
    super.frame()
    if close_up:
        var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
        var target := skeleton.to_global(head.origin) + Vector3.UP * .025
        camera.size = detail_size
        camera.position = target + Vector3(0, .3, 4)
        camera.look_at(target)
    else:
        camera.position.y -= .075


func pose(fraction: float) -> void:
    progress = clampf(fraction, 0., 1.)
    player.seek(progress * player.current_animation_length, true)
    frame()
    timeline.set_value_no_signal(progress)
    label.text = "%s     %.2f / %.2f s" % [
        CLIPS[selected], player.current_animation_position, player.current_animation_length]
    playback.text = "空格    播放" if held else "空格    暂停"
    portrait.text = "H    全身" if close_up else "H    头肩"
    blade.text = "W    卸剑" if weapon.visible else "W    佩剑"


func scrub(value: float) -> void:
    held = true
    pose(value)


func key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.pressed = true
    _input(event)


func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        turning = event.pressed and root.gui_get_hovered_control() == null
    if event is InputEventMouseMotion and turning and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        angle += event.relative.x * .008
        frame()
    if event is InputEventKey and event.keycode == KEY_H:
        if event.pressed and not event.echo:
            portraits(not close_up)
    else:
        super._input(event)
    if event is InputEventKey and event.pressed:
        pose(progress)


func examples() -> void:
    key(KEY_SPACE)
    if not held:
        quit(1)
        return
    for i in CLIPS.size():
        if i % 2:
            choices[i].pressed.emit()
        else:
            key(KEY_1 + i)
        if selected != i or held:
            quit(1)
            return
        timeline.value = FRAMES[i]
        if not held or absf(progress - FRAMES[i]) > .001:
            quit(1)
            return
        await capture(ACTIONS[i])
    key(KEY_1)
    portrait.pressed.emit()
    scrub(0.)
    await capture("portrait")
    await capture("portrait_next")
    var pose_frame := FileAccess.get_sha256(shots.path_join("portrait.webp"))
    if pose_frame.is_empty() or pose_frame != FileAccess.get_sha256(shots.path_join("portrait_next.webp")):
        push_error("Head camera unstable after switching from prone")
        quit(1)
        return
    scrub(1.33 / player.current_animation_length)
    await capture("blink")
    key(KEY_H)
    key(KEY_W)
    key(KEY_LEFT)
    if weapon.visible or close_up or player.current_animation_position >= 1.33:
        quit(1)
        return
    await capture("empty")
    var prior := angle
    key(KEY_A)
    if angle == prior:
        quit(1)
        return
    playback.pressed.emit()
    if held:
        quit(1)
        return
    print("STUDIO PASS")
    quit()
