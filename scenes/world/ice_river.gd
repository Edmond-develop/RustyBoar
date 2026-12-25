class_name IceRiver
extends StaticBody3D
## Огромное замёрзшее озеро — первый участок «Бореи».
##
## С юга на север (шаг 41):
##   915…518  Каток и Ледяной лабиринт (450 м в ширину)
##   518…385  Ледяное поле — расширяется до 800 м, иди куда хочешь
##   385…330  Воронка: поле сужается, по краям — ледяные стены
##   330…302  Узкий скользкий проход между высокими ледяными стенами
##   302…-654 Ледяной каньон (ice_canyon.gd, canyon_layout.gd): дороги в ущельях над пропастью;
##            озера льда здесь нет, кроме трёх замёрзших прудов (POOLS)
##   -654…    дальше озера нет: Снежная пустошь (snow_waste.gd), за ней — прежний мир
##            (лавинный склон и т.д.), сдвинутый к северу
##
## Всё строится из кода по «зерну» layout_seed, поэтому у всех игроков в сети
## озеро и препятствия получаются одинаковыми.
##
## Живой лёд:
##  * каждый проход оставляет на участке 2×2 м трещины (шаг — 1, бег — 2),
##    они рисуются поверх льда (ice_cracks.gd) и с каждым уровнем страшнее;
##  * наступил на участок, где трещины уже есть, — риск провала по таблице crack_risk
##    (1 трещина — 30%, 2 — 60%, 3 — 90%, 4 — 95%, 5 — 99%, 6+ — 100%);
##  * провал без предупреждения: круг ~12 м раскалывается и уходит под воду (ice_collapse.gd);
##  * по озеру разбросаны слабые участки (6–10 м): лёд там чуть темнее и тоньше на вид,
##    и даже на свежем льду с первого шага шанс провалиться — weak_risk (70%);
##  * в полынье дрон плавает (это делает скрипт дрона), посылка держится на плаву.
##
## Вода подо льдом (шаг 18):
##  * глубина разная — от 2 до 12 м (lake_depth): на мелководье лёд светлее и сквозь него
##    видно дно, над глубиной — почти чёрный; рельеф дна строит terrain.gd по той же функции;
##  * подо льдом медленное течение (current_at), может утянуть дрона от полыньи;
##  * вид под водой — мутная вода и столбы света под полыньями (underwater_fx.gd);
##  * на льду стоят жаровни (heat_source.gd): рядом лёд на дроне тает быстро,
##    и лёд вокруг жаровни толстый — не трескается.
##
## Лёд разбит на куски 30×30 м: при новой полынье перестраиваются только соседние куски.
## Высота льда зависит только от z — функция river_y(z) (её же использует рельеф).

const SOUTH_SHIFT := 1400.0        ## Расширение Ледяного поля на юг (Снежная гора z <= 160 не сдвигается)

@export var half_width := 560.0         ## Самая большая полуширина (Ледяное поле); у каждого z своя — hw_at()
@export var z_start := 915.0 + SOUTH_SHIFT
@export var z_end := -2354.0
@export var row := 0.85                ## Шаг рядов сетки льда (меньше — круглее полыньи)
@export var chunk_size := 54.0
@export var layout_seed := 20261008
@export var ice_material: Material
@export var water_material: Material
@export var water_depth := 0.50
@export var ice_friction := 0.045      ## Трение льда (меньше — сильнее скользит)

@export_group("Трещины и проломы")
@export var crack_cell := 2.0          ## Размер участка, м
## Риск провалиться, наступив на участок с N трещинами (N = номер в списке, 0 — свежий лёд)
@export var crack_risk := PackedFloat32Array([0.0, 0.30, 0.60, 0.90, 0.95, 0.99, 1.0])
@export var collapse_radius := 6.0     ## Радиус провала (6 м = круг ~12 м)
@export var weak_spot_count := 240     ## Сколько слабых участков на расширенном озере (в шейдер попадают ближайшие 96)
@export var weak_spot_size := Vector2(3.0, 5.0)   ## Радиус слабого участка (м)
@export var weak_risk := 0.7           ## Шанс провалиться на слабом участке с каждого шага
@export var max_dynamic_holes := 520

const SKIRT := 0.95
const COLLAPSE := preload("res://scenes/world/ice_collapse.gd")
const COLLAPSE_WARN := 0.45     ## Сколько лёд трещит паутиной, прежде чем провалиться
var _pending_breaks: Array[Vector3] = []    ## провалы «в процессе» (x, z, радиус)
const UNDERWATER := preload("res://scenes/world/underwater_fx.gd")
const HEATER := preload("res://scenes/world/heat_source.gd")

## Глубина воды (от поверхности воды до дна), м
const DEPTH_MIN := 7.5
const DEPTH_MAX := 22.0
const WATER_GAP := 0.6        ## Насколько вода ниже льда (как water_depth)
const CURRENT_SPEED := 0.3    ## Скорость течения подо льдом, м/с
## Где стоят жаровни: z (по x ищем ближайший к тропе крепкий лёд)
const HEATER_Z := [920.0 + SOUTH_SHIFT, 900.0 + SOUTH_SHIFT, 505.0 + SOUTH_SHIFT, 1780.0, 1520.0, 1270.0, 860.0, 620.0, 380.0]
## Каток и Ледяной лабиринт: толстый старый лёд — не трескается и не проваливается
const TOROS_Z := Vector2(518.0 + SOUTH_SHIFT, 916.0 + SOUTH_SHIFT)
## Размеры озера для статических функций (как z_start / z_end); LAKE_HALF — ширина у катка и на севере
const LAKE_HALF := 225.0
const MAZE_HALF := 255.0
const LAKE_Z_START := 915.0 + SOUTH_SHIFT
const LAKE_Z_END := -2354.0    ## (сдвиг на −1700 за Снежной горой)

## Шаг 41: старый лёд севернее Разломов сдвинут на SHIFT к северу, на его месте — поле и каньон
const SHIFT := 1040.0
const FIELD_S := 518.0 + SOUTH_SHIFT
const FIELD_HALF := 560.0      ## Полуширина расширенного Ледяного поля (1120 м)
const FIELD_N := 260.0         ## Северный край поля — дальше воронка (шаг 140: проход длиннее)
const PASS_S := 215.0          ## Воронка кончается — дальше узкий проход (лёд), перегорожен камнями (шаг 140)
## Шаг 140: обход камней — две полосы тонкого льда (x0, x1, z0, z1): трещит от каждого шага, топтаться нельзя
const THIN_RECTS := [Vector4(-37.5, -30.5, 160.0, 212.0), Vector4(30.5, 37.5, 160.0, 212.0)]
const THIN_COLLAPSE := 2.6     ## радиус провала на тонком льду
const THIN_STAND := 1.2        ## стоишь на тонком льду столько секунд — ещё трещина
const CANYON_S := 160.0
const PASS_HALF := 40.0        ## шаг 139: у подножия горы лёд шире (было 14)        ## Горловина каньона (конец воронки)
const CANYON_N := -2354.0      ## Северный край каньона — дальше Снежная пустошь
## Замёрзшие пруды в каньоне: [x0, x1, z0, z1, высота льда] (план — canyon_layout.gd)
const POOLS := []                  ## шаг 139: каньона с прудами больше нет (на его месте — Снежная гора, snow_hill.gd)

static var _depth_noise: FastNoiseLite
## Сильные подводные течения: «реки» подо льдом от одной полыньи к другой.
## [ax, az, bx, bz, ширина, скорость]. Одинаковы у всех (строятся по зерну).
static var streams: Array = []
const UNDERWATER_STREAMS := preload("res://scenes/world/lake_streams.gd")
const LAKE_BED := preload("res://scenes/world/lake_bed.gd")
const CRACKS := preload("res://scenes/world/ice_cracks.gd")
const BLOCKADE := preload("res://scenes/world/ice_blockade.gd")
const SFX := preload("res://scripts/sfx.gd")
const RIM_SHADER := preload("res://shaders/ice_rim.gdshader")
const BUCKET_STEP := 16.0

## Полыньи (заполняются в _generate_holes и при проломах)
var circles: Array[Vector3] = []       ## (x, z, радиус)
var rects: Array[Vector4] = []         ## (x_min, x_max, z_min, z_max)
## Особые места для расстановки препятствий
var thin_patches: Array[Vector3] = []  ## тонкий лёд над полыньёй (x, z, радиус)
var band_isthmuses: Array[float] = []  ## перешейки в первой полосе полыней (x)
var final_isthmuses: Array[float] = [] ## перешейки в финальной полосе (x)

