class_name SnowTerrain
extends StaticBody3D
## Процедурный рельеф снежной планеты «Борея».
## Высота в каждой точке = лёгкий шум + специально спланированные участки.
## Центральная полоса сохраняет сетку 1,5 м для ловушек. Полная
## ширина с боковыми участками определяется Frontier.half_width(z).
const Frontier := preload("res://scenes/world/frontier.gd")
const Flanks := preload("res://scenes/world/flank_mesh.gd")
var _frontier: Frontier

@export var size_x := 540.0
@export var size_z := 6675.0 + IceRiver.SOUTH_SHIFT
@export var north_edge_z := -5460.0
@export var cell := 1.5
@export var noise_seed := 7
@export var terrain_material: Material

## Трещины: (центр по z, полуширина)
const CREVASSES := [Vector2(-12.0, 3.0), Vector2(-30.0, 3.5)]
const CREVASSE_DEPTH := -30.0
const LAKE_CENTER := Vector2(0.0, -175.0)     ## (в старых координатах)
const OLD_NORTH_EDGE := -215.0                 ## северный край мира в старых координатах
## Каньон: ущелья в плато (canyon_layout.gd); горловина — до ABYSS_S, дно пропасти — ABYSS_Y
const ABYSS_HALF := 300.0
const ABYSS_S := 274.0       ## горловина заходит под площадку A — без щели
const ABYSS_N := CanyonLayout.Z_MIN
const HILL := preload("res://scenes/world/snow_hill_layout.gd")
const NORTH_SHADER := preload("res://shaders/snow_north.gdshader")
const ABYSS_Y := CanyonLayout.ABYSS_Y
const SOUTH_SHIFT := IceRiver.SOUTH_SHIFT
# Масштаб исходных гряд сохраняется у основной тропы.
const VALLEY_WING_OUT := 516.
const HILL_WING_OUT := 2634.
const LAKE_RADIUS := Vector2(24.0, 17.0)
const CRASH_NOSE := Vector2(0.0, 1104.0 + IceRiver.SOUTH_SHIFT)
const CRASH_TAIL := Vector2(12.0, 1204.0 + IceRiver.SOUTH_SHIFT)
const LANDING_PAD := Vector2(18., 2496.6)
var _crags := FastNoiseLite.new()
const BASE_START_Z := 950.0 + IceRiver.SOUTH_SHIFT   ## Отсюда на юг начинается база (луг)
const BASE_SPAWN := Vector2(8.0, 1084.0 + IceRiver.SOUTH_SHIFT)   ## Где появляются дроны

## Текстуры земли (нарисованы для игры: цвет + объём)
const TEXTURES := {
	"moss_tex": preload("res://assets/textures/terrain/moss_albedo.png"),
	"moss_nrm": preload("res://assets/textures/terrain/moss_normal.png"),
	"soil_tex": preload("res://assets/textures/terrain/soil_albedo.png"),
	"soil_nrm": preload("res://assets/textures/terrain/soil_normal.png"),
	"rock_tex": preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg"),
	"rock_nrm": preload("res://assets/ropeway/rocks/textures/rock_face_03_nor_gl_2k.jpg"),
	"snow_tex": preload("res://assets/textures/terrain/snow_albedo.png"),
	"snow_nrm": preload("res://assets/textures/terrain/snow_normal.png"),
}

var _noise := FastNoiseLite.new()
var _big_noise := FastNoiseLite.new()
var _north_mat: ShaderMaterial


func _mat_for_z(z: float) -> Material:
	return _north_mat if (_north_mat != null and z < 250.0 + SOUTH_SHIFT) else terrain_material


func _ready() -> void:
	add_to_group("safe_ground")
	add_to_group("terrain")
	add_to_group("gfx_listeners")
	if _distant:
		_stream_distant()
		return
	_prepare()
	_build()

# First six rows cover the base, the shore and the whole descent camera path.
# Independent samplers keep the worker's height caches out of the live world.
const CHUNK := 64
const BASE_ROWS := 6 * CHUNK
var _pending: Thread
var _distant: Thread
var _rest: SnowTerrain
var _stop := false
var _grid_tiles := 0
var _staged := false

func sampler() -> SnowTerrain:
	var copy := SnowTerrain.new()
	copy.size_x = size_x
	copy.size_z = size_z
	copy.north_edge_z = north_edge_z
	copy.cell = cell
	copy.noise_seed = noise_seed
	copy.terrain_material = terrain_material.duplicate()
	copy._prepare()
	return copy

func prepare_surface(staged := false) -> void:
	# In co-op the crew and both flight and surface assets are resident at
	# transition. Keep only the first kilometre of the route until orbit unloads.
	_staged = staged
	_prepare()
	_rest = sampler()
	_rest.terrain_material = terrain_material
	_rest._north_mat = _north_mat
	_pending = Thread.new()
	_distant = Thread.new()
	if _pending.start(_build.bind(0, BASE_ROWS)) != OK:
		_pending = null
		_distant = null
		_rest.free()
		return
	if _distant.start(_rest._build_route.bind(staged), Thread.PRIORITY_LOW) != OK:
		_pending.wait_to_finish()
		_pending = null
		_distant = null
		_rest.free()
		for child in get_children():
			child.free()

func _build_route(staged: bool) -> void:
	# Initialise the shared route lookups before any distant guide asks for them.
	HILL.total()
	WasteLayout.length()
	MountainLayout.road_len()
	MountainLayout.gl_cracks()
	if not _stop:
		_build(BASE_ROWS, BASE_ROWS * 2 if staged else -1)

func base_busy() -> bool:
	return _pending != null and _pending.is_alive()

func finish_base() -> void:
	if _pending:
		_pending.wait_to_finish()
		_pending = null

func _stream_distant() -> void:
	await get_tree().process_frame
	if _stop: return
	await _transfer_tiles()
	if _stop: return
	if _staged:
		_rest._grid_tiles = 0
		_distant = Thread.new()
		if _distant.start(_rest._build.bind(BASE_ROWS * 2), Thread.PRIORITY_LOW) == OK:
			await _transfer_tiles()
		else:
			_distant = null
			_rest._build(BASE_ROWS * 2)
			await _attach_tiles()
	if not _stop: _rest.free()

