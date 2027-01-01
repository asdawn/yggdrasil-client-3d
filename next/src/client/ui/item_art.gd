extends RefCounted
## The same silhouettes are used on the doll, bag, warehouse and 3D preview.
const Mark = preload("res://ui/inscription.gd")
const Loot = preload("res://view/loot.gd")
const SLOTS := ["","主手","副手","头部","胸甲","手套","护腿","靴子","左戒","右戒","纹章","披风"]
const GOLD := Color("f3ce8a")
const MINT := Color("8fe6cf")
const PALE := Color("ecede1")
const FAINT := Color("a4b8bd")
const SHAPES := {
	2:[20,4,34,9,32,25,20,36,8,25,6,9],
	3:[6,17,9,10,16,7,20,2,24,7,31,10,34,17,32,33,25,36,25,24,31,18,21,20,20,29,17,20,9,18,15,24,15,36,8,33],
	4:[4,11,12,5,20,11,28,5,36,11,33,18,29,17,27,27,30,33,20,36,10,33,13,27,11,17,7,18],
	5:[10,35,11,26,5,16,8,13,14,20,13,7,17,6,19,16,20,4,24,4,24,16,27,6,30,7,29,18,32,12,35,14,31,25,28,34],
	6:[8,5,32,5,34,18,31,36,22,34,20,17,18,34,9,36,6,18],
	7:[11,5,30,5,26,24,35,29,35,35,9,35,12,23],
	10:[20,2,25,12,36,8,32,20,36,30,26,27,20,38,14,27,4,30,8,20,4,8,15,12],
	11:[13,4,27,4,35,34,22,31,20,37,5,34,10,20]
}

static func glyph(c: CanvasItem,slot: int,rect: Rect2,fill: Color,edge: Color) -> void:
	var scale := rect.size.x/40.0
	var mid := rect.get_center()
	if slot in [8,9]:
		c.draw_arc(mid+Vector2(0,4)*scale,10*scale,0,TAU,32,edge,2,true)
		c.draw_circle(mid-Vector2(0,8)*scale,5*scale,edge)
	elif slot==1:
		c.draw_line(rect.position+Vector2(7,33)*scale,rect.position+Vector2(34,6)*scale,edge,4,true)
		c.draw_line(rect.position+Vector2(8,19)*scale,rect.position+Vector2(21,32)*scale,edge,3,true)
	else:
		var pts := PackedVector2Array()
		var coords: Array = SHAPES.get(slot,SHAPES[10])
		for i in range(0,coords.size(),2):
			pts.append(rect.position+Vector2(coords[i],coords[i+1])*scale)
		c.draw_colored_polygon(pts,fill)
		pts.append(pts[0])
		c.draw_polyline(pts,edge,1.4,true)
		if slot in [3,6,5,11]:
			var y: int = {3:13,6:11,5:28,11:13}[slot]
			c.draw_line(rect.position+Vector2(11,y-2)*scale,rect.position+Vector2(29,y+1)*scale,edge,2,true)
			c.draw_circle(rect.position+Vector2(20,y)*scale,2.6*scale,edge)

static func swatch(tpl: int) -> Color:
	match int(tpl/10000):
		104: return Color("eebe75")
		105: return Color("78d9b2")
		103: return Color("99bffc")
		_: return GOLD if tpl==1073022 else Color("92b1be")

static func tile(c: CanvasItem,box: Rect2,item: Dictionary,info: Dictionary,slot:=0,active:=false,hover:=false) -> void:
	var empty := item.is_empty()
	var tpl := int(item.get("tpl",0))
	var dye:=preload("res://ui/item_catalogue.gd").dye(info)
	var edge:=dye if info.has("tint") else swatch(tpl)
	var selected := GOLD if active else MINT
	c.draw_rect(box,Color("4c3924") if hover or active else (Color("120f0e") if empty else Color("35251b")))
	c.draw_rect(box,selected if hover or active else (Color("665445") if empty else edge.darkened(.32)),false,2 if active else 1)
	if empty:
		c.draw_line(box.position+Vector2(2,2),Vector2(box.end.x-2,box.position.y+2),Color("020915"),1)
		c.draw_line(box.end-Vector2(2,2),Vector2(box.position.x+2,box.end.y-2),Color("b995604d"),1)
		if slot:
			glyph(c,slot,box.grow(-6),Color("382b22"),Color("94785c"))
		return
	for i in 4:
		var p := box.get_center()+Vector2(-1 if i%2==0 else 1,-1 if i<2 else 1)*(box.size*.5-Vector2(3,3))
		c.draw_circle(p,1,edge)
	var kind := int(info.get("slot",0))
	var icon:=box
	if box.size.x!=box.size.y:
		var side:=minf(box.size.x,box.size.y)
		icon=Rect2(box.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side)
	var spin:=hover and int(info.get("kind",0))==1 and not Loot.Comfort.reduced
	if spin:
		c.draw_set_transform(icon.get_center(),sin(Time.get_ticks_msec()*.003)*.34,Vector2.ONE*.96)
		icon.position=-icon.size*.5
	if kind in [2,3,5,6,11] and not Loot.portrait(tpl):
		glyph(c,kind,icon.grow(-3),edge.darkened(.42),edge)
	else:
		Loot.icon(c,Loot.kind(tpl,info),icon.grow(-3),dye.lightened(.32),tpl)
	if info.get("outfit",0) and box.size.x>=28:
		# One to five inlaid studs distinguish a set from a loose piece.
		var count:=clampi(1+int(info.get("req_lv",1))/50,1,5)
		var at:=box.position+Vector2(6,box.size.y-6)
		for i in count:
			var pt:=at+Vector2(i*4,0)
			c.draw_circle(pt,2.1,Color("130f12"))
			c.draw_circle(pt,1.42,dye.lightened(.46))
	if spin:
		c.draw_set_transform(Vector2.ZERO)
	if int(info.get("kind",0))==1:
		Mark.frame(c,box,Mark.grade(item),int(item.get("plus",0)),Time.get_ticks_msec()*.001)
		if active or hover:
			c.draw_rect(box.grow(1),selected,false,1.7,true)
	if item.get("bound",0):
		var p := box.position+Vector2(box.size.x-11,4)
		c.draw_arc(p+Vector2(3,1),2.5,PI,TAU,10,GOLD,1.5,true)
		c.draw_rect(Rect2(p+Vector2(-1,1),Vector2(8,6)),GOLD)
	if item.get("qty",1)>1:
		var qty := str(item.qty)
		var point := box.end-Vector2(qty.length()*9+2,4)
		c.draw_string_outline(ThemeDB.fallback_font,point,qty,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,Color.BLACK)
		c.draw_string(ThemeDB.fallback_font,point,qty,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	if kind>0 and item.get("max_dur",0)>0 and item.get("dur",0)<item.max_dur:
		var ratio: float = float(item.dur)/item.max_dur
		var strip := Rect2(box.position.x+2,box.end.y-4,box.size.x-4,2)
		c.draw_rect(strip,Color("5b2e2b"))
		strip.size.x *= ratio
		c.draw_rect(strip,Color("ed7969") if ratio<.25 else MINT)