var _check_timer := 0.0
var _holes_by_row: Array = []
var _circle_buckets := {}
var _chunk_meshes := {}                ## Vector2i -> MeshInstance3D
var _chunk_shapes := {}                ## Vector2i -> CollisionShape3D
var _dynamic_holes := 0

var _cracks := {}                      ## участок -> сколько на нём трещин (общий счётчик)
var _drone_cell := {}                  ## дрон -> участок, на котором он сейчас (у хоста)
var _clock := 0.0
const CRUNCHES := ["ice_crack", "ice_crack1", "ice_crack2"]
var _next_crunch := 0.0
var _crunch_index := 0
var _crunch_rng := RandomNumberGenerator.new()
var _weak_shader_z := 999999.0
var _crack_fx: Node3D                  ## слой трещин (ice_cracks.gd)
var _rim_mat: ShaderMaterial
var weak_spots: Array[Vector3] = []    ## слабые участки (x, z, радиус)
var heaters: Array[Vector3] = []       ## жаровни на льду


static func river_y(z: float) -> float:
	if z >= CANYON_S - 2.0:
		return 0.0
	if z > CANYON_N:
		for p in POOLS:                          # пруды каньона (по z не пересекаются по высоте)
			if z > p[2] - 2.0 and z < p[3] + 2.0:
				return p[4]
		return -8.0
	return _old_river_y(z + SHIFT)


## Полуширина льда на этой широте (в каньоне — 0, там только пруды)
static func hw_at(z: float) -> float:
	if z >= FIELD_S:
		var local_z := z - SOUTH_SHIFT
		var widen := smoothstep(518.0, 524.0, local_z) * (1.0 - smoothstep(772.0, 820.0, local_z))
		return lerpf(LAKE_HALF, MAZE_HALF, widen)
	if z >= FIELD_S - 36.0:
		return lerpf(LAKE_HALF, FIELD_HALF, smoothstep(FIELD_S, FIELD_S - 36.0, z))
	if z >= FIELD_N:
		return FIELD_HALF
	if z >= PASS_S:
		return lerpf(PASS_HALF, FIELD_HALF, (z - PASS_S) / (FIELD_N - PASS_S))
	if z >= CANYON_S:
		return PASS_HALF
	if z > CANYON_N:
		return 0.0
	return LAKE_HALF