func _transfer_tiles() -> void:
	while _distant.is_alive():
		await get_tree().process_frame
		if _stop: return
	_distant.wait_to_finish()
	_distant = null
	await _attach_tiles()

func _attach_tiles() -> void:
	# Budget for the physics server as well as add_child itself. The central
	# grid uses high resolution triangle meshes, the outer slopes are lighter.
	var count := 0
	for child in _rest.get_children():
		count += 1
		if count <= _rest._grid_tiles or count % 4 == 0:
			await get_tree().process_frame
		if _stop: return
		_rest.remove_child(child)
		add_child(child)

func stop_streaming() -> void:
	_stop = true
	if is_instance_valid(_rest): _rest._stop = true

func cancel_surface() -> void:
	stop_streaming()
	finish_base()
	if is_instance_valid(_rest):
		if _distant:
			_distant.wait_to_finish()
			_distant = null
		_rest.free()

func _exit_tree() -> void:
	cancel_surface()

func _prepare():
	_noise.seed = noise_seed
	_frontier = Frontier.new(noise_seed)
	_crags.seed = noise_seed + 53
	_crags.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_crags.frequency = .00265
	_crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crags.fractal_octaves = 6
	_crags.fractal_gain = .49
	_crags.fractal_weighted_strength = .24
	_noise.frequency = 0.03
	_noise.fractal_octaves = 3
	_big_noise.seed = noise_seed + 1
	_big_noise.frequency = 0.008
	var sm := terrain_material as ShaderMaterial
	if sm:
		sm.set_shader_parameter("bedding",preload("res://assets/expedition/bedding.png"))
		sm.set_shader_parameter("moraine",preload("res://assets/expedition/moraine.png"))
		sm.set_shader_parameter("drift", preload("res://assets/expedition/drift.png"))
		sm.set_shader_parameter("wind_field", preload("res://assets/expedition/weather.png"))
		for key in TEXTURES:
			sm.set_shader_parameter(key, TEXTURES[key])
		# шаг 132: снег в горах — фото-текстура (если файлы на месте)
		if ResourceLoader.exists("res://assets/glacier/snow013_color.jpg"):
			sm.set_shader_parameter("snow2_tex", load("res://assets/glacier/snow013_color.jpg"))
			sm.set_shader_parameter("snow2_nrm", load("res://assets/glacier/snow013_normal.jpg"))
			sm.set_shader_parameter("snow2_on", 1.0)
		# Общие карты породы для всех масштабов, в том числе у северного материала.
		for layer in ["cliff", "hill_rock"]:
			sm.set_shader_parameter(layer + "_tex", TEXTURES["rock_tex"])
			sm.set_shader_parameter(layer + "_nrm", TEXTURES["rock_nrm"])
			sm.set_shader_parameter(layer + "_on", 1.0)
		sm.set_shader_parameter("meadow_spawn", BASE_SPAWN)
		sm.set_shader_parameter("meadow_start_z", BASE_START_Z + 15.0)
		sm.set_shader_parameter("meadow_full_z", BASE_START_Z + 85.0)
		sm.set_shader_parameter("ice_wall_rect", Vector4(-360.0, IceRiver.CANYON_S + 1.0, 360.0, IceRiver.CANYON_S + 40.0))   # шаг 139: ледяные стены — только у прохода
		sm.set_shader_parameter("granite_rect", Vector4(-2700.0, HILL.Z_TOP - 80.0, 2700.0, HILL.Z_FOOT + 180.0))  # шаг 143: цельный гранит на всех боковых хребтах пропасти без цветовых швов
		sm.set_shader_parameter("valley_rect", Vector4(-520.0, AvalancheLayout.N_Z, 520.0, AvalancheLayout.S_Z + AvalancheLayout.CALM))
		_north_mat = ShaderMaterial.new()
		_north_mat.shader = NORTH_SHADER
		for p in ["wind_field", "drift","bedding", "moraine", "snow_tex", "snow_nrm", "snow2_tex", "snow2_nrm", "snow2_on", "cliff_tex", "cliff_nrm", "cliff_on",
				"hill_rock_tex", "hill_rock_nrm", "hill_rock_on", "ground_scale", "normal_strength", "snow_tint",
				"ice_color", "sparkle_amount", "ice_wall_rect", "peak_z", "granite_rect", "valley_rect"]:
			_north_mat.set_shader_parameter(p, sm.get_shader_parameter(p))


func set_gfx_level(level: int) -> void:
	for material in [terrain_material, _north_mat]:
		if material is ShaderMaterial:
			material.set_shader_parameter("detail_range", [.36,.68,1.][level])



func world_half_width(z: float) -> float:
	return Frontier.half_width(z)


func height_at(x: float, z: float) -> float:
	var ax := absf(x)
	if z >= 1840. and ax <= 820.:
		return _basin(x,z)
	if z > 1640. and ax < 1120.:
		var k := smoothstep(1640.,1840.,z)*(1.-smoothstep(820.,1120.,ax))
		return lerpf(_inland(x,z),_basin(x,z),k)
	return _inland(x,z)


func _inland(x: float, z: float) -> float:
	var ax := absf(x)
	if ax < 48. or (ax < 74. and z < 2315.) or _frontier == null:
		return _route_height(x,z)
	var k := _frontier.influence(ax,z)
	if k <= 0.: return _route_height(x,z)
	var h := _frontier.elevation(x,z)
	if k >= 1.: return h
	return lerpf(_route_height(x,z),h,k)


