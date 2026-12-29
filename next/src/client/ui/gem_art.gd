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
static var textures := {}

static func is_gem(tpl: int) -> bool:
	return TONES.has(tpl)

static func texture(tpl: int) -> Texture2D:
	if not textures.has(tpl):
		var colors: Array = TONES[tpl]
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
			<path d="%s" fill="%s" stroke="#fff5d3" stroke-width="2"/>
			<path d="M32 6 L14 24 L20 42 L32 58 Z" fill="%s"/>
			<path d="M32 6 L50 24 L44 42 L32 58 Z" fill="%s"/>
			<path d="M32 6 L14 24 L32 17 L50 24 Z M20 42 L32 58 L32 48 Z" fill="%s"/>
			<path d="M32 17 L44 30 L32 48 L20 30 Z" fill="%s"/>
			<path d="M32 17 L20 30 L32 26 L44 30 Z M20 30 L32 48 L27 31 Z" fill="white" fill-opacity=".74"/>
			<path d="M20 8 L22 17 L30 19 L22 21 L20 31 L18 21 L10 19 L18 17 Z" fill="white"/>
			</svg>"""%[SHAPES[tpl],colors[3],colors[1],colors[2],colors[0],colors[1]]
		var image := Image.new()
		if image.load_svg_from_string(svg)!=OK:
			return null
		textures[tpl] = ImageTexture.create_from_image(image)
	return textures[tpl]