## Где по x есть лёд на этой широте: отрезки (x0, x1)
static func spans_at(z: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if z >= LAKE_Z_START or z <= LAKE_Z_END:
		return out
	if z > CANYON_N and z < CANYON_S:
		for p in POOLS:
			if z > p[2] and z < p[3]:
				out.append(Vector2(p[0], p[1]))
		return out
	var hw := hw_at(z)
	out.append(Vector2(-hw, hw))
	return out


## Точка над озером (с отступом margin от края льда)
static func in_lake(x: float, z: float, margin: float = 0.0) -> bool:
	if z >= LAKE_Z_START - margin or z <= LAKE_Z_END + margin:
		return false
	for sp in spans_at(z):
		if x > sp.x + margin and x < sp.y - margin:
			if z > CANYON_N and z < CANYON_S:
				# в пруду — отступ и по z
				for p in POOLS:
					if x > p[0] and x < p[1] and z > p[2] + margin and z < p[3] - margin:
						return true
				return false
			return true
	return false


## Пруд каньона в этой точке (или пустой массив)
static func pool_at(x: float, z: float) -> Array:
	for p in POOLS:
		if x > p[0] and x < p[1] and z > p[2] and z < p[3]:
			return p
	return []


static func _old_river_y(z: float) -> float:
	if z >= 410.0:
		return 0.0
	if z >= 394.0:
		return lerpf(0.0, -2.5, smoothstep(410.0, 394.0, z))
	if z >= 252.0:
		return -2.5
	if z >= 238.0:
		return lerpf(-2.5, -5.0, smoothstep(252.0, 238.0, z))
	if z >= 92.0:
		return -5.0
	if z >= 80.0:
		return lerpf(-5.0, 0.0, smoothstep(92.0, 80.0, z))
	return 0.0


static func _noise() -> FastNoiseLite:
	if _depth_noise == null:
		_depth_noise = FastNoiseLite.new()
		_depth_noise.seed = 9137
		_depth_noise.frequency = 0.011
		_depth_noise.fractal_octaves = 3
	return _depth_noise


## Глубина воды в точке (м): от DEPTH_MIN до DEPTH_MAX, у берегов мельче.
## Одна и та же у всех игроков (не зависит от случайности).
static func lake_depth(x: float, z: float) -> float:
	# старое озеро сдвинуто на SHIFT — глубины берём по его прежним координатам (дно то же, что было)
	var zs := z + SHIFT if z <= CANYON_N else z
	var n := _noise().get_noise_2d(x, zs) * 0.5 + 0.5
	var t := smoothstep(0.32, 0.68, n)
	if z > CANYON_N and z < CANYON_S - 2.0:
		var pl := pool_at(x, z)
		if pl.size() > 5:
			return deep_pool_depth(x, z, pl)
		return lerpf(2.6, 4.0, t)       # пруды каньона неглубокие
	var edge := minf(minf(hw_at(z) - absf(x), LAKE_Z_START - z), z - LAKE_Z_END)
	if z <= CANYON_N:
		edge = minf(edge, CANYON_N - z)
	t *= smoothstep(0.0, 30.0, edge)
	if z > 915.0 and z < 1185.0 and x > 15.0 and x < 115.0:
		# В восточном кратере-тупике под обвалом сразу глубоко (15..22 м), чтобы персонаж тонул
		t = maxf(t, 0.55 + 0.45 * smoothstep(1185.0, 980.0, z))
	return lerpf(DEPTH_MIN, DEPTH_MAX, t)


## Насколько вода студит дрона (1 — как везде; в Глубоком озере у ворот — тёплые ключи)
static func water_cold(x: float, z: float) -> float:
	if z > CANYON_N and z < CANYON_S:
		var pl := pool_at(x, z)
		if pl.size() > 5:
			return 0.25
	return 1.0


## Глубокое озеро у ворот: у берега площадки мелко, к западу глубже, яма и грот — по плану
static func deep_pool_depth(x: float, z: float, pl: Array) -> float:
	var maxd: float = pl[5]
	var shore := minf(minf(x - pl[0], pl[1] - x), minf(z - pl[2], pl[3] - z))
	var d := lerpf(2.5, maxd - 4.0, smoothstep(pl[1] - 2.0, pl[1] - 28.0, x))
	# глубокая яма
	pass
	# у берега — отмель
	d = minf(d, 1.2 + shore * 1.4)
	return clampf(d, 1.0, maxd)


## Высота дна озера
static func bed_y(x: float, z: float) -> float:
	return river_y(z) - WATER_GAP - lake_depth(x, z)


## Сильные течения: от полыньи A к соседней полынье B (16–34 м), подо льдом.
## Упал в такую полынью — утащит под лёд и вынесет к следующей.
func _generate_streams() -> void:
	streams.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed + 4242
	var cand: Array[Vector3] = []
	for c in circles:
		var zone_ok := c.y > FIELD_N + 5.0 and c.y < FIELD_S - 6.0 and not BLOCKADE.in_rock(c.x, c.y, 12.0)
		if zone_ok and c.z >= 1.5 and absf(c.x) < hw_at(c.y) - 20.0:
			cand.append(c)
	var used := {}
	var tries := 0
	while streams.size() < 42 and tries < 1600 and cand.size() > 2:
		tries += 1
		var ai := rng.randi() % cand.size()
		if used.has(ai):
			continue
		var a: Vector3 = cand[ai]
		var best := -1
		for bi in cand.size():
			if bi == ai or used.has(bi):
				continue
			var b: Vector3 = cand[bi]
			var dist := Vector2(b.x - a.x, b.y - a.y).length()
			if dist > 16.0 + a.z and dist < 34.0 and rng.randf() < 0.5:
				best = bi
				break
		if best < 0:
			continue
		var bb: Vector3 = cand[best]
		used[ai] = true
		used[best] = true
		streams.append([a.x, a.y, bb.x, bb.y, rng.randf_range(5.5, 7.5), rng.randf_range(2.8, 3.6)])


## Сильное течение в точке (м/с) — только внутри «рек» подо льдом
static func stream_at(x: float, z: float) -> Vector3:
	var v := Vector3.ZERO
	for s in streams:
		var ax: float = s[0]
		var az: float = s[1]
		var dx: float = s[2] - ax
		var dz: float = s[3] - az
		var L := sqrt(dx * dx + dz * dz)
		if L < 0.1:
			continue
		var nx := dx / L
		var nz := dz / L
		var px := x - ax
		var pz := z - az
		var t := px * nx + pz * nz
		if t < -3.0 or t > L + 2.0:
			continue
		var lx := px - nx * t
		var lz := pz - nz * t
		var d := sqrt(lx * lx + lz * lz)
		var w: float = s[4]
		if d > w:
			continue
		var k := (1.0 - smoothstep(w * 0.55, w, d)) * smoothstep(-3.0, 1.0, t) * (1.0 - smoothstep(L - 3.0, L + 1.5, t))
		var sp: float = s[5]
		v += Vector3(nx, 0.0, nz) * sp * k
		if d > 0.01:
			v -= Vector3(lx / d, 0.0, lz / d) * 0.5 * k * (d / w)   # затягивает в середину струи
	return v


## Течение подо льдом в точке (горизонтальная скорость, м/с)
static func current_at(x: float, z: float) -> Vector3:
	var a := _noise().get_noise_2d(z * 0.6 + 731.0, x * 0.6 - 417.0) * TAU * 1.5
	return Vector3(cos(a), 0.0, sin(a)) * CURRENT_SPEED


## Естественный неровный контур полыньи (без квадратных «майнкрафт»-ступенек и идеальных кругов)
static func circle_sdf(c: Vector3, x: float, z: float) -> float:
	var dx := x - c.x
	var dz := z - c.y
	var bound := c.z * 1.24 + 2.6
	if absf(dx) > bound or absf(dz) > bound:
		return maxf(absf(dx), absf(dz)) - c.z
	var d2 := dx * dx + dz * dz
	if d2 > bound * bound:
		return sqrt(d2) - c.z
	var min_r := c.z * 0.76 - 2.6
	if min_r > 0.0 and d2 < min_r * min_r:
		return sqrt(d2) - c.z
	var ang := atan2(dz, dx)
	var ph := c.x * 0.137 + c.y * 0.293
	var jag := 1.0 + 0.11 * sin(ang * 5.0 + ph) + 0.065 * cos(ang * 9.0 - ph * 1.7) + 0.035 * sin(ang * 13.0 + ph * 0.7)
	return sqrt(d2) - c.z * jag


func is_hole(x: float, z: float, pad: float = 0.0) -> bool:
	if not _circle_buckets.is_empty() and pad <= 1.5:
		for item in _circle_buckets.get(floori(z / BUCKET_STEP), []):
			var c: Vector3 = item
			if circle_sdf(c, x, z) < pad:
				return true
	else:
		for c in circles:
			if circle_sdf(c, x, z) < pad:
				return true
	for r in rects:
		if x > r.x - pad and x < r.y + pad and z > r.z - pad and z < r.w + pad:
			return true
	return false


func in_bounds(pos: Vector3) -> bool:
	return in_lake(pos.x, pos.z)


## Высота поверхности воды в полыньях
func water_y(z: float) -> float:
	return river_y(z) - water_depth


## Точка в открытой воде (в полынье, ниже уровня льда)
func is_open_water(pos: Vector3) -> bool:
	return in_bounds(pos) and is_hole(pos.x, pos.z) and pos.y < river_y(pos.z) - 0.25


## Куда выбраться из полыньи: ближайшая точка твёрдого льда в пределах reach.
## prefer — направление, которое предпочитаем (куда смотрит/плывёт дрон).
## Возвращает Vector3.INF, если твёрдого льда рядом нет.
func nearest_ice(pos: Vector3, reach: float, prefer: Vector3 = Vector3.ZERO) -> Vector3:
	var near_c: Array[Vector3] = []
	for c in circles:
		if Vector2(pos.x - c.x, pos.z - c.y).length() < c.z + reach + 1.0:
			near_c.append(c)
	var near_r: Array[Vector4] = []
	var m := reach + 1.0
	for r in rects:
		if pos.x > r.x - m and pos.x < r.y + m and pos.z > r.z - m and pos.z < r.w + m:
			near_r.append(r)
	var best := Vector3.INF
	var best_score := INF
	for i in 16:
		var a := TAU * i / 16.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var d := 0.3
		while d <= reach:
			var q := pos + dir * d
			if _solid_ice(q.x, q.z, near_c, near_r):
				var land := pos + dir * (d + 0.5)
				if not _solid_ice(land.x, land.z, near_c, near_r):
					land = q
				var score := d - dir.dot(prefer) * 0.4
				if score < best_score:
					best_score = score
					best = Vector3(land.x, river_y(land.z) + 0.1, land.z)
				break
			d += 0.15
	return best


func _solid_ice(x: float, z: float, near_c: Array[Vector3], near_r: Array[Vector4]) -> bool:
	if not in_lake(x, z, 0.3):
		return false
	for c in near_c:
		if circle_sdf(c, x, z) < 0.25:
			return false
	for r in near_r:
		if x > r.x - 0.25 and x < r.y + 0.25 and z > r.z - 0.25 and z < r.w + 0.25:
			return false
	return true


var _layout_rng: RandomNumberGenerator

func prepare_ice(sample: Node = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	_generate_holes(rng)
	_generate_weak_spots()
	_generate_streams()
	if sample:
		# Cut maze crevasses before meshing so there is no second mesh rebuild.
		var maze := IceLayout.TOROS.new()
		maze.name = "Toros"
		maze.prepare_maze(self, sample)
		var obstacles := IceLayout.new()
		obstacles.name = "Obstacles"
		obstacles.add_child(maze)
		add_child(obstacles)
	_build_ice()
	_build_water()
	_make_depth_map()
	_layout_rng = rng


func _ready() -> void:
	add_to_group("safe_ground")
	add_to_group("ice_lake")
	var slippery := PhysicsMaterial.new()
	slippery.friction = ice_friction
	physics_material_override = slippery

	if not _layout_rng:
		prepare_ice()
	var sm := ice_material as ShaderMaterial
	if sm:
		sm.set_shader_parameter("snow_edge_z", z_start)
		sm.set_shader_parameter("veins", preload("res://assets/maze/fissures.png"))
		sm.set_shader_parameter("crust", preload("res://assets/expedition/drift.png"))
		sm.render_priority = 0
	if water_material:
		water_material.render_priority = -2
	_rim_mat = ShaderMaterial.new()
	_rim_mat.shader = RIM_SHADER

	_crack_fx = CRACKS.new()
	_crack_fx.name = "Cracks"
	add_child(_crack_fx)

	var layout := get_node_or_null("Obstacles") as IceLayout
	var streamed := layout != null
	if not layout:
		layout = IceLayout.new()
		layout.name = "Obstacles"
		add_child(layout)
	layout.build(self, _layout_rng)

	var uw := Node3D.new()
	uw.set_script(UNDERWATER)
	uw.name = "Underwater"
	add_child(uw)
	var st := Node3D.new()
	st.set_script(UNDERWATER_STREAMS)
	st.name = "Streams"
	add_child(st)
	_place_heaters.call_deferred()
	if streamed and get_tree().current_scene and get_tree().current_scene.has_method("near_route"):
		await get_tree().current_scene.near_route(z_start + 65.0)
	var bed := Node3D.new()
	bed.set_script(LAKE_BED)
	bed.name = "LakeBed"
	add_child(bed)


## Карта глубины для шейдера льда: над глубиной лёд темнее, на мелководье видно дно
func _make_depth_map() -> void:
	var sm := ice_material as ShaderMaterial
	if sm == null:
		return
	var step := 4.5
	var w := int(ceil(half_width * 2.0 / step)) + 1
	var h := int(ceil((z_start - z_end) / step)) + 1
	var img := Image.create(w, h, false, Image.FORMAT_R8)
	for j in h:
		for i in w:
			var px := -half_width + i * step
			var pz := z_end + j * step
			var d := lake_depth(px, pz)
			# над сильным течением лёд промыт снизу — темнее (видно «тёмную реку» между полыньями)
			var k := clampf((d - DEPTH_MIN) / (DEPTH_MAX - DEPTH_MIN) + stream_at(px, pz).length() * 0.35, 0.0, 1.0)
			img.set_pixel(i, j, Color(k, 0, 0))
	sm.set_shader_parameter("depth_map", ImageTexture.create_from_image(img))
	sm.set_shader_parameter("depth_rect", Vector4(-half_width - step * 0.5, z_end - step * 0.5, w * step, h * step))


## Жаровни: недалеко от тропы, на крепком льду, где нет препятствий
func _place_heaters() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var probe := SphereShape3D.new()
	probe.radius = 1.6
	for z in HEATER_Z:
		for k in 24:
			var x := 7.0 + k * 3.0
			if k % 2 == 1:
				x = -x + 3.0
			if is_hole(x, z, 4.0) or is_weak_spot(Vector3(x, 0, z)) or BLOCKADE.in_rock(x, z, 3.0) or (z < z_start and not in_lake(x, z, 4.0)):
				continue
			var y := river_y(z)
			if z > z_start:   # в лагере — на земле
				var terrain = get_tree().get_first_node_in_group("terrain")
				if terrain:
					y = terrain.height_at(x, z)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = probe
			q.transform = Transform3D(Basis.IDENTITY, Vector3(x, y + 1.8, z))
			var blocked := false
			for hit in space.intersect_shape(q, 8):
				var c: Object = hit.get("collider")
				if c != self and not (c is RigidBody3D) and not (c is CharacterBody3D):
					blocked = true
					break
			if blocked:
				continue
			var hs := Node3D.new()
			hs.set_script(HEATER)
			hs.name = "Heater%d" % heaters.size()
			hs.position = Vector3(x, y, z)
			add_child(hs)
			heaters.append(Vector3(x, y, z))
			break


## Рядом с жаровней лёд толстый: не трескается и не проваливается
func near_heater(x: float, z: float, extra: float = 0.0) -> bool:
	for h in heaters:
		if Vector2(x - h.x, z - h.z).length() < 5.0 + extra:
			return true
	return false


func _physics_process(delta: float) -> void:
	_clock += delta
	var me: Node3D = Network.local_player
	if me and is_instance_valid(me) and absf(me.global_position.z - _weak_shader_z) > 90.0:
		_upload_weak_spots(me.global_position.z)
	if multiplayer.is_server():
		_server_wear()

	_check_timer -= delta
	if _check_timer > 0.0:
		return
	_check_timer = 0.25
	# Хост: посылку, утонувшую или застрявшую под льдом, возвращаем на тропу
	if multiplayer.is_server():
		for node in get_tree().get_nodes_in_group("parcel"):
			var p := node as Parcel
			# (печати ворот лежат на дне нарочно — их не трогаем)
			if p and not p.is_held and not p.get("dive_ok") and in_bounds(p.global_position) \
					and p.global_position.y < water_y(p.global_position.z) - 2.0:
				p.server_return_to_path()


# ---------------------------------------------------------------------------
#  Трещины и риск пролома (общие для всех игроков, решает хост)
#
#   Лёд поделён на участки 2×2 м. Каждый проход оставляет на участке трещины:
#   шаг — 1, бег — 2. Свежий лёд безопасен. Наступаешь на участок, где трещины
#   уже есть, — бросаем кубик по таблице crack_risk:
#     1 трещина — 30%, 2 — 60%, 3 — 90%, 4 — 95%, 5 — 99%, 6 и больше — 100%.
#   Не повезло — лёд без предупреждения раскалывается кругом ~12 м и уходит под воду.
# ---------------------------------------------------------------------------

## Стоит ли дрон на льду озера (не в воде и не на заплатке над полыньёй)
func _on_lake_ice(d: Node) -> bool:
	if d.is_dead or not d.is_grounded():
		return false
	var p: Vector3 = d.global_position
	return in_bounds(p) and absf(p.y - river_y(p.z)) < 0.4 and not is_hole(p.x, p.z)


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / crack_cell), floori(p.z / crack_cell))