func _route_height(x: float, z: float) -> float:
	if z >= 520.0 + SOUTH_SHIFT:
		return _basin(x,z)
	if z <= AvalancheLayout.N_Z:
		return _peak_height(x, z)          # шаг 72: за Лавинной долиной — Пик (прежний мир убран)
	if z <= WasteLayout.N_Z:
		var hv := _valley_height(x, z)
		# у северного края долина переходит в прежний мир (площадка перед Трещинами)
		var tn := smoothstep(AvalancheLayout.N_Z + 40.0, AvalancheLayout.N_Z, z)
		if tn > 0.0:
			hv = lerpf(hv, _peak_height(x, AvalancheLayout.N_Z), tn)
		return hv
	if z <= IceRiver.CANYON_N:
		var h := _waste_height(x, z)
		# у северного края пустошь переходит в Лавинную долину
		var t := smoothstep(WasteLayout.N_Z + 60.0, WasteLayout.N_Z, z)
		if t > 0.0:
			h = lerpf(h, _valley_height(x, WasteLayout.N_Z), t)
		return h
	if z >= IceRiver.CANYON_S + 2.0:
		return _field_height(x, z)
	if z <= IceRiver.CANYON_S - 2.0:
		# шаг 139: Снежная гора (вместо каньона); у северного края — плавно в пустошь
		var hc := _hill_height(x, z)
		var kn := smoothstep(IceRiver.CANYON_N, IceRiver.CANYON_N + 22.0, z)
		if kn < 1.0:
			hc = lerpf(_waste_height(x, z), hc, kn)
		return hc
	var k := (z - (IceRiver.CANYON_S - 2.0)) / 4.0
	return lerpf(_hill_height(x, z), _field_height(x, z), k)


## Снежная пустошь: сугробы и заструги, у тропы ровнее, ледниковые овраги, по бокам горы
func _waste_height(x: float, z: float) -> float:
	var ax := absf(x)
	var bn := _big_noise.get_noise_2d(x * 1.6, z * 1.6)
	var dunes := bn * 2.4 + _noise.get_noise_2d(x * 0.55, z * 0.55) * 0.9
	# заструги — мелкие гребешки, вытянутые поперёк ветра
	var sas := 0.2 * sin(x * 0.5 + z * 0.33 + _noise.get_noise_2d(x * 1.7, z * 1.7) * 3.0)
	var pd := WasteLayout.path_dist(x, z)
	var h := WasteLayout.base_y(z) + (dunes + sas) * lerpf(0.22, 1.0, smoothstep(4.0, 16.0, pd))
	# Скруглённые снежные губы, крутые борта и пологое русло. Эта же сетка идёт в коллизию.
	var rim := WasteLayout.ravine_at(x, z)
	if rim.x < 3.5:
		var lip := 0.29 * smoothstep(-1.6, 0.0, rim.x) * (1.0 - smoothstep(0.0, 3.5, rim.x))
		var bed := rim.y - WasteLayout.RAVINE_DEPTH + bn * 0.36 + sas * 0.24
		h = lerpf(h + lip, bed, smoothstep(0.0, -WasteLayout.BED_EDGE, -rim.x))
	# у выхода со Снежной горы — ровно, на уровне берега
	h = lerpf(h, -2.5, smoothstep(-2390.0, -2357.0, z))
	# горы по бокам — предгорья пустоши без открытых плоских граней
	var edge := clampf((ax - 286.0) * 1.35, 0.0, 82.0) * (1.0 - 0.65 * smoothstep(950.0, 1550.0, ax))
	return h + edge + edge * 0.25 * _big_noise.get_noise_2d(z * 2.0, x * 2.0)


## Шаг 72–73: Пик (MountainLayout) — предвершина со спиральной тропой и главная вершина к северу;
## вокруг равнина, по краям — зубчатые горы-рамка
func _peak_height(x: float, z: float) -> float:
	var n1 := _big_noise.get_noise_2d(x * 1.8, z * 1.8)
	var n2 := _noise.get_noise_2d(x * 0.6, z * 0.6)
	var dx := x - MountainLayout.CX
	var dz := z - MountainLayout.CZ
	var r := sqrt(dx * dx + dz * dz)
	var bx := x - MountainLayout.BX
	var bz := z - MountainLayout.BZ
	var rb := sqrt(bx * bx + bz * bz)
	var calm := minf(smoothstep(MountainLayout.R0 + 15.0, MountainLayout.R0 + 70.0, r), smoothstep(250.0, 320.0, rb))
	var plain := MountainLayout.BASE_Y + (n2 * 0.6 + 2.0 * _big_noise.get_noise_2d(x * 0.7, z * 0.7)) * calm
	# горы-рамка: край неровный (отроги и заливы), склоны с контрфорсами, наверху — зубцы и пики
	var wob := _big_noise.get_noise_2d(z * 0.9 + 77.0, 3.0) * 40.0 + _noise.get_noise_2d(z * 0.25, 9.0) * 10.0
	var wob2 := _big_noise.get_noise_2d(x * 0.9 - 51.0, 7.0) * 40.0
	var ex := clampf((absf(x) - MountainLayout.EDGE_X - wob) * 1.6, 0.0, 160.0)
	var en := clampf((MountainLayout.PLAIN_N - z - wob2) * 1.6, 0.0, 160.0)
	var f := maxf(ex, en)
	if f > 0.0:
		var rn := 1.0 - absf(_big_noise.get_noise_2d(x * 1.15 + 300.0, z * 1.15))
		var gully := absf(sin((x + z) * 0.045 + n1 * 3.0)) * 2.0 - 1.0
		plain += f * (1.0 + 0.3 * n1) + gully * 9.0 * smoothstep(5.0, 40.0, f) + pow(rn, 3.0) * 190.0 * smoothstep(15.0, 120.0, f)
	var h := plain
	var g := MountainLayout.ground(x, z, n1, n2)
	if not is_nan(g):
		h = maxf(h, g)
	var gb := MountainLayout.block(x, z, n1, n2)
	if not is_nan(gb):
		h = maxf(h, gb)
	# шаг 79: широкая пропасть с выступами
	var cv := MountainLayout.sp_carve(x, z, 0., h)
	if not is_nan(cv):
		h = minf(h, cv)
	# шаг 86: ледник — ровное поле внутри и плавный снежно-каменистый откос по краям
	var gv := MountainLayout.gl_carve(x, z, h)
	if not is_nan(gv):
		h = gv
	return h


