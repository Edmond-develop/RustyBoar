class_name IceBlockade
extends Node3D
## Каменистый завал в середине Ледяного поля (z ≈ 900…1185) и три пути сквозь него:
##
##  1. Западное ущелье (x ≈ -165): ЛОВУШКА «сжимающиеся стены». При заходе в глубь
##     коридора массивные гранитные стены с треском срываются с места и сближаются;
##     кто не успеет выбежать обратно на юг, того расплющивает в лепёшку.
##  2. Средний проход (извилистый каньон в центре): ВЕРНЫЙ ПУТЬ к северной половине
##     озера и подъёмнику Снежной горы.
##  3. Восточное ущелье → ледяной кратер (x ≈ +205, z ≈ 962): ЛОВУШКА-ТУПИК.
##     Маяк с ящиком в каменном амфитеатре; при приближении обваливаются камни,
##     пол кратера трескается полыньями, а из-под льда бьют морозные гейзеры.
##
## Всё строится из кода по фиксированному зерну и использует только CC0-ассеты.

const Z_NORTH := 900.0
const Z_SOUTH := 1185.0
const HALF_SPAN := 592.0

const CRUSH_X := -52.0
const CRUSH_TRIGGER_Z := 1035.0
const CRUSH_NORTH_END := 926.0
const CRUSH_JAW_Z0 := 922.0
const CRUSH_JAW_Z1 := 1104.0
const CRUSH_GAP_OPEN := 7.2          ## полузазор открытых смыкающихся стен (14.4 м проход)
const CRUSH_GAP_SHUT := 0.72         ## полузазор в конце сжатия (1.44 м — видна «лепёшка» между скалами)
const CRUSH_WARN_DUR := 0.70
const CRUSH_CLOSE_DUR := 7.60
const CRUSH_HOLD_DUR := 3.60
const CRUSH_RESET_DUR := 3.50

const CALDERA_CENTER := Vector2(62.0, 962.0)
const CALDERA_R := 34.0
const CALDERA_TRIGGER_R := 24.0

## Горные жёлобы камнепада в кальдере: валуны срываются с высоких скальных цирков (d ≈ +10…+11 м, y ≈ 24.5 м)
## у подножия крутых гор (до 42+ м), физически катятся вниз по 47° кулуару и мгновенно крошат лёд при ударе.
const CALDERA_CHUTES := [
	{
		"perch": Vector2(36.0, 926.5), "land": Vector2(51.0, 950.0), "delay": 0.25, "scale": 3.4,
		"shatter": [Vector3(53.0, 949.0, 9.6), Vector3(39.0, 954.0, 8.8), Vector3(60.0, 937.0, 9.2), Vector3(48.0, 963.0, 9.8)],
	},
	{
		"perch": Vector2(88.0, 926.5), "land": Vector2(73.0, 950.0), "delay": 0.55, "scale": 3.4,
		"shatter": [Vector3(72.0, 949.0, 9.6), Vector3(85.0, 958.0, 8.6), Vector3(73.0, 936.0, 8.6), Vector3(63.0, 957.0, 9.8)],
	},
	{
		"perch": Vector2(18.0, 963.0), "land": Vector2(46.0, 966.0), "delay": 0.95, "scale": 3.6,
		"shatter": [Vector3(55.0, 967.0, 10.0), Vector3(38.0, 972.0, 9.0), Vector3(45.0, 937.0, 8.8), Vector3(77.0, 968.0, 9.4)],
	},
	{
		"perch": Vector2(106.0, 968.0), "land": Vector2(77.0, 974.0), "delay": 1.35, "scale": 3.5,
		"shatter": [Vector3(70.0, 976.0, 9.6), Vector3(86.0, 974.0, 8.6), Vector3(50.0, 980.0, 9.4), Vector3(62.0, 987.0, 9.2)],
	},
	{
		"perch": Vector2(39.5, 998.0), "land": Vector2(61.0, 1000.0), "delay": 1.75, "scale": 3.4,
		"shatter": [Vector3(51.0, 998.0, 8.8), Vector3(69.0, 1000.0, 8.8), Vector3(60.0, 1010.0, 9.0)],
	},
	{
		"perch": Vector2(84.5, 1022.0), "land": Vector2(61.5, 1022.0), "delay": 2.20, "scale": 3.4,
		"shatter": [Vector3(51.0, 1021.0, 8.8), Vector3(70.0, 1022.0, 8.8), Vector3(60.0, 1033.0, 9.0)],
	},
	{
		"perch": Vector2(38.0, 1046.0), "land": Vector2(60.0, 1046.0), "delay": 2.65, "scale": 3.4,
		"shatter": [Vector3(49.0, 1045.0, 8.8), Vector3(68.0, 1046.0, 8.8), Vector3(58.0, 1058.0, 9.0)],
	},
	{
		"perch": Vector2(81.0, 1072.0), "land": Vector2(58.0, 1073.0), "delay": 3.10, "scale": 3.4,
		"shatter": [Vector3(49.0, 1069.0, 8.6), Vector3(67.0, 1071.0, 8.6), Vector3(57.0, 1082.0, 8.8)],
	},
	{
		"perch": Vector2(33.0, 1096.0), "land": Vector2(55.5, 1097.0), "delay": 3.55, "scale": 3.3,
		"shatter": [Vector3(47.0, 1095.0, 8.6), Vector3(64.0, 1096.0, 8.6), Vector3(55.0, 1107.0, 8.4)],
	},
]

const ROCK_SHADER := preload("res://shaders/rock_blockade.gdshader")
const BOULDER_SHADER := preload("res://shaders/snow_boulder.gdshader")
const CHECKPOINT := preload("res://scenes/world/checkpoint.gd")
const HEATER := preload("res://scenes/world/heat_source.gd")
const DEBRIS := preload("res://scenes/world/debris.gd")
const SFX := preload("res://scripts/sfx.gd")

const BIG := {
	"boulder": "res://assets/lake_boulders/boulder_01_lo.res",
	"cracked": "res://assets/lake_boulders/rock_cracked_lo.res",
}
const SMALL := ["Rock_Snow_1", "Rock_Snow_2", "Rock_Snow_3", "Rock_Snow_4", "Rock_Snow_5", "Rock_Snow_6", "Rock_Snow_7"]

const CLIFF_A := preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg")
const CLIFF_A_NRM := preload("res://assets/ropeway/rocks/textures/rock_face_03_nor_gl_2k.jpg")
const CLIFF_B := preload("res://assets/ropeway/rocks/textures/cliff_side_diff_1k.jpg")
const CLIFF_B_NRM := preload("res://assets/ropeway/rocks/textures/cliff_side_nor_gl_1k.jpg")
const SNOW_TEX := preload("res://assets/textures/terrain/snow_albedo.png")
const SNOW_NRM := preload("res://assets/textures/terrain/snow_normal.png")

static var _noise: FastNoiseLite

## Средняя линия скрытого верного прохода (далеко на восточном фланге за скальным уступом)
static func main_x(z: float) -> float:
	var t := clampf((z - Z_NORTH) / (Z_SOUTH - Z_NORTH), 0.0, 1.0)
	return 275.0 + 26.0 * sin(t * PI * 1.42)


static func main_slope(z: float) -> float:
	var t := clampf((z - Z_NORTH) / (Z_SOUTH - Z_NORTH), 0.0, 1.0)
	return 26.0 * (PI * 1.42 / (Z_SOUTH - Z_NORTH)) * cos(t * PI * 1.42)