func _cell_center(cell: Vector2i) -> Vector3:
	var x := (cell.x + 0.5) * crack_cell
	var z := (cell.y + 0.5) * crack_cell
	return Vector3(x, river_y(z), z)


## Сколько трещин на льду в этой точке
func cracks_at(p: Vector3) -> int:
	return _cracks.get(_cell_of(p), 0)


## Риск провалиться, наступив на участок с n трещинами
func risk_for(n: int) -> float:
	if n <= 0:
		return 0.0
	return crack_risk[mini(n, crack_risk.size() - 1)]


## Слабые участки — своё «зерно», чтобы не сдвинуть расстановку препятствий
func _generate_weak_spots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed + 7777
	# пруды каньона: лёд в трещинах почти везде
	for k in POOLS.size():
		var pl: Array = POOLS[k]
		var want: int = [7, 5, 0, 0][k]
		var pt := 0
		while want > 0 and pt < 200:
			pt += 1
			var r := rng.randf_range(3.0, 4.6)
			var x: float = rng.randf_range(pl[0] + r + 1.0, pl[1] - r - 1.0)
			var z: float = rng.randf_range(pl[2] + r + 1.0, pl[3] - r - 1.0)
			if is_hole(x, z, r + 1.0):
				continue
			var ok2 := true
			# там, где дорога выходит на пруд, лёд крепкий — первый шаг не в пролом
			for key in CanyonLayout.ROADS:
				for e in [CanyonLayout.ROADS[key][0], CanyonLayout.ROADS[key][-1]]:
					if Vector2(x - e[0], z - e[2]).length() < r + 8.0:
						ok2 = false
			for w in weak_spots:
				if Vector2(x - w.x, z - w.y).length() < r + w.z + 1.5:
					ok2 = false
					break
			if ok2:
				weak_spots.append(Vector3(x, z, r))
				want -= 1
	var tries := 0
	# (шаг 50: озера севернее каньона нет; места, что выпали бы туда, считаем «занятыми»,
	#  чтобы на южном озере слабые участки остались там же, где были)
	while weak_spots.size() < weak_spot_count and tries < weak_spot_count * 45:
		tries += 1
		var r := rng.randf_range(weak_spot_size.x, weak_spot_size.y)
		var z := rng.randf_range(FIELD_N + r + 8.0, z_start - 18.0)   # у лагеря лёд крепкий
		if z > TOROS_Z.x - r - 4.0 and z < TOROS_Z.y + r + 4.0:
			continue   # в Торосах лёд толстый
		var hw := hw_at(z)
		var x := rng.randf_range(-hw + r + 2.0, hw - r - 2.0)
		if BLOCKADE.in_rock(x, z, r + 2.0):
			continue
		if absf(x - BLOCKADE.CRUSH_X) < 16.0 and z >= BLOCKADE.CRUSH_NORTH_END - 4.0 and z <= BLOCKADE.Z_SOUTH + 10.0:
			continue
		if Vector2(x - BLOCKADE.CALDERA_CENTER.x, z - BLOCKADE.CALDERA_CENTER.y).length() < BLOCKADE.CALDERA_R + 6.0:
			continue
		if not in_lake(x, z, r + 2.0) or is_hole(x, z, r + 2.0):
			continue
		var ok := true
		for w in weak_spots:
			if Vector2(x - w.x, z - w.y).length() < r + w.z + 6.0:
				ok = false
				break
		if ok:
			weak_spots.append(Vector3(x, z, r))

	# Несколько опасных мест на изгибах верного среднего прохода
	for bz in [942.0, 995.0, 1088.0, 1132.0]:
		var bx := BLOCKADE.main_x(bz) + (4.5 if int(bz) % 2 == 0 else -4.5)
		if not is_hole(bx, bz, 4.0):
			weak_spots.append(Vector3(bx, bz, 3.6))

	_upload_weak_spots(z_start - 300.0)


func _upload_weak_spots(cam_z: float) -> void:
	_weak_shader_z = cam_z
	var sm := ice_material as ShaderMaterial
	if sm == null:
		return
	var arr := PackedVector4Array()
	# полосы тонкого льда у выхода к Снежной горе — всегда загружены в шейдер
	for r in THIN_RECTS:
		var v: Vector4 = r
		var zc := v.z + 2.5
		while zc < v.w - 1.0:
			arr.append(Vector4((v.x + v.y) * 0.5, zc, 3.7, 0.0))
			zc += 4.0
	var ranked := weak_spots.duplicate()
	ranked.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return absf(a.y - cam_z) < absf(b.y - cam_z))
	for w in ranked:
		if arr.size() >= 96:
			break
		arr.append(Vector4(w.x, w.y, w.z, 0.0))
	while arr.size() < 96:
		arr.append(Vector4(0, 0, 0, 0))
	sm.set_shader_parameter("weak_spots", arr)


## Толстый лёд (не трескается): каток и лабиринт, узкий проход к каньону и выход из каньона —
## там проходят все, и обойти нельзя
static func thick_ice(z: float) -> bool:
	return (z > TOROS_Z.x and z < TOROS_Z.y) or (z <= CANYON_N and z > CANYON_N - 14.0)


## Шаг 140: полосы тонкого льда в обход камней
static func thin_ice(x: float, z: float) -> bool:
	for r in THIN_RECTS:
		var v: Vector4 = r
		if x > v.x and x < v.y and z > v.z and z < v.w:
			return true
	return false


func is_weak_spot(p: Vector3) -> bool:
	for w in weak_spots:
		if Vector2(p.x - w.x, p.z - w.y).length() < w.z:
			return true
	return false


