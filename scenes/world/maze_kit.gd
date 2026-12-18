extends RefCounted
## Модули Blender в метрах. Стены группируются по секторам для отсечения камерой.
const PACK := preload("res://assets/maze/borea.glb")
static var meshes := {}
static var shapes := {}
static var frost: ShaderMaterial
var batches := {}
var bodies := {}

static func mesh(key: String) -> Mesh:
	if meshes.is_empty():
		var root := PACK.instantiate()
		for item in root.find_children("*", "MeshInstance3D", true, false):
			meshes[String(item.name)] = item.mesh
		root.free()
		frost = ShaderMaterial.new()
		frost.shader = preload("res://shaders/serac.gdshader")
		frost.set_shader_parameter("fissures", preload("res://assets/maze/fissures.png"))
		for k in meshes:
			if k.begins_with("Wall") or k in ["Arch", "Fang", "Teeth", "Spire"]:
				meshes[k].surface_set_material(0, frost)
	return meshes[key]


static func show_part(parent: Node3D, key: String, pos := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	mi.name = key
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	parent.add_child(mi)
	return mi


static func box(parent: CollisionObject3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = center
	parent.add_child(col)


func place(key: String, pos: Vector3, yaw := 0.0, size := Vector3.ONE, solid := true) -> void:
	var sector := Vector2i(floori(pos.x / 62.0), floori(pos.z / 62.0))
	var tr := Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), pos)
	if not batches.has(sector):
		batches[sector] = {}
		var body := StaticBody3D.new()
		body.add_to_group("safe_ground")
		bodies[sector] = body
	var batch: Dictionary = batches[sector]
	if not batch.has(key):
		batch[key] = []
	batch[key].append(tr)
	if solid:
		if not shapes.has(key):
			# Гладкая огибающая не цепляет груз за трещины. Под аркой важен точный просвет.
			shapes[key] = mesh(key).create_trimesh_shape() if key == "Arch" else mesh(key).create_convex_shape(true, true)
		var col := CollisionShape3D.new()
		col.shape = shapes[key]
		col.transform = tr
		bodies[sector].add_child(col)


func finish(parent: Node3D) -> void:
	for sector in batches:
		var body: StaticBody3D = bodies[sector]
		for key in batches[sector]:
			var xs: Array = batches[sector][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh(key)
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i])
			var part := MultiMeshInstance3D.new()
			part.multimesh = mm
			part.visibility_range_end = 330.0
			part.visibility_range_end_margin = 18.0
			body.add_child(part)
		parent.add_child(body)
	batches.clear()
	bodies.clear()