## Лавинная долина: широкое снежное дно вдоль тропы, по бокам — выразительные альпийские горы с кулуарами и гребнями
func _valley_height(x: float, z: float) -> float:
	var s := AvalancheLayout.s_of(z)
	var cx := AvalancheLayout.center_x(s)
	var hw := AvalancheLayout.half_w(s)
	var dx := x - cx
	var d := absf(dx) - hw
	var h := AvalancheLayout.floor_y(s)
	# широкое дно: мелкие сугробы, к краям чуть выше (тропа — посередине)
	h += _noise.get_noise_2d(x * 0.7, z * 0.7) * 0.45 + 0.00032 * minf(dx * dx, hw * hw)
	# шаг 66: трещины поперёк дна в зоне погони
	h += AvalancheLayout.crack_off(x, s)
	if d > 0.0:
		# Плавный продольный профиль долины: без отвесных «обрезков» у южного входа (z=-3368) и у Пика (z=-4288)
		var south_w := smoothstep(0.0, 58.0, s)
		var north_w := 1.0 - smoothstep(AvalancheLayout.LENGTH - 68.0, AvalancheLayout.LENGTH, s)
		var end_out := smoothstep(28.0, 100.0, s) * (1.0 - smoothstep(AvalancheLayout.LENGTH - 100.0, AvalancheLayout.LENGTH - 28.0, s))
		var wall_env := south_w * north_w * lerpf(1.0, end_out, smoothstep(375.0, 415.0, absf(x)))
		var peaks_env := smoothstep(28.0, 185.0, s) * (1.0 - smoothstep(AvalancheLayout.LENGTH - 185.0, AvalancheLayout.LENGTH - 28.0, s))

		# Геологический сдвиг (domain warp): убираем прямые линейки вдоль X/Z — гребни и кулуары вьются естественно
		var side_tag := signf(dx) * 410.0
		var wx := x + _big_noise.get_noise_2d(x * 0.42 + 19.0, z * 0.42 - 37.0) * 48.0
		var wz := z + _big_noise.get_noise_2d(x * 0.42 - 61.0, z * 0.42 + 23.0) * 48.0
		var rib := _big_noise.get_noise_2d(wx * 0.72 + side_tag, wz * 0.72)
		var ridge1 := 1.0 - absf(_big_noise.get_noise_2d(wx * 0.56 + 130.0, wz * 0.48 - 45.0))
		var ridge2 := 1.0 - absf(_big_noise.get_noise_2d(wx * 0.95 - 85.0, wz * 0.92 + 115.0))
		var detail := _noise.get_noise_2d(wx * 0.34, wz * 0.34)

		# Скальные откосы и заснеженные контрфорсы вдоль кромки долины
		var wall := 0.34 * d + 0.0052 * d * d
		wall += rib * 12.0 * smoothstep(10.0, 48.0, d)
		wall += (pow(ridge2, 2.0) - 0.32) * 18.0 * smoothstep(18.0, 75.0, d)
		wall += detail * 3.0 * smoothstep(4.0, 24.0, d)
		var outer_skirt := 1.0 - 0.65 * smoothstep(VALLEY_WING_OUT - 170.0, VALLEY_WING_OUT - 10.0, absf(x))
		h += minf(wall, 88.0 + rib * 16.0) * wall_env * outer_skirt

		# Скульптурные альпийские массивы и зубчатые пики на средней дистанции (d ≈ 125..245 м, высота ~185–265 м над дном),
		# которые за гребнем естественно спускаются в предгорья — без плоских обрезанных стен по краям сетки
		var rise := smoothstep(42.0, 145.0, d)
		var backslope := 1.0 - smoothstep(235.0, 395.0, d)
		var wing_cap := 1.0 - smoothstep(VALLEY_WING_OUT - 95.0, VALLEY_WING_OUT - 6.0, absf(x))
		var massif_env := rise * (0.16 + 0.84 * backslope) * wing_cap * peaks_env
		var summit := pow(ridge1, 1.85) * 115.0 + pow(ridge2, 2.15) * 38.0
		var massif_base := 65.0 + rib * 20.0 + detail * 7.0
		h += (massif_base + summit) * massif_env
	return h


## Ледяное поле и воронка: дно подо льдом шириной hw_at(z), берег, за ним горы
func _field_height(x: float, z: float) -> float:
	var ax := absf(x)
	var hw := IceRiver.hw_at(z)
	var ry := IceRiver.river_y(z)
	var water := smoothstep(IceRiver.CANYON_S, IceRiver.CANYON_S + 8.0, z)
	var inside := 1.0 - smoothstep(hw - 1.0, hw + 1.0, ax)
	var bed := ry - (IceRiver.WATER_GAP + IceRiver.lake_depth(x, z)) * water
	var shore := ry + clampf((ax - hw) * 0.35, 0.0, 6.0)
	var h := lerpf(shore, bed, inside)
	var edge := clampf((ax - hw - 12.0) * 1.5, 0.0, 45.0)
	var bn := _big_noise.get_noise_2d(z * 2.0, x * 2.0)
	var approach := smoothstep(285.,310.,z)*(1.-smoothstep(1860.,1918.,z))
	var h_out := h + (edge + edge * 0.15 * bn)*(1.-approach)
	var slim := maxf(HILL.side_limit(z), hw + 18.0 * smoothstep(235.0, 290.0, z))
	if approach>0. and ax>hw-12.:
		var ramp := ry + clampf((ax-hw)*.27, -2.5,6.)
		h_out = lerpf(h_out, ramp, approach*smoothstep(hw-12.,hw-6.,ax))
	if ax > slim and approach<1.:
		var n1 := _noise.get_noise_2d(x * 0.5, z * 0.5)
		return lerpf(_hill_side_ridge(x, z, ax, slim, h_out, bn, n1),h_out,approach)
	return h_out