## Линия правого центрального ущелья (очевидный вход → тупик в кратере)
static func dead_x(z: float) -> float:
	return 52.0 + 10.0 * smoothstep(Z_SOUTH, 1020.0, z)


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## SDF трёх проходов (< 0 — открытый лёд прохода, > 0 — камень завала)
static func path_sdf(x: float, z: float) -> float:
	if z < Z_NORTH - 8.0 or z > Z_SOUTH + 8.0:
		return -20.0

	# 1) Западная ловушка (прямое ущелье, обрывается тупиком на z ≈ 924)
	var cw := lerpf(8.8, 15.0, smoothstep(1110.0, Z_SOUTH, z))
	var d_crush: float
	if z >= CRUSH_NORTH_END:
		d_crush = absf(x - CRUSH_X) - cw
	else:
		d_crush = Vector2(x - CRUSH_X, CRUSH_NORTH_END - z).length() - cw

	# 2) Скрытый верный проход на восточном фланге (чуть уже — и без фонарей у входа)
	var mx := main_x(z)
	var ms := main_slope(z)
	var m_perp := absf(x - mx) / sqrt(1.0 + ms * ms)
	var mw := 11.2 + 3.0 * (smoothstep(1156.0, Z_SOUTH, z) + (1.0 - smoothstep(Z_NORTH, 932.0, z)))
	var d_main := m_perp - mw

	# 3) Восточное ущелье → круглая кальдера-тупик
	var dx_off := dead_x(z)
	var d_corridor: float
	var dw := lerpf(10.5, 14.5, smoothstep(1130.0, Z_SOUTH, z))
	if z >= 962.0:
		d_corridor = absf(x - dx_off) / 1.06 - dw
	else:
		d_corridor = Vector2(x - dx_off, 962.0 - z).length() - dw
	var d_caldera := Vector2(x - CALDERA_CENTER.x, z - CALDERA_CENTER.y).length() - CALDERA_R
	var d_east := _smin(d_corridor, d_caldera, 7.5)

	return minf(d_crush, minf(d_main, d_east))


## True если точка внутри скальной толщи завала (для отсева полыней и валунов)
static func in_rock(x: float, z: float, margin: float = 0.0) -> bool:
	if z < Z_NORTH - margin or z > Z_SOUTH + margin:
		return false
	return path_sdf(x, z) > -margin


static func _fn() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 9417
		_noise.frequency = 0.028
		_noise.fractal_octaves = 3
	return _noise


## Высота скального завала в (x, z) — под проходами опускается в глубину озера (-24 м), на гряде 19…34 м
static func height_at(x: float, z: float) -> float:
	if z <= Z_NORTH - 8.0 or z >= Z_SOUTH + 8.0:
		return -24.0
	var d := path_sdf(x, z)
	if d <= 0.0:
		return lerpf(-24.0, -2.4, smoothstep(-3.5, 0.0, d))
	var env_s := smoothstep(Z_SOUTH + 7.0, Z_SOUTH - 10.0, z)
	var env_n := smoothstep(Z_NORTH - 7.0, Z_NORTH + 6.5, z)
	var env := minf(env_s, env_n)
	if env <= 0.001:
		return -2.4
	var fn := _fn()
	var n1 := fn.get_noise_2d(x * 0.75, z * 0.75)
	var n2 := fn.get_noise_2d(x * 2.1 + 91.0, z * 2.1 - 37.0)
	var ridge := 1.0 - absf(fn.get_noise_2d(x * 0.45 - 40.0, z * 0.45 + 60.0))
	var wall := pow(smoothstep(0.0, 5.5, d), 0.58)
	var top := 19.5 + ridge * 11.0 + n1 * 4.2 + n2 * 1.6
	top += 4.5 * smoothstep(28.0, 95.0, absf(x))
	# Высокий амфитеатр гор вокруг кальдеры (до 36–46 м, чтобы валуны срывались со склона реальных гор, а не с края низкой стенки)
	if x >= -14.0 and x <= 138.0 and z >= 904.0 and z <= 1138.0:
		var bx := smoothstep(-14.0, 12.0, x) * smoothstep(138.0, 112.0, x)
		var bz := smoothstep(904.0, 916.0, z) * smoothstep(1138.0, 1108.0, z)
		top += bx * bz * (6.0 + 18.0 * smoothstep(4.5, 19.0, d))
	# на краях озера смыкается с берегами
	top += clampf((absf(x) - 545.0) * 0.35, 0.0, 22.0)
	var h := lerpf(-2.4, top, wall * env)
	# На восточной кальдере вырезаем гладкие U-образные кулуары: от горного цирка над валуном (y≈37 м) через полку (24.5 м)
	# по крутому скальному жёлобу 47° вниз к кромке кратера — валуны катят физически прямо по горному склону
	if x >= 4.0 and x <= 122.0 and z >= 910.0 and z <= 1118.0 and d > 0.15:
		var pt := Vector2(x, z)
		var chute_wall := smoothstep(0.15, 1.25, d)
		for spec in CALDERA_CHUTES:
			var p2: Vector2 = spec["perch"]
			var l2: Vector2 = spec["land"]
			var seg := l2 - p2
			var slen := seg.length()
			if slen > 1.0:
				var dir2 := seg / slen
				var dist_h := (pt - p2).dot(dir2)
				if dist_h >= -5.5 and dist_h <= 15.5:
					var dist_c := clampf(dist_h, -5.0, 14.5)
					var d_perp := pt.distance_to(p2 + dir2 * dist_c)
					if d_perp < 6.4:
						var k_ch := (1.0 - smoothstep(2.4, 6.4, d_perp)) * smoothstep(-5.0, 0.2, dist_c)
						var ramp_y := 24.5 - dist_c * 1.12 - 0.85 * smoothstep(0.0, 2.8, maxf(dist_c, 0.0))
						var chute_y := ramp_y + (d_perp * d_perp) * 0.24
						h = lerpf(h, minf(h, chute_y), k_ch * chute_wall)
	return h


# ---------------------------------------------------------------------------

var _rng := RandomNumberGenerator.new()
var _river: Node
var _rock_mat: ShaderMaterial
var _jaw_mat: ShaderMaterial
var _meshes := {}
var _mats := {}
var _shapes := {}
var _small_lists := {}

# Состояние западной ловушки (сжимающиеся стены)
enum CrushState { IDLE, WARN, CLOSING, SHUT, REOPENING }
var crush_state: int = CrushState.IDLE
var _crush_t := 0.0
var _jaw_l: AnimatableBody3D
var _jaw_r: AnimatableBody3D
var _jaw_dust_l: GPUParticles3D
var _jaw_dust_r: GPUParticles3D
var _ledge_dust: Array[GPUParticles3D] = []
var _grind_sfx: AudioStreamPlayer3D
var _jaw_faces: Array[MeshInstance3D] = []

# Состояние восточного тупика (обвал в кратере и гейзеры)
var _caldera_active := false
var _caldera_t := 0.0
var _caldera_boulders: Array[Dictionary] = []
var _geysers: Array[Dictionary] = []
var _geyser_cd := {}
var _caldera_beacon_light: OmniLight3D


func _ready() -> void:
	add_to_group("ice_blockade")
	_rng.seed = 20261209
	_river = get_tree().get_first_node_in_group("ice_lake")
	_init_materials()
	_init_props()
	_build_barrier_chunks()
	_dress_canyons_and_rims()
	_build_crush_jaws()
	_build_caldera_trap()
	_build_main_pass_props()
	_build_approach_hub()
	_flush_small_props()


func _init_materials() -> void:
	_rock_mat = ShaderMaterial.new()
	_rock_mat.shader = ROCK_SHADER
	_rock_mat.set_shader_parameter("cliff_a", CLIFF_A)
	_rock_mat.set_shader_parameter("cliff_a_nrm", CLIFF_A_NRM)
	_rock_mat.set_shader_parameter("cliff_b", CLIFF_B)
	_rock_mat.set_shader_parameter("cliff_b_nrm", CLIFF_B_NRM)
	_rock_mat.set_shader_parameter("snow_tex", SNOW_TEX)
	_rock_mat.set_shader_parameter("snow_nrm", SNOW_NRM)
	# Крутые склоны гор оставляем тёмным базальтом (не сливаются с туманом), снег лежит только на пологих гребнях наверху
	_rock_mat.set_shader_parameter("snow_thresh", 0.89)

	_jaw_mat = _rock_mat.duplicate() as ShaderMaterial
	_jaw_mat.set_shader_parameter("stress_glow", 0.35)


