extends RefCounted
const Art = preload("res://view/journey_art.gd")
const DURATION := 42.0
const GOLD := Color("ffd47b")
const LIGHT := Color("fff5c8")


static func aura(c: CanvasItem, foot: Vector2, k: float, t: float) -> void:
	var alpha := smoothstep(0.0,0.065,t)*(1.0-smoothstep(0.42,0.96,t))
	var size := k*(0.4+0.82*(1.0-pow(1.0-t,5)))
	Art.glow(c,foot-Vector2(0,k*0.95),size*1.55,Color(GOLD,alpha*0.53))
	c.draw_set_transform(foot,0,Vector2(1,0.32))
	for r in [size,size*0.87]:
		c.draw_arc(Vector2.ZERO,r,0,TAU,72,Color(GOLD,alpha),3,true)
	for i in 12:
		var ray := Vector2.RIGHT.rotated(i*TAU/12.0+t*1.8)
		c.draw_line(ray*size*0.87,ray*size*1.12,Color(LIGHT,alpha),3,true)
	c.draw_set_transform(Vector2.ZERO)
	for i in 15:
		var x := cos(i*2.4)*size*0.84
		var height := (1.6+0.9*sin(i*3.5))*k*smoothstep(0.0,0.34,t)
		var base := foot+Vector2(x,k*0.16*sin(i*2.4))
		var width := 1.2+1.7*(i%4)
		c.draw_polygon(PackedVector2Array([base-Vector2(width,0),base+Vector2(width,0),
			base-Vector2(0,height)]),PackedColorArray([Color(GOLD,alpha*0.35),Color(LIGHT,alpha*0.42),Color(GOLD,0)]))


static func banner(c: CanvasItem, foot: Vector2, k: float, level: int, t: float, reduced: bool) -> void:
	var alpha := smoothstep(0.0,0.06,t)*(1.0-smoothstep(0.76,1.0,t))
	if not reduced:
		for i in 23:
			var age := clampf((t-i%7*0.038)*1.34,0.0,1.0)
			var radius := sin(age*PI)*(3.0+i%4)
			if radius<=0.01:
				continue
			var p := foot+Vector2(sin(i*2.4+age*0.8)*(0.54+age*0.55),-age*(1.5+0.27*(i%6)))*k
			Art.glow(c,p,radius*3,Color(GOLD,alpha*0.68))
			for axis in [Vector2(1,0),Vector2(0,1.55)]:
				c.draw_line(p-axis*radius,p+axis*radius,Color(LIGHT,alpha),1.7,true)
	var font := ThemeDB.fallback_font
	var y := maxf(93.0,foot.y-k*2.52-(0.0 if reduced else 21.0*smoothstep(0.0,0.53,t)))
	for i in 2:
		var msg := "等级提升   Lv.%d"%level if i==0 else "生命与法力已回满"
		var size := 29 if i==0 else 17
		var at := Vector2(foot.x-font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5,y+i*25)
		c.draw_string_outline(font,at,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,7,Color(0.16,0.085,0.04,alpha))
		c.draw_string(font,at,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(GOLD if i==0 else LIGHT,alpha))