## Ледяной каньон: горловина у z 302…279, дальше пропасть 60 м во всю ширину,
## отвесные стены и горы по бокам; в пропасти — три пруда на «столбах» (берег 4 м и обрыв)
func _canyon_height(x: float, z: float) -> float:
	var ax := absf(x)
	var bn := _big_noise.get_noise_2d(z * 2.0, x * 2.0)
	# северная кромка: берег старого озера на его уровне (над ним — стена плато)
	if z < CanyonLayout.Z_MIN and ax < IceRiver.LAKE_HALF:
		return IceRiver.river_y(IceRiver.CANYON_N - 0.1)
	# горловина: ровный снег шириной 28 м, по бокам — стены
	if z > ABYSS_S:
		var wall := clampf((ax - 14.0) * 4.0, 0.0, 30.0)
		return wall + wall * 0.2 * bn + clampf((ax - 40.0) * 0.6, 0.0, 30.0)
	# пещера-«убежище»: ровный пол под ледяной крышей
	if CanyonLayout.in_cave(x, z):
		return CanyonLayout.CAVE_Y - 0.02
	# ущелья в ледяном плато: внутри — пропасть, по краю — отвесная стена
	var d := CanyonLayout.wall_d(x, z)
	var floor_y := ABYSS_Y + _noise.get_noise_2d(x * 0.7, z * 0.7) * 4.0
	var top := CanyonLayout.PLATEAU + bn * 4.0 + clampf((ax - 345.0) * 1.5, 0.0, 25.0)
	var h := floor_y
	if d > 0.0:
		h = lerpf(floor_y, top, smoothstep(0.0, CanyonLayout.WALL, d))
	# пруды: дно под водой, береговая кромка и обрыв в пропасть
	for p in IceRiver.POOLS:
		var px := maxf(maxf(p[0] - x, x - p[1]), 0.0)
		var pz := maxf(maxf(p[2] - z, z - p[3]), 0.0)
		var pd := sqrt(px * px + pz * pz)
		var y: float = p[4]
		if pd <= 0.0:
			var inner := minf(minf(x - p[0], p[1] - x), minf(z - p[2], p[3] - z))
			var bed := y - IceRiver.WATER_GAP - IceRiver.lake_depth(x, z)
			return lerpf(y - 0.02, bed, smoothstep(0.6, 2.6, inner))
		# кромка неровной ширины (4…7.4 м), обрыв — уступами (не плоская стенка)
		var rw := 4.0 + CanyonLayout.pool_rim_extra(x, z)
		var s := pd - rw
		# за 4 м кромка чуть понижается (дороги, подходящие к пруду снизу, не упираются в неё)
		var lip := maxf(minf(pd, rw) - 4.0, 0.0) * 0.35
		var rim := y - lip if s < 0.0 else y - lip - (s * 7.0 + 2.2 * sin(s * 1.3))
		h = maxf(h, rim)
	return h


## Объёмные альпийские хребты по флангам пропасти и Снежной горы (без скрытой впадины на кромке и плоских плит)
func _hill_side_ridge(x: float, z: float, ax: float, slim: float, base_h: float, bn: float, n1: float) -> float:
	var canyon_band := smoothstep(-135.0, -35.0, z) * (1.0 - smoothstep(235.0, 435.0, z))
	var bay_warp := _big_noise.get_noise_2d(signf(x) * 85.0, z * 0.18) * 32.0 * canyon_band
	var d := ax - (slim * 0.84 + bay_warp)
	if d <= 0.0:
		return base_h
	var side_tag := signf(x) * 340.0
	var wx := x + _big_noise.get_noise_2d(x * 0.42 + 29.0, z * 0.42 - 41.0) * 52.0
	var wz := z + _big_noise.get_noise_2d(x * 0.42 - 53.0, z * 0.42 + 19.0) * 52.0
	var r1 := 1.0 - absf(_big_noise.get_noise_2d(wx * 0.62 + 140.0 + side_tag * 0.3, wz * 0.54 - 60.0))
	var r2 := 1.0 - absf(_big_noise.get_noise_2d(wx * 1.15 - 95.0, wz * 1.08 + 110.0))
	var rib := _big_noise.get_noise_2d(wx * 0.78 + side_tag, wz * 0.78)
	var south_cap := 1.0 - smoothstep(235.0, 505.0, z)
	var north_k := smoothstep(-2340.0, -1820.0, z)
	# Плавный подъём плеча хребта без провала между вершиной (+300..+380) и краем пропасти
	var sh_target := lerpf(325.0, 140.0, smoothstep(-15.0, 290.0, z))
	var shoulder := lerpf(base_h, maxf(base_h, sh_target), smoothstep(8.0, 220.0, d) * canyon_band * south_cap)
	var foot_t := smoothstep(0.0, 180.0, d)
	var rise := smoothstep(20.0, 280.0, d)
	var backslope := 1.0 - 0.75 * smoothstep(1150.0, HILL_WING_OUT - 60.0, ax)
	var foothills := lerpf(0.0, 48.0, foot_t) * (1.0 + 0.16 * bn)
	var waste_edge := clampf((ax - 286.0) * 1.35, 0.0, 82.0) * (1.0 - 0.65 * smoothstep(950.0, 1550.0, ax)) * (1.0 + 0.25 * bn)
	var peaks := (38.0 + pow(r1, 1.55) * 145.0 + pow(r2, 1.85) * 62.0 + rib * 26.0 + n1 * 5.0) * rise * backslope * south_cap * north_k
	return shoulder + lerpf(waste_edge, foothills + peaks, north_k)


