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
