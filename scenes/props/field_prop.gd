extends MeshInstance3D

@export var model: String
@export var fit_box := false

func _ready() -> void:
	mesh = preload("res://scenes/world/field_kit.gd").mesh(model)
	if fit_box:
		var col: CollisionShape3D = get_node("../CollisionShape3D")
		scale = (col.shape as BoxShape3D).size