## Шаг 139: Снежная гора — склон над озером (подъёмник), вершина, трасса для сноуборда
## (изгибы, лес, гребень над ущельями, выкат), по бокам — высокие берега и горы
func _hill_height(x: float, z: float) -> float:
	var ax := absf(x)
	var bn := _big_noise.get_noise_2d(z * 2.0, x * 2.0)
	var n1 := _noise.get_noise_2d(x * 0.5, z * 0.5)
	var slim := HILL.side_limit(z)
	var zw := z + HILL.rim_warp_z(x, z)
	var s_soft := smoothstep(95.0, 290.0, ax)
	var z_top_eff := HILL.Z_TOP - 28.0 * s_soft
	var chasm_n_eff := HILL.CHASM_N + 12.0 * s_soft
	# Скульптурные плечи вершины и обрыва за пределами верхней станции (±85 м) — без плоской «взлётной полосы» на ±720 м
	var flank_k := smoothstep(85.0, 760.0, ax) * smoothstep(-320.0, -65.0, z) * (1.0 - smoothstep(-10.0, 56.0, zw))
	var shoulder_lift := flank_k * (84.0 + _big_noise.get_noise_2d(x * 0.42 + 90.0, z * 0.42) * 32.0)
	if zw > z_top_eff:
		# шаг 140: широкий уступ у льда → изогнутая пропасть с твёрдым дном и пологой тропой → гранёная стена
		var fy := HILL.face_y(z, x)
		var ledge_half := lerpf(155.0, IceRiver.PASS_HALF + 12.0, smoothstep(HILL.Z_FOOT - 2.0, 188.0, zw))
		var pw := clampf((ax - ledge_half) * 1.35, 0.0, 58.0) * smoothstep(HILL.CHASM_S - 2.0, HILL.CHASM_S + 4.0, zw)
		# стены пропасти и горы: колотые гранитные контрфорсы и кулуары без горизонтальных «слоёв»; в створе канатки чисто
		var wall_k := smoothstep(HILL.CHASM_S + 1.0, HILL.CHASM_S - 3.0, zw) * (1.0 - smoothstep(HILL.CHASM_S - 6.0, HILL.CHASM_S - 12.0, zw)) \
				+ smoothstep(chasm_n_eff + 8.0, chasm_n_eff - 6.0, zw) * smoothstep(z_top_eff + 2.0, z_top_eff + 20.0, zw)
		var lift_guard := 0.25 + 0.75 * smoothstep(7.0, 26.0, absf(x - (HILL.LIFT_X + 1.5)))
		var ramp_info := HILL.ascent_info(x, z)
		var ramp_k := 1.0 - smoothstep(14.0, 32.0, ramp_info.y)
		var hy := fy * 0.34 + zw * 0.85
		var buttress := _big_noise.get_noise_2d(x * 0.78 + hy * 0.22 + n1 * 16.0, hy * 0.68) * 10.5
		var couloir := _big_noise.get_noise_2d(x * 1.45 - hy * 0.36, fy * 0.28 + zw * 0.4) * 4.2 + n1 * 2.2
		var flank_sculpt := 1.0 + 1.35 * smoothstep(135.0, 440.0, ax)
		var rib := ((buttress + couloir) * lift_guard * flank_sculpt + n1 * 1.2) * (1.0 - ramp_k * 0.85)
		var floor_m := (1.0 - smoothstep(chasm_n_eff + 4.0, chasm_n_eff - 4.0, zw)) * smoothstep(HILL.CHASM_S - 8.0, HILL.CHASM_S - 14.0, zw)
		var floor_n := (maxf(bn, 0.0) * 3.2 + n1 * 0.6) * floor_m * (1.0 - ramp_k * 0.8)
		var ledge_n := n1 * 0.25 * smoothstep(HILL.CHASM_S + 2.0, HILL.CHASM_S + 5.0, zw)
		var h0 := fy + shoulder_lift + pw + rib * wall_k + floor_n + ledge_n
		if ramp_k > 0.001:
			var ramp_y := lerpf(HILL.CHASM_Y, HILL.LEDGE_Y, clampf(ramp_info.x, 0.0, 1.0)) + n1 * 0.2
			h0 = lerpf(h0, ramp_y, ramp_k)
		return _hill_side_ridge(x, z, ax, slim, h0, bn, n1)
	# открытый верхний склон плавно переходит в лесную трассу: огромная чаша с мягким поднятием бортов и ровными волнами
	var ok := HILL.open_k(x, z)
	var bowl_z := smoothstep(-2150.0, -1400.0, z) * (1.0 - smoothstep(-95.0, -28.0, z))
	var bank := 56.0 * pow(smoothstep(260.0, HILL.OPEN_HALF_W, ax), 1.32) * bowl_z
	var open_roll := n1 * 0.14 + bn * 1.1 * smoothstep(60.0, 300.0, ax)
	var h: float
	if ax > HILL.FAST_X:
		# далеко от трассы hill_y == slope_y(z) и off == 1.0: пропускаем перебор сегментов (ускоряет крылья в разы)
		h = HILL.slope_y(z) + lerpf(n1 * 1.1 + bn * 3.5, open_roll, ok) + bank
	else:
		var hinfo := HILL.hill_info(x, z)
		h = float(hinfo[0])
		var hw := HILL.half_w(float(hinfo[2]))
		var off := smoothstep(hw - 2.0, hw + 10.0, float(hinfo[1]))
		var forest_rough := n1 * lerpf(0.15, 1.1, off) + bn * 3.5 * off       # шаг 144: на трассе — ровнее
		h += lerpf(forest_rough, open_roll, ok) + bank
	# у вершины — ровная площадка под станцию, а по бокам она переходит в плечи склона
	h = lerpf(h, HILL.TOP_Y + n1 * 0.3, smoothstep(HILL.Z_START + 4.0, z_top_eff, zw)) + shoulder_lift
	return _hill_side_ridge(x, z, ax, slim, h, bn, n1)


# Keep the ice bed deep, but bring it up under the last few metres of ice.
# At the field entrance the contour runs almost east-west. Measure across
# it in Z there, otherwise one terrain cell spans the entire bank.
func _shore(x: float, z: float) -> float:
	var d := maxf(x - IceRiver.hw_at(z), z - IceRiver.LAKE_Z_START)
	if z < 2030.:
		var u := clampf((x-IceRiver.LAKE_HALF)/(IceRiver.FIELD_HALF-IceRiver.LAKE_HALF),0.,1.)
		var coast := IceRiver.FIELD_S - 36.*(.5-sin(asin(1.-2.*u)/3.))
		var across := maxf(z-coast,x-IceRiver.FIELD_HALF)
		if z < IceRiver.FIELD_S:
			d = across if x >= IceRiver.LAKE_HALF else maxf(d, minf(across, x-IceRiver.LAKE_HALF))
		else:
			d = minf(d, across)
	return d


# The ridges surrounding the landing basin. The distant expedition peak
# has its own weather and rope routes, independent of this snow line.
static func basin_slope(p: Vector3) -> bool:
	return p.z >= 1840. and absf(p.x) < 910. and (absf(p.x)>45. or p.z>2525.)


