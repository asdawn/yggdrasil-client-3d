extends CanvasLayer
## Covers the interval between selecting a character and presenting a complete
## 3D scene. This layer is separate from the interactive map and its HUD.
const Atlas=preload("res://world_map.gd")
var atlas:=Atlas.new()
var caption:=Label.new()
var started:=-1
var shown_frame:=-1
var scene:=""
var presented:=""
var first_3d_frame:=-1

func _ready() -> void:
	layer=95
	hide()
	var backing:=ColorRect.new()
	backing.size=Vector2(1280,720)
	backing.color=Color("241b14")
	add_child(backing)
	atlas.presentation=true
	backing.add_child(atlas)
	atlas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var plate:=StyleBoxFlat.new()
	plate.bg_color=Color("21170df5")
	plate.border_color=Color("cfaa68")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(6)
	caption.add_theme_stylebox_override("normal",plate)
	caption.add_theme_color_override("font_color",Color("ffe5a7"))
	caption.add_theme_font_size_override("font_size",18)
	caption.position=Vector2(299,638)
	caption.size=Vector2(500,44)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backing.add_child(caption)

func reset() -> void:
	hide()
	scene=""
	presented=""
	started=-1
	first_3d_frame=-1

func frame() -> int:
	# Headless checks don't submit frames to a GPU.
	return Engine.get_process_frames() if DisplayServer.get_name()=="headless" else Engine.get_frames_drawn()

func begin() -> void:
	if visible:
		return
	started=Time.get_ticks_msec()
	shown_frame=frame()
	first_3d_frame=-1
	show()

func update_scene(s,ready:bool,problem:String) -> bool:
	var c=s.map_view
	var key:="%d/%d/%s/%d/%d"%[s.live_cid,s.live_scene,c.map_key,c.maze_floor,c.tower_floor]
	if ready and not visible and presented==key:
		return false
	begin()
	if scene!=key:
		first_3d_frame=-1
		scene=key
	var place:String=c.map_key if s.live_cid else ""
	if not s.live_cid:
		for person in s.roster:
			if person.cid==s.enter_cid:
				place=person.get("place","")
				break
	var at:=Atlas.MAPS.find(place)
	if atlas.current!=place or atlas.player_level!=s.live_level:
		atlas.current=place
		atlas.player_level=s.live_level if s.live_cid else 0
		atlas.queue_redraw()
	var elapsed:=Time.get_ticks_msec()-started
	if not problem.is_empty():
		caption.text=problem+"    ·    Esc 返回登录"
	elif elapsed>=10000:
		caption.text="等待场景数据    ·    Esc 返回登录"
	else:
		caption.text="正在前往 "+(Atlas.TITLES[at] if at>=0 else "世界")+"   "+"·".repeat(1+int(elapsed/320)%3)
	# Present the atlas before performing synchronous terrain/model work.
	if not ready or s.collecting_people or frame()<=shown_frame:
		first_3d_frame=-1
		return true
	if first_3d_frame<0:
		first_3d_frame=frame()
	elif frame()>first_3d_frame:
		presented=key
		hide()
	return false