func _init_props() -> void:
	for k in BIG:
		var m: Mesh = load(BIG[k])
		_meshes[k] = m
		var src := m.surface_get_material(0) as StandardMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = BOULDER_SHADER
		if src:
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("rough_tex", src.roughness_texture)
			sm.set_shader_parameter("rough_channel", 1 if src.ao_enabled else 0)
		sm.set_shader_parameter("tint", Color(0.84, 0.88, 0.95) if k == "boulder" else Color(0.68, 0.72, 0.78))
		_mats[k] = sm
	var snow_m := StandardMaterial3D.new()
	snow_m.albedo_color = Color(0.88, 0.92, 0.97)
	snow_m.roughness = 0.86
	var rock_m := StandardMaterial3D.new()
	rock_m.albedo_color = Color(0.28, 0.30, 0.35)
	rock_m.roughness = 0.92
	for k2 in SMALL:
		var src_m: Mesh = load("res://assets/hill_nature/%s.obj" % k2)
		var m2 := src_m.duplicate() as Mesh
		for i in m2.get_surface_count():
			var sm2 := src_m.surface_get_material(i)
			var nm := sm2.resource_name if sm2 else ""
			m2.surface_set_material(i, snow_m if nm == "Snow" else rock_m)
		_meshes[k2] = m2
		_small_lists[k2] = []


# ---------------------------------------------------------------------------
#  Массив скального завала (единые водонепроницаемые куски рельефа)
# ---------------------------------------------------------------------------
func _build_barrier_chunks() -> void:
	# [x0, x1, step] — в ущельях сетка 2 м для точной геометрии и коллизии стен, на флангах 3–6 м
	var bands := [
		[-HALF_SPAN, -268.0, 6.0],
		[-268.0, -94.0, 3.0],
		[-94.0, 112.0, 2.0],
		[112.0, 226.0, 3.0],
		[226.0, 346.0, 2.0],
		[346.0, HALF_SPAN, 6.0],
	]
	for b in bands:
		_build_barrier_piece(float(b[0]), float(b[1]), Z_NORTH - 8.0, Z_SOUTH + 7.0, float(b[2]))


func _build_barrier_piece(x0: float, x1: float, z0: float, z1: float, step: float) -> void:
	var nx := int(round((x1 - x0) / step)) + 1
	var nz := int(round((z1 - z0) / step)) + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)

	var gx := nx + 2
	var gz := nz + 2
	var hs := PackedFloat32Array()
	hs.resize(gx * gz)
	for j in gz:
		var pz := z0 + (j - 1) * step
		var row := j * gx
		for i in gx:
			hs[row + i] = height_at(x0 + (i - 1) * step, pz)

	var inv2s := 1.0 / (2.0 * step)
	var c := Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
	for j in nz:
		var pz := z0 + j * step
		var rcur := (j + 1) * gx
		var rp := (j + 2) * gx
		var rm := j * gx
		for i in nx:
			var px := x0 + i * step
			var h := hs[rcur + i + 1]
			verts[j * nx + i] = Vector3(px, h, pz) - c
			var dhx := (hs[rcur + i + 2] - hs[rcur + i]) * inv2s
			var dhz := (hs[rp + i + 1] - hs[rm + i + 1]) * inv2s
			norms[j * nx + i] = Vector3(-dhx, 1.0, -dhz).normalized()

	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var k := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var d := a + nx
			var e := d + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = d
			idx[k + 3] = b; idx[k + 4] = e; idx[k + 5] = d
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _rock_mat)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = c
	mi.visibility_range_end = 920.0
	mi.visibility_range_end_margin = 50.0
	add_child(mi)

	var body := StaticBody3D.new()
	body.add_to_group("safe_ground")
	body.add_to_group("lake_rock")
	body.position = c
	var col := CollisionShape3D.new()
	var sh := mesh.create_trimesh_shape()
	sh.backface_collision = false
	col.shape = sh
	body.add_child(col)
	add_child(body)


# ---------------------------------------------------------------------------
#  Валуны CC0 вдоль ущелий и подошвы гряды (MultiMesh + большие валуны)
# ---------------------------------------------------------------------------
func _shape(model: String) -> Shape3D:
	if not _shapes.has(model):
		_shapes[model] = (_meshes[model] as Mesh).create_convex_shape(true, true)
	return _shapes[model]


func _place_rock(model: String, at: Vector3, r: float, h: float, yaw: float, tilt := 0.0, solid := true) -> void:
	var mesh: Mesh = _meshes.get(model)
	if mesh == null:
		return
	var aabb := mesh.get_aabb()
	var sx := r * 2.0 / maxf(aabb.size.x, 0.01)
	var sz := r * 2.0 / maxf(aabb.size.z, 0.01)
	var sy := h / maxf(aabb.size.y, 0.01)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(sx, sy, sz))
	var org := at - b * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z) + Vector3.DOWN * h * 0.14
	var xf := Transform3D(b, org)
	if _small_lists.has(model):
		(_small_lists[model] as Array).append(xf)
		if not solid or r < 0.7:
			return
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _mats[model]
		mi.visibility_range_end = 680.0
		mi.lod_bias = 0.65
		mi.global_transform = xf
		add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		body.add_to_group("lake_rock")
		var cs := CollisionShape3D.new()
		cs.shape = _shape(model)
		body.add_child(cs)
		body.global_transform = xf
		add_child(body)


