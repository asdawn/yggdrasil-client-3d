extends Control
## Offset nameplates from the fight. Selection still uses the server drop id.
var boxes := {}
var anchors := {}
var titles := {}
var colors := {}
var art
var icons := {}
# Keep the rarity colour on the item itself. The badge is part of the
# same mouse target, with equal width before and after protection ends.
const CLAIMS := ["","优先","同队","公开"]
const TINTS := [Color.WHITE,Color("ffda8a"),Color("8fe4eb"),Color("c4cbd3")]

static func claim(row: Dictionary) -> int:
	var value:=int(row.get("priority",0))
	return value if not row.coin and value in [1,2,3] else 0

func badge_width(row: Dictionary) -> float:
	return float(2*font_px+10) if claim(row) else 0.

# The server sends the nearest 12 drops. Even at the larger font size the
# space between the target banner and the status notice fits all 12 rows.
const Comfort=preload("res://ui/comfort.gd")
var font_px := 15
var player_box := Rect2()
var rescue_boxes:Array[Rect2]=[]
var pointer := Vector2(-1,-1)

# The projection changes while zooming. Use a world-space envelope for
# shoulders, head and feet rather than reserving a fixed part of the screen.
func silhouette(camera: Camera3D,player: Vector3) -> Rect2:
	var foot:=camera.unproject_position(player)
	var top:=player+Vector3.UP*2.2
	var head:=camera.unproject_position(top)
	var radius:=absf(camera.unproject_position(top+camera.global_basis.x*.75).x-head.x)
	return Rect2(head,foot-head).abs().grow_individual(radius+6.,9.,radius+6.,12.)

func occupied(area: Rect2) -> bool:
	for guard in rescue_boxes:
		if area.intersects(guard):
			return true
	for eid in boxes:
		if area.intersects(boxes[eid]):
			return true
	return false

func label_box(foot: Vector2,width: float,roster: Rect2,chart: Rect2,previous: Rect2) -> Rect2:
	var height := float(font_px+10)
	var pitch := height+4.
	var rows := floori((490.-92.+4.)/pitch)
	var nearest := clampi(roundi((foot.y-92.-height*.5)/pitch),0,rows-1)
	var right_first := foot.x+width+68.<size.x
	var fallback:=Rect2()
	for step in range(2*rows-1):
		var row := nearest+ceili(step*.5)*(1 if step%2==0 else -1)
		if row<0 or row>=rows:
			continue
		var y := 92.+row*pitch
		var left := maxf(12.,roster.end.x+8.) if y<roster.end.y+6. else 12.
		var right := minf(size.x-12.,chart.position.x-8.) if y<chart.end.y+6. else size.x-12.
		var overlaps := y+height>player_box.position.y and y<player_box.end.y
		var mid:=player_box.get_center().x
		var prefer_right := foot.x>=mid if overlaps else right_first
		# Keep the previous side while a pile passes under the player.
		if overlaps and previous.has_area() and absf(foot.x-mid)<28.:
			prefer_right=previous.get_center().x>=mid
		for attempt in 2:
			var toward_right := prefer_right if attempt==0 else not prefer_right
			var x := foot.x+56. if toward_right else foot.x-width-56.
			var lo:=left
			var hi:=right
			if overlaps:
				if toward_right:
					lo=maxf(lo,player_box.end.x+3.)
				else:
					hi=minf(hi,player_box.position.x-3.)
			elif toward_right and x+width>right and foot.x-width-56.>=left:
				continue
			elif not toward_right and x<left and foot.x+width+56.<=right:
				continue
			# Reserve the captive and the dialogue line at their projected
			# positions. Move the pile's edge first, then try the other side.
			for guard in rescue_boxes:
				if y+height>guard.position.y and y<guard.end.y:
					if toward_right and x+width>=guard.position.x:
						lo=maxf(lo,guard.end.x+3.)
					elif not toward_right and x<=guard.end.x:
						hi=minf(hi,guard.position.x-3.)
			if hi-lo<width:
				continue
			var candidate := Rect2(clampf(x,lo,hi-width),y,width,height)
			if occupied(candidate.grow(1)):
				continue
			if overlaps and attempt==1 and absf(foot.x-mid)>=28.:
				# Try nearby rows on the pile's side before drawing across the player.
				if not fallback.has_area():
					fallback=candidate
				continue
			return candidate
		if step>=6 and fallback.has_area():
			return fallback
	return fallback