func _server_wear() -> void:
	for d in get_tree().get_nodes_in_group("player"):
		if not _on_lake_ice(d):
			continue   # подпрыгнул или на заплатке — участок не сбрасываем, иначе проход засчитается дважды
		var cell := _cell_of(d.global_position)
		var thin := thin_ice(d.global_position.x, d.global_position.z)
		if _drone_cell.get(d, Vector2i(2147483647, 0)) == cell:
			# шаг 140: топчусь на тонком льду — он всё равно трещит
			if thin:
				var st: float = _thin_stand.get(d, 0.0) + get_physics_process_delta_time()
				_thin_stand[d] = st
				if st >= THIN_STAND:
					_thin_stand[d] = 0.0
					_wear_cell(d, cell, true, 1)
			continue
		_thin_stand[d] = 0.0
		var dz: float = d.global_position.z
		if not thin and (near_heater(d.global_position.x, dz) or thick_ice(dz)):
			_drone_cell[d] = cell
			continue
		_drone_cell[d] = cell
		_wear_cell(d, cell, thin, 2 if d.is_sprinting else 1)


var _thin_stand := {}


## Участок под дроном: кубик на провал по числу трещин, иначе — добавить трещины
func _wear_cell(d: Node3D, cell: Vector2i, thin: bool, add: int) -> void:
	var before: int = _cracks.get(cell, 0)
	var risk := risk_for(before)
	if not thin and is_weak_spot(_cell_center(cell)):   # участок слабый, если его центр в слабом пятне
		risk = maxf(risk, weak_risk)
	if randf() < risk:
		var p: Vector3 = d.global_position
		var jr := 0.6 if thin else 1.5
		var jitter := Vector3(randf_range(-jr, jr), 0.0, randf_range(-jr, jr))
		_server_break(p.x + jitter.x, p.z + jitter.z, THIN_COLLAPSE if thin else collapse_radius)
		return
	var v: Vector3 = d.velocity
	var dir_yaw := atan2(-v.z, v.x) if Vector2(v.x, v.z).length() > 0.3 else randf() * PI
	_set_cracks.rpc(cell, before + add, randi(), dir_yaw)


@rpc("authority", "call_local", "reliable")
func _set_cracks(cell: Vector2i, count: int, seed_value: int, dir_yaw: float = NAN) -> void:
	var before: int = _cracks.get(cell, 0)
	_cracks[cell] = count
	var center := _cell_center(cell)
	for lv in range(before + 1, count + 1):
		# первая полоса на участке — вдоль пути дрона, остальные пересекают её
		var yaw := dir_yaw if lv == 1 else NAN
		_crack_fx.add_crack(cell, center, crack_cell, lv, seed_value + lv * 7919, yaw)
	# Дальние трещины других игроков не должны занимать паузу у слушателя.
	if count <= before or _clock < _next_crunch:
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(center) > 18.0 * 18.0:
		return
	_next_crunch = _clock + _crunch_rng.randf_range(0.86, 1.12)
	_crunch_index = (_crunch_index + _crunch_rng.randi_range(1, 2)) % CRUNCHES.size()
	var vol := lerpf(-16.5, -13.5, clampf(float(count) / 5.0, 0.0, 1.0))
	SFX.play(self, center, CRUNCHES[_crunch_index], vol, _crunch_rng.randf_range(0.95, 1.03), 18.0)


## Проломить лёд в точке (можно вызывать на любом компьютере — решит хост)
func request_break(pos: Vector3, radius: float, _warn: float = 0.0) -> void:
	if multiplayer.is_server():
		_server_break(pos.x, pos.z, radius)
	else:
		_rpc_request_break.rpc_id(1, pos.x, pos.z, radius)


## Массовый ударный пролом (от обвала валунов): при warn_sec > 0 сначала трещит паутиной, затем проваливается серия полыней
func request_shatter_batch(items: Array, warn_sec: float = 0.0) -> void:
	if not multiplayer.is_server() or items.is_empty():
		return
	var packed: Array[Vector3] = []
	for item in items:
		var v: Vector3 = item
		if _dynamic_holes >= max_dynamic_holes:
			break
		if in_lake(v.x, v.y, 1.0) and v.y < z_start - 3.0 and not near_heater(v.x, v.y, v.z):
			packed.append(Vector3(v.x, v.y, clampf(v.z, 1.2, 10.5)))
			_dynamic_holes += 1
	if not packed.is_empty():
		_shatter_batch.rpc(packed, randi(), clampf(warn_sec, 0.0, 1.5))


@rpc("authority", "call_local", "reliable")
func _shatter_batch(items: Array[Vector3], seed_base: int, warn_sec: float = 0.0) -> void:
	if items.is_empty():
		return
	if warn_sec > 0.02:
		var warn_center := Vector3.ZERO
		var fx_cap := 1 if items.size() <= 4 else 2
		for i in items.size():
			var v: Vector3 = items[i]
			warn_center += Vector3(v.x, river_y(v.y), v.y)
			if i < fx_cap:
				var fx := Node3D.new()
				fx.set_script(COLLAPSE)
				fx.set("radius", v.z)
				fx.set("seed_value", seed_base + i * 313)
				fx.set("warn", warn_sec)
				fx.position = Vector3(v.x, river_y(v.y) + 0.02, v.y)
				add_child(fx)
			if i < 6:
				var cell := _cell_of(Vector3(v.x, 0.0, v.y))
				_crack_fx.add_crack(cell, _cell_center(cell), crack_cell, 5, seed_base + i * 719, NAN)
		warn_center /= float(items.size())
		SFX.play(self, warn_center, "ice_crack_hi", -2.5, randf_range(0.86, 1.02), 85.0)
		get_tree().create_timer(warn_sec, true, true).timeout.connect(_finish_shatter_batch.bind(items, seed_base, false))
	else:
		_finish_shatter_batch(items, seed_base, true)


func _finish_shatter_batch(items: Array[Vector3], seed_base: int, spawn_fx: bool) -> void:
	var min_x := 1e9
	var max_x := -1e9
	var min_z := 1e9
	var max_z := -1e9
	var fx_center := Vector3.ZERO
	var spawned_fx := 0
	# Сначала добавляем все проломы волны в buckets, чтобы лучевые трещины знали о соседних полыньях
	for v in items:
		circles.append(v)
		_bucket_circle(v)
		min_x = minf(min_x, v.x - v.z)
		max_x = maxf(max_x, v.x + v.z)
		min_z = minf(min_z, v.y - v.z)
		max_z = maxf(max_z, v.y + v.z)
		fx_center += Vector3(v.x, river_y(v.y), v.y)
	for i in items.size():
		var v: Vector3 = items[i]
		_crack_fx.clear_circle(v.x, v.y, v.z, crack_cell)
		_crack_fx.add_rim_cracks(v.x, v.y, v.z, seed_base + i * 919)
		if spawn_fx and spawned_fx < (1 if items.size() <= 4 else 2):
			var fx := Node3D.new()
			fx.set_script(COLLAPSE)
			fx.set("radius", v.z)
			fx.set("seed_value", seed_base + i * 313)
			fx.set("warn", 0.06)
			fx.position = Vector3(v.x, river_y(v.y) + 0.02, v.y)
			add_child(fx)
			spawned_fx += 1
	_refresh_area(min_x, max_x, min_z, max_z)
	fx_center /= float(items.size())
	SFX.play(self, fx_center, "ice_break", -7.5, randf_range(0.88, 1.02), 95.0)
	var me = Network.local_player
	if me:
		var dist := Vector2(me.global_position.x - fx_center.x, me.global_position.z - fx_center.z).length()
		if dist < 48.0:
			me.add_shake(clampf(0.45 - dist * 0.008, 0.10, 0.45))


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_break(x: float, z: float, radius: float) -> void:
	if multiplayer.is_server():
		_server_break(x, z, radius)


func _server_break(x: float, z: float, radius: float) -> void:
	if _dynamic_holes >= max_dynamic_holes:
		return
	for pb in _pending_breaks:
		if Vector2(pb.x - x, pb.y - z).length() < pb.z + radius:
			return      # тут уже трещит — второй провал не нужен
	if not in_lake(x, z, 1.0) or z > z_start - 3.0:
		return
	if near_heater(x, z, radius):
		return
	_collapse.rpc(x, z, clampf(radius, 0.8, 9.0), randi())