func _dress_canyons_and_rims() -> void:
	# Валуны у подошвы скал (южный и северный фасад завала) и по кромкам ущелий
	var big_lists := {"boulder": [], "cracked": []}
	var add_big := func(k: String, at: Vector3, r: float, h: float, yaw: float, tilt := 0.0, solid := false):
		var m: Mesh = _meshes[k]
		var aabb := m.get_aabb()
		var sx := r * 2.0 / maxf(aabb.size.x, 0.01)
		var sz := r * 2.0 / maxf(aabb.size.z, 0.01)
		var sy := h / maxf(aabb.size.y, 0.01)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(sx, sy, sz))
		var org := at - b * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z) + Vector3.DOWN * h * 0.28
		var xf := Transform3D(b, org)
		(big_lists[k] as Array).append(xf)
		if solid:
			var body := StaticBody3D.new()
			body.add_to_group("lake_rock")
			var cs := CollisionShape3D.new()
			cs.shape = _shape(k)
			body.add_child(cs)
			body.global_transform = xf
			add_child(body)

	# Осыпь и крупные глыбы вдоль южного и северного фронта гряды (-560..+560)
	for edge_z in [Z_SOUTH + 2.0, Z_NORTH - 2.0]:
		var x := -550.0
		while x <= 550.0:
			x += _rng.randf_range(12.0, 22.0)
			var sd_edge := path_sdf(x, edge_z)
			if sd_edge < 5.0:
				continue
			var k := "boulder" if _rng.randf() < 0.55 else "cracked"
			var r := _rng.randf_range(3.2, 6.2)
			var h := _rng.randf_range(3.5, 7.5)
			add_big.call(k, Vector3(x, 0.0, edge_z + _rng.randf_range(-4.0, 4.0)), r, h, _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2), sd_edge < 14.0)
			# мелкая каменная россыпь у подножия (не лезет внутрь прохода)
			if sd_edge >= 6.5:
				for m in 2:
					_place_rock(SMALL[_rng.randi() % SMALL.size()],
						Vector3(x + _rng.randf_range(-4.5, 4.5), 0.0, edge_z + _rng.randf_range(-4.0, 4.0)),
						_rng.randf_range(0.5, 1.1), _rng.randf_range(0.6, 1.5), _rng.randf() * TAU, 0.0, false)

	# Оформление стен главного среднего ущелья (все выступающие валуны у стен — с реальной коллизией)
	var zz := Z_NORTH + 8.0
	while zz < Z_SOUTH - 6.0:
		var mx := main_x(zz)
		for s_val in [-1.0, 1.0]:
			var sd: float = s_val
			var wx: float = mx + sd * _rng.randf_range(16.2, 19.5)
			var wy := height_at(wx, zz)
			if wy >= 5.5 and wy < 22.0 and path_sdf(wx, zz) >= 3.2:
				var k2 := "cracked" if _rng.randf() < 0.65 else "boulder"
				var rr := _rng.randf_range(2.6, 4.2)
				add_big.call(k2, Vector3(wx, clampf(wy - rr * 0.75, 0.0, 4.5), zz), rr, _rng.randf_range(3.6, 6.0), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2), true)
			_place_rock(SMALL[_rng.randi() % SMALL.size()],
				Vector3(mx + sd * _rng.randf_range(12.2, 13.8), 0.0, zz + _rng.randf_range(-3.0, 3.0)),
				_rng.randf_range(0.65, 1.15), _rng.randf_range(0.7, 1.5), _rng.randf() * TAU, 0.0, true)
		zz += _rng.randf_range(14.0, 21.0)
	# Мощные каменные столпы у двух заметных центральных ловушек + маскирующий отрог перед скрытым проходом
	for gate_x in [CRUSH_X, dead_x(Z_SOUTH)]:
		for sd_g in [-1.0, 1.0]:
			var gx: float = gate_x + sd_g * 15.8
			add_big.call("cracked", Vector3(gx, 0.0, Z_SOUTH + 2.5), 4.2, 7.5, _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15), true)
	# Скальный отрог-ширма чуть западнее скрытого входа (с центра озера скрытый проход замаскирован скалами)
	var hide_m := main_x(Z_SOUTH)
	for sp_off in [[hide_m - 22.0, Z_SOUTH + 10.0, 6.5, 11.0], [hide_m - 13.0, Z_SOUTH + 14.0, 5.2, 8.5], [hide_m + 14.5, Z_SOUTH + 4.0, 4.4, 7.0]]:
		add_big.call("cracked", Vector3(float(sp_off[0]), 0.0, float(sp_off[1])), float(sp_off[2]), float(sp_off[3]), _rng.randf() * TAU, 0.0, true)
	# Осыпь по кромке восточного кратера-тупика (с коллизией, но оставляем горные жёлобы обвала чистыми для скатывания валунов)
	for i in 22:
		var ang := TAU * float(i) / 22.0 + _rng.randf_range(-0.1, 0.1)
		var pt := CALDERA_CENTER + Vector2(cos(ang), sin(ang)) * _rng.randf_range(CALDERA_R + 0.4, CALDERA_R + 2.8)
		var near_chute := false
		for spec in CALDERA_CHUTES:
			var p2: Vector2 = spec["perch"]
			var l2: Vector2 = spec["land"]
			var seg := l2 - p2
			var t := clampf((pt - p2).dot(seg) / maxf(seg.length_squared(), 1.0), -0.2, 1.0)
			if pt.distance_to(p2 + seg * t) < 6.4:
				near_chute = true
				break
		if not near_chute and path_sdf(pt.x, pt.y) > -0.2:
			_place_rock(SMALL[_rng.randi() % SMALL.size()], Vector3(pt.x, 0.0, pt.y),
				_rng.randf_range(0.75, 1.4), _rng.randf_range(0.9, 1.9), _rng.randf() * TAU, 0.0, true)

	# Гребень из огромных зубцов глубоко внутри хребта гряды (без свешивания над ущельями)
	for i in 68:
		var rx := _rng.randf_range(-480.0, 480.0)
		var rz := _rng.randf_range(Z_NORTH + 22.0, Z_SOUTH - 22.0)
		if path_sdf(rx, rz) < 16.0:
			continue
		var gy := height_at(rx, rz)
		if gy > 15.0:
			var k3 := "cracked" if _rng.randf() < 0.7 else "boulder"
			add_big.call(k3, Vector3(rx, gy - 3.2, rz), _rng.randf_range(4.5, 8.0), _rng.randf_range(5.5, 10.5), _rng.randf() * TAU, _rng.randf_range(-0.25, 0.25), false)

	for k in big_lists:
		var arr: Array = big_lists[k]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[k]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mats[k]
		mmi.visibility_range_end = 520.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------------------------------------------------------------------------
#  ЛОВУШКА 1 — Сжимающиеся каменистые стены (западное ущелье)
# ---------------------------------------------------------------------------
func _build_crush_jaws() -> void:
	_jaw_l = AnimatableBody3D.new()
	_jaw_r = AnimatableBody3D.new()
	_jaw_l.sync_to_physics = true
	_jaw_r.sync_to_physics = true
	_jaw_l.add_to_group("lake_rock")
	_jaw_r.add_to_group("lake_rock")
	add_child(_jaw_l)
	add_child(_jaw_r)

	var mid_z := (CRUSH_JAW_Z0 + CRUSH_JAW_Z1) * 0.5
	var len_z := CRUSH_JAW_Z1 - CRUSH_JAW_Z0
	_jaw_l.position = Vector3(CRUSH_X - CRUSH_GAP_OPEN, 0.0, mid_z)
	_jaw_r.position = Vector3(CRUSH_X + CRUSH_GAP_OPEN, 0.0, mid_z)

	for side_idx in 2:
		var jaw: AnimatableBody3D = _jaw_l if side_idx == 0 else _jaw_r
		var sgn := -1.0 if side_idx == 0 else 1.0  # -1 = левая стена, её лицо обращено в +X
		# Физический монолит (грань чуть выступает вперёд скульптурного рельефа, чтобы руки/плечи не лезли в камень)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(11.0, 22.0, len_z)
		col.shape = box
		col.position = Vector3(sgn * 5.44, 10.5, 0.0)
		jaw.add_child(col)

		# Детальный скульптурный каменный фасад (смещение вершин шумом — не плоская плита!)
		var mi := MeshInstance3D.new()
		mi.mesh = _build_jaw_mesh(sgn, 11.0, 21.5, len_z)
		mi.material_override = _jaw_mat
		mi.visibility_range_end = 680.0
		jaw.add_child(mi)
		_jaw_faces.append(mi)

		# Колотый базальтовый гребень по верху стены и редкая приледниковая осыпь, плотно вросшая в лёд
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var b_mesh: Mesh = _meshes["cracked"]
		mm.mesh = b_mesh
		var xfs: Array[Transform3D] = []
		var aabb := b_mesh.get_aabb()
		var pz := -len_z * 0.46
		while pz < len_z * 0.46:
			# низ: утопленная в монолит осыпь (без пустотелых выступов перед коллизией)
			if _rng.randf() < 0.55:
				var r0 := _rng.randf_range(1.3, 1.9)
				var h0 := _rng.randf_range(1.4, 2.2)
				var b0 := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(r0 * 2.0 / maxf(aabb.size.x, 0.01), h0 / maxf(aabb.size.y, 0.01), r0 * 2.2 / maxf(aabb.size.z, 0.01)))
				var pos0 := Vector3(sgn * 1.95, -0.35, pz + _rng.randf_range(-1.5, 1.5)) - b0 * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
				xfs.append(Transform3D(b0, pos0))
			# верх: зубцы на вершине монолита (y ≈ 19 м)
			var r1 := _rng.randf_range(3.2, 4.8)
			var h1 := _rng.randf_range(4.0, 6.2)
			var b1 := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(r1 * 2.0 / maxf(aabb.size.x, 0.01), h1 / maxf(aabb.size.y, 0.01), r1 * 2.4 / maxf(aabb.size.z, 0.01)))
			var pos1 := Vector3(sgn * 3.2, 18.8, pz + _rng.randf_range(-1.8, 1.8)) - b1 * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
			xfs.append(Transform3D(b1, pos1))
			pz += _rng.randf_range(8.5, 13.0)
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var bmi := MultiMeshInstance3D.new()
		bmi.multimesh = mm
		bmi.material_override = _mats["cracked"]
		bmi.visibility_range_end = 420.0
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jaw.add_child(bmi)

	# Частицы снежно-ледяной крошки, выбиваемой из-под сдвигающихся стен
	_jaw_dust_l = FX.particles(Color(0.84, 0.89, 0.94, 0.72), 76, 1.3, 0.24, 1.2, 4.0, Vector3(0, 2.2, 0), 25.0, false)
	FX.set_box(_jaw_dust_l, Vector3(0.4, 0.6, 65.0))
	_jaw_dust_l.position = Vector3(0.2, 0.4, 0.0)
	_jaw_l.add_child(_jaw_dust_l)

	_jaw_dust_r = FX.particles(Color(0.84, 0.89, 0.94, 0.72), 76, 1.3, 0.24, 1.2, 4.0, Vector3(0, 2.2, 0), 25.0, false)
	FX.set_box(_jaw_dust_r, Vector3(0.4, 0.6, 65.0))
	_jaw_dust_r.position = Vector3(-0.2, 0.4, 0.0)
	_jaw_r.add_child(_jaw_dust_r)

	# Осыпающаяся с верха стен каменная и снежная пыль при предупреждении и движении
	for k in 4:
		var dz := lerpf(CRUSH_JAW_Z0 + 18.0, CRUSH_JAW_Z1 - 18.0, float(k) / 3.0)
		var p := FX.particles(Color(0.72, 0.76, 0.82, 0.75), 46, 1.8, 0.22, 1.0, 3.2, Vector3(0, -14.0, 0), 30.0, false)
		FX.set_box(p, Vector3(11.0, 0.5, 14.0))
		p.position = Vector3(CRUSH_X, 17.5, dz)
		add_child(p)
		_ledge_dust.append(p)

	for spray in [_jaw_dust_l, _jaw_dust_r]:
		spray.visibility_aabb = AABB(Vector3(-5, -2, -71), Vector3(10, 14, 142))
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for fall in _ledge_dust:
		fall.visibility_aabb = AABB(Vector3(-15, -25, -19), Vector3(30, 30, 38))
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grind_sfx = SFX.loop(self, "rock_grind", -3.0, 140.0)
	_grind_sfx.position = Vector3(CRUSH_X, 3.0, mid_z)

	# Приманка в дальнем конце западного ущелья (ящик + тёплый сигнал-маячок)
	var lure := StaticBody3D.new()
	lure.set_script(DEBRIS)
	lure.set("kind", 1)
	lure.set("seed_value", 991)
	lure.position = Vector3(CRUSH_X, 0.02, 938.0)
	lure.rotation.y = 0.45
	add_child(lure)
	_add_beacon_lamp(Vector3(CRUSH_X, 1.9, 938.0), Color(1.0, 0.62, 0.24), 2.4, 22.0)