func _basin(x: float, z: float) -> float:
	var ax := absf(x)
	var d := _shore(ax,z)
	if d > -12. and d < 0.:
		d += 2.8*(.75+_noise.get_noise_2d(x,z))*smoothstep(-12.,-5.,d)*(1.-smoothstep(-3.,0.,d))
	if d < -2.:
		var depth := IceRiver.WATER_GAP + IceRiver.lake_depth(x,z)
		return lerpf(.055,-depth,smoothstep(2.,16.,-d))
	var local_z := z-SOUTH_SHIFT
	var n := _noise.get_noise_2d(x,local_z)
	var broad := _big_noise.get_noise_2d(x,local_z)
	var bank := .055 + maxf(0.,d)*(.14+.053*n+.068*broad)
	var meadow := smoothstep(2315.,2350.,z)
	var rolling := n*lerpf(.32,1.55,smoothstep(5.,16.,ax)) + maxf(0.,broad)*8.*smoothstep(20.,51.,ax)
	var ground := lerpf(minf(bank,5.+n*1.7+broad*3.),rolling,meadow)
	var pad := Vector2(x,z).distance_to(LANDING_PAD)
	if pad < 24.: ground = lerpf(.15,ground,smoothstep(14.,24.,pad))

	# Windward spurs divide into a close range around the meadow and
	# a higher, staggered divide beyond the moraine and supply shelters.
	var foot := lerpf(248.,52.,smoothstep(2290.,2460.,z))
	var run := ax-foot
	var apron := smoothstep(2.,102.,d)
	var flank := smoothstep(-8.,138.,run + 25.*broad) * apron
	if flank <= 0. and z < 2508. and ax < 632.: return ground
	var warp := _big_noise.get_noise_2d(x*.53+417.,z*.48)
	var fold := _crags.get_noise_2d(x*.84+warp*32.,z*.94+broad*11.)
	var ribs := _crags.get_noise_2d(x*2.7-z*.64,z*3.1)
	var crest := clampf(.48+.51*fold,0.,1.)
	var relief := .21+.57*crest+.22*warp+.088*ribs
	var ridge := 118.*(1.-smoothstep(122.,324.,run+warp*78.))
	var divide := 311.*smoothstep(350.,677.,ax+warp*136.)*(1.-smoothstep(730.,1050.,ax))
	var height := (22.+ridge+divide)*flank
	# Broad, climbable shoulders below the exposed ridges. Keep even the
	# saddles above the frost line before the last strip of terrain.
	var rear := smoothstep(2518.,2615.,z+8.*broad) * (75.+23.*crest+13.*warp)
	var outer := smoothstep(646.,809.,ax+13.*warp) * (83.+27.*crest)
	var shoulder := maxf(rear,outer)
	var ridge_y := height*relief + n*minf(4.,height*.041)
	var overlap := maxf(0.,1.-absf(ridge_y-shoulder)/13.)
	ground += maxf(ridge_y,shoulder) + 3.25*overlap*overlap*smoothstep(0.,13.,shoulder)
	if ax>350. and z>2320.:
		var camp: Vector2 = Frontier.CAMPS[0 if x>0. else 1]
		var dist := Vector2(x,z).distance_to(camp)
		if dist<103.:
			ground = lerpf(_frontier.elevation(x,z),ground,smoothstep(37.,103.,dist))
	return ground


func _build(start := 0, end := -1) -> void:
	var nx := int(size_x / cell) + 1
	var last := int(size_z / cell)
	var stop := last if end < 0 else mini(end, last)
	var nz := stop - start + 1
	var x0 := -size_x * 0.5
	var z0 := north_edge_z + size_z - start * cell

	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	for iz in nz:
		if _stop: return
		var z := z0 - iz * cell
		for ix in nx:
			heights[iz * nx + ix] = height_at(x0 + ix * cell, z)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	verts.resize(nx * nz)
	normals.resize(nx * nz)
	for iz in nz:
		if _stop: return
		for ix in nx:
			var i := iz * nx + ix
			verts[i] = Vector3(x0 + ix * cell, heights[i], z0 - iz * cell)
			var hl := heights[iz * nx + maxi(ix - 1, 0)]
			var hr := heights[iz * nx + mini(ix + 1, nx - 1)]
			var hs := heights[maxi(iz - 1, 0) * nx + ix]        # южнее (z больше)
			var hn := heights[mini(iz + 1, nz - 1) * nx + ix]   # севернее (z меньше)
			if (ix == 0 or ix == nx-1) and verts[i].z>1740.:
				if ix == 0: hl = height_at(verts[i].x-cell, verts[i].z)
				else: hr = height_at(verts[i].x+cell, verts[i].z)
			# Same centred normal on both sides of the streaming boundary.
			if iz == 0 and start > 0:
				hs = height_at(x0 + ix * cell, z0 + cell)
			if iz == nz - 1 and stop < last:
				hn = height_at(x0 + ix * cell, z0 - nz * cell)
			normals[i] = Vector3(-(hr - hl) / (2.0 * cell), 1.0, -(hs - hn) / (2.0 * cell)).normalized()

	_build_chunks(verts, normals, nx, nz, start > 0)
	# The two ridges framing the descent must be present in the first frame.
	if start == 0 and not _stop:
		Flanks.new().build(self,0,1)
	if end < 0 and not _stop:
		Flanks.new().build(self,1)


## Куски рельефа по CHUNK клеток: рядом — полная сетка, дальше FAR_FROM м — каждая вторая вершина.
## Точка куска — в его середине (по ней считается дальность).
const NORTH_WALL := 7.0           ## шаг 70: ширина обрыва каньона к пустоши
const GATE_FRONT := -650.3        ## шаг 70: тут кончается дорога LX (у ворот), дальше — снег
const FAR_FROM := 120.0
const LOD_STEPS := [1, 2, 5]
const LOD_DIST := [76.0, 240.0]

