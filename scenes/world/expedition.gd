extends Node3D
## Декорации вне маршрутов. Коллизии есть у техники, лагеря и крупных торосов.
const WORLD := preload("res://scenes/world/frontier.gd")
const KIT := preload("res://scenes/world/field_kit.gd")
const FOOTPRINT := {
	"Relay": Vector3(1.25, 3.0, 1.24),
	"Crawler": Vector3(3.52, 2.64, 5.34),
	"Sledge": Vector3(1.11, 0.81, 2.61),
	"Cache": Vector3.ONE,
	"Drum": Vector3(.69, .9, .69),
	"Shelter": Vector3(2.24, 1.49, 2.75),
	"Bivouac": Vector3(2.24, 1.49, 2.75),
}
var terrain: Node
var lake: Node
var _rng := RandomNumberGenerator.new()
var _detail := {}
var _ice_shape: Shape3D

func _ready() -> void:
	if not lake:
		_build.call_deferred()


func _build() -> void:
	terrain = get_tree().get_first_node_in_group("terrain")
	lake = get_tree().get_first_node_in_group("ice_lake")
	if not terrain or not lake:
		return
	populate(terrain, lake)


func populate(land: Node, river: Node) -> void:
	terrain = land
	lake = river
	_rng.seed = 30681
	# Луг и место разгрузки
	_camp("Relay", -6, 2460, .54)
	_camp("Sledge", 1.7, 2476, .79)
	_camp("Cache", 2.4, 2478, .26)
	_camp("Drum", 1.4, 2478.7, 0)
	_camp("Crawler", 20, 2463, -.86)
	# Берег. Свободный центр для переноски груза и возрождения.
	_camp("Relay", -9, 2322, .75)
	_camp("Shelter", -8, 2330, .89)
	_camp("Sledge", -5.7, 2332, -.4)
	_camp("Bivouac", -13, 2326, 1.0)
	_camp("Crawler", 9.6, 2325.4, -.74)
	_camp("Cache", 5.3, 2326.8, .9)
	_camp("Cache", 6.5, 2326.3, .11)
	_camp("Relay", 19, -2359, -.8)
	_camp("Sledge", 12, -2364, .11)
	_camp("Bivouac", -16, -3391, 1.0)
	_camp("Cache", -14, -3390, .24)
	_camp("Relay", -26, -3459, -.027)
	_camp("Relay", 31, -4269, -.7)
	# Группы торосов оставляют свободными каток, горку, проходы завала и лабиринт.
	_ice_shape = KIT.mesh("PackIce").create_convex_shape(true, true)
	for point in [Vector2(24,2259),Vector2(-19,2233),Vector2(64,2211),Vector2(-48,2199)]:
		_floe(point.x, point.y)
	for z in range(1875, 276, -76):
		if z < 1335 and z > 955:
			continue
		for side in [-1,1]:
			_floe(side * _rng.randf_range(19,104), z + _rng.randf_range(-18,18))
	# Мелкая осыпь вдоль склонов, края лавинной долины и подножья пика.
	for band in [Vector2i(-80,-2280),Vector2i(-3420,-4210),Vector2i(-4310,-4700)]:
		for z in range(band.x,band.y,-54):
			for side in [-1,1]:
				var x: float = _rng.randf_range(38,184)*side
				for i in 12:
					var u := x + _rng.randfn(0,3.8)
					var v := z + _rng.randfn(0,3.3)
					var y: float = terrain.height_at(u,v)
					if y < -4 or absf(terrain.height_at(u+0.4,v)-y) > .27:
						continue
					var r := _rng.randf_range(.12,.43)
					_queue("Scree%d" % (i % 2), Vector3(u,y-.04,v),r)
	_scree_banks()
	_snow_drifts()
	_survey_camps()
	_flush()