func _build_jaw_mesh(sgn: float, thick: float, h_max: float, len_z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := 46
	var ny := 9
	var fn := _fn()
	var face_in := -sgn  # -1 для правой стены (+X смотрит в -X), +1 для левой стены (-X смотрит в +X)
	var pts: Array = []
	pts.resize(nz + 1)
	for j in nz + 1:
		pts[j] = []
		pts[j].resize(ny + 1)
		var pz := -len_z * 0.5 + len_z * float(j) / nz
		for i in ny + 1:
			var fy := float(i) / ny
			var py := lerpf(-1.0, h_max, fy)
			var disp := fn.get_noise_2d((pz + sgn * 130.0) * 0.95, py * 0.36) * 1.15
			disp += fn.get_noise_2d((pz - sgn * 70.0) * 2.5, py * 2.2) * 0.42
			# у кромки льда базальтовый рельеф уходит внутрь скалы (ни один полигон не выступает перед коллизией)
			var base_buttress := 0.25 * (1.0 - smoothstep(0.0, 0.28, fy))
			var overhang := -0.22 * sin(fy * PI) + base_buttress
			# Наклонные плоскости скола и гребни вместо плоских отсечённых пятен.
			var seam := py + pz * 0.24 * sgn + disp * 2.8
			var flake := absf(fposmod(seam, 5.7) - 2.85) / 2.85
			var recess := 0.37 - (disp + overhang) * 0.42 + flake * 0.27
			var px := sgn * clampf(recess, 0.05, 0.92)
			if i == ny:
				px += sgn * 1.6
			if i > 0 and i < ny and j > 0 and j < nz:
				py += sin(pz * 1.17 + fy * 8.0) * 0.62
				pts[j][i] = Vector3(px, py, pz + cos(py * 0.83 + pz) * 0.88)
			else:
				pts[j][i] = Vector3(px, py, pz)

	# Внутреннее лицо стены (по часовой стрелке снаружи = лицевая сторона в Godot)
	for j in nz:
		for i in ny:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j + 1][i]
			var c: Vector3 = pts[j][i + 1]
			var d: Vector3 = pts[j + 1][i + 1]
			if sgn < 0.0:
				st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
				st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
			else:
				st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
				st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)
	# Торцы (южный и северный) + верхняя широкая крышка, чтобы не просвечивало сзади
	for j in nz:
		var t0: Vector3 = pts[j][ny]
		var t1: Vector3 = pts[j + 1][ny]
		var b0 := Vector3(t0.x + sgn * thick, t0.y, t0.z)
		var b1 := Vector3(t1.x + sgn * thick, t1.y, t1.z)
		if sgn < 0.0:
			st.add_vertex(t0); st.add_vertex(t1); st.add_vertex(b0)
			st.add_vertex(t1); st.add_vertex(b1); st.add_vertex(b0)
		else:
			st.add_vertex(t0); st.add_vertex(b0); st.add_vertex(t1)
			st.add_vertex(t1); st.add_vertex(b0); st.add_vertex(b1)
	for j in [0, nz]:
		for i in ny:
			var a: Vector3 = pts[j][i]
			var c: Vector3 = pts[j][i + 1]
			var ba := a + Vector3(sgn * thick, 0.0, 0.0)
			var bc := c + Vector3(sgn * thick, 0.0, 0.0)
			var south_cap: bool = (j == 0)
			var flip: bool = (sgn < 0.0) == south_cap
			if flip:
				st.add_vertex(a); st.add_vertex(c); st.add_vertex(ba)
				st.add_vertex(c); st.add_vertex(bc); st.add_vertex(ba)
			else:
				st.add_vertex(a); st.add_vertex(ba); st.add_vertex(c)
				st.add_vertex(c); st.add_vertex(ba); st.add_vertex(bc)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
