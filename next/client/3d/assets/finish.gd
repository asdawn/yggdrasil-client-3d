extends RefCounted
## The original costumes use vertex colours and have no UVs. Generate a
## seamless jacquard, tanned hide and brushed metal swatch once per session.
static var swatches := {}
const SurfaceMaps=preload("res://assets/surfaces.gd")
const HAIR=preload("res://assets/hair.gdshader")
const WEAVE={"damask":"fabric_pattern_07","leather":"brown_leather","metal":"metal_plate"}
const WIDTH = 128

static func swatch(kind: String) -> Texture2D:
	if swatches.has(kind):
		return swatches[kind]
	var img := Image.create(WIDTH,WIDTH,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1729
	for y in WIDTH:
		for x in WIDTH:
			var u := TAU*x/WIDTH
			var v := TAU*y/WIDTH
			var grain := rng.randf()-.5
			var intensity := .96
			match kind:
				"damask":
					var diamond := absf(cos(2*u)+cos(2*v))
					var piping := smoothstep(.11,.015,absf(diamond-.32))
					var petal := pow(absf(sin(2*u)*sin(4*v)),4)
					var weave := cos(32*u)*cos(32*v)
					intensity = .905+.03*weave+.07*piping+.075*petal+.021*grain
				"leather":
					var creases := sin(10*u+2.5*cos(7*v))+cos(14*v+2*sin(8*u))
					intensity = .93+.09*grain-.082*pow(absf(creases)*.5,7)
				"grain":
					intensity = .90+.071*sin(6*u+1.7*sin(v*2.0))+.07*grain+.045*cos(17*v+2*sin(3*u))
				"hair":
					var lock := 14*u+.7*sin(v)+.2*sin(3*v)
					intensity = .965+.021*cos(lock)+.012*cos(3*lock)+.013*grain
				"natural":
					intensity = .923+.1*grain+.038*sin(12*u+2*sin(4*v))*cos(13*v)+.056*sin(3*v+cos(u))
				"metal":
					intensity = .964+.014*sin(26*v+sin(2*u))+.033*grain+.014*cos(7*v)
			img.set_pixel(x,y,Color(intensity,intensity,intensity))
	img.generate_mipmaps()
	swatches[kind] = ImageTexture.create_from_image(img)
	return swatches[kind]

# Runtime GLB loading skips the editor's mipmap import pass. Generate a
# filtered pyramid once, before the library packs a reusable actor scene.
# Packed roughness/metallic images stay shared by both material channels.
static func filtered(base: StandardMaterial3D,cache: Dictionary) -> StandardMaterial3D:
	if DisplayServer.get_name()=="headless" or base.has_meta("filtered") or base.uv1_triplanar:
		return base
	var mat := base.duplicate() as StandardMaterial3D
	for channel in ["albedo_texture","metallic_texture","roughness_texture","normal_texture"]:
		var tex: Texture2D=base[channel]
		if not tex:
			continue
		if not cache.has(tex):
			cache[tex]=tex
			var image := tex.get_image()
			if not image or image.is_empty() or image.has_mipmaps():
				continue
			if image.is_compressed() and image.decompress()!=OK:
				continue
			if image.generate_mipmaps(channel=="normal_texture")==OK:
				cache[tex]=ImageTexture.create_from_image(image)
		mat[channel]=cache[tex]
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.set_meta("filtered",true)
	return mat

# Only the combed cards have strand-aligned UVs. Keep the vertex-coloured
# hair of older town models on the triplanar fallback below.
static func hair(base: StandardMaterial3D) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=HAIR
	mat.resource_name=base.resource_name
	mat.set_shader_parameter("strands",base.albedo_texture)
	mat.set_shader_parameter("tint",base.albedo_color)
	var clipped:=base.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.set_shader_parameter("cutoff",base.alpha_scissor_threshold if clipped else 0.)
	mat.set_shader_parameter("single_sided",base.cull_mode==BaseMaterial3D.CULL_BACK)
	return mat

static func apply(visual: Node3D) -> int:
	var count := 0
	var filtered_maps := {}
	for model in visual.find_children("*","MeshInstance3D",true,false):
		for i in model.mesh.get_surface_count():
			var active: Material=model.get_active_material(i)
			if active is ShaderMaterial and active.shader==HAIR:
				count+=1
				continue
			var base := active as StandardMaterial3D
			if not base:
				continue
			var surface := base.resource_name.to_lower()
			if base.albedo_texture:
				var filtered_mat:=filtered(base,filtered_maps)
				if surface in ["hair","filaments","tresses","wisps"] and not base.uv1_triplanar and model.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TANGENT:
					model.mesh.surface_set_material(i,hair(filtered_mat))
				elif filtered_mat!=base:
					model.mesh.surface_set_material(i,filtered_mat)
				count += 1
				if surface!="skin":
					continue
				base=filtered_mat
			# Keep the same matte response on vertex-coloured and mapped skin.
			# Reserve the small, sharp catchlight for eyes.
			if surface in ["skin","complexion","lips","iris","brows","lashes","filaments","gem","ruby","pearl"]:
				if not base.has_meta("portrait_finish"):
					var detail := base.duplicate() as StandardMaterial3D
					detail.metallic = 0.0
					detail.roughness = .64
					detail.metallic_specular = .26
					match surface:
						"iris","gem","ruby","pearl":
							detail.roughness = .22
							detail.metallic_specular = .62
						"lips":
							detail.roughness = .43
						"brows","lashes":
							detail.roughness = .87
							detail.metallic_specular = .12
						"filaments":
							detail.roughness = .49
							detail.rim_enabled = true
							detail.rim = .11
							detail.rim_tint = .84
					detail.set_meta("portrait_finish",true)
					model.mesh.surface_set_material(i,detail)
				continue
			var kind := ""
			match surface:
				"towntunic","townskirt","linen","satin","silk","velvet","ribbon","dress","coat","sleeve","sash","petal","pine","moss":
					kind = "damask"
				"boots","leather","buckskin":
					kind = "leather"
				"metal","gold","champagne","steel","iron","edge":
					kind = "metal"
				"wood","paper":
					kind = "grain"
				"hair":
					kind = "hair"
				"stone","matte","enamel":
					kind = "natural"
				_:
					continue
			var mat := base.duplicate() as StandardMaterial3D
			mat.albedo_texture = swatch(kind)
			mat.uv1_triplanar = true
			mat.uv1_triplanar_sharpness = 5.0
			mat.uv1_scale = Vector3.ONE*(4.5 if kind=="damask" else 6.0)
			if kind=="metal":
				mat.metallic = .62
				mat.roughness = .27
			elif kind in ["natural","grain"]:
				mat.roughness = .76
			elif kind=="hair":
				mat.roughness = .52
				mat.rim_enabled = true
				mat.rim = .13
				mat.rim_tint = .8
			elif kind=="leather":
				mat.roughness = .56
			else:
				mat.roughness = .75
				mat.rim_enabled = true
				mat.rim = .18
				mat.rim_tint = .75
			weave(mat,kind,1.7 if kind=="damask" else .94)
			model.mesh.surface_set_material(i,mat)
			count += 1
	return count

static func weave(mat: StandardMaterial3D,kind: String,repeat_scale: float) -> void:
	if DisplayServer.get_name()!="headless" and WEAVE.has(kind):
		var key: String = WEAVE[kind]
		var arm := SurfaceMaps.texture(key+"_arm_1k.jpg")
		mat.normal_enabled=true
		mat.normal_texture=SurfaceMaps.texture(key+"_nor_gl_1k.jpg")
		mat.normal_scale=.56 if kind!="metal" else .32
		mat.roughness_texture=arm
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.roughness=.61 if kind=="metal" else .94
		mat.ao_enabled=true
		mat.ao_texture=arm
		mat.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.uv1_scale=Vector3.ONE*repeat_scale
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