# ---------------------------------------------------------------------------
#  Провал (у всех игроков одинаково): дыра во льду появляется сразу,
#  льдины раскалываются и за полсекунды уходят под воду (ice_collapse.gd)
# ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _collapse(x: float, z: float, radius: float, seed_value: int) -> void:
	# сначала — паутина трещин и дрожь (COLLAPSE_WARN), потом лёд проваливается
	_dynamic_holes += 1
	_pending_breaks.append(Vector3(x, z, radius))
	var fx := Node3D.new()
	fx.set_script(COLLAPSE)
	fx.set("radius", radius)
	fx.set("seed_value", seed_value)
	fx.set("warn", COLLAPSE_WARN)
	fx.position = Vector3(x, river_y(z) + 0.02, z)
	add_child(fx)
	for d in get_tree().get_nodes_in_group("player"):
		var dd := Vector2(d.global_position.x - x, d.global_position.z - z).length()
		if dd < radius + 0.5 and d.has_method("ice_warning"):
			d.ice_warning(Vector3(x, river_y(z), z))
	var me = Network.local_player
	if me:
		var dist := Vector2(me.global_position.x - x, me.global_position.z - z).length()
		if dist < radius + 12.0:
			me.add_shake(clampf(0.18 - dist * 0.01, 0.05, 0.18))
	SFX.play(self, Vector3(x, river_y(z), z), "ice_crack_hi", -5.5, randf_range(0.92, 1.08), 55.0)
	get_tree().create_timer(COLLAPSE_WARN, true, true).timeout.connect(_open_collapse.bind(x, z, radius, seed_value))


func _open_collapse(x: float, z: float, radius: float, seed_value: int) -> void:
	for i in range(_pending_breaks.size() - 1, -1, -1):
		var pb: Vector3 = _pending_breaks[i]
		if is_equal_approx(pb.x, x) and is_equal_approx(pb.y, z):
			_pending_breaks.remove_at(i)
	circles.append(Vector3(x, z, radius))
	_open_hole_area(x, z, radius)
	_crack_fx.clear_circle(x, z, radius, crack_cell)
	_crack_fx.add_rim_cracks(x, z, radius, seed_value)
	SFX.play(self, Vector3(x, river_y(z), z), "ice_break", -5.0, randf_range(0.90, 1.06), 75.0)
	var me = Network.local_player
	if me:
		var dist := Vector2(me.global_position.x - x, me.global_position.z - z).length()
		if dist < radius + 12.0:
			me.add_shake(clampf(0.35 - dist * 0.015, 0.08, 0.35))


func _open_hole_area(x: float, z: float, radius: float) -> void:
	_bucket_circle(Vector3(x, z, radius))
	_refresh_area(x - radius, x + radius, z - radius, z + radius)
	# Будим всё, что лежало на этом льду (иначе «спящие» предметы зависнут в воздухе)
	for node in get_tree().get_nodes_in_group("parcel"):
		var rb := node as RigidBody3D
		if rb and Vector2(rb.global_position.x - x, rb.global_position.z - z).length() < radius + 1.5:
			rb.sleeping = false


# ---------------------------------------------------------------------------
#  Где полыньи (по нарастающей сложности)
# ---------------------------------------------------------------------------

func _generate_holes(rng: RandomNumberGenerator) -> void:
	# Расширенное Ледяное поле (z 260…1918): множество полыней и разводий по всей длине и ширине
	var tries := 0
	var placed := 0
	while placed < 360 and tries < 2200:
		tries += 1
		var z := rng.randf_range(FIELD_N + 6.0, FIELD_S - 10.0)
		var hw := hw_at(z)
		var x := rng.randf_range(-hw + 8.0, hw - 8.0)
		var r := rng.randf_range(1.5, 3.0)
		if BLOCKADE.in_rock(x, z, r + 4.5):
			continue
		if z > BLOCKADE.Z_SOUTH - 4.0 and z < BLOCKADE.Z_SOUTH + 52.0 and absf(x) < 310.0:
			continue
		if absf(x - BLOCKADE.CRUSH_X) < 16.0 and z >= BLOCKADE.CRUSH_NORTH_END - 4.0 and z <= BLOCKADE.Z_SOUTH + 10.0:
			continue
		if Vector2(x - BLOCKADE.CALDERA_CENTER.x, z - BLOCKADE.CALDERA_CENTER.y).length() < BLOCKADE.CALDERA_R + 6.0:
			continue
		circles.append(Vector3(x, z, r))
		placed += 1
	tries = 0
	placed = 0
	while placed < 52 and tries < 600:
		tries += 1
		var z := rng.randf_range(FIELD_N + 18.0, FIELD_S - 36.0)
		if z > BLOCKADE.Z_NORTH - 32.0 and z < BLOCKADE.Z_SOUTH + 55.0:
			continue
		var hw := hw_at(z)
		var x := rng.randf_range(-hw + 30.0, hw - 30.0)
		if absf(x) < 25.0:
			x += 50.0 * signf(x + 0.01)       # посередине поля — свободный проход
		circles.append(Vector3(x, z, rng.randf_range(5.0, 8.5)))
		placed += 1
	# Полыньи у обочин верного прохода — нужно аккуратно обходить изгибы
	for bz in [962.0, 1022.0, 1110.0]:
		var off := -5.5 if int(bz) % 2 == 0 else 5.5
		circles.append(Vector3(BLOCKADE.main_x(bz) + off, bz, 2.3))


## Полоса воды поперёк всего озера, через которую ведут узкие перешейки.
func _band_with_isthmuses(z_min: float, z_max: float, gap_min: float, gap_max: float,
		width_min: float, width_max: float, out: Array[float], rng: RandomNumberGenerator) -> void:
	var w := LAKE_HALF
	var x := -w - 1.0
	while x < w + 1.0:
		var next := x + rng.randf_range(gap_min, gap_max)
		if next > w - 4.0:
			rects.append(Vector4(x, w + 1.0, z_min, z_max))
			break
		var iw := rng.randf_range(width_min, width_max)
		rects.append(Vector4(x, next, z_min, z_max))
		out.append(next + iw * 0.5)
		x = next + iw


# ---------------------------------------------------------------------------
#  Построение льда кусками 30×30 м. Каждый ряд — длинные полосы между полыньями.
# ---------------------------------------------------------------------------

func _row_count() -> int:
	return int(round((z_start - z_end) / row))


const MS_CELL := 1.8

func _bucket_circle(c: Vector3) -> void:
	var pad_r := c.z * 1.28 + 2.0
	var b0 := floori((c.y - pad_r) / BUCKET_STEP)
	var b1 := floori((c.y + pad_r) / BUCKET_STEP)
	for b in range(b0, b1 + 1):
		if not _circle_buckets.has(b):
			_circle_buckets[b] = []
		(_circle_buckets[b] as Array).append(c)


func _build_ice() -> void:
	_circle_buckets.clear()
	for c in circles:
		_bucket_circle(c)
	var ncx := int(ceil(half_width * 2.0 / chunk_size))
	var ncz := int(ceil((z_start - z_end) / chunk_size))
	for cz in ncz:
		var cz_z1 := z_start - cz * chunk_size
		var cz_z0 := cz_z1 - chunk_size
		if cz_z1 <= CANYON_S + 0.5 and cz_z0 >= CANYON_N - 0.5 and POOLS.is_empty():
			continue
		var row_hw := maxf(hw_at(cz_z1), hw_at(cz_z0))
		for cx in ncx:
			var xa := -half_width + cx * chunk_size
			var xb := minf(xa + chunk_size, half_width)
			if xb < -row_hw - 1.0 or xa > row_hw + 1.0:
				continue
			_build_chunk(Vector2i(cx, cz))


## Перестроить лёд в прямоугольнике (после новой полыньи)
func _refresh_area(x0: float, x1: float, z0: float, z1: float) -> void:
	var cx0 := int(floor((x0 - 2.0 + half_width) / chunk_size))
	var cx1 := int(floor((x1 + 2.0 + half_width) / chunk_size))
	var cz0 := int(floor((z_start - z1 - 2.0) / chunk_size))
	var cz1 := int(floor((z_start - z0 + 2.0) / chunk_size))
	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			var key := Vector2i(cx, cz)
			if _chunk_meshes.has(key):
				_build_chunk(key)


func _chunk_holes(xa: float, xb: float, z_lo: float, z_hi: float) -> Array:
	var local_c: Array[Vector3] = []
	var seen := {}
	var b0 := floori((z_lo - 2.0) / BUCKET_STEP)
	var b1 := floori((z_hi + 2.0) / BUCKET_STEP)
	for b in range(b0, b1 + 1):
		for item in _circle_buckets.get(b, []):
			var c: Vector3 = item
			if seen.has(c):
				continue
			seen[c] = true
			var rr := c.z * 1.28 + 1.0
			if c.x + rr >= xa and c.x - rr <= xb and c.y + rr >= z_lo and c.y - rr <= z_hi:
				local_c.append(c)
	var local_r: Array[Vector4] = []
	for r in rects:
		if r.y >= xa - 1.0 and r.x <= xb + 1.0 and r.w >= z_lo - 1.0 and r.z <= z_hi + 1.0:
			local_r.append(r)
	return [local_c, local_r]


