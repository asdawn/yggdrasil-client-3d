extends RefCounted
## Battle overlays use native canvas coordinates. The portrait and both gauges
## use the same equipment motif regardless of the local or remote costume.
const Heraldry = preload("res://ui/heraldry.gd")
const Plates = preload("res://plates.gd")
const MOTIFS := {1:"gryphons",2:"arcane",3:"sylvan",4:"oath",5:"gryphons",6:"arcane",90:"oath"}
# Centre and radius of the inner rim as fractions of the source width.
const RIMS := {1:Vector3(.494,.508,.312),2:Vector3(.494,.5,.34),3:Vector3(.49,.49,.337),4:Vector3(.5,.51,.349),5:Vector3(.494,.508,.312),6:Vector3(.494,.5,.34),90:Vector3(.5,.51,.349)}
const TRIM_TINT := {4:Color("ffe187"),5:Color("d485a6"),6:Color("94eccf")}
static var globes := {}

static func accent(job: int) -> Color:
	return Heraldry.metal(job)

static func trim(c: Control,job: int,p: Vector2,diameter: float) -> void:
	var image := Plates.get_tex("art/ui/"+MOTIFS.get(job,MOTIFS[1])+".png")
	var ring: Vector3 = RIMS.get(job,RIMS[1])
	if image:
		var extent := image.get_size()*(diameter/image.get_width())
		c.draw_texture_rect(image,Rect2(p-extent*Vector2(ring.x,ring.y),extent),false,TRIM_TINT.get(job,Color.WHITE))
	else:
		c.draw_arc(p,diameter*ring.z,0,TAU,60,accent(job),3,true)

static func plate(c: Control,rect: Rect2,edge: int=28,job: int=0) -> void:
	var tint := Color(Heraldry.style(job)[5]) if job else Color.WHITE
	var image: Texture2D = Plates.get_tex("art/ui/embossed.png")
	if not image:
		c.draw_rect(rect,Color("211d1b"))
		return
	var src := image.get_size()
	var margin := minf(edge,minf(rect.size.x,rect.size.y)*.45)
	var a := [0.0,margin,rect.size.x-margin,rect.size.x]
	var b := [0.0,margin,rect.size.y-margin,rect.size.y]
	var u := [0.0,206.0,src.x-206,src.x]
	var v := [0.0,206.0,src.y-206,src.y]
	for x in 3:
		for y in 3:
			c.draw_texture_rect_region(image,Rect2(rect.position+Vector2(a[x],b[y]),Vector2(a[x+1]-a[x],b[y+1]-b[y])),Rect2(u[x],v[y],u[x+1]-u[x],v[y+1]-v[y]),tint)

# Cache the glass lighting once. The horizon clips the liquid, not its frame.
static func globe(kind: int) -> Texture2D:
	if globes.has(kind):
		return globes[kind]
	var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
	var deep: Color = [Color("0b070b"),Color("40020a"),Color("040d39")][kind]
	var light: Color = [Color("2e2930"),Color("ff2030"),Color("157eff")][kind]
	var glow: Color = [Color("252130"),Color("ff7332"),Color("48deff")][kind]
	for y in 128:
		for x in 128:
			var t := (Vector2(x,y)-Vector2(63.5,63.5))/64.0
			var d := t.length()
			if d>1: continue
			var cloud := sin(t.x*15+sin(t.y*16))*sin(t.y*21+sin(t.x*11))
			var col := deep.lerp(light,(.65+.33*t.y+.06*cloud)*(1.0-pow(d,4)))
			col = col.lerp(glow,.62*exp(-5*t.x*t.x-16*pow(t.y-.63,2)))
			var shine := (t+Vector2(.28,.51))*Vector2(2.8,5.7)
			shine.y += shine.x*.28
			var rim := exp(-pow((d-.89)*26,2))*(.45-.31*t.y)
			col = col.lerp(Color.WHITE,clampf(.8*exp(-shine.length_squared())+rim*.54+.19*exp(-4*(t+Vector2(.25,.67)).length_squared()),0,1))
			img.set_pixel(x,y,col)
	img.generate_mipmaps()
	globes[kind] = ImageTexture.create_from_image(img)
	return globes[kind]

