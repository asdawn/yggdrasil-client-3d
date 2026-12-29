extends RefCounted

## 从 next/art 读初步成稿。路径相对客户端工程的上两级。

static var _cache := {}


static func get_tex(rel: String) -> Texture2D:
	if _cache.has(rel):
		return _cache[rel]
	var root := ProjectSettings.globalize_path("res://")
	var path := root.path_join("../../").path_join(rel).simplify_path()
	var img := Image.new()
	var tex: Texture2D = null
	if img.load(path) == OK:
		if rel.begins_with("art/ui/") or rel.begins_with("art/fauna/") or rel in ["art/icon/treasures.png","art/journey/scabbards.png","art/journey/torso.png","art/journey/kit.png","art/journey/limbs.png"]:
			# Tiny moving ornaments alias badly when projected into the battle view.
			img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[rel] = tex
	return tex


static func get_sprite(rel: String) -> Texture2D:
	var key := rel + "#cut"
	if _cache.has(key):
		return _cache[key]
	var src := get_tex(rel)
	if src == null:
		_cache[key] = null
		return null
	var img := src.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var hi := maxf(c.r, maxf(c.g, c.b))
			var lo := minf(c.r, minf(c.g, c.b))
			if rel.ends_with("shadowmoor.png") and lo>0.63:
				img.set_pixel(x,y,Color(c,c.a*smoothstep(0.83,0.63,lo)))
			elif hi >= 0.94 and hi - lo <= 0.06:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	if img.has_mipmaps():
		img.generate_mipmaps()
	var cut := ImageTexture.create_from_image(img)
	_cache[key] = cut
	return cut
