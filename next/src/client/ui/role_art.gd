extends RefCounted
## 11 只在界面中表示女剑士。两种剑系角色沿用协议号 1，用性别区分。
const Plates = preload("res://plates.gd")
const SWORD := 11
const LEGENDS:={90:16,91:35,92:38,93:39}
const CUTS := {
	1: ["1",Rect2(0,0,626,1254),Rect2(210,0,213,213)],
	SWORD: ["1",Rect2(629,0,625,1254),Rect2(843,0,218,218)],
	2: ["23",Rect2(344,1,336,701),Rect2(448,13,140,140)],
	3: ["23",Rect2(685,707,338,800),Rect2(784,716,140,140)],
	4: ["45",Rect2(1,730,509,805),Rect2(176,732,161,161)],
	5: ["45",Rect2(514,1,509,725),Rect2(674,1,168,168)],
	90:["myth",Rect2(1243,14,421,924),Rect2(1352,27,201,201)]
}
const SIZES := {"1":Vector2(1254,1254),"23":Vector2(1024,1536),"45":Vector2(1024,1536),"myth":Vector2(1672,941)}
# 力、敏、体、灵。与服务端 progress.OriginOf 和自动成长保持一致。
const START := {
	1: ["10 / 10 / 10 / 10","2 / 1 / 1 / 1","单剑、盾","裂斩伤害 +8%"],
	SWORD: ["12 / 8 / 13 / 7","2 / 0 / 2 / 1","单剑、重甲护手","旋风扫冷却 −12%"],
	2: ["9 / 8 / 10 / 13","1 / 1 / 1 / 2","短杖、中甲头盔","火球伤害 +8%"],
	3: ["8 / 13 / 11 / 8","0 / 2 / 2 / 1","猎弓、轻甲护手","箭雨伤害 +8%"],
	4: ["9 / 9 / 9 / 13","1 / 1 / 1 / 2","权杖、披风","守护契约冷却 −12%"],
	5: ["12 / 13 / 7 / 8","2 / 2 / 0 / 1","影刃、轻甲厚靴","划影伤害 +8%"]
}
static var cache := {}

static func card(job: int, sex: int,legend:=0) -> int:
	if legend and LEGENDS.values().has(legend):
		return LEGENDS.find_key(legend)
	return SWORD if job==1 and sex==2 else job

static func sex_of(id: int) -> int:
	return 1 if id in [1,2,5] else 2

static func portrait(job: int, face := false) -> Texture2D:
	if not CUTS.has(job) and not LEGENDS.has(job):
		return null
	var key := job*2+int(face)
	if cache.has(key):
		return cache[key]
	if LEGENDS.has(job):
		var art:=Plates.get_tex("art/entrance/legend_%d.png"%LEGENDS[job])
		if art:
			if face:
				var head:=AtlasTexture.new()
				head.atlas=art
				head.region=Rect2(145,177,414,414) if job==90 else Rect2(158,169,388,388) if job==92 else Rect2(153,130,398,398)
				head.filter_clip=true
				cache[key]=head
				return head
			cache[key]=art
			return art
		if job!=90:
			return null
	var board: String = CUTS[job][0]
	var path := "doc/art/boards/myth.png" if job==90 else "art/entrance/vocations_"+board+".png"
	var src := Plates.get_tex(path)
	if not src:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	var box: Rect2 = CUTS[job][1+int(face)]
	var scale: Vector2 = Vector2(src.get_size())/SIZES[board]
	atlas.region = Rect2(box.position*scale,box.size*scale)
	atlas.filter_clip = true
	cache[key] = atlas
	return atlas

static func framed(c: Control,art: Texture2D,center: Vector2,h: float,edge: Color) -> void:
	var extent := Vector2(art.get_size())*(h/art.get_height())
	var box := Rect2((center-extent*.5).round(),extent.round())
	c.draw_rect(box.grow(6),Color("070f18ea"))
	c.draw_rect(box.grow(6),edge.darkened(.45),false,1)
	c.draw_texture_rect(art,box,false)
	c.draw_rect(box.grow(1),Color(edge,.7),false)
	for side in [-1,1]:
		for up in [-1,1]:
			var p := box.get_center()+Vector2(side,up)*(box.size*.5+Vector2(4,4))
			c.draw_polyline(PackedVector2Array([p-Vector2(13*side,0),p,p-Vector2(0,13*up)]),edge,2,true)