func _ice_sdf(x: float, z: float, local_c: Array[Vector3], local_r: Array[Vector4]) -> float:
	var d := minf(hw_at(z) - absf(x), minf(z_start - z, z - z_end))
	if z < CANYON_S and z > CANYON_N:
		if POOLS.is_empty():
			return -1.0
		var pd := -1e9
		for p in POOLS:
			var dx := maxf(float(p[0]) - x, x - float(p[1]))
			var dz := maxf(float(p[2]) - z, z - float(p[3]))
			pd = maxf(pd, -maxf(dx, dz))
		d = minf(d, pd)
	elif POOLS.is_empty():
		if z >= CANYON_S and z < CANYON_S + 30.0:
			d = minf(d, z - CANYON_S)
		elif z <= CANYON_N and z > CANYON_N - 30.0:
			d = minf(d, CANYON_N - z)
	for c in local_c:
		d = minf(d, circle_sdf(c, x, z))
	for r in local_r:
		d = minf(d, maxf(maxf(r.x - x, x - r.y), maxf(r.z - z, z - r.w)))
	return d if not is_zero_approx(d) else 0.0001


func _emit_ice_tri(verts: PackedVector3Array, normals: PackedVector3Array, faces: PackedVector3Array, p0: Vector2, p1: Vector2, p2: Vector2) -> void:
	var a := Vector3(p0.x, river_y(p0.y) + 0.02, p0.y)
	var b := Vector3(p1.x, river_y(p1.y) + 0.02, p1.y)
	var c := Vector3(p2.x, river_y(p2.y) + 0.02, p2.y)
	for v in [a, b, c]:
		verts.append(v)
		normals.append(Vector3.UP)
		faces.append(v)


func _emit_ice_quad(verts: PackedVector3Array, normals: PackedVector3Array, faces: PackedVector3Array, x0: float, x1: float, z0: float, z1: float) -> void:
	var p0 := Vector2(x0, z0)
	var p1 := Vector2(x0, z1)
	var p2 := Vector2(x1, z1)
	var p3 := Vector2(x1, z0)
	_emit_ice_tri(verts, normals, faces, p0, p1, p2)
	_emit_ice_tri(verts, normals, faces, p0, p2, p3)


func _emit_rim_wall(verts: PackedVector3Array, normals: PackedVector3Array, p: Vector2, q: Vector2) -> void:
	var a := Vector3(p.x, river_y(p.y) + 0.02, p.y)
	var b := Vector3(q.x, river_y(q.y) + 0.02, q.y)
	var n := Vector3(-(b.z - a.z), 0.0, b.x - a.x).normalized()
	_add_skirt(verts, normals, a, b, n)


static func _det2(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)


func _emit_ice_vis_tri(verts: PackedVector3Array, normals: PackedVector3Array, p0: Vector2, p1: Vector2, p2: Vector2) -> void:
	for p in [p0, p1, p2]:
		verts.append(Vector3(p.x, river_y(p.y) + 0.02, p.y))
		normals.append(Vector3.UP)


func _emit_rim_cell(verts: PackedVector3Array, normals: PackedVector3Array, faces: PackedVector3Array,
		s_verts: PackedVector3Array, s_normals: PackedVector3Array,
		poly: Array[Vector2], x0: float, x1: float, z1: float, z0: float,
		local_c: Array[Vector3], _local_r: Array[Vector4]) -> void:
	# Коллизия остаётся по прямолинейному контуру (быстрее Jolt BVH), а визуальная кромка уточняется по дуге
	for ti in poly.size() - 2:
		var a := Vector3(poly[0].x, river_y(poly[0].y) + 0.02, poly[0].y)
		var b := Vector3(poly[ti + 1].x, river_y(poly[ti + 1].y) + 0.02, poly[ti + 1].y)
		var c := Vector3(poly[ti + 2].x, river_y(poly[ti + 2].y) + 0.02, poly[ti + 2].y)
		faces.append(a); faces.append(b); faces.append(c)

	var e_in: Vector2 = poly[0]
	var e_out: Vector2 = poly[poly.size() - 1]
	var seg := e_out - e_in
	var seg_len := seg.length()
	if seg_len >= 0.70 and not local_c.is_empty():
		var e_mid := (e_in + e_out) * 0.5
		var s := 1e9
		for c_h in local_c:
			s = minf(s, circle_sdf(c_h, e_mid.x, e_mid.y))
		if absf(s) < 2.0:
			var n_ice := Vector2(seg.y, -seg.x) / seg_len
			e_mid -= n_ice * clampf(s, -seg_len * 0.36, seg_len * 0.36)
			e_mid.x = clampf(e_mid.x, x0 + 0.01, x1 - 0.01)
			e_mid.y = clampf(e_mid.y, z1 + 0.01, z0 - 0.01)
			var out_d := _det2(e_in, e_out, e_mid)
			if out_d > 1e-4:
				for ti in poly.size() - 2:
					_emit_ice_vis_tri(verts, normals, poly[0], poly[ti + 1], poly[ti + 2])
				_emit_ice_vis_tri(verts, normals, e_in, e_out, e_mid)
				_emit_rim_wall(s_verts, s_normals, e_in, e_mid)
				_emit_rim_wall(s_verts, s_normals, e_mid, e_out)
				return
			elif out_d < -1e-4:
				var c_sum := Vector2.ZERO
				for k in range(1, poly.size() - 1):
					c_sum += poly[k]
				var anc: Vector2 = (c_sum / float(poly.size() - 2)) * 0.72 + ((e_in + e_out) * 0.5) * 0.28
				poly.append(e_mid)
				var n := poly.size()
				var ok := true
				for k in n:
					if _det2(anc, poly[k], poly[(k + 1) % n]) <= 1e-4:
						ok = false
						break
				if ok:
					for k in n:
						_emit_ice_vis_tri(verts, normals, anc, poly[k], poly[(k + 1) % n])
					_emit_rim_wall(s_verts, s_normals, e_in, e_mid)
					_emit_rim_wall(s_verts, s_normals, e_mid, e_out)
					return
				poly.resize(n - 1)
	for ti in poly.size() - 2:
		_emit_ice_vis_tri(verts, normals, poly[0], poly[ti + 1], poly[ti + 2])
	_emit_rim_wall(s_verts, s_normals, e_in, e_out)


