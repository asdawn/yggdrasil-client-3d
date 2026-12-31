extends RefCounted
## Presentation only. No changes to server timing, hit boxes or outcomes.
const FILE := "user://display.cfg"
static var loaded := false
static var contrast := false
static var reduced := false
static var large := false
static var minimap := true
static var until := 0

static func restore() -> void:
	if loaded:
		return
	loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(FILE)==OK:
		minimap = cfg.get_value("view","minimap",true)==true
		large = cfg.get_value("view","large",false)==true
		contrast = cfg.get_value("view","contrast",false)==true
		reduced = cfg.get_value("view","reduced",false)==true

static func toggle(code: int) -> bool:
	if code not in [KEY_F8,KEY_F9]:
		return false
	if code==KEY_F8:
		contrast = not contrast
	else:
		reduced = not reduced
	until = Time.get_ticks_msec()+2100
	save()
	return true

static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("view","minimap",minimap)
	cfg.set_value("view","large",large)
	cfg.set_value("view","contrast",contrast)
	cfg.set_value("view","reduced",reduced)
	if cfg.save(FILE)!=OK:
		push_warning("无法保存显示偏好")

static func toast(c,font: Font) -> void:
	if Time.get_ticks_msec()>=until:
		return
	var msg := "F8 强化预警 %s    F9 减少动态 %s" % ["开" if contrast else "关","开" if reduced else "关"]
	c.draw_rect(Rect2(864,103,382,37),Color("07111df8"))
	c.draw_string(font,Vector2(880,129),msg,HORIZONTAL_ALIGNMENT_LEFT,354,18,Color.WHITE)

static func stripe(c,a: Vector2,b: Vector2,r: float) -> void:
	if not contrast:
		return
	var d := a.direction_to(b)
	var side := d.orthogonal()
	for signum in [-1,1]:
		var offset: Vector2 = side*r*signum
		c.draw_line(a+offset,b+offset,Color.BLACK,7)
		c.draw_line(a+offset,b+offset,Color.WHITE,3)
	for i in range(20,int(a.distance_to(b))-12,32):
		var at := a+d*i
		c.draw_line(at+side*(r-4)-d*9,at-side*(r-4)+d*9,Color.WHITE,2)
