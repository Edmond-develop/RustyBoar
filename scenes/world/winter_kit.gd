extends RefCounted

const LIBRARY := preload("res://assets/expedition/winter.glb")
static var _items := {}

static func mesh(key: String) -> ArrayMesh:
	if _items.is_empty():
		var gallery := LIBRARY.instantiate()
		var shell := ShaderMaterial.new()
		shell.shader = preload("res://shaders/timber.gdshader")
		shell.set_shader_parameter("planks",preload("res://assets/bridge/wood_planks_diff_1k.jpg"))
		shell.set_shader_parameter("wear",preload("res://assets/expedition/alloy.png"))
		for item in gallery.find_children("*","MeshInstance3D",true,false):
			var id := String(item.name)
			var part: ArrayMesh = item.mesh
			part.surface_set_material(0,shell)
			_items[id]=part
		gallery.free()
	return _items[key]

static func put(parent: Node3D,key: String,position: Vector3,basis:=Basis.IDENTITY) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=key
	part.mesh=mesh(key)
	part.transform=Transform3D(basis,position)
	parent.add_child(part)
	return part