#  ЛОВУШКА 2 — Восточный кратер-тупик с обвалом, проломами и гейзерами
# ---------------------------------------------------------------------------
func _build_caldera_trap() -> void:
	# Приманка в глубине каменного амфитеатра: контейнер, сигнал, тёплая лампа
	var cache := StaticBody3D.new()
	cache.set_script(DEBRIS)
	cache.set("kind", 2)
	cache.set("seed_value", 2042)
	cache.position = Vector3(CALDERA_CENTER.x, 0.02, CALDERA_CENTER.y - 26.0)
	cache.rotation.y = 0.25
	add_child(cache)

	_caldera_beacon_light = _add_beacon_lamp(Vector3(CALDERA_CENTER.x, 2.5, CALDERA_CENTER.y - 26.0), Color(1.0, 0.65, 0.2), 2.8, 28.0)

	# Валуны обвала (реальные RigidBody3D): заклинены высоко в горных кулуарах (y ≈ 24.5 м у подножия крутых 42 м вершин).
	# При срабатывании содрогаются с камнепадом и физически катятся по 47° руслу вниз, на ударе мгновенно кроша лёд.
	var boulder_pm := PhysicsMaterial.new()
	boulder_pm.bounce = 0.08
	boulder_pm.friction = 0.05
	var cal_rock_mat := (_mats["boulder"] as ShaderMaterial).duplicate() as ShaderMaterial
	cal_rock_mat.set_shader_parameter("rolling", true)
	cal_rock_mat.set_shader_parameter("tint", Color(0.65, 0.69, 0.76))
	cal_rock_mat.set_shader_parameter("snow_amount", 0.15)
	cal_rock_mat.set_shader_parameter("snow_col", Color(0.84, 0.89, 0.95))
	var cal_cracked_mat := (_mats["cracked"] as ShaderMaterial).duplicate() as ShaderMaterial
	cal_cracked_mat.set_shader_parameter("rolling", true)
	cal_cracked_mat.set_shader_parameter("tint", Color(0.61, 0.66, 0.73))
	cal_cracked_mat.set_shader_parameter("snow_amount", 0.14)
	cal_cracked_mat.set_shader_parameter("snow_col", Color(0.84, 0.89, 0.95))

	# Один общий меш осколков для всех девяти ударов, без физических тел.
	var shard := BoxMesh.new()
	shard.size = Vector3(0.41, 0.11, 0.27)
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.64, 0.85, 0.95)
	ice.roughness = 0.26
	shard.material = ice
	for idx in CALDERA_CHUTES.size():
		var spec: Dictionary = CALDERA_CHUTES[idx]
		var p2: Vector2 = spec["perch"]
		var l2: Vector2 = spec["land"]
		var sc: float = spec["scale"]
		var sph_r := sc * 0.78
		var ground_h := height_at(p2.x, p2.y)
		var dhx := (height_at(p2.x + 1.0, p2.y) - height_at(p2.x - 1.0, p2.y)) / 2.0
		var dhz := (height_at(p2.x, p2.y + 1.0) - height_at(p2.x, p2.y - 1.0)) / 2.0
		var slope_n := Vector3(-dhx, 1.0, -dhz).normalized()
		# Центр покоится прямо на наклонном дне кулуара (слегка утоплен без висения в воздухе)
		var perch := Vector3(p2.x, ground_h, p2.y) + slope_n * (sph_r * 0.88)
		var land := Vector3(l2.x, 0.45, l2.y)

		var body := RigidBody3D.new()
		body.mass = 95.0
		body.gravity_scale = 1.85
		body.continuous_cd = true
		body.physics_material_override = boulder_pm
		body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		body.freeze = true
		body.add_to_group("lake_rock")
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = sph_r
		col.shape = sph
		body.add_child(col)

		# Грубая угловатая скальная глыба из двух сдвинутых обломков тёмного гранита (без вида гладкого «шара»)
		var main_k := "boulder" if idx % 2 == 0 else "cracked"
		var sub_k := "cracked" if main_k == "boulder" else "boulder"
		var aabb_m := (_meshes[main_k] as Mesh).get_aabb()
		var vscale := Vector3(sc * 2.25 / aabb_m.size.x, sc * 1.55 / aabb_m.size.y, sc * 1.95 / aabb_m.size.z)
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[main_k]
		mi.material_override = cal_rock_mat if main_k == "boulder" else cal_cracked_mat
		mi.scale = vscale
		mi.rotation = Vector3(0.28 * (1 if idx % 2 == 0 else -1), idx * 1.35, 0.18)
		mi.position = -(Basis.from_euler(mi.rotation) * (vscale * aabb_m.get_center()))
		var mass_visual := Node3D.new()
		body.add_child(mass_visual)
		mass_visual.add_child(mi)

		var aabb_s := (_meshes[sub_k] as Mesh).get_aabb()
		var sscale := Vector3(sc * 1.55 / aabb_s.size.x, sc * 1.35 / aabb_s.size.y, sc * 1.45 / aabb_s.size.z)
		var sub_mi := MeshInstance3D.new()
		sub_mi.mesh = _meshes[sub_k]
		sub_mi.material_override = cal_cracked_mat if sub_k == "cracked" else cal_rock_mat
		sub_mi.scale = sscale
		sub_mi.rotation = Vector3(-0.42, idx * 2.1 + 0.9, 0.35)
		sub_mi.position = Vector3(sc * 0.42, sc * 0.18, -sc * 0.25) - (Basis.from_euler(sub_mi.rotation) * (sscale * aabb_s.get_center()))
		mass_visual.add_child(sub_mi)

		body.position = perch
		add_child(body)
		var dust := FX.particles(Color(0.84, 0.89, 0.95, 0.78), 30, 1.35, 0.20, 2.0, 5.5, Vector3(0, -5.5, 0), 42.0, true)
		FX.set_box(dust, Vector3(2.4, 0.6, 2.4))
		# Эмиттер не вращается вместе с камнем и не уходит на дно.
		dust.position = perch - Vector3.UP * sph_r * 0.64
		dust.visibility_aabb = AABB(Vector3(-10, -7, -10), Vector3(20, 17, 20))
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dust)
		var spray := FX.particles(Color.WHITE, 18, 1.08, 0.12, 4.5, 10.5, Vector3(0, -17, 0), 67.0, true)
		spray.draw_pass_1 = shard
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spray.visibility_aabb = AABB(Vector3(-14, -10, -14), Vector3(28, 20, 28))
		var spray_pm := spray.process_material as ParticleProcessMaterial
		spray_pm.angle_max = 360.0
		spray_pm.angular_velocity_min = -510.0
		spray_pm.angular_velocity_max = 510.0
		spray_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		spray_pm.emission_ring_axis = Vector3.UP
		spray_pm.emission_ring_radius = sph_r * 1.22
		spray_pm.emission_ring_inner_radius = sph_r * 0.85
		spray.position = land
		add_child(spray)
		var roll_dir := Vector3(l2.x - p2.x, 0.0, l2.y - p2.y).normalized()
		var roll_axis := Vector3.UP.cross(roll_dir).normalized()
		_caldera_boulders.append({
			"body": body,
			"perch": perch,
			"land": land,
			"sph_r": sph_r,
			"delay": float(spec["delay"]),
			"scale": sc,
			"roll_axis": roll_axis,
			"visual": mass_visual,
			"shed": false,
			"base_rot": Basis.IDENTITY,
			"dust": dust,
			"spray": spray,
			"shatter": spec["shatter"],
			"launched": false,
			"warned": false,
			"hit": false,
			"settled": false,
		})

	# Два морозных гейзера в кратере
	for gx in [Vector2(CALDERA_CENTER.x - 9.0, CALDERA_CENTER.y - 5.0), Vector2(CALDERA_CENTER.x + 10.0, CALDERA_CENTER.y + 6.0)]:
		var jet := FX.particles(Color(0.86, 0.96, 1.0, 0.78), 110, 1.15, 0.22, 8.0, 15.0, Vector3(0, -9.8, 0), 12.0, false)
		FX.set_box(jet, Vector3(1.2, 0.3, 1.2))
		var pm := jet.process_material as ParticleProcessMaterial
		pm.direction = Vector3.UP
		jet.position = Vector3(gx.x, 0.15, gx.y)
		add_child(jet)
		_geysers.append({"pos": gx, "fx": jet})


# ---------------------------------------------------------------------------
#  Середина (верный проход) + южная развилка с чекпоинтом
# ---------------------------------------------------------------------------
func _build_main_pass_props() -> void:
	# Жаровня на широком изгибе верного пути — островок тепла посреди перехода
	var hx := main_x(1042.0) + 7.5
	var heater := Node3D.new()
	heater.set_script(HEATER)
	heater.name = "PassHeater"
	heater.position = Vector3(hx, 0.02, 1042.0)
	add_child(heater)


func _build_approach_hub() -> void:
	# Контрольная точка перед завалом: после ловушки возрождаешься здесь, а не через пол-озера
	var cp := Area3D.new()
	cp.set_script(CHECKPOINT)
	cp.name = "BlockadeCheckpoint"
	cp.set("title", "Контрольная точка — Каменистый завал")
	cp.set("subtitle", "Впереди два широких прохода — но верный путь может прятаться в стороне")
	cp.set("snap_to_terrain", false)
	cp.set("size", Vector3(1100.0, 12.0, 36.0))
	cp.set("respawn_offset", Vector3(0.0, 0.5, 10.0))
	cp.position = Vector3(0.0, 0.0, Z_SOUTH + 32.0)
	add_child(cp)

	_signpost(Vector3(0.0, 0.0, Z_SOUTH + 26.0),
		"КАМЕНИСТЫЙ ЗАВАЛ\nДва широких прохода прямо впереди...\nили путь скрыт дальше среди скал?")
	_signpost(Vector3(CRUSH_X - 11.0, 0.0, Z_SOUTH + 4.0), "ЗАПАДНЫЕ ВРАТА")
	_signpost(Vector3(dead_x(Z_SOUTH) + 11.0, 0.0, Z_SOUTH + 4.0), "ВОСТОЧНЫЕ ВРАТА")

	# Тёплые манящие фонари только у двух очевидных ловушек в центре — скрытый проход в стороне без подсветки
	_add_beacon_lamp(Vector3(CRUSH_X - 5.5, 3.2, Z_SOUTH + 3.0), Color(1.0, 0.58, 0.2), 2.8, 22.0)
	_add_beacon_lamp(Vector3(CRUSH_X + 5.5, 3.2, Z_SOUTH + 3.0), Color(1.0, 0.58, 0.2), 2.8, 22.0)
	_add_beacon_lamp(Vector3(dead_x(Z_SOUTH) - 5.5, 3.2, Z_SOUTH + 3.0), Color(1.0, 0.58, 0.2), 2.8, 22.0)
	_add_beacon_lamp(Vector3(dead_x(Z_SOUTH) + 5.5, 3.2, Z_SOUTH + 3.0), Color(1.0, 0.58, 0.2), 2.8, 22.0)