# Ветер сдувает снег с низких гряд по краям маршрута. К центру остаются
# только мелкие осколки. Генератор не меняет позиции твёрдых препятствий.
func _scree_banks() -> void:
	const HILL := preload("res://scenes/world/snow_hill_layout.gd")
	_rng.seed = 19143
	var s := 42.0
	while s < HILL.total() - 24.0:
		var side := HILL.dir(s).orthogonal() * _side()
		var width := HILL.half_w(s) * _rng.randf_range(.66, 1.16)
		_fan(HILL.at(s) + side * width, side, _rng.randf_range(.39, .87))
		s += _rng.randf_range(19, 52)
	s = 28.0
	while s < WasteLayout.length() - 24.0:
		var side := WasteLayout.side_at(s) * _side()
		var bank := WasteLayout.point_at(s) + side * _rng.randf_range(6, 18)
		if WasteLayout.ravine_dist(bank.x, bank.y) > 6.0:
			_fan(bank, side, _rng.randf_range(.31, .75))
		s += _rng.randf_range(16, 43)
	s = 24.0
	while s < AvalancheLayout.RIFT_S - 15.0:
		var side := Vector2(_side(), 0)
		var bank := Vector2(AvalancheLayout.center_x(s), AvalancheLayout.z_of(s))
		_fan(bank + side * _rng.randf_range(16, 52), side, _rng.randf_range(.48, .92))
		s += _rng.randf_range(19, 41)
	for z in range(-4310, -4470, -19):
		var side := Vector2(_side(), 0)
		_fan(Vector2(-25, z) + side * _rng.randf_range(8, 24), side, .65)


func _side() -> float:
	return 1.0 if _rng.randf() > .5 else -1.0


func _fan(center: Vector2, side: Vector2, size: float) -> void:
	var drift := side.rotated(_rng.randf_range(-.9, .9))
	for i in _rng.randi_range(10, 21):
		var k := 0.0 if i == 0 else _rng.randf()
		var p := center - drift * k * size * 9.0 + drift.orthogonal() * _rng.randfn(0, .45 + k * 1.55)
		var radius := size * (1.0 if i == 0 else _rng.randf_range(.24, .81) * (1.0 - k * .77))
		var y: float = terrain.height_at(p.x, p.y)
		if y < -5.0 or absf(terrain.height_at(p.x + radius, p.y) - y) > radius * .57 or absf(terrain.height_at(p.x, p.y + radius) - y) > radius * .57:
			continue
		var point := Vector3(p.x, y - radius * .09, p.y)
		_queue("Scree%d" % (i % 2), point, radius, _rng.randf_range(.48, .83))


# Узкие заструги по ветру. Глубокое основание уходит под снег,
# а касательная плоскость повторяет склон. У трещин пропускаем весь гребень.
func _snow_drifts() -> void:
	const HILL := preload("res://scenes/world/snow_hill_layout.gd")
	_rng.seed = 38085
	var s := 31.0
	while s < HILL.open_end_s() - 12.0:
		_drift_line(HILL.at(s), .97 + .35 * sin(s * .019))
		s += _rng.randf_range(7, 17)
	s = 22.0
	while s < AvalancheLayout.RIFT_S - 20:
		_drift_line(Vector2(AvalancheLayout.center_x(s), AvalancheLayout.z_of(s)), -.97 + .38 * sin(s * .013))
		s += _rng.randf_range(7, 16)


func _drift_line(center: Vector2, angle: float) -> void:
	var start := center + Vector2(_side() * _rng.randf_range(5.5, 23), 0)
	var upwind := Vector2(cos(angle), -sin(angle))
	for i in _rng.randi_range(3, 7):
		var p := start + upwind * i * 1.47 + upwind.orthogonal() * _rng.randfn(0, 2.8)
		var y: float = terrain.height_at(p.x, p.y)
		var dx: float = (terrain.height_at(p.x+1, p.y) - terrain.height_at(p.x-1, p.y)) * .5
		var dz: float = (terrain.height_at(p.x, p.y+1) - terrain.height_at(p.x, p.y-1)) * .5
		var normal := Vector3(-dx, 1, -dz).normalized()
		if normal.y < .91:
			continue
		var basis := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, angle + _rng.randfn(0, .13))
		var size := Vector3(_rng.randf_range(.66, 1.51), _rng.randf_range(.58, 1.14), _rng.randf_range(.56, 1.6))
		var tr := Transform3D(basis * Basis.from_scale(size), Vector3(p.x, y - .018, p.y))
		var fits := true
		for end in [-2.35, -1.2, 1.2, 2.35]:
			var q: Vector3 = tr.origin + tr.basis.z * end
			if absf(terrain.height_at(q.x, q.z) - q.y) > .105:
				fits = false
				break
		if fits:
			_store("Sastrugi", tr)


