extends RefCounted
## Everyday clothing uses the same chest socket as the outer cuirass.
## Keep the skinned body, sleeves and skirt deformation on the source rig.
const Finish=preload("res://assets/finish.gd")
const PALETTE:={
	"paladin":"827565","swordswoman":"b69983","wizard":"59667a",
	"archer":"81927a","moon":"b8b8cf","assassin":"4e4b55","lastiara":"d3c9b6"
}
const FEMININE:=["swordswoman","archer","moon","lastiara"]
static var fabrics:={}
static var cuts:={}

static func fabric(color: Color) -> StandardMaterial3D:
	if not fabrics.has(color):
		var m:=StandardMaterial3D.new()
		m.resource_name="Plain linen"
		m.albedo_color=color
		m.roughness=.96
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		Finish.weave(m,"damask",1.8)
		fabrics[color]=m
	return fabrics[color]

static func prepare(body:Node3D,role:String) -> void:
	var tone:=Color(PALETTE.get(role,"918677"))
	for node in body.find_children("*","MeshInstance3D",true,false):
		var part:=node as MeshInstance3D
		if part.name not in ["Body","Costume"] or not part.mesh or role=="lastiara":
			continue
		for i in part.mesh.get_surface_count():
			var source:=part.mesh.surface_get_material(i)
			if not source:
				continue
			match source.resource_name.to_lower():
				"linen","silk","satin","velvet","brocade","coat","moss","pine","steel":
					part.set_surface_override_material(i,fabric(tone))
				"leather","boots","buckskin":
					part.set_surface_override_material(i,fabric(tone.darkened(.55)))

static func tunic(role: String,motion) -> MeshInstance3D:
	var slim:=role in FEMININE
	var tone:=Color(PALETTE.get(role,"918677"))
	var node:=MeshInstance3D.new()
	node.name="LinenTunic"
	var shoulders:Vector3=(motion.rest_world[motion.socket.Arm_L].origin+motion.rest_world[motion.socket.Arm_R].origin)*.5
	node.position=(shoulders-motion.rest_world[motion.socket.Chest].origin)/motion.unit
	var width:float=motion.rest_world[motion.socket.Arm_L].origin.distance_to(shoulders)/motion.unit
	node.scale=Vector3(clampf(width/.185,.92,1.16),1.,1.)
	if not cuts.has(slim):
		# Height, half width and depth. The narrow belts are separate rings.
		var rings:=[Vector3(.036,.092,.099),Vector3(.002,.186,.133),
			Vector3(-.105,.193,.165),Vector3(-.21,.172,.149),
			Vector3(-.274,.14 if slim else .171,.131),Vector3(-.302,.144 if slim else .173,.132),
			Vector3(-.37,.177 if slim else .187,.151),Vector3(-.397,.185 if slim else .19,.155)]
		var mesh:=ArrayMesh.new()
		for band in 2:
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in rings.size()-1:
				if (j in [4,6])!=(band==1):
					continue
				for k in 32:
					for corner in [0,1,2,1,3,2]:
						var row:int=j+int(corner/2)
						var u:=float(k+int(corner)%2)/32.
						var angle:=TAU*u
						var ring:Vector3=rings[row]
						var fold:=1.+.017*cos(12.*angle)*maxf(0.,(row-4.)/3.)
						var drop:=.043*absf(cos(angle)) if slim and row>=6 else 0.
						st.set_uv(Vector2(u,2.*(.036-ring.x)))
						st.add_vertex(Vector3(sin(angle)*ring.y*fold,ring.x-drop,cos(angle)*ring.z*fold+.007))
			st.index()
			st.generate_normals()
			st.generate_tangents()
			st.commit(mesh)
		cuts[slim]=mesh
	node.mesh=cuts[slim]
	node.set_surface_override_material(0,fabric(tone))
	node.set_surface_override_material(1,fabric(tone.darkened(.48)))
	return node
