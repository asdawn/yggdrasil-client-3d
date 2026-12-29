extends RefCounted
## Hardware pointer. The point at (3,3) stays fixed even when the loot label moves.
const TYPES := ["单剑","重剑","影刃","猎弓","短弓","长弓","短杖","权杖","契杖"]
const DEFAULTS := {1:"单剑",2:"短杖",3:"猎弓",4:"权杖",5:"影刃",6:"契杖",90:"单剑"}
const FRAME := """<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 40 40">
<defs><linearGradient id="iron" x1="0" y1="1" x2="1" y2="0">
<stop stop-color="#242931"/><stop offset=".28" stop-color="#77838e"/><stop offset=".49" stop-color="#f1f6fb"/>
<stop offset=".54" stop-color="#aab6c3"/><stop offset=".75" stop-color="#515b68"/><stop offset="1" stop-color="#c9d4db"/>
</linearGradient><radialGradient id="r" cx=".32" cy=".25" r=".8"><stop stop-color="#ffffff"/><stop offset=".4" stop-color="#b8cbd7"/><stop offset="1" stop-color="#343e4b"/></radialGradient></defs>
<g stroke-linejoin="round" stroke-linecap="round" fill="url(#iron)">
<g transform="translate(.5 1)" stroke="#090e16" stroke-width="3">%s</g>
<g stroke="#d3dce6" stroke-width=".7">%s</g>
<path fill="none" stroke="#283340" stroke-width="1.2" d="%s"/>
</g></svg>"""
var images := {}
var current := ""
var equipped := -2
var role := -1
var weapon := ""

static func style(title: String,job: int) -> String:
	for kind in TYPES:
		if title.contains(kind):
			return kind
	return "单剑" if title.contains("剑") else DEFAULTS.get(job,"空手")

static func render(kind: String) -> Image:
	var metal := ""
	var bevel := ""
	match kind:
		"拾取":
			metal = '<path d="M18 29L9 25Q4 22 5 19Q6 17 9 18L14 20L2 6Q1 2 5 2L18 14L13 6Q13 2 17 4L24 12L21 7Q21 3 25 5L31 13Q34 10 35 15L36 22L33 28L35 31L25 37Z"/><path d="M19 29L32 24L36 31L24 37Z"/>'
			bevel = "M14 20L17 17M18 14L20 17M24 12L26 15M31 13L32 16M8 13L12 9M17 12L21 9M25 12L28 9M17 21L21 18L29 16L31 22L21 26ZM24 33L33 29"
		"空手":
			metal = '<path d="M2 2L31 16L19 19L15 31Z"/>'
			bevel = "M4 4L19 19"
		"猎弓","短弓","长弓":
			var edge: int={"猎弓":6,"短弓":13,"长弓":2}[kind]
			metal = '<path fill="none" stroke-width="1.1" d="M%s 33L33 33L33 %s"/>'%[edge,edge]
			match kind:
				"短弓": metal += '<path d="M13 34L12 23L18 15L23 12L34 13L29 17Q18 18 17 29Z"/>'
				"长弓": metal += '<path d="M2 34Q9 9 34 2Q11 15 2 34Z"/>'
				_: metal += '<path d="M6 34Q9 13 17 14Q16 9 34 6L30 10Q21 12 20 20Q12 21 10 30Z"/>'
			metal += '<path d="M2 2L14 6L11 9L30 28L35 28L36 36L28 35L28 31L9 11L6 14Z"/>'
			bevel = "M4 4L10 10M13 13L29 29M30 30L34 34"
		"短杖","权杖","契杖":
			metal = '<path d="M9 13L13 9L35 32L34 36L31 35Z"/>'
			match kind:
				"权杖": metal += '<path d="M2 2L10 5L13 10L19 5L23 10L16 14L15 18L10 23L5 19L10 13L5 10Z"/>'
				"契杖": metal += '<path d="M2 2Q19 1 21 13L14 21Q3 20 2 2L10 15L15 10Z"/>'
				_: metal += '<path d="M2 2L14 4L18 13L13 18L4 14Z"/>'
			metal += '<circle cx="10" cy="10" r="4.6" fill="url(#r)"/>'
			bevel = "M16 16L33 33M18 21L21 18M27 30L30 27"
		_:
			metal = '<path d="M21 24L24 21L35 31L36 36L31 35Z"/>'
			match kind:
				"重剑": metal += '<path d="M2 2L15 5L28 20L20 28L5 15Z"/>'
				"影刃": metal += '<path d="M2 2Q9 14 21 13L26 21L21 26Q4 18 2 2Z"/>'
				_: metal += '<path d="M2 2L11 6L26 21L21 26L6 11Z"/>'
			metal += '<path d="M13 29L18 28L28 18L29 13L32 20L20 32Z"/><circle cx="24" cy="24" r="3" fill="url(#r)"/>'
			bevel = ("M6 10Q11 17 21 21" if kind=="影刃" else "M5 5L21 21")+"M27 30L30 27M30 33L33 30"
	var img := Image.new()
	if img.load_svg_from_string(FRAME%[metal,metal,bevel],3.)!=OK:
		return null
	img.resize(40,40,Image.INTERPOLATE_LANCZOS)
	return img

func update(game) -> void:
	var p: Vector2=game.pointer
	if game.journey.modal() or game.view.wardrobe.panel.visible or not game.journey.hud.get_rect().has_point(p) or game.journey.hud.captures(p) or (game.journey.chart.visible and game.journey.chart.get_rect().has_point(p)):
		apply("")
		return
	var mouse=game.shell.field_mouse
	var pick: bool=mouse.mode=="pick" and mouse.drops.has(mouse.target)
	if not pick and not mouse.drops.is_empty():
		pick=mouse.drops.has(game.journey.loot.hit(p)) or game.actor_at(p).begins_with("d")
	var main: int=game.view.wardrobe.main
	if main!=equipped or role!=game.job:
		equipped=main
		role=game.job
		weapon="空手" if main==0 else style(game.shell.Satchel.template(main).get("name","") if main>0 else "",role)
	apply("拾取" if pick else weapon)

func apply(kind: String) -> void:
	if current==kind:
		return
	current=kind
	if DisplayServer.get_name()=="headless":
		return
	if kind=="":
		Input.set_custom_mouse_cursor(null)
		return
	if not images.has(kind):
		var img := render(kind)
		if not img:
			Input.set_custom_mouse_cursor(null)
			return
		images[kind]=ImageTexture.create_from_image(img)
	Input.set_custom_mouse_cursor(images[kind],Input.CURSOR_ARROW,Vector2(3,3))