func _build_chunks(verts: PackedVector3Array, normals: PackedVector3Array, nx: int, nz: int, streaming: bool) -> void:
	var cz := 0
	while cz < nz - 1:
		var ez := mini(cz + CHUNK, nz - 1)
		var cx := 0
		while cx < nx - 1:
			if _stop: return
			# One complete tile per physics body, so streaming another tile
			# never rebuilds the shapes already active in the world.
			var tile: StaticBody3D = self
			if streaming:
				tile = StaticBody3D.new()
				tile.add_to_group("safe_ground")
				add_child(tile)
				_grid_tiles += 1
			var ex := mini(cx + CHUNK, nx - 1)
			var center := (verts[cz * nx + cx] + verts[ez * nx + ex]) * 0.5
			# шаг 75: точка куска — на средней высоте, а к дальностям — пол-перепада высот куска:
			# иначе у высоких кусков (обрывы горы) рядом с игроком включалась грубая сетка, и камера
			# у скалы оказывалась «внутри» неё — гора просвечивала насквозь
			var lo := INF
			var hi := -INF
			var zz := cz
			while zz <= ez:
				var xx := cx
				while xx <= ex:
					var hy := verts[zz * nx + xx].y
					lo = minf(lo, hy)
					hi = maxf(hi, hy)
					xx += 4
				zz += 4
			center.y = (lo + hi) * 0.5
			var bonus := (hi - lo) * 0.5 + (280.0 if center.z < -4320.0 else 0.0)
			# шаг 74: уровни детализации (вдали — реже сетка), у дальних — «юбка» вниз (без щелей на стыках)
			for li in LOD_STEPS.size():
				var step: int = LOD_STEPS[li]
				var m := _chunk_mesh(verts, normals, nx, cx, cz, ex, ez, step, center, tile)
				var mi := MeshInstance3D.new()
				mi.mesh = m
				mi.position = center
				if li > 0:
					mi.visibility_range_begin = float(LOD_DIST[li - 1]) + (minf(bonus, 40.0) if li == 1 else bonus)
					mi.visibility_range_begin_margin = 6.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if li < LOD_STEPS.size() - 1:
					mi.visibility_range_end = float(LOD_DIST[li]) + (minf(bonus, 40.0) if li == 0 else bonus)
					mi.visibility_range_end_margin = 6.0
				else:
					mi.visibility_range_end = 2500.0 + bonus
					mi.visibility_range_end_margin = 60.0
				tile.add_child(mi)
			cx = ex
		cz = ez


func _chunk_mesh(verts: PackedVector3Array, normals: PackedVector3Array, nx: int, cx: int, cz: int,
		ex: int, ez: int, step: int, center: Vector3, tile: StaticBody3D) -> ArrayMesh:
	var xs: Array[int] = []
	var x := cx
	while x < ex:
		xs.append(x)
		x += step
	xs.append(ex)
	var zs: Array[int] = []
	var z := cz
	while z < ez:
		zs.append(z)
		z += step
	zs.append(ez)
	var w := xs.size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	v.resize(w * zs.size())
	n.resize(w * zs.size())
	var amin := Vector3(INF, INF, INF)
	var amax := Vector3(-INF, -INF, -INF)
	for j in zs.size():
		for i in w:
			var src: int = zs[j] * nx + xs[i]
			var pt := verts[src] - center
			v[j * w + i] = pt
			n[j * w + i] = normals[src]
			amin = amin.min(pt)
			amax = amax.max(pt)
	var surf_aabb := AABB(amin, amax - amin)
	var idx := PackedInt32Array()
	idx.resize((w - 1) * (zs.size() - 1) * 6)
	var idx_k := 0
	for j in zs.size() - 1:
		for i in w - 1:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			idx[idx_k] = a; idx[idx_k + 1] = c; idx[idx_k + 2] = b
			idx[idx_k + 3] = b; idx[idx_k + 4] = c; idx[idx_k + 5] = d
			idx_k += 6
	# Reuse the full-resolution grid before adding visual skirts. This avoids
	# allocating a second monolithic mesh for all four million triangles.
	if step == 1:
		var faces := PackedVector3Array()
		faces.resize(idx.size())
		for i in idx.size(): faces[i] = v[idx[i]]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = center
		tile.add_child(col)
	# В долине видны обе стороны стыка с горы. Закрываем и ближний LOD:
	# у соседней упрощённой сетки вершина может оказаться ниже основной.
	var valley_seam := center.z >= AvalancheLayout.N_Z - CHUNK * cell and center.z <= AvalancheLayout.S_Z + CHUNK * cell
	var peak_seam:=center.z<AvalancheLayout.N_Z and absf(center.x)<320.
	if step > 1 or valley_seam or peak_seam:
		# юбка: по краю куска — полоса вниз (закрывает щели к соседу с другой детализацией)
		var depth := (5.5 if peak_seam else 1.5) * step
		var hgt := zs.size()
		var rings: Array = []
		var top: Array[int] = []
		var bot: Array[int] = []
		for i in w:
			top.append(i)
			bot.append((hgt - 1) * w + i)
		var lef: Array[int] = []
		var rig: Array[int] = []
		for j in hgt:
			lef.append(j * w)
			rig.append(j * w + w - 1)
		rings.append(top)
		rings.append(bot)
		rings.append(lef)
		rings.append(rig)
		for edge in rings:
			var e: Array = edge
			var base := v.size()
			# шаг 138: на крутых склонах грубая сетка расходится с соседней на десятки метров — короткая юбка
			# не закрывала щель, и издали в горах «светилось» небо сквозь склон. Юбка — по крутизне края
			var st := 0.0
			for k3 in e.size() - 1:
				var a3 := v[int(e[k3])]
				var b3 := v[int(e[k3 + 1])]
				st = maxf(st, absf(a3.y - b3.y) / maxf(Vector2(a3.x - b3.x, a3.z - b3.z).length(), 0.1))
			depth = 1.5 * step * (1.0 + 3.0 * minf(st, 4.0))
			for k2 in e.size():
				v.append(v[int(e[k2])] + Vector3.DOWN * depth)
				n.append(n[int(e[k2])])
			var sk_i := idx.size()
			idx.resize(sk_i + (e.size() - 1) * (12 if valley_seam else 6))
			for k2 in e.size() - 1:
				var p0 := int(e[k2])
				var p1 := int(e[k2 + 1])
				var q0 := base + k2
				var q1 := base + k2 + 1
				idx[sk_i] = p0; idx[sk_i + 1] = q1; idx[sk_i + 2] = p1
				idx[sk_i + 3] = p0; idx[sk_i + 4] = q0; idx[sk_i + 5] = q1
				sk_i += 6
				if valley_seam:
					idx[sk_i] = p0; idx[sk_i + 1] = p1; idx[sk_i + 2] = q1
					idx[sk_i + 3] = p0; idx[sk_i + 4] = q1; idx[sk_i + 5] = q0
					sk_i += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Общая AABB без учёта юбок: иначе центр смещается вниз и соседние LOD-ы пропадают со склонов
	m.custom_aabb = surf_aabb
	var mat_c := _mat_for_z(center.z)
	if mat_c:
		m.surface_set_material(0, mat_c)
	return m