func _signpost(pos: Vector3, txt: String) -> void:
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.1
	cm.height = 2.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.30, 0.34)
	mat.metallic = 0.7
	mat.roughness = 0.45
	cm.material = mat
	pole.mesh = cm
	pole.position = pos + Vector3(0.0, 1.4, 0.0)
	add_child(pole)

	var lb := Label3D.new()
	lb.text = txt
	lb.font_size = 38
	lb.outline_size = 12
	lb.modulate = Color(1.0, 0.88, 0.65)
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.position = pos + Vector3(0.0, 3.3, 0.0)
	add_child(lb)


func _add_beacon_lamp(pos: Vector3, col: Color, energy: float, range_m: float) -> OmniLight3D:
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.1
	cm.height = pos.y
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.25, 0.27, 0.32)
	pm.metallic = 0.75
	cm.material = pm
	pole.mesh = cm
	pole.position = Vector3(pos.x, pos.y * 0.5, pos.z)
	add_child(pole)

	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	var bm := StandardMaterial3D.new()
	bm.albedo_color = col
	bm.emission_enabled = true
	bm.emission = col
	bm.emission_energy_multiplier = 4.5
	sm.material = bm
	bulb.mesh = sm
	bulb.position = pos + Vector3(0.0, 0.2, 0.0)
	add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = range_m
	light.position = pos + Vector3(0.0, 0.4, 0.0)
	add_child(light)
	return light


func _flush_small_props() -> void:
	for k in _small_lists:
		var arr: Array = _small_lists[k]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[k]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 420.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------------------------------------------------------------------------
#  Логика обеих ловушек (кадровая)
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_process_crush(delta)
	_process_caldera(delta)


# Дрожат только фасады, отдельно от физических тел. Пульсация затухает на границах фаз.
func _grind_motion(t: float, intensity: float) -> void:
	var pulse := absf(sin(t * 3.7) * cos(t * 2.3))
	for i in 2:
		var phase := t * 32.0 + i * 2.47
		_jaw_faces[i].position = Vector3(0, sin(phase), cos(phase * 0.71)) * (0.044 * pulse * intensity)
	_jaw_dust_l.amount_ratio = 0.45 + 0.55 * pulse
	_jaw_dust_r.amount_ratio = 0.45 + 0.55 * (1.0 - pulse)
	_grind_sfx.pitch_scale = 0.94 + 0.09 * pulse * intensity


