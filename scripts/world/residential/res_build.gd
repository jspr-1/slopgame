class_name ResBuild
extends RefCounted
## Turns a ResPlan into a building node: every module mesh of the plan merged into one
## mesh per material (a handful of draw calls per building, with automatic LODs), the
## yard and paths as textured ground, and box colliders on the walls, like the rest of
## the village (Build.add_box_shape).

static var lod := true


## Build under parent at the parcel's position and yaw. Returns the StaticBody3D.
static func spawn(parent: Node3D, parcel: Dictionary, plan: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Res_" + String(parcel["id"])
	var p2: Vector2 = parcel["pos"]
	body.position = Vector3(p2.x, 0, p2.y)
	body.rotation.y = float(parcel["rot"])
	parent.add_child(body)
	var mi := MeshInstance3D.new()
	mi.name = "Building"
	mi.mesh = merged_mesh(plan)
	body.add_child(mi)
	for box in plan["solids"]:
		var a: AABB = box
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = a.size.max(Vector3(0.1, 0.1, 0.1))
		cs.shape = sh
		cs.position = a.get_center()
		body.add_child(cs)
	body.set_meta("plan_sig", plan["sig"])
	return body


static func merged_mesh(plan: Dictionary) -> Mesh:
	var tools := {}     # slot -> SurfaceTool
	for it in plan["items"]:
		var m: Mesh = ResKit.mesh(it[0])
		if m == null:
			continue
		var t: Transform3D = it[1]
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			var slot := mat.resource_name if mat else "wall"
			if not tools.has(slot):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[slot] = st
			(tools[slot] as SurfaceTool).append_from(m, s, t)
	for gr in plan["ground"]:
		var slot: String = "ground:" + String(gr[0])
		if not tools.has(slot):
			var st2 := SurfaceTool.new()
			st2.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[slot] = st2
		_quad(tools[slot], gr[1], float(gr[2]))
	var im := ImporterMesh.new()
	var slots := tools.keys()
	slots.sort()
	for slot in slots:
		var st: SurfaceTool = tools[slot]
		st.index()
		if slot not in ["glass", "glow"]:
			st.generate_tangents()
		var arrays := st.commit_to_arrays()
		var mslot: String = slot.trim_prefix("ground:")
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, ResKit.material(mslot, plan["finish"], plan["roof"], plan["door_col"]), slot)
	if lod:
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


static func _quad(st: SurfaceTool, r: Rect2, y: float) -> void:
	var a := Vector3(r.position.x, y, r.position.y)
	var b := Vector3(r.end.x, y, r.position.y)
	var c := Vector3(r.end.x, y, r.end.y)
	var d := Vector3(r.position.x, y, r.end.y)
	for v in [a, b, c, a, c, d]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)
