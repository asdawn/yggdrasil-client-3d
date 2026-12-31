extends RefCounted
## Faceted silhouettes remain distinct even on small ground labels.
const LIFE := 2000001
const SOUL := 2000002
const HARMONY := 2000004
const TONES := {LIFE:["#ffb7b3","#ff565f","#ab173b","#580e37"],
	SOUL:["#9ffffe","#389aff","#3a47cd","#1c206c"],
	HARMONY:["#fff5a6","#ffbf38","#db6520","#8d3524"]}
const SHAPES := {
	LIFE:"M32 4 L54 16 L58 35 L32 60 L6 35 L10 16 Z",
	SOUL:"M32 3 L52 24 L47 46 L32 61 L17 46 L12 24 Z",
	HARMONY:"M32 4 L54 14 L60 35 L47 54 L32 60 L17 54 L4 35 L10 14 Z"
}
const ADD:=2000060
const PALETTES:=[
	["#ffd2ca","#fe4d57","#a10932","#470c25"],
	["#d3f5ff","#459cff","#253ec3","#1c1649"],
	["#c8ffe3","#33ed97","#08775c","#053229"],
	["#fff7cc","#ffdf41","#e58216","#652f0b"],
	["#ffffff","#c5eeff","#8c94da","#363162"]]
const EFFECTS:=["生命 +%d","法力 +%d","幸运 +%d","防御 +%d","抗性 +%d%%"]
static var textures := {}

static func stone(tpl:int) -> bool:
	return tpl>=2010001 and tpl<=2010045 and tpl%10 in range(1,6)

static func colors_for(tpl:int) -> Array:
	if stone(tpl):
		return PALETTES[(tpl-2010000)/10]
	if tpl==ADD:
		return ["#ffdbfa","#fa70f1","#a02296","#390f47"]
	return TONES[tpl]

static func effect(tpl:int) -> String:
	if tpl==ADD:
		return "追加 +4，最多 +16"
	if not stone(tpl):
		return ""
	var family:=(tpl-2010000)/10
	return EFFECTS[family]%([24,18,30,4,1][family]*(tpl%10))

static func available(tpl:int,row:Dictionary) -> bool:
	if tpl==ADD:
		return row.get("addition",0)<16
	if stone(tpl):
		return not row.get("j2",0)
	return false

static func is_gem(tpl: int) -> bool:
	return TONES.has(tpl) or tpl==ADD or stone(tpl)

static func texture(tpl: int) -> Texture2D:
	if not textures.has(tpl):
		var colors: Array = colors_for(tpl)
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
			<path d="%s" fill="%s" stroke="#fff5d3" stroke-width="2"/>
			<path d="M32 6 L14 24 L20 42 L32 58 Z" fill="%s"/>
			<path d="M32 6 L50 24 L44 42 L32 58 Z" fill="%s"/>
			<path d="M32 6 L14 24 L32 17 L50 24 Z M20 42 L32 58 L32 48 Z" fill="%s"/>
			<path d="M32 17 L44 30 L32 48 L20 30 Z" fill="%s"/>
			<path d="M32 17 L20 30 L32 26 L44 30 Z M20 30 L32 48 L27 31 Z" fill="white" fill-opacity=".74"/>
			<path d="M20 8 L22 17 L30 19 L22 21 L20 31 L18 21 L10 19 L18 17 Z" fill="white"/>
			</svg>"""%[SHAPES.get(tpl,SHAPES[[LIFE,SOUL,HARMONY][tpl%3]]),colors[3],colors[1],colors[2],colors[0],colors[1]]
		var image := Image.new()
		if image.load_svg_from_string(svg)!=OK:
			return null
		textures[tpl] = ImageTexture.create_from_image(image)
	return textures[tpl]
