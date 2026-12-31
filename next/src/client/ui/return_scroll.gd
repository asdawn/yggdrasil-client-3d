extends RefCounted
## One cached drawing for belt, vendor, satchel and travel panel.
static var cities:={}
static func parchment() -> AtlasTexture:
	var img:=Image.new()
	var svg:="""<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 80 80">
<defs><linearGradient id="p" x2="1" y2="0"><stop stop-color="#914725"/><stop offset=".25" stop-color="#e2a855"/><stop offset=".5" stop-color="#ffefb6"/><stop offset=".85" stop-color="#e7b969"/><stop offset="1" stop-color="#8e472b"/></linearGradient><linearGradient id="r" x2="0" y2="1"><stop stop-color="#fff5b6"/><stop offset=".45" stop-color="#efb65d"/><stop offset="1" stop-color="#994421"/></linearGradient></defs>
<g transform="rotate(31 40 40)" stroke="#421c0d" stroke-width="2" stroke-linejoin="round">
<path d="M23 11H59Q51 33 58 66H22Q28 41 23 11Z" fill="url(#p)"/>
<path d="M23 6H59Q67 9 60 19H22Q14 12 23 6Z" fill="url(#r)"/>
<path d="M25 6Q16 11 24 19M57 7Q48 13 57 18" fill="none" stroke="#8f471d"/>
<path d="M29 23H51M30 27H45M30 31H51M29 53H50" stroke="#935325" stroke-width="1.4"/>
<path d="M22 59H57Q65 59 63 69Q61 74 56 74H23Q14 71 18 63Z" fill="url(#r)"/>
<ellipse cx="58" cy="66" rx="6" ry="7" fill="#ffc570"/><ellipse cx="59" cy="66" rx="3" ry="4" fill="#512609"/>
<path d="M24 35L55 34V44L24 45ZM38 43L31 58L37 55L41 59L44 44L55 55L56 50L62 50L50 40Z" fill="#ae2030"/>
<circle cx="41" cy="40" r="10" fill="#762024"/><circle cx="41" cy="40" r="8" fill="#bf2834" stroke="#ffd47d"/>
<path d="M41 33L45 40L41 47L37 40Z" fill="#fff6b4" stroke="none"/>
</g></svg>"""
	if img.load_svg_from_string(svg)!=OK:
		return null
	var texture:=AtlasTexture.new()
	texture.atlas=ImageTexture.create_from_image(img)
	texture.region=Rect2(0,0,img.get_width(),img.get_height())
	return texture

static func city(id:int) -> Texture2D:
	if not cities.has(id):
		var paper:=preload("res://plates.gd").get_tex("art/ui/world-parchment.png")
		var tile:=AtlasTexture.new()
		tile.atlas=paper
		tile.region=[Rect2(),Rect2(80,313,363,194),Rect2(108,127,359,192),Rect2(59,503,355,198)][id]
		tile.filter_clip=true
		cities[id]=tile
	return cities[id]

# Preserve the native button, including its label and keyboard focus.
static func style_card(tile:Button,id:int,large:bool,markets:bool) -> void:
	tile.custom_minimum_size.y=106 if large else 88
	tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tile.draw.connect(draw_card.bind(tile,id,large,markets))

static func draw_card(tile:Button,id:int,large:bool,markets:bool) -> void:
	var active:=tile.is_hovered() or tile.has_focus()
	var accent:Color=[Color.WHITE,Color("ffce89"),Color("a6e7c1"),Color("b8cdff")][id]
	var shade:Color=[Color.BLACK,Color("331c16"),Color("0d2a25"),Color("191e39")][id]
	var gold:=Color("ffdf93") if active else Color("9b7845")
	var box:=Rect2(Vector2.ZERO,tile.size)
	var h:=tile.size.y
	var w:=tile.size.x
	var edge:=floorf(h*1.78)
	var fade:=floorf(edge*.25)
	if active:
		shade=shade.lightened(.08)
	tile.draw_rect(box,shade)
	tile.draw_texture_rect(city(id),Rect2(2,2,edge-2,h-4),false,Color.WHITE if active else Color("e7dcc9"))
	for k in int(fade):
		tile.draw_rect(Rect2(edge-fade+k,2,1,h-4),Color(shade,smoothstep(0.,fade-1,k)))
	tile.draw_rect(box.grow(-.5),gold,false,1.)
	tile.draw_rect(box.grow(-3.5),Color(gold,.5),false,1.)
	var x:=edge-6
	var y:=floorf(h/2)
	tile.draw_line(Vector2(x,y+2),Vector2(w-32,y+2),Color(gold,.56))
	tile.draw_string(tile.get_theme_default_font(),Vector2(x,y-6),tile.text,HORIZONTAL_ALIGNMENT_LEFT,w-x-24,24 if large else 20,accent)
	var caption:String=["","王城  ·  黑市珍品","森林  ·  装备祝福","魔法  ·  宝石合成"][id] if markets else ["","战士之城","精灵之城","魔法之城"][id]
	tile.draw_string(tile.get_theme_default_font(),Vector2(x,y+(30 if large else 25)),caption,HORIZONTAL_ALIGNMENT_LEFT,w-x-12,18 if large else 15,Color("ebd8b9"))
	var tip:=Vector2(w-13,y-11)
	tile.draw_polyline(PackedVector2Array([tip+Vector2(-7,-7),tip,tip+Vector2(-7,7)]),gold,2.,true)
	for corner in [Vector2(5,5),Vector2(5,h-5),Vector2(w-5,5),Vector2(w-5,h-5)]:
		var v:Vector2=(box.get_center()-corner).sign()
		tile.draw_colored_polygon(PackedVector2Array([corner,corner+v*Vector2(12,0),corner+v*3,corner+v*Vector2(0,12)]),gold)