func _build_chunk(key: Vector2i) -> void:
	var xa := -half_width + key.x * chunk_size
	var xb := minf(xa + chunk_size, half_width)
	var z_hi := z_start - key.y * chunk_size
	var z_lo := maxf(z_hi - chunk_size, z_end)
	if xb <= xa + 0.05 or z_hi <= z_lo + 0.05:
		return

	var hole_data := _chunk_holes(xa, xb, z_lo, z_hi)
	var local_c: Array[Vector3] = hole_data[0]
	var local_r: Array[Vector4] = hole_data[1]

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var faces := PackedVector3Array()
	var s_verts := PackedVector3Array()
	var s_normals := PackedVector3Array()

	# Быстрая ветка: ровные сплошные куски без полыней и криволинейных берегов — всего несколько треугольников
	var min_hw := minf(hw_at(z_lo), hw_at(z_hi))
	var flat_zone := (z_lo >= FIELD_N + 2.0 and z_hi <= FIELD_S - 40.0) or (z_lo >= FIELD_S + 2.0 and z_hi <= z_start - 2.0)
	if local_c.is_empty() and local_r.is_empty() and flat_zone and xa >= -min_hw + 1.5 and xb <= min_hw - 1.5:
		var steps := 4
		var dz_f := (z_hi - z_lo) / steps
		for k in steps:
			var pz0 := z_hi - k * dz_f
			_emit_ice_quad(verts, normals, faces, xa, xb, pz0, pz0 - dz_f)
	else:
		# Контурная разбивка (Marching Squares): плавные и природно-колотые очертания полыней и берегов без квадратов
		var nx_c := maxi(1, int(round((xb - xa) / MS_CELL)))
		var nz_c := maxi(1, int(round((z_hi - z_lo) / MS_CELL)))
		var dx := (xb - xa) / nx_c
		var dz := (z_hi - z_lo) / nz_c
		var sd := PackedFloat32Array()
		sd.resize((nx_c + 1) * (nz_c + 1))
		for iz in nz_c + 1:
			var pz := z_hi - iz * dz
			var row_off := iz * (nx_c + 1)
			for ix in nx_c + 1:
				sd[row_off + ix] = _ice_sdf(xa + ix * dx, pz, local_c, local_r)

		for iz in nz_c:
			var z0 := z_hi - iz * dz
			var z1 := z0 - dz
			var r0 := iz * (nx_c + 1)
			var r1 := (iz + 1) * (nx_c + 1)
			var full_start := -1
			for ix in nx_c:
				var s0 := sd[r0 + ix]
				var s1 := sd[r1 + ix]
				var s2 := sd[r1 + ix + 1]
				var s3 := sd[r0 + ix + 1]
				var m := (1 if s0 > 0.0 else 0) | (2 if s1 > 0.0 else 0) | (4 if s2 > 0.0 else 0) | (8 if s3 > 0.0 else 0)
				if m == 15:
					if full_start < 0:
						full_start = ix
					continue
				if full_start >= 0:
					_emit_ice_quad(verts, normals, faces, xa + full_start * dx, xa + ix * dx, z0, z1)
					full_start = -1
				if m == 0:
					continue
				var x0 := xa + ix * dx
				var x1 := x0 + dx
				var c0 := Vector2(x0, z0)
				var c1 := Vector2(x0, z1)
				var c2 := Vector2(x1, z1)
				var c3 := Vector2(x1, z0)
				if m == 5 or m == 10:
					var sc := 0.25 * (s0 + s1 + s2 + s3)
					var e01 := c0.lerp(c1, s0 / (s0 - s1))
					var e12 := c1.lerp(c2, s1 / (s1 - s2))
					var e23 := c2.lerp(c3, s2 / (s2 - s3))
					var e30 := c3.lerp(c0, s3 / (s3 - s0))
					if m == 5:
						if sc > 0.0:
							var h: Array[Vector2] = [c0, e01, e12, c2, e23, e30]
							for ti in 4:
								_emit_ice_tri(verts, normals, faces, h[0], h[ti + 1], h[ti + 2])
							_emit_rim_wall(s_verts, s_normals, e12, e01)
							_emit_rim_wall(s_verts, s_normals, e30, e23)
						else:
							_emit_ice_tri(verts, normals, faces, c0, e01, e30)
							_emit_ice_tri(verts, normals, faces, c2, e23, e12)
							_emit_rim_wall(s_verts, s_normals, e30, e01)
							_emit_rim_wall(s_verts, s_normals, e12, e23)
					else:
						if sc > 0.0:
							var h2: Array[Vector2] = [e01, c1, e12, e23, c3, e30]
							for ti in 4:
								_emit_ice_tri(verts, normals, faces, h2[0], h2[ti + 1], h2[ti + 2])
							_emit_rim_wall(s_verts, s_normals, e01, e30)
							_emit_rim_wall(s_verts, s_normals, e23, e12)
						else:
							_emit_ice_tri(verts, normals, faces, e01, c1, e12)
							_emit_ice_tri(verts, normals, faces, e23, c3, e30)
							_emit_rim_wall(s_verts, s_normals, e01, e12)
							_emit_rim_wall(s_verts, s_normals, e23, e30)
					continue

				# Остальные 12 случаев: один связный выпуклый полигон в порядке по часовой стрелке
				var cs: Array[Vector2] = [c0, c1, c2, c3]
				var ss: Array[float] = [s0, s1, s2, s3]
				var start_i := 0
				for k_s in 4:
					if ss[k_s] > 0.0 and ss[(k_s + 3) % 4] <= 0.0:
						start_i = k_s
						break
				var prev_w := (start_i + 3) % 4
				var e_in: Vector2 = cs[prev_w].lerp(cs[start_i], ss[prev_w] / (ss[prev_w] - ss[start_i]))
				var poly: Array[Vector2] = [e_in]
				var k_cur := start_i
				var e_out := e_in
				for _step in 4:
					poly.append(cs[k_cur])
					var nxt := (k_cur + 1) % 4
					if ss[nxt] <= 0.0:
						e_out = cs[k_cur].lerp(cs[nxt], ss[k_cur] / (ss[k_cur] - ss[nxt]))
						poly.append(e_out)
						break
					k_cur = nxt
				_emit_rim_cell(verts, normals, faces, s_verts, s_normals, poly, x0, x1, z1, z0, local_c, local_r)
			if full_start >= 0:
				_emit_ice_quad(verts, normals, faces, xa + full_start * dx, xb, z0, z1)

	var existing_mi: MeshInstance3D = _chunk_meshes.get(key)
	if verts.is_empty() and existing_mi == null:
		return
	var mi := existing_mi
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 340.0
		add_child(mi)
		_chunk_meshes[key] = mi
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		_chunk_shapes[key] = col

	var col_node := _chunk_shapes[key] as CollisionShape3D
	if verts.is_empty():
		mi.mesh = null
		col_node.disabled = true
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if ice_material:
		mesh.surface_set_material(0, ice_material)
	if not s_verts.is_empty():
		var s_arrays := []
		s_arrays.resize(Mesh.ARRAY_MAX)
		s_arrays[Mesh.ARRAY_VERTEX] = s_verts
		s_arrays[Mesh.ARRAY_NORMAL] = s_normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s_arrays)
		if _rim_mat:
			mesh.surface_set_material(1, _rim_mat)
	mi.mesh = mesh
	(col_node.shape as ConcavePolygonShape3D).set_faces(faces)
	col_node.disabled = false


func _overlap(run: Vector2, holes: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for h in holes:
		var a := maxf(run.x, h.x)
		var b := minf(run.y, h.y)
		if b > a + 0.01:
			out.append(Vector2(a, b))
	return out


func _add_skirt(verts: PackedVector3Array, normals: PackedVector3Array, p: Vector3, q: Vector3, n: Vector3) -> void:
	var pd := p - Vector3(0, SKIRT, 0)
	var qd := q - Vector3(0, SKIRT, 0)
	for v in [p, q, pd, q, qd, pd]:
		verts.append(v)
		normals.append(n)


func _build_water() -> void:
	# Разбиваем поверхность воды на сектора с дальностью видимости (отсечение вне кадра и вдали — не тратим GPU под Снежной горой)
	var z_tile := 108.0
	var x_tile := 280.0
	var z_hi := z_start + 1.0
	while z_hi > z_end - 1.0:
		var z_lo := maxf(z_hi - z_tile, z_end - 1.0)
		var zm_tile := (z_hi + z_lo) * 0.5
		if zm_tile > CANYON_N - 2.0 and zm_tile < CANYON_S and POOLS.is_empty():
			z_hi = z_lo
			continue
		var row_hw := maxf(hw_at(z_hi), hw_at(z_lo)) + 2.0
		var x_a := -half_width - 2.0
		while x_a < half_width + 2.0:
			var x_b := minf(x_a + x_tile, half_width + 2.0)
			if x_b < -row_hw or x_a > row_hw:
				x_a = x_b
				continue
			var verts := PackedVector3Array()
			var normals := PackedVector3Array()
			var z := z_hi
			while z > z_lo + 0.01:
				var z1 := maxf(z - 4.0, z_lo)
				var zm := (z + z1) * 0.5
				var in_canyon := zm > CANYON_N - 2.0 and zm < CANYON_S
				var y0 := river_y(zm) - water_depth
				var y1 := y0
				if not in_canyon:
					y0 = river_y(z) - water_depth
					y1 = river_y(z1) - water_depth
				var sps: Array[Vector2] = []
				if in_canyon:
					for pl in POOLS:
						if zm > pl[2] - 1.0 and zm < pl[3] + 1.0:
							var sx0 := maxf(float(pl[0]) - 0.5, x_a)
							var sx1 := minf(float(pl[1]) + 0.5, x_b)
							if sx1 > sx0 + 0.1:
								sps.append(Vector2(sx0, sx1))
				else:
					var hw := maxf(hw_at(z), hw_at(z1)) + 2.0
					var sx0 := maxf(-hw, x_a)
					var sx1 := minf(hw, x_b)
					if sx1 > sx0 + 0.1:
						sps.append(Vector2(sx0, sx1))
				for sp in sps:
					var a := Vector3(sp.x, y0, z)
					var b := Vector3(sp.y, y0, z)
					var c := Vector3(sp.x, y1, z1)
					var d := Vector3(sp.y, y1, z1)
					for v in [a, c, b, b, c, d]:
						verts.append(v)
						normals.append(Vector3.UP)
				z = z1
			if not verts.is_empty():
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = verts
				arrays[Mesh.ARRAY_NORMAL] = normals
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				if water_material:
					mesh.surface_set_material(0, water_material)
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.visibility_range_end = 360.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
			x_a = x_b
		z_hi = z_lo
