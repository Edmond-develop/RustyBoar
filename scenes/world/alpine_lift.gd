extends Node3D
## Геометрия Northline. Локальный ноль каретки на канате, штанга качается
## независимо от наклона ходовых роликов. Размеры в метрах.
const L := preload("res://scenes/world/snow_hill_layout.gd")
const LANE := 3.0
const RADIUS := LANE * 0.5
const HANDLE := preload("res://assets/alpine_lift/handle.res")
const CARRIER := preload("res://assets/alpine_lift/carrier.res")
const SHEAVE := preload("res://assets/alpine_lift/sheave.res")
const SAMPLES := 2000

var _metal := StandardMaterial3D.new()
var _paint := StandardMaterial3D.new()
var _path := PackedVector3Array()
var _run := L.cable_len()
var _lap := 2.0 * (_run + PI * RADIUS)
var _travel := 0.0
var _wheels: Array[MeshInstance3D] = []
var _rollers: Array[MeshInstance3D] = []
var _handles: MultiMesh
var _cars: MultiMesh
var _count := 0
var _occupied: Array[Vector3] = []


func _model(mesh: Mesh, at: Vector3, metal := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _metal if metal else _paint
	mi.position = at
	add_child(mi)
	return mi


func _solid(at: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.transform = Transform3D(axes, at)
	add_child(body)


func _label(at: Vector3, yaw: float, title: String, width: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 92
	label.outline_size = 0
	label.pixel_size = width / label.font_size
	label.modulate = tint
	label.position = at
	label.rotation.y = yaw
	label.visibility_range_end = 145.0
	add_child(label)


func _terminal(top: bool) -> void:
	var p := (L.lift_top() if top else L.lift_bottom()) + Vector3.RIGHT * RADIUS
	var yaw := PI if top else 0.0
	var face := Basis(Vector3.UP, yaw)
	_model(preload("res://assets/alpine_lift/terminal.res"), p, false).rotation.y = yaw
	_solid(p + face * Vector3(0, -0.15, -0.865), Vector3(7.5, 0.3, 6.72))
	# Наклонный настил перекрывает перепад до снега в обоих направлениях.
	var ramp := face * Basis(Vector3.RIGHT, 0.308 if top else 0.085)
	var foot := p + face * Vector3(0, 0.012, 2.348)
	_model(preload("res://assets/alpine_lift/apron.res"), foot, false).basis = ramp
	_solid(foot + ramp * Vector3(0, -0.07, 1.7), Vector3(6.1, 0.14, 3.4), ramp)
	for side in [-1, 1]:
		_solid(foot + ramp * Vector3(side * 3.0, 0.49, 1.7), Vector3(0.085, 1.0, 3.12), ramp)
	var cabin := p + face * Vector3(7.25, 0, 0.6)
	preload("res://scenes/world/winter_kit.gd").put(self,"Dispatch",cabin,face)
	_solid(cabin + Vector3.UP * 1.53, Vector3(5.08, 3.12, 3.85), face)
	for sign_x in [-1.,1.]:
		var pitch := face*Basis(Vector3.BACK,-sign_x*atan(.57))
		_solid(cabin+face*Vector3(sign_x*1.5,4.0473,0.),Vector3(3.453,.39,5.01),pitch)
	for side in [-1, 1]:
		for z in [-1.62, 1.67]:
			_solid(p + face * Vector3(side * 3.16, 2.3, z), Vector3(0.39, 4.65, 0.42))
		_solid(p + face * Vector3(side * 3.42, 0.52, -1.8), Vector3(0.09, 1.06, 4.55))
		var rise := 2.025 if (side > 0) == top else 0.0
		var sign_pos := p + Vector3(0.0, 5.065 + rise, side * 2.556)
		_label(sign_pos, PI if side < 0 else 0.0, "02    ВЕРШИНА" if top else "01    УЩЕЛЬЕ", 0.446, Color("ffcd75"))
		var lamp := OmniLight3D.new()
		lamp.position = p + Vector3(3.12 * side, 3.16, 0.45)
		lamp.light_color = Color("ffb762")
		lamp.light_energy = 2.4
		lamp.omni_range = 5.5
		lamp.shadow_enabled = false
		add_child(lamp)
	var axis := _path[-1] if top else _path[0]
	_wheels.append(_model(preload("res://assets/alpine_lift/bullwheel.res"), axis + Vector3.RIGHT * RADIUS))


func _support(k: float, ground: float) -> void:
	var center := L.cable_point(k) + Vector3.RIGHT * RADIUS
	var extent := maxf(center.y - ground, 2.0)
	var levels := ceili(extent / 5.0)
	var mast := preload("res://assets/alpine_lift/mast.res")
	# Одна секция решётки повторяется до земли, без отдельных узлов для ступеней.
	var tower := _batch(mast, levels)
	for i in levels:
		tower.set_instance_transform(i, Transform3D(Basis.IDENTITY, center + Vector3.DOWN * (i + 1) * 5.0))
	_solid(center + Vector3.DOWN * extent * 0.5, Vector3(1.21, extent, 1.15))
	_model(preload("res://assets/alpine_lift/crosshead.res"), center)
	var guide := Basis.looking_at(point(k + 0.001) - point(k - 0.001), Vector3.UP)
	for lane in 2:
		var yoke := _model(preload("res://assets/alpine_lift/yoke.res"), point(k) + Vector3.RIGHT * (LANE * lane) + guide.y * 0.224)
		yoke.basis = guide
		for ds in [-0.5, 0.0, 0.5]:
			var sample_k: float = k + ds / _run
			var tangent := (point(sample_k + 0.001) - point(sample_k - 0.001)).normalized()
			var normal := Vector3.RIGHT.cross(tangent)
			var pos := point(sample_k) + Vector3.RIGHT * (LANE * lane) + normal * 0.224
			_rollers.append(_model(SHEAVE, pos))


func _batch(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _metal
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


func build(terrain: Node) -> void:
	for mat in [_metal, _paint]:
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.49 if mat == _metal else 0.82
		mat.metallic = 0.31 if mat == _metal else 0.02
	for i in range(SAMPLES + 1):
		_path.append(L.cable_point(float(i) / SAMPLES))
	var wire := _model(preload("res://assets/alpine_lift/cable.res"), Vector3.ZERO)
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_terminal(false)
	_terminal(true)
	for k in L.cable_tower_ks():
		var p := point(k)
		_support(k, terrain.height_at(p.x + RADIUS, p.z) if terrain else 0.0)
	_count = roundi(_lap / 24.0)
	_handles = _batch(HANDLE, _count)
	_cars = _batch(CARRIER, _count)
	advance(0.0, [])


func point(k: float) -> Vector3:
	var t := clampf(k, 0.0, 1.0) * SAMPLES
	var i := mini(int(t), SAMPLES - 1)
	return _path[i].lerp(_path[i + 1], t - i)


func new_handle() -> MeshInstance3D:
	var holder := _model(HANDLE, Vector3.ZERO)
	var car := MeshInstance3D.new()
	car.mesh = CARRIER
	car.material_override = _metal
	holder.add_child(car)
	return holder


func place_rider(holder: MeshInstance3D, grip: Transform3D, up: bool) -> void:
	holder.global_transform = grip.translated_local(Vector3.UP * L.ROD)
	# Z монотонна и у сетевых копий. Каретка и кисти не зависят
	# от редких пакетов позы и используют тот же визуальный центр.
	var lo := 0
	var hi := SAMPLES
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _path[mid].z > holder.position.z:
			lo = mid
		else:
			hi = mid
	var forward := _path[hi] - _path[lo]
	var car := holder.get_child(0) as MeshInstance3D
	car.global_basis = Basis.looking_at(forward if up else -forward, Vector3.UP)


func advance(distance: float, players: Array) -> void:
	_travel = fposmod(_travel + distance, _lap)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(Vector3(1.5, 151, 60)) > 700.0 * 700.0:
		return
	for wheel in _wheels:
		wheel.rotate_y(-distance / RADIUS)
	for i in _rollers.size():
		_rollers[i].rotate_x(distance / 0.184 * (1.0 if i % 6 < 3 else -1.0))
	_occupied.clear()
	for d in players:
		if d.snow != null and d.snow.mpose == 50:
			_occupied.append(d.snow.mpose_pt + Vector3.UP * L.ROD)
	var visible_count := 0
	var half := _lap * 0.5
	for i in _count:
		var s := fposmod(_travel + _lap * i / _count, _lap)
		var up := s < half
		var dist := s if up else s - half
		var pos: Vector3
		var tangent: Vector3
		var yaw := 0.0 if up else PI
		if dist < _run:
			var k := dist / _run if up else 1.0 - dist / _run
			pos = point(k) + Vector3.RIGHT * (0.0 if up else LANE)
			tangent = point(k + 0.001) - point(k - 0.001)
			if not up:
				tangent = -tangent
		else:
			# Полукруг вокруг приводного шкива вместо скачка на соседнюю ветвь.
			var arc := (dist - _run) / RADIUS
			yaw -= arc
			pos = (_path[-1] if up else _path[0]) + Vector3.RIGHT * RADIUS
			pos -= Basis(Vector3.UP, yaw).x * RADIUS
			tangent = Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var taken := false
		for other in _occupied:
			if absf(other.x - pos.x) < 1.55 and other.distance_squared_to(pos) < 13.0 * 13.0:
				taken = true
				break
		if taken:
			continue
		var sway := sin(s * TAU * 8.0 / _lap + i) * 0.06
		_handles.set_instance_transform(visible_count, Transform3D(L.hanger_basis(yaw, -0.08, sway), pos))
		_cars.set_instance_transform(visible_count, Transform3D(Basis.looking_at(tangent, Vector3.UP), pos))
		visible_count += 1
	_handles.visible_instance_count = visible_count
	_cars.visible_instance_count = visible_count

