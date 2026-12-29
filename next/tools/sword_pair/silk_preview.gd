extends SceneTree
## Capture deterministic animation frames from the V4 viewer, one dye per shot.
const RATE := 24
const COUNT := RATE * 4
const ANGLES = [[-48.0, 4.0, 14.0, 64.0], [98.0, 168.0, -2.0, -53.0], [-171.0, -117.0, -54.0, 8.0]]

func _initialize() -> void:
    call_deferred("capture")

func capture() -> void:
    var g = load("res://gallery.tscn").instantiate()
    root.add_child(g)
    var folder := ProjectSettings.globalize_path("res://../../../../.cache/silk_frames").simplify_path()
    if DirAccess.make_dir_recursive_absolute(folder) != OK:
        quit(1)
        return
    for i in range(4):
        await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(folder.path_join("showroom.png"))
    g.toggle_cloak()
    for i in range(3):
        await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(folder.path_join("uncloaked.png"))
    g.toggle_cloak()
    for ui in g.find_children("*","CanvasLayer",true,false):
        ui.visible = false
    g.set_process_unhandled_input(false)
    g.toggle_idle()
    g.cam.position = Vector3(0,1.19,5.1)
    g.cam.look_at(Vector3(0,0.874,0))
    g.cam.size = 2.48
    for shot in range(3):
        var pair := [shot,shot+3]
        for i in range(6):
            g.models[i].visible = i in pair
        for f in range(COUNT):
            var t := float(f)/(COUNT-1)
            var ease := t*t*(3.0-2.0*t)
            for pose in range(2):
                var actor = g.models[pair[pose]]
                var a := lerpf(ANGLES[shot][pose*2],ANGLES[shot][pose*2+1],ease)
                actor.rotation_degrees.y = a
                var spacing := [1.923-0.143*ease,1.35,1.827]
                var shift := [0.0,0.0,-0.158+0.15*ease]
                actor.position.x = (pose-0.5)*spacing[shot] + 0.19*sin(deg_to_rad(a)) + shift[shot]
                g.players[pair[pose]].seek(float(f)/RATE,true)
            await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            var path := folder.path_join("look_%04d.jpg" % (shot*COUNT+f))
            if image.save_jpg(path,0.97) != OK:
                quit(1)
                return
        print("Captured ",shot+1," / 3")
    quit()
