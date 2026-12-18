extends Node3D
## Общая модель костра. Группа используется штатной проверкой нагрева и оттаивания дрона.
const FIRE := preload("res://assets/waste/campfire.scn")
@export var heat_radius := 6.0
var follow_snow := false
var hearth := false
var _flame: Node3D
var _light: OmniLight3D
var _sparks: GPUParticles3D
var _time := 0.0


func _ready() -> void:
	add_to_group("heat_source")
	var model := FIRE.instantiate() as Node3D
	model.scale = Vector3.ONE * (1.05 if hearth else 1.42)
	if hearth:
		model.position = Vector3(0, -0.29, -0.065)
	# Подгоняем основание под локальный уклон снега.
	var terrain := get_tree().get_first_node_in_group("terrain")
	if follow_snow and terrain:
		var p := global_position
		var dx: float = terrain.height_at(p.x + 0.7, p.z) - terrain.height_at(p.x - 0.7, p.z)
		var dz: float = terrain.height_at(p.x, p.z + 0.7) - terrain.height_at(p.x, p.z - 0.7)
		model.basis = Basis(Quaternion(Vector3.UP, Vector3(-dx, 1.4, -dz).normalized())) * model.basis
		model.position.y = 0.012
	add_child(model)
	_flame = model.get_node("Campfire with logs/Flames")
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.5, 0.5) if hearth else Vector3.UP * 0.88
	_light.light_color = Color(1.0, 0.51, 0.21)
	_light.omni_range = heat_radius + (3.0 if hearth else 1.0)
	_light.shadow_enabled = false
	add_child(_light)
	_sparks = FX.particles(Color(1.0, 0.53, 0.1), 12, 1.36, 0.017, 0.72, 1.85, Vector3(0.32, 0.45, 0), 19, false, true)
	_sparks.position.y = 0.54
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	if hearth:
		_sparks.position = Vector3(0, 0.22, -0.065)
		_sparks.lifetime = 0.46
		return  # У камина уже есть собственная коллизия.
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = 0.64 if follow_snow else 0.4
	ring.height = 0.54 if follow_snow else 1.0
	col.shape = ring
	col.position.y = ring.height * 0.5
	body.add_child(col)
	add_child(body)
	var tag := Label3D.new()
	tag.text = "Костёр • здесь можно отогреться"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1, 0.81, 0.51)
	tag.font_size = 24
	tag.outline_size = 7
	tag.position.y = 1.65
	tag.visibility_range_end = 12.0
	add_child(tag)
	_time = global_position.x


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var nearby := cam != null and global_position.distance_squared_to(cam.global_position) < 48.0 * 48.0
	if _light.visible != nearby:
		_light.visible = nearby
	if _sparks.emitting != nearby:
		_sparks.emitting = nearby
	if not nearby:
		return
	_time += delta
	var wave := sin(_time * 9.4) * 0.09 + sin(_time * 17.8) * 0.055 + sin(_time * 5.2) * 0.08
	_flame.scale = Vector3(1.24 - wave * 0.4, 1.38 + wave, 1.24 + wave * 0.26)
	_flame.rotation.z = 0.07 * sin(_time * 6.8)
	_light.light_energy = 2.45 + wave * 2.4