# Survey camps are landmarks and heat sources, never respawn checkpoints.
func _survey_camps() -> void:
	for i in WORLD.CAMPS.size():
		var p:Vector2 = WORLD.CAMPS[i]
		var side := signf(p.x)
		_camp("Relay", p.x + 5.2*side, p.y - 2., .77*i)
		_camp("Shelter" if i%2 else "Bivouac", p.x - 3.3, p.y - 4.5, .15*i)
		var fire := preload("res://scenes/world/heat_source.gd").new()
		fire.position = Vector3(p.x, terrain.height_at(p.x,p.y), p.y)
		add_child(fire)
		if i%3==0:
			_camp("Crawler", p.x+7., p.y+5., -.48)
			_camp("Drum", p.x+4., p.y+4., -.12)
		elif i%3==1:
			_camp("Sledge", p.x-4., p.y+2., 1.15)
			_camp("Cache", p.x-5.3, p.y+3.4, .12)
		else:
			_camp("Cache", p.x+4., p.y+3., .06)
			_camp("Shelter", p.x+1.6, p.y-6., -.9)
		for j in 3:
			var dir := Vector2.from_angle(i+j*2.15)
			_fan(p+dir*13., dir, .82)


func _camp(key: String, x: float, z: float, yaw: float) -> void:
	var size: Vector3 = FOOTPRINT[key]
	var p := Vector3(x, terrain.height_at(x,z)-.06, z)
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis(Vector3.UP,yaw),p)
	body.add_to_group("safe_ground")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y*.5
	body.add_child(col)
	KIT.put(body,key,col.position if key in ["Drum","Cache"] else Vector3.ZERO)
	add_child(body)


func _floe(x: float, z: float) -> void:
	for i in 4:
		var u := x+_rng.randf_range(-5,5)
		var v := z+_rng.randf_range(-4,4)
		var p := Vector3(u,IceRiver.river_y(v),v)
		var scale_factor := _rng.randf_range(.68,1.8) if i == 0 else _rng.randf_range(.22,.82)
		var radius := 3.3*scale_factor
		if not IceRiver.in_lake(u,v,radius) or lake.is_hole(u,v,radius) or IceRiver.thin_ice(u,v):
			continue
		var safe := true
		for w in lake.weak_spots:
			if Vector2(w.x-u,w.y-v).length_squared() < (w.z+radius)*(w.z+radius):
				safe = false
				break
		if not safe:
			continue
		p.y -= scale_factor*.28
		var tr := _queue("PackIce", p, scale_factor)
		var col := CollisionShape3D.new()
		col.shape = _ice_shape
		var body := StaticBody3D.new()
		body.transform = tr
		body.add_child(col)
		add_child(body)


func _queue(key: String, p: Vector3, factor: float, flatten := 1.0) -> Transform3D:
	var tr := Transform3D(Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3(1, flatten, 1) * factor),p)
	_store(key, tr)
	return tr


func _store(key: String, tr: Transform3D) -> void:
	var p := tr.origin
	var sector := Vector2i(floori(p.x/110),floori(p.z/110))
	if not _detail.has(sector):
		_detail[sector] = {}
	var groups: Dictionary = _detail[sector]
	if not groups.has(key):
		groups[key] = []
	groups[key].append(tr)


func _flush() -> void:
	var ridge := KIT.mesh("Sastrugi").duplicate() as ArrayMesh
	ridge.surface_set_material(0, terrain._mat_for_z(-350.0))
	for sector in _detail:
		for key in _detail[sector]:
			var items: Array = _detail[sector][key]
			var origin: Vector3 = items[0].origin
			var batch := MultiMesh.new()
			batch.mesh = ridge if key == "Sastrugi" else KIT.mesh(key)
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.instance_count = items.size()
			for i in items.size():
				batch.set_instance_transform(i, Transform3D(items[i].basis,items[i].origin-origin))
			var group := MultiMeshInstance3D.new()
			group.position = origin
			group.multimesh = batch
			group.visibility_range_end = 330.0 if key == "PackIce" else 85.0
			group.visibility_range_end_margin = 8.0
			if key != "PackIce":
				group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(group)
	_detail.clear()