static func orb(c: Control,p: Vector2,job: int,kind: int,now: int,cap: int,diameter: float) -> void:
	var u: Vector3 = RIMS.get(job,RIMS[1])
	var r := diameter*(u.z+.008)
	var frac := clampf(float(now)/maxi(1,cap),0,1)
	var base := Rect2(p-Vector2(r,r),Vector2.ONE*r*2)
	c.draw_texture_rect(globe(0),base,false)
	if frac>0:
		c.draw_texture_rect_region(globe(kind),Rect2(base.position+Vector2.DOWN*2*r*(1-frac),Vector2(2*r,2*r*frac)),Rect2(0,128-128*frac,128,128*frac))
	if frac>0 and frac<1:
		var surface_y := (1-frac*2)*r
		var w := sqrt(maxf(0,r*r-surface_y*surface_y))
		c.draw_line(p+Vector2(-w,surface_y),p+Vector2(w,surface_y),Color("ffad87") if kind==1 else Color("88e6ff"),1.6,true)
	trim(c,job,p,diameter)
	# Keep the crest above the digits at any liquid level.
	Heraldry.crest(c,job,kind,p-Vector2(0,r*.514),r*1.04)
	var font := c.get_theme_default_font()
	var px := clampi(roundi(r*.46),14,21)
	for i in 2:
		var str_ := str(now) if i==0 else "/ "+str(cap)
		var pos := p+Vector2(-r,r*(.235 if i==0 else .642))
		var sz := px if i==0 else maxi(11,px-6)
		while sz>10 and font.get_string_size(str_,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>r*1.62:
			sz-=1
		c.draw_string_outline(font,pos,str_,HORIZONTAL_ALIGNMENT_CENTER,r*2,sz,4,Color("090708dc"))
		c.draw_string(font,pos,str_,HORIZONTAL_ALIGNMENT_CENTER,r*2,sz,Color("fff2dc"))

# A single text line carries the life gauge. No panel or input region.
static func enemy_name(c: Control,mob: Dictionary,y: int) -> void:
	var font := c.get_theme_default_font()
	var elite: bool = mob.get("elite",false)
	var label := ("精英  " if elite else "")+str(mob.name)+"    Lv."+str(mob.level)
	var w := clampi(ceili(font.get_string_size(label,HORIZONTAL_ALIGNMENT_CENTER,-1,18).x)+48,240,400)
	var origin := Vector2(floorf(640-w*.5),y)
	var fraction := clampf(float(mob.hp)/maxi(1,mob.max),0.0,1.0)
	c.draw_rect(Rect2(origin,Vector2(w,26)),Color("100909b8"))
	c.draw_rect(Rect2(origin,Vector2(w*fraction,26)),Color("991219e8"))
	c.draw_rect(Rect2(origin,Vector2(w*fraction,12)),Color("f14c4029"))
	var baseline := origin+Vector2(0,20)
	c.draw_string_outline(font,baseline,label,HORIZONTAL_ALIGNMENT_CENTER,w,18,4,Color("140909"))
	c.draw_string(font,baseline,label,HORIZONTAL_ALIGNMENT_CENTER,w,18,Color("ffda7a") if elite else Color("fff1da"))

static func experience(c: Control,box: Rect2,level: int,xp: int,need: int,job: int=1) -> float:
	var ink := Heraldry.field(job)
	var glow := Color(Heraldry.style(job)[4])
	var pct := 1.0 if level>=200 else clampf(float(xp)/maxi(1,need),0,1)
	c.draw_rect(box.grow(2),accent(job).darkened(.28))
	c.draw_rect(box.grow(1),Color("0c0806"))
	c.draw_rect(box,ink.lightened(.1))
	if pct>0:
		var fill := Rect2(box.position,Vector2(box.size.x*pct,box.size.y))
		c.draw_rect(fill,glow.darkened(.29))
		c.draw_rect(Rect2(fill.position,Vector2(fill.size.x,box.size.y*.52)),glow)
		c.draw_rect(Rect2(fill.position+Vector2.DOWN,Vector2(fill.size.x,1)),glow.lightened(.65))
		c.draw_line(fill.end,fill.end-Vector2(0,box.size.y),Color("fffadb"),2)
	for i in range(1,10):
		c.draw_rect(Rect2(box.position+Vector2(i*box.size.x*.1,0),Vector2(2,box.size.y)),Color("0c0806ba"))
	return pct