func refresh(actors: Dictionary, camera: Camera3D, drops: Dictionary,ui,player: Vector3,rescue=null) -> void:
	rescue_boxes.clear()
	if drops.is_empty() and boxes.is_empty() and not player_box.has_area():
		return
	player_box=Rect2()
	pointer=ui.game.pointer
	var previous:=boxes
	boxes={}
	anchors.clear()
	titles.clear()
	colors.clear()
	icons.clear()
	queue_redraw()
	if ui.hud.blocked or ui.chart.expanded or drops.is_empty():
		return
	player_box=silhouette(camera,player)
	if rescue and rescue.visible and rescue.beacon.visible:
		var sign:Rect2=rescue.sign_box(camera)
		if sign.intersects(Rect2(Vector2.ZERO,size)):
			rescue_boxes.append(sign)
			var body:=silhouette(camera,rescue.global_position)
			body.position.y=minf(body.position.y,sign.end.y)
			body.end.y=camera.unproject_position(rescue.global_position).y+10.
			rescue_boxes.append(body)
	var roster: Rect2 = ui.hud.roster.get_rect() if ui.hud.roster.visible else Rect2()
	var chart: Rect2 = ui.chart.get_rect() if ui.chart.visible else Rect2()
	font_px=19 if Comfort.large else 15
	for eid in drops:
		var node = actors.get("d"+str(eid))
		if not node or camera.is_position_behind(node.position):
			continue
		var origin: Vector3=node.position+Vector3.UP*.18
		var part: Node3D=node.get_child(0)
		if part.has_meta("scatter"):
			var spread: Vector3=part.get_meta("scatter")
			origin=node.position+Vector3(spread.x,.18*spread.y,spread.z)
			if part is MeshInstance3D:
				origin=part.global_transform*part.get_aabb().get_center()
		var foot := camera.unproject_position(origin)
		if not Rect2(Vector2.ZERO,size).has_point(foot):
			continue
		var title: String = drops[eid].title
		var grade := int(drops[eid].get("grade",0))
		if grade in range(1,8):
			title = "%s · %s +%d"%[art.Mark.NAMES[grade],title,drops[eid].get("plus",0)]
		var width := clampf(get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x+38,100,410)
		width+=badge_width(drops[eid])
		var rect := label_box(foot,width,roster,chart,previous.get(eid,Rect2()))
		if not rect.has_area():
			continue
		boxes[eid] = rect
		anchors[eid] = foot
		titles[eid] = title
		icons[eid] = drops[eid]
		colors[eid] = Color("ffd677") if drops[eid].coin else (Color(art.Mark.COLORS[grade]) if grade in range(1,8) else Color("9ff0e1"))

func closest_in_pile(eid: int,point: Vector2) -> int:
	if not anchors.has(eid) or not icons[eid].has("at"):
		return eid
	var best:=eid
	var near: float=point.distance_squared_to(anchors[eid])
	for other in anchors:
		if other==eid or icons[other].at!=icons[eid].at:
			continue
		var d:=point.distance_squared_to(anchors[other])
		if d<near:
			near=d
			best=other
	return best

func hit(point: Vector2) -> int:
	for eid in boxes:
		if boxes[eid].has_point(point):
			return eid
	return -1

# Clip even when both endpoints are outside the silhouette, on opposite sides.
func leader_end(point: Vector2,foot: Vector2) -> Vector2:
	var end:=clip_leader(point,foot,player_box)
	for guard in rescue_boxes:
		end=clip_leader(point,end,guard)
	return end

func clip_leader(point:Vector2,foot:Vector2,avoid:Rect2) -> Vector2:
	var delta:=foot-point
	var enter:=0.
	var leave:=1.
	for axis in 2:
		if is_zero_approx(delta[axis]):
			if point[axis]<avoid.position[axis] or point[axis]>avoid.end[axis]:
				return foot
			continue
		var a: float=(avoid.position[axis]-point[axis])/delta[axis]
		var b: float=(avoid.end[axis]-point[axis])/delta[axis]
		enter=maxf(enter,minf(a,b))
		leave=minf(leave,maxf(a,b))
		if enter>=leave:
			return foot
	return point+delta*enter

func _draw() -> void:
	var hover := hit(pointer)
	for eid in boxes:
		var box: Rect2 = boxes[eid]
		var foot: Vector2 = anchors[eid]
		var point:=Vector2(clampf(foot.x,box.position.x,box.end.x),clampf(foot.y,box.position.y,box.end.y))
		var start:=leader_end(point,foot)
		if start.distance_squared_to(point)>4.:
			draw_line(start,point,Color("ffd79399"),1.0,true)
	for eid in boxes:
		var box: Rect2 = boxes[eid]
		var tint: Color = colors[eid]
		draw_rect(box,Color("254644") if hover==eid else Color("0d1c28f5"))
		draw_rect(box,tint if hover==eid else tint.darkened(.42),false,1)
		art.icon(self,icons[eid].icon,Rect2(box.position+Vector2(4,2),Vector2.ONE*(box.size.y-4)),Color.WHITE,icons[eid].get("tpl",0))
		var w:=badge_width(icons[eid])
		var font:=get_theme_font("font")
		draw_string(font,box.position+Vector2(box.size.y,font_px+3),titles[eid],HORIZONTAL_ALIGNMENT_CENTER,box.size.x-box.size.y-4-w,font_px,tint)
		if w:
			var id:=claim(icons[eid])
			var pos:=box.position+Vector2(box.size.x-w,0)
			var color: Color=TINTS[id]
			draw_rect(Rect2(pos+Vector2(0,2),Vector2(w-2,box.size.y-4)),Color(color,.12))
			draw_string(font,pos+Vector2(0,font_px+3),CLAIMS[id],HORIZONTAL_ALIGNMENT_CENTER,w-2,font_px,color)
