extends RefCounted
## The carried mesh, colour and item tooltip share the same catalogue row.
const Loot=preload("res://assets/ground_loot.gd")
static var by_name:Dictionary={}
static func wear(foe:Node3D,m:Dictionary,book) -> void:
	if by_name.is_empty():
		book.load_catalog()
		for id in book.catalog:
			var row:Dictionary=book.catalog[id]
			if row.has("source"):
				by_name[row.source]=[id,row]
	var title:=str(m.name).trim_prefix("愤怒的")
	if not by_name.has(title):
		return
	var pair:Array=by_name[title]
	var row:Dictionary=pair[1]
	var mesh:=foe.get_node_or_null("CarriedRelic") as MeshInstance3D
	var hue:=Color((int(row.tint)<<8)|255)
	var guard:bool=row.slot==2
	if mesh==null:
		mesh=Loot.make(pair[0])
		mesh.name="CarriedRelic"
		foe.add_child(mesh)
		mesh.position=Vector3(-.43 if guard else .47,1.03,.32)
		mesh.rotation=Vector3(0,.28,-.34 if not guard else .08)
		mesh.scale=Vector3.ONE*(1.14 if row.family==1005 else (1.95 if row.family==1021 else 1.55))
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.albedo_color=hue.lightened(.42)
		mat.metallic=.46
		mat.roughness=.32
		mat.emission_enabled=true
		mat.emission=hue
		mesh.material_override=mat
	var charging:bool=m.wind>0 and m.wind<=6
	var surface:=mesh.material_override as StandardMaterial3D
	surface.emission_energy_multiplier=.85 if charging else .08
	if not charging or mesh.get_meta("striking",false):
		if not charging:
			mesh.set_meta("striking",false)
		return
	mesh.set_meta("striking",true)
	var swing:=mesh.create_tween()
	swing.tween_property(mesh,"rotation:x",-.55,.10)
	swing.tween_property(mesh,"rotation:x",.86 if not guard else .32,.16)
	swing.tween_property(mesh,"rotation:x",0.,.19)
	var ring:=MeshInstance3D.new()
	var arc:=TorusMesh.new()
	arc.inner_radius=.26
	arc.outer_radius=.29
	arc.rings=24
	arc.ring_segments=5
	ring.mesh=arc
	ring.rotation.x=PI*.5
	ring.position=mesh.position
	ring.material_override=surface
	foe.add_child(ring)
	var pulse:=ring.create_tween().set_parallel()
	pulse.tween_property(ring,"scale",Vector3.ONE*(2.9 if guard else 1.7),.33)
	pulse.tween_property(ring,"position:z",.85 if guard else 1.8,.33)
	pulse.chain().tween_callback(ring.queue_free)
