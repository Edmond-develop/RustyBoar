extends RefCounted

const LIBRARY := preload("res://assets/expedition/field.glb")
static var _meshes := {}

static func mesh(key: String) -> ArrayMesh:
	if _meshes.is_empty():
		var metal := ShaderMaterial.new()
		metal.shader = preload("res://shaders/equipment.gdshader")
		metal.set_shader_parameter("patina", preload("res://assets/expedition/alloy.png"))
		var stone := metal.duplicate() as ShaderMaterial
		stone.set_shader_parameter("mineral", true)
		stone.set_shader_parameter("patina", preload("res://assets/expedition/bedding.png"))
		var ice := ShaderMaterial.new()
		ice.shader = preload("res://shaders/serac.gdshader")
		ice.set_shader_parameter("fissures", preload("res://assets/maze/fissures.png"))
		var gallery := LIBRARY.instantiate()
		for item in gallery.find_children("*", "MeshInstance3D", true, false):
			var id := String(item.name)
			var m: ArrayMesh = item.mesh
			m.surface_set_material(0, ice if id == "PackIce" else (stone if id.begins_with("Scree") else metal))
			_meshes[id] = m
		gallery.free()
	return _meshes[key]


static func put(parent: Node3D, key: String, p: Vector3, b := Basis.IDENTITY) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key
	part.mesh = mesh(key)
	part.transform = Transform3D(b, p)
	parent.add_child(part)
	return part