func _process_crush(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	var mid_z := (CRUSH_JAW_Z0 + CRUSH_JAW_Z1) * 0.5

	match crush_state:
		CrushState.IDLE:
			for p in players:
				if not is_instance_valid(p) or p.get("is_dead"):
					continue
				var gp: Vector3 = p.global_position
				if absf(gp.x - CRUSH_X) < 11.0 and gp.z >= CRUSH_JAW_Z0 and gp.z <= CRUSH_TRIGGER_Z and gp.y > -1.0:
					_start_crush()
					break

		CrushState.WARN:
			_crush_t += delta
			_shake_near(Vector3(CRUSH_X, 0.0, mid_z), 130.0, 0.22)
			var warn := clampf(_crush_t / CRUSH_WARN_DUR, 0.0, 1.0)
			_grind_motion(_crush_t, sin(warn * PI))
			# Осыпь идёт от точки срыва к концам ущелья.
			for fall in _ledge_dust:
				if not fall.emitting and absf(fall.position.z - CRUSH_TRIGGER_Z) < 12.0 + warn * 100.0:
					fall.emitting = true
			if _crush_t >= CRUSH_WARN_DUR:
				crush_state = CrushState.CLOSING
				_crush_t = 0.0
				_jaw_dust_l.emitting = true
				_jaw_dust_r.emitting = true
				_grind_sfx.play()

		CrushState.CLOSING:
			_crush_t += delta
			var u := clampf(_crush_t / CRUSH_CLOSE_DUR, 0.0, 1.0)
			_grind_motion(_crush_t, sin(u * PI) * (0.55 + u))
			var ease_u := pow(u, 1.28)
			var half_gap := lerpf(CRUSH_GAP_OPEN, CRUSH_GAP_SHUT, ease_u)
			_jaw_l.position.x = CRUSH_X - half_gap
			_jaw_r.position.x = CRUSH_X + half_gap
			_shake_near(Vector3(CRUSH_X, 0.0, mid_z), 140.0, lerpf(0.12, 0.45, u))

			# «Лепёшка» — как только стены сомкнулись до опасного зазора по центру игрока
			if half_gap <= 1.02:
				for p in players:
					if not is_instance_valid(p) or p.get("is_dead"):
						continue
					var gp: Vector3 = p.global_position
					if gp.z >= CRUSH_JAW_Z0 - 1.0 and gp.z <= CRUSH_JAW_Z1 + 1.0 and absf(gp.x - CRUSH_X) < 2.2:
						if p.has_method("crush_kill"):
							p.crush_kill("Раздавлен в лепёшку смыкающимися скалами!")
						elif p.has_method("kill"):
							p.kill("Раздавлен в лепёшку смыкающимися скалами!")
						SFX.play(self, gp, "rock_crush", 4.0, 0.95, 90.0)

			if u >= 1.0:
				crush_state = CrushState.SHUT
				_crush_t = 0.0
				_grind_sfx.stop()
				_jaw_dust_l.emitting = false
				_jaw_dust_r.emitting = false
				for ld in _ledge_dust:
					ld.emitting = false
				SFX.play(self, Vector3(CRUSH_X, 1.0, mid_z), "rock_crush", 3.5, 0.82, 140.0)
				_shake_near(Vector3(CRUSH_X, 0.0, mid_z), 145.0, 0.65)

		CrushState.SHUT:
			_crush_t += delta
			if _crush_t >= CRUSH_HOLD_DUR:
				# Ждём, пока внутри не останется живых (иначе сбросится сразу после возрождения)
				var occupied := false
				for p in players:
					if is_instance_valid(p) and not p.get("is_dead"):
						var gp: Vector3 = p.global_position
						if absf(gp.x - CRUSH_X) < 10.5 and gp.z >= CRUSH_JAW_Z0 - 2.0 and gp.z <= CRUSH_JAW_Z1 + 4.0:
							occupied = true
							break
				if not occupied:
					crush_state = CrushState.REOPENING
					_crush_t = 0.0
					_grind_sfx.volume_db = -9.0
					_grind_sfx.play()

		CrushState.REOPENING:
			_crush_t += delta
			var u2 := smoothstep(0.0, 1.0, clampf(_crush_t / CRUSH_RESET_DUR, 0.0, 1.0))
			_grind_motion(_crush_t, 0.64 * sin(u2 * PI))
			var half_gap2 := lerpf(CRUSH_GAP_SHUT, CRUSH_GAP_OPEN, u2)
			_jaw_l.position.x = CRUSH_X - half_gap2
			_jaw_r.position.x = CRUSH_X + half_gap2
			if u2 >= 1.0:
				crush_state = CrushState.IDLE
				_crush_t = 0.0
				_grind_sfx.stop()
				_grind_sfx.volume_db = -3.0


func _start_crush() -> void:
	crush_state = CrushState.WARN
	_crush_t = 0.0
	var mid_z := (CRUSH_JAW_Z0 + CRUSH_JAW_Z1) * 0.5
	SFX.play(self, Vector3(CRUSH_X, 2.0, mid_z), "rock_crush", 3.0, 0.72, 130.0)
	SFX.play(self, Vector3(CRUSH_X, 0.2, 1020.0), "ice_crack_hi", 1.5, 0.9, 95.0)
	if _river and _river.has_method("_set_cracks") and multiplayer.is_server():
		# Лёд вдоль ущелья трескается от содрогания скал
		for zz in [1050.0, 1032.0, 1012.0, 990.0]:
			var cell := Vector2i(floori(CRUSH_X / 2.0), floori(zz / 2.0))
			_river._set_cracks.rpc(cell, 2, int(zz) * 31, PI * 0.5)


func _process_caldera(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if _caldera_beacon_light:
		_caldera_beacon_light.light_energy = 2.0 + 1.4 * absf(sin(Time.get_ticks_msec() * 0.005))

	if not _caldera_active:
		for p in players:
			if not is_instance_valid(p) or p.get("is_dead"):
				continue
			var gp: Vector3 = p.global_position
			if Vector2(gp.x - CALDERA_CENTER.x, gp.z - CALDERA_CENTER.y).length() < CALDERA_TRIGGER_R and gp.y > -1.0:
				_caldera_active = true
				_caldera_t = 0.0
				SFX.play(self, Vector3(CALDERA_CENTER.x, 3.0, CALDERA_CENTER.y), "rock_crush", 3.0, 0.8, 120.0)
				SFX.play(self, Vector3(CALDERA_CENTER.x, 0.2, CALDERA_CENTER.y), "ice_crack_hi", 2.0, 0.88, 110.0)
				_shake_near(Vector3(CALDERA_CENTER.x, 0.0, CALDERA_CENTER.y), 110.0, 0.55)
				for g in _geysers:
					(g["fx"] as GPUParticles3D).emitting = true
				break
		return

	_caldera_t += delta
	# Реальный физический сход валунов со склонов гор: дрожь с пылью -> свободное качение и падение RigidBody3D ->
	# в момент удара об лёд мгновенный пролом по всей зоне + погружение камней в воду до дна.
	for b in _caldera_boulders:
		var body: RigidBody3D = b["body"]
		var delay: float = b["delay"]
		var perch: Vector3 = b["perch"]
		var land: Vector3 = b["land"]
		var sph_r: float = b["sph_r"]

		# За 0.25 с до срыва валун содрогается на склоне горы и сыплет снежно-каменную пыль
		if not b["warned"] and _caldera_t >= maxf(delay - 0.25, 0.0):
			b["warned"] = true
			var slip := b["dust"] as GPUParticles3D
			slip.position = perch - Vector3.UP * sph_r * 0.64
			slip.restart()
		if not b["launched"]:
			if _caldera_t < delay:
				if b["warned"]:
					var lead := clampf(1.0 - (delay - _caldera_t) / 0.25, 0.0, 1.0)
					var mass_visual := b["visual"] as Node3D
					mass_visual.basis = Basis(b["roll_axis"], 0.085 * lead * lead)
					mass_visual.position = (mass_visual.basis.y - Vector3.UP) * sph_r
					body.position = perch + Vector3(sin(_caldera_t * 52.0), 0.0, cos(_caldera_t * 45.0)) * 0.11
				continue
			b["launched"] = true
			body.position = perch
			body.freeze = false
			var to_land := Vector3(land.x - perch.x, 0.0, land.z - perch.z)
			var h_dir := to_land.normalized()
			# Лёгкий срыв вдоль скального русла — дальше валун прижимается и катится по склону горы под силой тяжести
			body.linear_velocity = h_dir * 2.4 + Vector3(0.0, -1.2, 0.0)
			body.angular_velocity = b["roll_axis"] * randf_range(3.8, 5.8)
			continue

		if not b["hit"]:
			var by := body.global_position.y
			var bvy := body.linear_velocity.y
			# Плавно сводим наклон к физическому вращению, не трогая коллайдер.
			var elapsed := _caldera_t - delay
			var mass_visual := b["visual"] as Node3D
			if mass_visual.transform != Transform3D.IDENTITY:
				if elapsed >= 0.18:
					mass_visual.transform = Transform3D.IDENTITY
				else:
					mass_visual.basis = Basis(b["roll_axis"], 0.085 * (1.0 - smoothstep(0.0, 0.18, elapsed)))
					mass_visual.position = (mass_visual.basis.y - Vector3.UP) * sph_r
			if not b["shed"] and elapsed >= 0.68 and by > sph_r + 3.0:
				b["shed"] = true
				var trail := b["dust"] as GPUParticles3D
				trail.global_position = body.global_position - Vector3.UP * sph_r * 0.82
				trail.restart()
			if (by <= sph_r + 0.55 and bvy < -1.0) or (_caldera_t - delay > 3.6):
				b["hit"] = true
				var impact := body.global_position if by <= sph_r + 0.55 else land
				impact.y = 0.15
				for key in ["dust", "spray"]:
					var burst := b[key] as GPUParticles3D
					burst.global_position = impact
					burst.restart()
				SFX.play(self, body.global_position, "rock_crush", 3.5, randf_range(0.86, 1.08), 130.0)
				_shake_near(body.global_position, 110.0, 0.52)
				if _river and _river.has_method("request_shatter_batch"):
					_river.request_shatter_batch(b["shatter"], 0.0)
				# После пролома льда отключаем столкновение с береговой скалой, чтобы камень чисто ушёл на дно кратера
				body.collision_mask = 0
				body.linear_damp = 0.55
				body.angular_damp = 1.4
				body.gravity_scale = 3.5
				body.linear_velocity = Vector3(body.linear_velocity.x * 0.08, -13.5, body.linear_velocity.z * 0.08)
		elif not b["settled"]:
			if body.global_position.y <= -16.0:
				b["settled"] = true
				body.freeze = true

	# Подбрасывающие ледяные гейзеры
	if _caldera_t > 0.6 and _caldera_t < 11.5:
		for g in _geysers:
			var gp2: Vector2 = g["pos"]
			for p in players:
				if not is_instance_valid(p) or p.get("is_dead"):
					continue
				if Vector2(p.global_position.x - gp2.x, p.global_position.z - gp2.y).length() < 2.6:
					var last_t: float = _geyser_cd.get(p, -10.0)
					if _caldera_t - last_t > 1.3 and p.has_method("launch"):
						_geyser_cd[p] = _caldera_t
						p.launch(7.5, 16.0, 0.35, 8.0, false, "geyser")
						SFX.play(self, p.global_position, "hiss", 1.0, 1.2, 40.0)

	if _caldera_t >= 11.5:
		for g in _geysers:
			(g["fx"] as GPUParticles3D).emitting = false

	# Сброс кратера через 28 с, когда игроков рядом нет
	if _caldera_t >= 28.0:
		var anyone := false
		for p in players:
			if is_instance_valid(p) and not p.get("is_dead"):
				if Vector2(p.global_position.x - CALDERA_CENTER.x, p.global_position.z - CALDERA_CENTER.y).length() < CALDERA_R + 14.0:
					anyone = true
					break
		if not anyone:
			_caldera_active = false
			_caldera_t = 0.0
			_geyser_cd.clear()
			for b in _caldera_boulders:
				var body: RigidBody3D = b["body"]
				body.freeze = true
				body.collision_mask = 1
				body.linear_damp = 0.0
				body.angular_damp = 0.0
				body.gravity_scale = 1.85
				body.linear_velocity = Vector3.ZERO
				body.angular_velocity = Vector3.ZERO
				body.position = b["perch"]
				body.basis = b["base_rot"]
				(b["visual"] as Node3D).transform = Transform3D.IDENTITY
				b["shed"] = false
				b["launched"] = false
				b["warned"] = false
				b["hit"] = false
				b["settled"] = false


func _shake_near(at: Vector3, max_dist: float, strength: float) -> void:
	var me: Node3D = Network.local_player
	if me and is_instance_valid(me):
		var d: float = me.global_position.distance_to(at)
		if d < max_dist and me.has_method("add_shake"):
			me.add_shake(strength * (1.0 - d / max_dist))
