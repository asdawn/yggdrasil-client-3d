extends RefCounted
## A small indexed mesh keeps the soles, posts and trunk fixed. Only the
## upper body, loose cloth or shoots respond to the current animation.
const Comfort = preload("res://ui/comfort.gd")
const N := 10
static var indices := PackedInt32Array()
static var coords := PackedVector2Array()


static func _grid() -> void:
	for y in range(N+1):
		for x in range(N+1):
			coords.append(Vector2(x,y)/N)
			if x<N and y<N:
				var i := y*(N+1)+x
				indices.append_array(PackedInt32Array([i,i+1,i+N+1,i+1,i+N+2,i+N+1]))


static func paint(c, tex: Texture2D, rect: Rect2, tint: Color, kind: String, t: float, person := -1) -> void:
	if Comfort.reduced:
		c.draw_texture_rect(tex,rect,false,tint)
		return
	if indices.is_empty():
		_grid()
	var atlas := tex
	var region := Rect2(Vector2.ZERO,Vector2.ONE)
	if tex is AtlasTexture:
		atlas = tex.atlas
		region = Rect2(tex.region.position/atlas.get_size(),tex.region.size/atlas.get_size())
	var uv := PackedVector2Array()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var gust := 0.75+0.24*sin(t*1.39)
	var phase := t*2.15+person*1.73
	var breath := sin(phase)
	var shift := sin(phase*0.47)*0.016
	var gesture := pow(maxf(0,cos(phase*0.51)),6.0)*sin(phase*2.3)
	for v in coords:
		var delta := Vector2.ZERO
		var shade := 1.0
		match kind:
			"resident":
				var chest := 1.0-smoothstep(0.27,0.9,v.y)
				delta = Vector2(shift,breath*0.012)*chest
				delta.x += (v.x-0.5)*0.016*chest*breath
				# Bell, jug, hammer and medicine vials have different grips.
				if person in [0,3,4,5,6,7]:
					var grip := Vector2(0.26,0.28)
					if person==5:
						grip = Vector2(0.72,0.19)
					var hand := 1.0-smoothstep(0.08,0.25,v.distance_to(grip))
					delta += Vector2(0.021,-0.039)*hand*gesture
				if person in [0,1,4,8]:
					var hem := smoothstep(0.17,0.4,absf(v.x-0.5))*sin(PI*v.y)
					delta.x += hem*0.026*gust*sin(t*3.7-v.y*5.0)
			"tree":
				var bend := (1.0-v.y)*(1.0-v.y)*gust
				delta.x = bend*(0.029*sin(t*2.1)+0.008*sin(t*4.9+v.x*8.0-v.y*3.0))
				delta.y = bend*0.008*cos(t*3.1+v.x*6.0)
				shade += bend*0.063*sin(t*2.7-v.x*6.0+v.y*7.0)
			"canopy":
				var fringe := (1.0-smoothstep(0.04,0.16,absf(v.y-0.4)))*sin(PI*v.x)
				delta.y = fringe*gust*0.018*sin(t*3.9-v.x*7.0)
				shade += 0.08*fringe*cos(t*3.9-v.x*7.0)
			"banner":
				var side := absf(v.x-0.5)
				var cloth := (1.0-smoothstep(0.06,0.15,absf(side-0.35)))*smoothstep(0.49,0.83,v.y)
				delta.x = 0.019*gust*cloth*sin(t*3.7-v.y*5.0+v.x*2.0)
				shade += cloth*0.1*cos(t*4.1-v.y*7.0)
			"grain":
				var stalk := (1.0-smoothstep(0.04,0.46,v.y))*sin(PI*v.x)
				delta.x += stalk*gust*0.025*sin(t*3.1-v.x*5.0)
		uv.append(region.position+v*region.size)
		points.append(rect.position+(v+delta)*rect.size)
		colors.append(Color(shade,shade,shade)*tint)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,points,colors,uv,
			PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())
