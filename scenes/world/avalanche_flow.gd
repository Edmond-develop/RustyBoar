extends Node3D
## Одна лавина Лавинной долины (шаг 56). Её создаёт avalanche.gd — у всех одинаково (по времени старта).
##
##   SIDE  — срыв со склона сбоку: трещина отрыва по склону, пласт ломается на глыбы,
##           поток катится вниз, через всё дно до другого склона (быстро: 8 → 24 м/с).
##   CHASE — большая лавина с перевала: со склонов у перевала срываются пласты (трещины отрыва),
##           дальше поток гонится вниз по долине. Скоростью управляет хост (avalanche.gd): фронт держится
##           в ~12 м за последним бегущим — бежишь без остановки, успеваешь впритык. Выдыхается у гребня.
##
## Из чего сделана:
##   * плотное тело — «вал» снега у фронта (меш перестраивается каждый кадр, шейдер крутит снег);
##   * пылевое облако — сотни клубов-billboard'ов, вылетают у фронта, растут и отстают;
##   * глыбы — настоящие физические тела, кувыркаются и скачут по склону;
##   * брызги у фронта; позади насыпает толстый слой снега (snow_layer.gd) — он остаётся лежать.
##   * (шаг 62) снежная волна-облако: огромные клубы пыли вылетают вперёд головы и обгоняют её —
##     впереди потока идёт стена пыли с ударным ветром (avalanche.gd толкает дронов, белеет экран);
##     глыбы, улёгшиеся на слой снега, остаются лежать; со склонов вокруг игрока сыплются струйки снега.
##   * Шейдеры, меши глыб и материалы — общие (static) и «прогреваются» при загрузке уровня (prewarm),
##     иначе первая лавина подвисала на компиляции шейдеров.

const W := preload("res://scenes/world/avalanche_layout.gd")

enum K { SIDE, CHASE }

const N := 36                      ## точек по фронту (округлый силуэт без лишних перестроек и углов)
const PUFFS := 280                 ## клубы пыли (оптимизировано по филлрейту и перерисовке)
const CHUNKS := 30

var kind := K.SIDE
var far := false                   ## шаг 137: срыв высоко на дальнем склоне — видно издалека, до дна ~13 с
const ATLAS := "res://assets/avalanche/cloud_atlas.png"
const DEBRIS_TEX := "res://assets/avalanche/snow_debris_color.jpg"
const DEBRIS_NRM := "res://assets/avalanche/snow_debris_normal.jpg"
const CLIFF_TEX := "res://assets/ropeway/rocks/textures/cliff_side_diff_1k.jpg"
var t := -1.0                      ## время от срыва (до 0 — предупреждение)
var warn := 1.0
var stopped := false
var done := false                  ## всё улеглось — можно удалять
var speed := 0.0                   ## скорость фронта сейчас
var flow_dir := Vector3.FORWARD    ## куда течёт (в середине фронта)

# SIDE
var zc := 0.0
var side := 1.0                    ## +1 — срыв с восточного склона (течёт на запад)
var width := 140.0
var _x0 := 0.0
var _x1 := 0.0
var _dist := 0.0
# CHASE
var s_front := 0.0
var s_start := 215.0
var s_end := W.RIFT_S - W.RIFT_HW           ## доходит ровно до начала пропасти с мостом (805) и обрывается в неё, не пересекая разлом
var ext_speed := -1.0              ## скорость, которую задаёт хост (−1 — своя)
var net_s := -1.0                  ## у остальных: где фронт у хоста

var front := PackedVector3Array()  ## точки фронта (на земле)
var dirs := PackedVector3Array()   ## направление потока у каждой точки

var _ter: Node
var _rng := RandomNumberGenerator.new()
var _body_mesh: ArrayMesh
var _body: MeshInstance3D
var _body_mat: ShaderMaterial
var _b_verts := PackedVector3Array()
var _b_uvs := PackedVector2Array()
var _b_uv2 := PackedVector2Array()
var _b_idx := PackedInt32Array()
var _body_t := 99.0
var _ga := PackedFloat32Array()     ## шаг 137: высоты рельефа под валом (кэш)
var _release_index := 0
var _stamp_n := 0
var _stamp_x := INF
var _stamp_s := -INF
var _mesh_origin := Vector3.ZERO
var _puff_mm: MultiMesh
var _puff_pos := PackedVector3Array()
var _puff_vel := PackedVector3Array()
var _puff_age := PackedFloat32Array()
var _puff_life := PackedFloat32Array()
var _puff_size := PackedFloat32Array()
var _puff_rot := PackedFloat32Array()
var _puff_drag := PackedFloat32Array()     ## куда тормозит клуб: доля скорости фронта (облако-волна — обгоняет)
var _puff_g := PackedFloat32Array()        ## высота земли под клубом (обновляется не каждый кадр)
var _puff_buf := PackedFloat32Array()      ## буфер мультимеша: 12 чисел матрицы + 4 своих на клуб
var _puff_frame := 0
var _cloud_acc := 0.0
var _puff_next := 0
var _emit_acc := 0.0
var _chunks: Array = []            ## [тело, возраст]
var _chunk_acc := 0.0
var _chunk_mat: StandardMaterial3D
var _chunk_meshes: Array[Mesh] = []
var _spray: GPUParticles3D
var _layer: Node                    ## snow_layer.gd
var _snout_done := false
var _puffs_dead := true
var _slab_index := 0
var _slough_t := 0.0
var _fractures: Array = []           ## линии отрыва (большая лавина): [[точки], склон]
var _crack: MeshInstance3D
var _age_after := 0.0
var _height := 0.0                 ## высота вала сейчас
var _lobe := FastNoiseLite.new()   ## «языки» вала: по фронту выше/ниже, меняются со временем


func setup_side(z_center: float, from_side: float, seed: int, is_far := false) -> void:
	kind = K.SIDE
	side = from_side
	far = is_far
	warn = 4.2 if far else 1.5
	t = -warn
	_rng.seed = seed
	# Ограничиваем боковую лавину строго границами горных склонов (не вылезает в «Передышку»/Пустошь и не доходит до разлома)
	# За предупреждение и спуск игрок успевает разогнаться вдоль тропы.
	# Удлиняем преимущественно по ходу маршрута. Границы фиксированы с момента срыва.
	var behind := 100.0 if far else 70.0
	var ahead := 174.0 if far else 90.0
	var sc_raw := W.s_of(z_center)
	var s_lo := maxf(sc_raw - behind, W.MTN_S_MIN)
	var s_hi := minf(sc_raw + ahead, W.RIFT_S - W.RIFT_HW - 8.0)
	if s_hi < s_lo + 20.0:
		s_lo = W.MTN_S_MIN
		s_hi = minf(s_lo + behind + ahead, W.RIFT_S - W.RIFT_HW - 8.0)
	width = s_hi - s_lo
	var s := (s_lo + s_hi) * 0.5
	zc = W.z_of(s)
	var cx := W.center_x(s)
	var hw := W.half_w(s)
	_x0 = cx + side * (hw + 46.0)
	_x1 = cx - side * (hw + 8.0)
	if far:
		var up := clampf(420.0 - absf(cx + side * hw), 120.0, 225.0)
		_x0 = cx + side * (hw + up)


func setup_chase(seed: int, from_s := 195.0) -> void:
	kind = K.CHASE
	warn = 5.5
	t = -warn
	_rng.seed = seed
	s_start = from_s
	s_front = s_start


func _ready() -> void:
	_ter = get_tree().get_first_node_in_group("terrain")
	if _ter == null and get_parent() != null:
		_ter = get_parent().get("_ter")
	_lobe.seed = _rng.randi()
	_lobe.frequency = 0.35
	front.resize(N)
	dirs.resize(N)
	_make_body()
	_make_puffs()
	_make_chunks()
	_layer = get_tree().get_first_node_in_group("snow_layer")
	_spray = make_spray()
	FX.set_box(_spray, Vector3(1.0, 1.45, width * 0.245) if kind == K.SIDE else Vector3(52, 1.8, 1))
	_spray.visibility_aabb = AABB(Vector3(-85, -36, -85), Vector3(170, 80, 170))
	add_child(_spray)
	_update_front(0.0)
	if kind == K.SIDE:
		if not far:
			_make_crack()                   # шаг 137: у дальнего срыва трещину отрыва не видно — только облако
	else:
		_make_fractures()



func _h(x: float, z: float) -> float:
	return _ter.height_at(x, z) if _ter else 0.0


# ---------------------------------------------------------------------------
#  Фронт
# ---------------------------------------------------------------------------

func _update_front(delta: float) -> void:
	if kind == K.SIDE:
		if t >= 0.0 and not stopped:
			speed = minf(10.0 + t * 14.0, 26.0) if not far else minf(7.0 + t * 7.5, 25.0)
			var left := absf(_x1 - _x0) - _dist
			if left < 18.0:
				speed *= clampf(left / 18.0, 0.15, 1.0)
			_dist += speed * delta
			if _dist >= absf(_x1 - _x0) - 0.5:
				stopped = true
				speed = 0.0
		var xf := _x0 - side * _dist
		flow_dir = Vector3(-side, 0.0, 0.0)
		for j in N:
			var u := float(j) / (N - 1) * 2.0 - 1.0
			var z := zc + u * width * 0.5
			# Плавная округлая дуга фронта без резкого V-залома в центре (C1)
			var arch := pow(maxf(1.0 - u * u, 0.0), 1.35)
			var x := xf - side * arch * 12.0
			var p := Vector3(x, 0.0, z)
			p.y = _h(p.x, p.z)
			front[j] = p
			var down := Vector3(-side, 0.0, u * 0.22).normalized()
			dirs[j] = down
	else:
		if t >= 0.0 and not stopped:
			if ext_speed >= 0.0:
				speed = move_toward(speed, ext_speed, 3.8 * delta)
			else:
				speed = minf(5.0 + t * 1.5, 10.0)
			s_front += speed * delta
			if net_s >= 0.0:
				s_front = lerpf(s_front, net_s, clampf(delta * 3.0, 0.0, 1.0))
			if s_front >= s_end - 0.5:
				stopped = true
				speed = 0.0
		flow_dir = W.path_dir(minf(s_front, W.RIFT_S - W.RIFT_HW))
		var side_v := Vector3(flow_dir.z, 0.0, -flow_dir.x)
		var hw := W.half_w(s_front) + 34.0
		var s_lip := W.RIFT_S - W.RIFT_HW
		var s_pit := W.RIFT_S - 1.5
		for j in N:
			var u2 := float(j) / (N - 1) * 2.0 - 1.0
			var s2 := minf(s_front + (1.0 - u2 * u2) * 8.0 - absf(u2) * 4.0, s_pit)
			var sr := minf(s2, s_lip)
			var p2 := Vector3(W.center_x(sr) + u2 * hw, 0.0, W.z_of(s2))
			p2.y = _h(p2.x, p2.z) - smoothstep(s_lip - 0.6, s_lip + 2.5, s2) * 4.0
			front[j] = p2
			# у склонов снег стекает к середине
			dirs[j] = (flow_dir + side_v * (-u2) * 0.35).normalized()


## Лавина у точки p: [накрыло?, скорость потока там]
func hit_test(p: Vector3) -> Array:
	if t < 0.0 or (stopped and _age_after > 0.6):
		return [false, Vector3.ZERO]
	var s := W.s_of(p.z)
	if s >= W.RIFT_S - W.RIFT_HW:
		return [false, Vector3.ZERO]          # на краю пропасти, на мосту и за разломом лавина уходит в разлом
	if kind == K.SIDE:
		if absf(p.z - zc) > width * 0.5:
			return [false, Vector3.ZERO]
		var j := clampi(roundi((p.z - zc) / width * (N - 1) + (N - 1) * 0.5), 0, N - 1)
		var fx: float = front[j].x
		# фронт прошёл мимо меня (я между ним и склоном, откуда он идёт), тело — до 45 м
		var behind := (p.x - fx) * side
		if behind > -1.2 and behind < 45.0:
			return [true, dirs[j] * maxf(speed, 9.0) + Vector3(0, 0, _rng.randf_range(-2.0, 2.0))]
		return [false, Vector3.ZERO]
	var cx := W.center_x(s)
	if absf(p.x - cx) > W.half_w(s) + 36.0:
		return [false, Vector3.ZERO]
	var u := clampf((p.x - cx) / (W.half_w(s) + 34.0), -1.0, 1.0)
	var sf := s_front + (1.0 - u * u) * 10.0 - absf(u) * 6.0
	if s < sf + 1.2 and s > sf - 60.0:
		return [true, (flow_dir + Vector3(flow_dir.z, 0, -flow_dir.x) * (-u) * 0.3).normalized() * maxf(speed * 1.05, 7.0)]
	return [false, Vector3.ZERO]


## Насколько точка позади фронта (в теле потока), м; отрицательное — впереди
func behind_front(p: Vector3) -> float:
	if kind == K.SIDE:
		# между соседними точками фронта — плавно (иначе едущий на валу подпрыгивает на стыках)
		var fj := clampf((p.z - zc) / width * (N - 1) + (N - 1) * 0.5, 0.0, N - 1.001)
		var j := int(fj)
		var fx := lerpf(front[j].x, front[mini(j + 1, N - 1)].x, fj - j)
		return (p.x - fx) * side
	var s := W.s_of(p.z)
	var cx := W.center_x(s)
	var u := clampf((p.x - cx) / (W.half_w(s) + 34.0), -1.0, 1.0)
	return s_front + (1.0 - u * u) * 10.0 - absf(u) * 6.0 - s


## Верх снежного вала над точкой (мировой y) — по нему «едет» тот, кого несёт
func surface_at(p: Vector3) -> float:
	var g := _h(p.x, p.z)
	var b := behind_front(p) / (1.0 if kind == K.CHASE else 0.7)
	if b < 0.0 or b > SURF[SURF.size() - 1].x or _height < 0.05:
		return g
	var fr := 0.0
	for i in SURF.size() - 1:
		var a: Vector2 = SURF[i]
		var c: Vector2 = SURF[i + 1]
		if b <= c.x:
			fr = lerpf(a.y, c.y, (b - a.x) / maxf(c.x - a.x, 0.001))
			break
	var u := 0.0
	if kind == K.SIDE:
		u = clampf((p.z - zc) / (width * 0.5), -1.0, 1.0)
	else:
		var s := W.s_of(p.z)
		u = clampf((p.x - W.center_x(s)) / (W.half_w(s) + 34.0), -1.0, 1.0)
	return g + fr * _height * (0.35 + 0.65 * (1.0 - pow(absf(u), 3.0))) - 0.15


## Шаг 137: насколько точка у края потока (0 — посередине, 1 — у самого края): у края заваливает неглубоко
func edge_k(p: Vector3) -> float:
	if kind == K.SIDE:
		return clampf(absf(p.z - zc) / (width * 0.5), 0.0, 1.0)
	var s := W.s_of(p.z)
	return clampf(absf(p.x - W.center_x(s)) / (W.half_w(s) + 34.0), 0.0, 1.0)


## Середина фронта (положение вала и точка отрыва)
func front_center() -> Vector3:
	return front[N / 2]


## Ближайшая часть широкого фронта. Середина может быть за сотню метров от игрока.
func distance_to_front(p: Vector3) -> float:
	var a := front[0]
	var b := front[N - 1]
	var u := (p.z - a.z) / (b.z - a.z) if kind == K.SIDE else (p.x - a.x) / (b.x - a.x)
	var j := clampi(int(u * (N - 1)), 0, N - 2)
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, front[j], front[j + 1]))


func _process(delta: float) -> void:
	t += delta
	if stopped:
		_age_after += delta
	else:
		_update_front(delta)
	var active := t >= 0.0 and not stopped
	var grow := clampf(t / 1.2, 0.0, 1.0) if t >= 0.0 else 0.0
	var fade := 1.0 - clampf(_age_after / 2.5, 0.0, 1.0)
	_height = (9.0 if kind == K.CHASE or far else 6.5) * grow * fade
	if t < 0.0:
		_release_front()
	if _body != null:
		if _height < 0.05:
			_body.visible = false
		else:
			_body.visible = true
			_body_t += delta
			var camv := get_viewport().get_camera_3d()
			var dist_b := distance_to_front(camv.global_position) if camv != null else 0.0
			var step_b := 0.032 if dist_b < 55.0 else (0.055 if dist_b < 115.0 else 0.085)
			if _body_t >= step_b:
				_body_t = 0.0
				_update_body()
				_mesh_origin = front_center()
			# Между обновлениями сетки вал движется со скоростью фронта, в том числе на спуске.
			_body.position = front_center() - _mesh_origin
			_body_mat.set_shader_parameter("motion", Vector4(flow_dir.x, flow_dir.z, t, fade * grow))
	_update_puffs(delta, active)
	_update_chunks(delta, active)
	if active:
		_stamp()
	if stopped and not _snout_done:
		_snout_done = true
		_stamp_snout()
		_spawn_track()
	var fc := front_center()
	_spray.global_position = fc + Vector3.UP * (_height * 0.44) + flow_dir * 1.6
	_spray.emitting = active and (kind == K.SIDE or s_front < W.RIFT_S - W.RIFT_HW - 3.0)
	var spray_pm := _spray.process_material as ParticleProcessMaterial
	spray_pm.direction = (flow_dir + Vector3.UP * 0.64).normalized()
	spray_pm.initial_velocity_max = speed * 1.21 + 2.0
	spray_pm.initial_velocity_min = speed * 0.82
	if _crack:
		_crack.visible = t < 4.0
	if kind == K.CHASE:
		if t < 0.0:
			_emit_warn_dust(delta)
			if t > -3.5 and _slab_index < 18:
				_release_slabs()
		elif active:
			_sloughs(delta)
	elif active:
		_sloughs(delta)
	if stopped and _age_after > 25.0:
		done = true


# ---------------------------------------------------------------------------
#  Тело: вал снега у фронта
# ---------------------------------------------------------------------------

const BODY_SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D debris : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D debris_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float span = 140.0;
// Направление движения, время отрыва, доля высоты.
uniform vec4 motion;
varying float ridge;
void vertex() {
	float t = motion.z;
	float w = smoothstep(0.0, 0.25, UV.y) * motion.w;
	vec2 q = vec2(UV.x * span, UV2.x);
	float roll = textureLod(noise, q * vec2(0.042, 0.028) + vec2(0.0, t * 0.115), 0.0).r - 0.5;
	float eddy = textureLod(noise, q * 0.093 + vec2(0.044, t * 0.24), 0.0).r - 0.5;
	ridge = (roll + eddy * 0.44) * w;
	VERTEX.y += ridge * 2.35;
	VERTEX.xz += motion.xy * (roll * 3.2 - eddy * 1.8) * w;
}
void fragment() {
	float t = motion.z;
	float dist = length(VERTEX);
	vec2 q = vec2(UV.x * span, UV2.x);
	// Развёртка идёт по дуге, включая вертикальную часть гребня. Медленные
	// складки и более быстрая мелкая крошка перекатываются через его край.
	float fold = texture(noise, q * vec2(0.077, 0.055) + vec2(0.0, t * 0.18)).r;
	vec2 uv = vec2(q.x * 0.217 + fold * 0.035, q.y * 0.215 + t * 0.66 + fold * 0.055);
	vec3 grain = texture(debris, uv).rgb;
	vec2 slope = texture(debris_n, uv).rg * 2.0 - 1.0;
	float fine = texture(noise, uv * 1.46 + vec2(0.03 * t, 0.48 * t)).r;
	float top = smoothstep(2.4, 10.2, q.y + fold * 2.6);
	float light = 0.05 + 0.37 * top + 0.14 * UV.y + 0.41 * ridge + 0.47 * (fold - 0.5);
	light += 0.32 * (fine - 0.5) + dot(slope, vec2(0.39, -0.49)) + (grain.r - 0.62) * 0.62;
	if(dist<82.0){
		vec2 crust_uv = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*uv*3.1;
		vec2 crust = texture(debris_n,crust_uv+vec2(fine*0.063,t*0.19)).rg*2.-1.;
		float cleft = 1.-smoothstep(.012,.115,abs(.44-fold+.135*(fine-.5)));
		light += (dot(crust,vec2(.26,-.34))-.16*cleft*(1.-top*.64))*(1.-smoothstep(32.,82.,dist));
	}
	vec3 c = mix(vec3(0.12,0.185,0.30), vec3(0.88,0.96,1.04), smoothstep(-0.15,0.94,light));
	ALBEDO = c * mix(0.80,1.0,smoothstep(0.0,0.34,UV.y));
	if (dist < 3.4 && fract(dot(FRAGCOORD.xy,vec2(0.75488,0.56984))) > smoothstep(0.65,3.4,dist)) discard;
}
"""


## Верх вала (по нему едут): сколько позади фронта → доля высоты (монотонно по «позади»)
const SURF := [Vector2(0.0, 0.45), Vector2(1.0, 0.9), Vector2(3.0, 1.0), Vector2(5.0, 0.9), Vector2(8.0, 0.74),
	Vector2(11.5, 0.56), Vector2(15.0, 0.4), Vector2(19.0, 0.23), Vector2(23.5, 0.1), Vector2(28.0, 0.0)]

## Профиль вала: плавный округлый вал без висящего «клюва» на крутом горном склоне, нос и хвост уходят в грунт
const PROFILE := [Vector2(-1.35, -0.07), Vector2(-1.1, 0.18), Vector2(-0.32, 0.4), Vector2(0.04, 0.59),
	Vector2(0.94, 0.86), Vector2(2.5, 1.0), Vector2(4.0, 0.93), Vector2(7.2, 0.78),
	Vector2(11.0, 0.59), Vector2(15.2, 0.40), Vector2(20.0, 0.21), Vector2(25.0, 0.07), Vector2(29.0, -0.03)]


func _make_body() -> void:
	_body_mesh = ArrayMesh.new()
	_body = MeshInstance3D.new()
	_body.mesh = _body_mesh
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_mat = body_material()
	_body_mat.set_shader_parameter("span", width if kind == K.SIDE else 280.0)
	_body.material_override = _body_mat
	add_child(_body)
	var rows := PROFILE.size()
	_b_verts.resize(N * rows)
	_b_uvs.resize(N * rows)
	_b_uv2.resize(N * rows)
	_b_idx.resize((N - 1) * (rows - 1) * 6)
	# Формат, индексы и координаты текстур неизменны. Обновляются только позиции.
	var arc := 0.0
	for k in rows:
		if k > 0:
			arc += ((PROFILE[k] - PROFILE[k - 1]) * Vector2(1.0, 8.0)).length()
		for j in N:
			var u := float(j) / (N - 1)
			_b_uvs[j * rows + k] = Vector2(u, clampf(PROFILE[k].y, 0.0, 1.0) * sin(PI * u))
			_b_uv2[j * rows + k] = Vector2(arc, 0.0)
	var w := 0
	for j in N - 1:
		for k in rows - 1:
			var a := j * rows + k
			var b := (j + 1) * rows + k
			_b_idx[w] = a
			_b_idx[w + 1] = b
			_b_idx[w + 2] = a + 1
			_b_idx[w + 3] = a + 1
			_b_idx[w + 4] = b
			_b_idx[w + 5] = b + 1
			w += 6


func _update_body() -> void:
	if _height < 0.05:
		return
	var rows := PROFILE.size()
	var len_k := 1.0 if kind == K.CHASE else 0.7
	var lip := clampf(_height / 7.0, 0.3, 1.3)
	# 5 точек по длине и синхронное обновление всех колонок (без зубцов при спуске с крутой горы)
	var anchors := [-1.2 * len_k, 4.5 * len_k, 12.0 * len_k, 21.0 * len_k, 29.0 * len_k]
	var na := anchors.size()
	if _ga.size() != N * na:
		_ga.resize(N * na)
	var z_lim := W.z_of(W.RIFT_S - 1.0)
	var bounds := AABB(front[0], Vector3.ZERO)
	for j in N:
		var fp: Vector3 = front[j]
		var d: Vector3 = dirs[j]
		for ai in na:
			var qa: Vector3 = fp - d * float(anchors[ai])
			if kind == K.CHASE and qa.z < z_lim:
				qa.z = z_lim
			_ga[j * na + ai] = _h(qa.x, qa.z)
		bounds = bounds.expand(fp).expand(fp - d * 30.0)
		var g0 := _ga[j * na]
		var g1 := _ga[j * na + 1]
		var g2 := _ga[j * na + 2]
		var g3 := _ga[j * na + 3]
		var g4 := _ga[j * na + 4]
		var u_col := float(j) / float(N - 1) * 2.0 - 1.0
		var wing := pow(maxf(1.0 - u_col * u_col, 0.0), 1.35)
		var lobe_val := clampf(_lobe.get_noise_2d(float(j) * 24.0 / N, t * 1.1) * 0.5 + 0.5, 0.0, 1.0)
		var hk := wing * (0.67 + 0.54 * lobe_val)
		var pulse := _lobe.get_noise_2d(float(j) * 1.95, t * 1.65 + 30.0)
		var lead := d * (pulse * 2.1 + (lobe_val - 0.5) * 3.4) * wing * minf(_height * 0.3, 1.0)
		for k in rows:
			var pr: Vector2 = PROFILE[k]
			var bx: float = pr.x * len_k * (1.0 if pr.x >= 0.0 else lip * maxf(hk, 0.12))
			var q := fp - d * bx
			if kind == K.CHASE:
				q.z = maxf(q.z, z_lim)
			var g: float
			if bx <= anchors[1]:
				g = lerpf(g0, g1, clampf((bx - anchors[0]) / (anchors[1] - anchors[0]), 0.0, 1.0))
			elif bx <= anchors[2]:
				g = lerpf(g1, g2, (bx - anchors[1]) / (anchors[2] - anchors[1]))
			elif bx <= anchors[3]:
				g = lerpf(g2, g3, (bx - anchors[2]) / (anchors[3] - anchors[2]))
			else:
				g = lerpf(g3, g4, clampf((bx - anchors[3]) / (anchors[4] - anchors[3]), 0.0, 1.0))
			var ripple := pulse * sin(k * 1.23 + t * 3.1) * 0.115
			var y := g + pr.y * _height * hk * (1.0 + ripple) - 0.12
			_b_verts[j * rows + k] = Vector3(q.x, y, q.z) + lead * maxf(pr.y, 0.0)
	# При частичной загрузке вершин движок не пересчитывает границы поверхности.
	_body.custom_aabb = bounds.grow(65.0)
	_update_clumps()
	if _body_mesh.get_surface_count() == 0:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _b_verts
		arr[Mesh.ARRAY_TEX_UV] = _b_uvs
		arr[Mesh.ARRAY_TEX_UV2] = _b_uv2
		arr[Mesh.ARRAY_INDEX] = _b_idx
		_body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	else:
		_body_mesh.surface_update_vertex_region(0, 0, _b_verts.to_byte_array())


# ---------------------------------------------------------------------------
#  Пылевое облако: клубы-billboard'ы
# ---------------------------------------------------------------------------

const PUFF_SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
// Шаг 137: клуб снежной пыли — фото-облако из флипбука (Unity Labs, CC0): 4 облака по 8×8 кадров;
// кадр — по возрасту клуба (облако растёт и клубится), между кадрами — плавно.
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D dust : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying float alpha;
float lin_depth(sampler2D dt, vec2 suv, mat4 inv_proj) {
	float d = texture(dt, suv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(suv * 2.0 - 1.0, d * 2.0 - 1.0);
#else
	vec3 ndc = vec3(suv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

varying float variant;
varying float age;
varying float shade;
varying vec2 vertical;
void vertex() {
	float sc = length(MODEL_MATRIX[0].xyz);
	alpha = INSTANCE_CUSTOM.x;
	variant = floor(INSTANCE_CUSTOM.y * 0.5);
	age = INSTANCE_CUSTOM.y - variant * 2.0;
	shade = INSTANCE_CUSTOM.w;
	float a = INSTANCE_CUSTOM.z * 6.2832;
	vertical = vec2(sin(a), -cos(a));
	VERTEX.xy = vec2(VERTEX.x * cos(a) - VERTEX.y * sin(a), VERTEX.x * sin(a) + VERTEX.y * cos(a)) * sc;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
vec4 frame(float f, vec2 uv) {
	float fi = clamp(floor(f), 0.0, 63.0);
	vec2 cellp = vec2(mod(fi, 8.0), floor(fi / 8.0));
	vec2 q = vec2(mod(variant, 2.0), floor(variant / 2.0));
	return texture(atlas, (q * 8.0 + cellp + clamp(uv,vec2(0.013),vec2(0.987))) / 16.0);
}
void fragment() {
	vec2 uv = UV - 0.5;
	float f = age * 62.0;
	vec4 c = mix(frame(f, UV), frame(f + 1.0, UV), fract(f));
	float fleck = texture(dust, UV * 2.8 + vec2(variant, age * 0.41)).r - 0.5;
	float dens = clamp(c.r * 0.97 + c.a * 0.14 + fleck * 0.50, 0.0, 1.0);
	// Высота в кадре до вращения текстуры. Внизу клуб закрыт плотным снегом,
	// наверху просвечивает. Оттенок не вращается вместе с самим клубом.
	float up = dot(uv, vertical);
	float light = clamp(0.045 + up * 1.02 + dens * 0.49 + (shade - 0.65) * 0.85 + fleck * 0.24, 0.0, 1.0);
	ALBEDO = mix(vec3(0.145,0.22,0.33), vec3(0.94,1.01,1.08), light);
	// мягкие клубы: растворяются у земли/склонов и перед самой камерой
	float scene = lin_depth(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX);
	float me = -VERTEX.z;
	float soft = clamp((scene - me) * 0.25, 0.0, 1.0) * smoothstep(0.4, 5.0, me);
	ALPHA = clamp(c.a * (1.15 + c.a * 0.26 + 0.56 * fleck), 0.0, 1.0) * alpha * soft;
}
"""


func _make_puffs() -> void:
	_puff_mm = MultiMesh.new()
	_puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	_puff_mm.use_custom_data = true
	# Срезаем прозрачные углы клубов, чтобы реже читать атлас и глубину при наложении.
	var corners := PackedVector2Array([Vector2(0.26, 0), Vector2(0.74, 0), Vector2(1, 0.26),
		Vector2(1, 0.74), Vector2(0.74, 1), Vector2(0.26, 1), Vector2(0, 0.74), Vector2(0, 0.26)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv in corners:
		st.set_uv(uv)
		st.add_vertex(Vector3(uv.x - 0.5, 0.5 - uv.y, 0))
	for j in range(1, 7):
		st.add_index(0)
		st.add_index(j)
		st.add_index(j + 1)
	_puff_mm.mesh = st.commit()
	_puff_mm.instance_count = PUFFS
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _puff_mm
	mmi.material_override = puff_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 400.0
	add_child(mmi)
	_puff_pos.resize(PUFFS)
	_puff_vel.resize(PUFFS)
	_puff_age.resize(PUFFS)
	_puff_life.resize(PUFFS)
	_puff_size.resize(PUFFS)
	_puff_rot.resize(PUFFS)
	_puff_drag.resize(PUFFS)
	_puff_g.resize(PUFFS)
	_puff_buf.resize(PUFFS * 16)
	_puff_buf.fill(0.0)
	for i in PUFFS:
		_puff_life[i] = 0.0
		_puff_age[i] = 1.0
		_puff_buf[i * 16 + 7] = -9999.0
	_puff_mm.buffer = _puff_buf


func _spawn_puff(at: Vector3, vel: Vector3, size: float, life: float, drag := 0.35) -> void:
	_puffs_dead = false
	var i := _puff_next
	_puff_next = (_puff_next + 1) % (PUFFS - N)
	_puff_pos[i] = at
	_puff_vel[i] = vel
	_puff_age[i] = 0.0
	_puff_life[i] = life
	_puff_size[i] = size * (1.0 + 0.56 * smoothstep(25.0, 115.0, at.y - W.floor_y(W.s_of(at.z)))) if far else size
	_puff_rot[i] = _rng.randf()
	_puff_drag[i] = drag
	_puff_g[i] = _h(at.x, at.z)


func _update_puffs(delta: float, active: bool) -> void:
	if not active and _puffs_dead:
		return
	if active:
		_puffs_dead = false
		var rate := (44.0 if kind == K.CHASE or far else 36.0) * clampf(speed / 8.0, 0.6, 1.3)
		_emit_acc += rate * delta
		while _emit_acc >= 1.0:
			_emit_acc -= 1.0
			# точка — в любом месте фронта (между опорными), чуть позади него
			var fj := fposmod(_puff_next * 0.618034 + _rng.randf() * 0.12, 1.0) * (N - 1)
			var j := mini(int(fj), N - 2)
			var fp: Vector3 = front[j].lerp(front[j + 1], fj - j)
			var d: Vector3 = dirs[j]
			# Низкая взвесь у подошвы и клубы над гребнем получают разный импульс.
			var low := _puff_next % 5 < 2
			var at := fp + Vector3.UP * _rng.randf_range(0.45, 2.4) + d * (_rng.randf_range(0.6, 2.8) if low else _rng.randf_range(-5.0, 0.0))
			if far and low and _dist < 150.0:
				# Начальные осыпи на видимой стороне перевала переходят в основное облако.
				var lip := _powder_lip(fp.z)
				if (fp.x - lip) * side > 0.0:
					at.x = lip - side * _rng.randf_range(0.0, 6.0)
					at.y = _h(at.x, at.z) + 1.8
			var v := d * speed * _rng.randf_range(0.9, 1.35) + Vector3.UP * _rng.randf_range(3.0, 10.0 if kind == K.CHASE else 7.5) \
				+ Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5))
			if low:
				v.y *= 0.47
				_spawn_puff(at, v, _rng.randf_range(5.2, 8.6), _rng.randf_range(1.8, 2.55), 0.99)
			else:
				v.y *= 1.34
				_spawn_puff(at, v, _rng.randf_range(8.5, 14.0) if kind == K.CHASE or far else _rng.randf_range(6.7, 11.4), _rng.randf_range(3.1, 4.35))
		# снежная волна-облако: клубы пыли вылетают из головы вперёд (перед разломом — не перелетают пропасть)
		var crate := (9.0 if kind == K.CHASE or far else 6.5) * clampf(speed / 9.0, 0.5, 1.3)
		if kind == K.CHASE and s_front >= W.RIFT_S - W.RIFT_HW - 5.0:
			crate = 0.0
		_cloud_acc += crate * delta
		while _cloud_acc >= 1.0:
			_cloud_acc -= 1.0
			var fj2 := _rng.randf_range(0.12, 0.88) * (N - 1)
			var j2 := mini(int(fj2), N - 2)
			var fp2: Vector3 = front[j2].lerp(front[j2 + 1], fj2 - j2)
			var d2: Vector3 = dirs[j2]
			var big := kind == K.CHASE or far
			_spawn_puff(fp2 + Vector3.UP * _rng.randf_range(1.5, 5.5) + d2 * _rng.randf_range(0.0, 3.0),
				d2 * speed * _rng.randf_range(1.22, 1.68) + Vector3.UP * _rng.randf_range(1.6, 5.2 if big else 4.2)
					+ Vector3(_rng.randf_range(-2.0, 2.0), 0.0, _rng.randf_range(-2.0, 2.0)),
				_rng.randf_range(9.0, 14.5) if big else _rng.randf_range(6.5, 10.5), _rng.randf_range(2.5, 3.8), 1.06)
	var cam := get_viewport().get_camera_3d()
	var cam_p := cam.global_position if cam else Vector3.ZERO
	_puff_frame += 1
	var fv := flow_dir * speed
	var z_lip := W.z_of(W.RIFT_S - W.RIFT_HW)
	var z_mid := W.z_of(W.RIFT_S)
	var any_live := false
	for i in PUFFS - N:
		var o := i * 16
		if _puff_age[i] >= _puff_life[i]:
			if _puff_buf[o] != 0.0:
				_puff_buf[o] = 0.0
				_puff_buf[o + 5] = 0.0
				_puff_buf[o + 10] = 0.0
				_puff_buf[o + 7] = -9999.0
			continue
		any_live = true
		_puff_age[i] += delta
		var a := _puff_age[i] / _puff_life[i]
		var v: Vector3 = _puff_vel[i]
		var dk: float = _puff_drag[i]
		var head := dk >= 0.8
		var drift := fv * dk
		drift.y = -0.85 if head else 0.8
		v = v.lerp(drift, clampf(delta * (1.25 if head else 0.68), 0.0, 1.0))
		var p: Vector3 = _puff_pos[i] + v * delta
		if p.z < z_lip:
			# Над разломом пыль оседает вниз в пропасть и не пересекает мост
			v.z = maxf(v.z, -1.5) * 0.85
			v.x *= 0.85
			v.y -= 15.0 * delta
			p.z = maxf(p.z, z_mid)
			_puff_age[i] += delta * 1.35
		if (i + _puff_frame) % 6 == 0:
			_puff_g[i] = _h(p.x, p.z)
		var g: float = _puff_g[i] + (0.6 if p.z >= z_lip else -2.0)
		# На переломе склона взвесь сползает вслед за снегом, без висящих в воздухе шаров.
		var gap := p.y - g
		var ceiling := _puff_size[i] * (0.38 if head else 0.89)
		if gap > ceiling:
			v.y -= minf(38.0, (gap - ceiling) * 4.5) * delta
			if far:
				p.y -= maxf(gap - ceiling * 1.15, 0.0) * minf(delta * 3.8, 1.0)
		if p.y < g:
			p.y = g
			v.y = maxf(v.y, 0.0)
		_puff_vel[i] = v
		_puff_pos[i] = p
		var sz: float = _puff_size[i] * (0.82 + smoothstep(0.0, 0.68, a) * 1.22 + a * 0.44)
		var al := smoothstep(0.0, 0.058, a) * (1.0 - smoothstep(0.46, 1.0, a)) * (0.51 if dk > 1.0 else 0.82)
		var dcp := p.distance_to(cam_p)
		# На уровне ног у фронта сквозь взвесь виден плотный вал и летящие комья.
		# Выше гребня и вдали клубы сохраняют объём.
		var detail:float=(1.-smoothstep(42.,122.,dcp))*(1.-smoothstep(1.8,7.8,p.y-g))
		al*=1.-detail*(.81 if head else .53)
		sz*=1.-detail*(.35 if head else .08)
		al *= smoothstep(4.0, 9.0, dcp)
		if far:
			al *= 1.0 + 0.6 * smoothstep(60.0, 220.0, dcp)
		if a >= 1.0:
			al = 0.0
		var shade := clampf(0.60 + (p.y - g) * 0.038, 0.60, 1.04)
		if al < 0.004:
			sz = 0.0
		_puff_buf[o] = sz
		_puff_buf[o + 1] = 0.0
		_puff_buf[o + 2] = 0.0
		_puff_buf[o + 3] = p.x
		_puff_buf[o + 4] = 0.0
		_puff_buf[o + 5] = sz
		_puff_buf[o + 6] = 0.0
		_puff_buf[o + 7] = p.y
		_puff_buf[o + 8] = 0.0
		_puff_buf[o + 9] = 0.0
		_puff_buf[o + 10] = sz
		_puff_buf[o + 11] = p.z
		_puff_buf[o + 12] = al
		_puff_buf[o + 13] = float(i % 4) * 2.0 + clampf(a, 0.0, 0.999)
		_puff_buf[o + 14] = _puff_rot[i] + a * (0.14 if i % 2 == 0 else -0.12)
		_puff_buf[o + 15] = shade
	_update_skirt(cam_p, z_lip)
	_puff_mm.buffer = _puff_buf
	if not active and not any_live and _height < 0.05:
		_puffs_dead = true


## Нижнюю полосу того же MultiMesh привязываем к рельефу. Гребень постоянно
## поднимает пыль с земли, даже если на склоне ветер уже унёс верхние клубы.
func _update_skirt(eye: Vector3, z_lip: float) -> void:
	var size := 16.9 if kind == K.CHASE else (14.2 if far else 10.0)
	var strength := smoothstep(0.15, 4.6, _height)
	for j in N:
		var o := (PUFFS - N + j) * 16
		var wave := sin(t * 2.2 + j * 2.43)
		var pulse := cos(t * 1.72 + j * 3.8)
		var p := front[j] + dirs[j] * (3.15 + 1.1 * pulse)
		p.y += 1.65 + wave * 1.15
		var dist := eye.distance_to(p)
		var al := strength * smoothstep(4.0, 8.0, dist) * smoothstep(z_lip, z_lip + 6.0, p.z)
		var scale_k := size * (1.0 + 0.21 * pulse) if al > 0.001 else 0.0
		_puff_buf[o] = scale_k
		_puff_buf[o + 5] = scale_k
		_puff_buf[o + 10] = scale_k
		_puff_buf[o + 3] = p.x
		_puff_buf[o + 7] = p.y
		_puff_buf[o + 11] = p.z
		_puff_buf[o + 12] = al * (.64+.15*wave)*lerpf(.29,1.,smoothstep(35.,132.,dist))
		_puff_buf[o + 13] = float(j % 4) * 2.0 + 0.32 + 0.13 * pulse
		_puff_buf[o + 14] = float(j) * 0.38 + wave * 0.074
		_puff_buf[o + 15] = 0.73 + pulse * 0.05


## Сколько метров впереди фронта идёт стена пыли (удар ветром — avalanche.gd)
func cloud_ahead() -> float:
	if t < 0.3 or stopped:
		return 0.0
	return clampf(speed * 1.3, 6.0, 18.0)


## Стена пыли впереди головы: 0 — нет, 1 — у самого фронта
func cloud_test(p: Vector3) -> float:
	var ca := cloud_ahead()
	if ca <= 0.0:
		return 0.0
	var s := W.s_of(p.z)
	if s >= W.RIFT_S - W.RIFT_HW:
		return 0.0
	var ahead := 0.0
	if kind == K.SIDE:
		if absf(p.z - zc) > width * 0.5:
			return 0.0
		var j := clampi(roundi((p.z - zc) / width * (N - 1) + (N - 1) * 0.5), 0, N - 1)
		ahead = -(p.x - front[j].x) * side
	else:
		var cx := W.center_x(s)
		if absf(p.x - cx) > W.half_w(s) + 36.0:
			return 0.0
		var u := clampf((p.x - cx) / (W.half_w(s) + 34.0), -1.0, 1.0)
		ahead = s - (s_front + (1.0 - u * u) * 10.0 - absf(u) * 6.0)
	if ahead < -1.2 or ahead > ca:
		return 0.0
	return 1.0 - clampf(ahead / ca, 0.0, 1.0)


func _emit_warn_dust(delta: float) -> void:
	# перед большой лавиной: высоко на обоих склонах срывается пыль и клубы спускаются в долину
	_emit_acc += 36.0 * delta
	while _emit_acc >= 1.0:
		_emit_acc -= 1.0
		var j := _rng.randi_range(0, N - 1)
		var fp: Vector3 = front[j]
		var s := s_start + _rng.randf_range(-35.0, 35.0)
		var sd := 1.0 if _rng.randf() < 0.5 else -1.0
		var mx := W.center_x(s) + sd * (W.half_w(s) + _rng.randf_range(32.0, 72.0))
		var mz := W.z_of(s)
		var at := Vector3(mx, _h(mx, mz) + _rng.randf_range(1.0, 4.0), mz) if _rng.randf() < 0.55 else fp + Vector3.UP * _rng.randf_range(0.5, 3.0)
		_spawn_puff(at, Vector3(-sd * 4.5, _rng.randf_range(1.5, 5.0), flow_dir.z * 3.0), _rng.randf_range(4.5, 8.0), 4.5)


# ---------------------------------------------------------------------------
#  Глыбы (физика)
# ---------------------------------------------------------------------------

# Выбросы снега из нескольких рядов вала. Общая сетка и отдельный
# генератор не меняют последовательность физических глыб в сетевой игре.
const CLUMPS := 176
var _clumps:MultiMesh
var _ejecta:=PackedVector4Array()

func _update_clumps() -> void:
	var cam:=get_viewport().get_camera_3d()
	if stopped or cam==null or speed<1.:
		_clumps.visible_instance_count=0
		return
	var eye:=cam.global_position
	var count:=0
	var energy:=minf(speed/21.,1.)*minf(1.,_height*.4)
	var rows:=PROFILE.size()
	for i in CLUMPS:
		var seed4:=_ejecta[i]
		var j:=int(seed4.x)
		if front[j].distance_squared_to(eye)>130.*130.: continue
		var row:=1+(i%5)
		var k:=rows*j+row
		var point:=_b_verts[k].lerp(_b_verts[k+rows],seed4.x-j)
		var phase:=fposmod(t/seed4.w+seed4.y,1.)
		var size:=seed4.z*energy*smoothstep(0.,.11,phase)*(1.-smoothstep(.72,1.,phase))
		size*=1.-smoothstep(70.,123.,point.distance_to(eye))
		if size<.04: continue
		var dt:=phase*seed4.w
		var dir:Vector3=dirs[j]
		var axis:=Vector3.UP.cross(dir).normalized()
		point+=dir*(dt*speed*(.145+.22*seed4.y))
		point+=axis*((seed4.y-.5)*dt*3.)
		var fall:=4.905*dt*(seed4.w-dt)*energy
		point.y+=fall-phase*phase*row*.7
		var rot:=Basis(axis,seed4.x+dt*(6.+10.*seed4.y))*Basis(Vector3.UP,seed4.x)
		_clumps.set_instance_transform(count,Transform3D(rot.scaled_local(Vector3(1.,.69,1.15)*size),point))
		count+=1
	_clumps.visible_instance_count=count


func _make_chunks() -> void:
	_chunk_mat = chunk_material()
	_chunk_meshes = chunk_meshes()
	_clumps=MultiMesh.new()
	_clumps.transform_format=MultiMesh.TRANSFORM_3D
	_clumps.mesh=_chunk_meshes[0]
	_clumps.instance_count=CLUMPS
	_clumps.visible_instance_count=0
	var spray:=MultiMeshInstance3D.new()
	spray.multimesh=_clumps
	spray.material_override=_chunk_mat
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(spray)
	var rng:=RandomNumberGenerator.new()
	rng.seed=_lobe.seed
	for i in CLUMPS:
		_ejecta.append(Vector4(lerpf(1.,N-2.,(i+rng.randf())/CLUMPS),rng.randf(),
			.09+.59*pow(rng.randf(),2.),rng.randf_range(.62,1.52)))


func _spawn_chunk(at: Vector3, vel: Vector3, big := 1.0) -> void:
	if _chunks.size() >= CHUNKS:
		var old: Array = _chunks.pop_front()
		if is_instance_valid(old[0]):
			(old[0] as Node).queue_free()
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	var s := _rng.randf_range(0.48, 1.75) * big
	rb.mass=clampf(135.*s*s*s,8.,1150.)
	rb.linear_damp=.09/maxf(s,.42)
	rb.angular_damp=.19+.12*s
	var cs := CollisionShape3D.new()
	var bs := SphereShape3D.new()
	bs.radius = 0.5 * s
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _chunk_meshes[_rng.randi_range(0, _chunk_meshes.size() - 1)]
	mi.material_override = _chunk_mat
	mi.scale = Vector3.ONE * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(mi)
	var pm := PhysicsMaterial.new()
	pm.bounce = lerpf(.24,.065,smoothstep(.35,2.,s))
	pm.friction = 0.6
	rb.physics_material_override = pm
	add_child(rb)
	rb.global_position = at
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(_rng.randf_range(-5, 5), _rng.randf_range(-3, 3), _rng.randf_range(-5, 5))
	_chunks.append([rb, 0.0, s])


func _update_chunks(delta: float, active: bool) -> void:
	if active:
		_chunk_acc += (12.0 if kind == K.CHASE else 14.0) * delta
		while _chunk_acc >= 1.0:
			_chunk_acc -= 1.0
			var j := _rng.randi_range(2, N - 3)
			var fp: Vector3 = front[j]
			var d: Vector3 = dirs[j]
			# глыбы вылетают из головы и скачут впереди потока
			_spawn_chunk(fp + Vector3.UP * _rng.randf_range(1.0, 3.5) + d * 0.5,
				d * speed * _rng.randf_range(1.04, 1.34) + Vector3.UP * _rng.randf_range(0.85, 5.3))
	var keep: Array = []
	for c in _chunks:
		var rb: RigidBody3D = c[0]
		if not is_instance_valid(rb):
			continue
		c[1] = float(c[1]) + delta
		var age: float = c[1]
		var cs_s := W.s_of(rb.global_position.z)
		if cs_s >= W.RIFT_S + 0.5 or rb.global_position.y < W.floor_y(clampf(cs_s, 0.0, W.LENGTH)) - 18.0:
			rb.queue_free()
			continue
		if cs_s >= W.RIFT_S - W.RIFT_HW - 0.5:
			var lv := rb.linear_velocity
			lv.z = maxf(lv.z, -1.5)
			lv.x *= 0.82
			lv.y = minf(lv.y, -4.0)
			rb.linear_velocity = lv
		# глыбу подгоняет поток, пока фронт рядом (но не за край разлома)
		elif active and age < 4.0:
			rb.apply_central_force(flow_dir * rb.mass * 4.2)
		# поток накрыл глыбу и насыпал снег — она остаётся лежать в нём (наполовину в снегу)
		if age > 1.5 and _layer != null and (stopped or behind_front(rb.global_position) > 11.0) \
				and _layer.depth_at(rb.global_position.x, rb.global_position.z) > 0.3:
			_layer.add_block((rb.get_child(1) as MeshInstance3D).mesh, rb.global_transform.basis.orthonormalized(),
				rb.global_position, float(c[2]))
			rb.queue_free()
			continue
		if age > 10.0:
			var k := clampf(1.0 - (age - 10.0) / 1.5, 0.0, 1.0)
			(rb.get_child(1) as Node3D).scale = Vector3.ONE * float(c[2]) * k
			if k <= 0.0:
				rb.queue_free()
				continue
		keep.append(c)
	_chunks = keep


# ---------------------------------------------------------------------------
#  Отложения и трещина отрыва
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
#  Слой снега позади фронта (snow_layer.gd)
# ---------------------------------------------------------------------------

## Каждый кадр: по полосам позади фронта насыпаем снег — толще посередине потока
func _stamp() -> void:
	if _layer == null or t < 0.4:
		return
	var fc := front_center()
	var fcs := W.s_of(fc.z)
	# Боковой фронт перемещается параллельно X. За один проход покрываем новую
	# полосу с шагом меньше клетки 1.5 м, при просадке кадров заполняем промежуток.
	var side_pass := kind == K.SIDE
	var step := absf(fc.x - _stamp_x)
	var rows := 3
	if side_pass:
		if step < 1.0:
			return
		if not is_finite(step):
			step = 0.0
		rows = clampi(ceili(step / 1.42), 1, 5)
	elif step < 0.55 and absf(fcs - _stamp_s) < 0.55:
		return
	elif is_finite(_stamp_s):
		rows=clampi(ceili(absf(fcs-_stamp_s)/1.42),3,8)
	_stamp_x = fc.x
	_stamp_s = fcs
	var dmax := 2.0 if (kind == K.CHASE or far) else 1.3
	for row in rows:
		var off := 8.5 if side_pass else 8.5 + row * 1.5
		var dx := side * step * (float(row) / rows) if side_pass else 0.0
		for j in N - 1:
			var a: Vector3 = front[j] - dirs[j] * off
			var b: Vector3 = front[j + 1] - dirs[j + 1] * off
			var steps := maxi(ceili(absf(b.z - a.z) / 1.48) if side_pass else int(a.distance_to(b) / 1.2), 1)
			for k in steps:
				var f := float(k) / steps
				var q := a.lerp(b, f)
				if W.s_of(q.z) >= W.RIFT_S - W.RIFT_HW:
					continue
				var u := (float(j) + f) / (N - 1) * 2.0 - 1.0
				var thick := dmax * sqrt(maxf(1.0 - u * u, 0.0))
				_layer.pile(q.x + dx, q.z, thick, dirs[j])


## Поток встал: у фронта — толстый «язык» из снега
func _stamp_snout() -> void:
	if _layer == null:
		return
	var dmax := 2.6 if (kind == K.CHASE or far) else 1.8
	for j in N - 1:
		for off in range(0, 12):
			var b := float(off) * 1.2
			var fp: Vector3 = front[j].lerp(front[j + 1], 0.5) - dirs[j] * b
			if W.s_of(fp.z) >= W.RIFT_S - W.RIFT_HW:
				continue
			var u := (float(j) + 0.5) / (N - 1) * 2.0 - 1.0
			var prof := clampf(b / 3.0, 0.0, 1.0) * (1.0 - clampf((b - 6.0) / 10.0, 0.0, 0.5))
			_layer.pile(fp.x, fp.z, dmax * prof * sqrt(maxf(1.0 - u * u, 0.0)), dirs[j])


# ---------------------------------------------------------------------------
#  Большая лавина: срыв пластов у перевала, осыпи со склонов впереди
# ---------------------------------------------------------------------------

func _make_fractures() -> void:
	# линии отрыва вдоль обоих склонов у перевала — тёмные трещины в снегу
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.28, 0.4)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for sd in [-1.0, 1.0]:
		var pts := []
		var s := s_start - 45.0
		while s <= s_start + 35.0:
			var x: float = W.center_x(s) + sd * (W.half_w(s) + 34.0 + 4.0 * sin(s * 0.21))
			var z := W.z_of(s)
			pts.append(Vector3(x, _h(x, z) + 0.05, z))
			s += 2.5
		_fractures.append([pts, sd])
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var o := Vector3(-sd * 0.8, 0.5, 0.0)
			for v in [a, b, b + o, a, b + o, a + o]:
				im.surface_add_vertex(v)
	im.surface_end()
	_crack = MeshInstance3D.new()
	_crack.mesh = im
	_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crack)


## Пласты ломаются по трещинам и съезжают в долину огромными глыбами
func _release_slabs() -> void:
	# Каскад вдоль двух трещин с небольшой задержкой второго склона.
	while _slab_index < 18 and t + 3.5 >= _slab_index * 0.095:
		var fr: Array = _fractures[_slab_index % 2]
		var pts: Array = fr[0]
		var sd: float = fr[1]
		var idx := clampi((_slab_index / 2) * 4 + _rng.randi_range(-1, 1), 0, pts.size() - 1)
		var p: Vector3 = pts[idx]
		_spawn_chunk(p + Vector3(-sd * 2.0, 1.5, 0.0), Vector3(-sd * _rng.randf_range(4.0, 9.0), -0.75, _rng.randf_range(-5.0, -2.0)), 2.1)
		for m in 3:
			_spawn_puff(p + Vector3(-sd * _rng.randf_range(0.0, 6.0), 1.0, _rng.randf_range(-4.0, 4.0)),
				Vector3(-sd * 6.0, _rng.randf_range(1.0, 4.0), 0.0), _rng.randf_range(4.5, 7.5), 4.5)
		_slab_index += 1


## Пока лавина гонится — впереди со склонов срываются струйки снега (только для вида)
func _sloughs(delta: float) -> void:
	_slough_t -= delta
	if _slough_t > 0.0:
		return
	_slough_t = _rng.randf_range(0.25, 0.6)
	# струйки сыплются со склонов вокруг того, кто смотрит (только для вида; у каждого свои)
	var me := get_viewport().get_camera_3d()
	if me == null:
		return
	var s := W.s_of(me.global_position.z) + _rng.randf_range(-40.0, 90.0)
	if s > W.SAFE_S or s < 0.0 or me.global_position.distance_to(front_center()) > 260.0:
		return
	var sd := 1.0 if _rng.randf() < 0.5 else -1.0
	var x := W.center_x(s) + sd * (W.half_w(s) + _rng.randf_range(15.0, 35.0))
	var z := W.z_of(s)
	var p := Vector3(x, _h(x, z) + 1.0, z)
	for m in 6:
		_spawn_puff(p + Vector3(0, m * 0.6, _rng.randf_range(-3.0, 3.0)), Vector3(-sd * _rng.randf_range(5.0, 9.0), -_rng.randf_range(2.0, 5.0), 0.0),
			_rng.randf_range(1.2, 2.4), 2.5)
	if _rng.randf() < 0.5:
		_spawn_chunk(p, Vector3(-sd * 6.0, -1.0, 0.0), 0.6)


func _make_crack() -> void:
	# тёмная линия отрыва поперёк склона, по ней пласт и уходит
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.3, 0.42)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var steps := 30
	for i in steps:
		var z0 := zc - width * 0.5 + width * i / steps
		var z1 := zc - width * 0.5 + width * (i + 1) / steps
		var x0 := _x0 + side * 3.0 * sin(z0 * 0.3)
		var x1 := _x0 + side * 3.0 * sin(z1 * 0.3)
		var a := Vector3(x0, _h(x0, z0) + 0.05, z0)
		var b := Vector3(x1, _h(x1, z1) + 0.05, z1)
		var off := Vector3(side * 0.6, 0.0, 0.0)
		for v in [a, b, b + off + Vector3.UP * 0.4, a, b + off + Vector3.UP * 0.4, a + off + Vector3.UP * 0.4]:
			im.surface_add_vertex(v)
	im.surface_end()
	_crack = MeshInstance3D.new()
	_crack.mesh = im
	_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crack)


## Дальний очаг может оказаться за гребнем. Мелкий снег начинает осыпаться
## с ближнего перегиба склона. Координаты физического фронта не меняются.
func _powder_lip(z: float) -> float:
	var s := W.s_of(z)
	var rim := W.center_x(s) + side * W.half_w(s)
	var height_band := 126.0 + 8.0 * sin(z * 0.081)
	return rim + side * minf(height_band, absf(_x0 - rim))


## Трещина расходится от очага к краям. На дальнем склоне доходит до зрителя
## сначала пыль, затем основной вал. До старта меняется только картинка.
func _release_front() -> void:
	if kind != K.SIDE:
		return
	var frac := clampf((t + warn) / (warn * 0.83), 0.0, 1.0)
	while _release_index < 14 and float(_release_index) / 14.0 <= frac:
		var u := (float(_release_index / 2) + 0.4) / 7.0
		var z := zc + u * width * (0.46 if _release_index % 2 else -0.46)
		var x := (_powder_lip(z) if far else _x0) + side * (3.0 * sin(z * 0.3) - 1.5)
		var p := Vector3(x, _h(x, z) + 0.9, z)
		var drop := Vector3(-side, -0.26, 0.0)
		if not far:
			_spawn_chunk(p, drop * _rng.randf_range(3.0, 6.0), 1.85)
		for j in 3:
			var dir := drop * (4.0 + j * 2.0) + Vector3(0, 2.3, _rng.randf_range(-4.5, 4.5))
			_spawn_puff(p, dir, (11.5 if far else 4.2) + j, 5.3 if far else 4.2)
		_release_index += 1


static var _ntex: NoiseTexture2D


static func _noise_tex() -> NoiseTexture2D:
	if _ntex == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_octaves = 4
		_ntex = NoiseTexture2D.new()
		_ntex.width = 256
		_ntex.height = 256
		_ntex.seamless = true
		_ntex.generate_mipmaps = true
		_ntex.noise = fn
	return _ntex


# ---------------------------------------------------------------------------
#  Общие ресурсы (один раз на игру) и прогрев шейдеров
# ---------------------------------------------------------------------------

static var _sh_body: Shader
static var _sh_puff: Shader
static var _s_chunk_mat: StandardMaterial3D
static var _s_chunk_meshes: Array[Mesh] = [
	preload("res://assets/avalanche/scree0.res"),
	preload("res://assets/avalanche/scree1.res"),
	preload("res://assets/avalanche/scree2.res"),
	preload("res://assets/avalanche/scree3.res"),
	preload("res://assets/avalanche/scree4.res"),
]
static var _s_spray_draw: Mesh
static var _s_spray_proc: ParticleProcessMaterial

func _spawn_track() -> void:
	if _ter == null:
		return
	var tracks: Array[Array] = []
	if kind == K.SIDE:
		var s := W.s_of(zc)
		var xf_base := W.center_x(s) + side * maxf(W.half_w(s) - 4.0, 14.0)
		tracks.append([_x0, xf_base, zc, width, side])
	else:
		# Большая лавина срывает пласты со склонов в начале и середине погони
		for off_s in [15.0, 165.0]:
			var ss := clampf(s_start + off_s, 180.0, W.SAFE_S - 90.0)
			for sd in [-1.0, 1.0]:
				var cx := W.center_x(ss)
				var hw := W.half_w(ss)
				tracks.append([cx + sd * (hw + 44.0), cx + sd * maxf(hw - 3.0, 12.0), W.z_of(ss), 95.0, sd])
	var host := get_parent()
	if host != null and host.has_method("register_track"):
		for tr in tracks:
			host.register_track(Vector4(tr[0], tr[1], tr[2], tr[3]))


static func body_material() -> ShaderMaterial:
	if _sh_body == null:
		_sh_body = Shader.new()
		_sh_body.code = BODY_SHADER
	var m := ShaderMaterial.new()
	m.shader = _sh_body
	m.set_shader_parameter("noise", _noise_tex())
	if tex_cached(DEBRIS_TEX):
		m.set_shader_parameter("debris", tex_cached(DEBRIS_TEX))
		m.set_shader_parameter("debris_n", tex_cached(DEBRIS_NRM))
	return m


static func puff_material() -> ShaderMaterial:
	if _sh_puff == null:
		_sh_puff = Shader.new()
		_sh_puff.code = PUFF_SHADER
	var m := ShaderMaterial.new()
	m.shader = _sh_puff
	m.set_shader_parameter("dust", _noise_tex())
	if tex_cached(ATLAS):
		m.set_shader_parameter("atlas", tex_cached(ATLAS))
	return m


## Шаг 137: текстуры лавины держу в памяти всю игру (грузятся при загрузке уровня, а не в момент срыва —
## первая загрузка облака занимала ~75 мс: тот самый рывок при старте лавины)
static var _tex_cache := {}


static func tex_cached(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	_tex_cache[path] = t
	return t


static func chunk_material() -> StandardMaterial3D:
	if _s_chunk_mat == null:
		_s_chunk_mat = StandardMaterial3D.new()
		_s_chunk_mat.albedo_color = Color(0.8, 0.86, 0.94)
		_s_chunk_mat.vertex_color_use_as_albedo = true
		_s_chunk_mat.albedo_texture = tex_cached(DEBRIS_TEX)
		_s_chunk_mat.uv1_triplanar = true
		_s_chunk_mat.uv1_scale = Vector3.ONE * 1.6
		_s_chunk_mat.roughness = 0.92
		_s_chunk_mat.rim_enabled = true
		_s_chunk_mat.rim = 0.19
	return _s_chunk_mat


## Облегчённые варианты глыб, по 300 треугольников, диаметр около метра.
static func chunk_meshes() -> Array[Mesh]:
	return _s_chunk_meshes


## Брызги у фронта (материалы общие)
static func make_spray() -> GPUParticles3D:
	if _s_spray_draw == null:
		var tmp := FX.particles(Color(0.96, 0.98, 1.0, 0.85), 160, 1.1, 0.112, 5.0, 12.0, Vector3(0, -15.5, 0), 21.0, false)
		_s_spray_draw = tmp.draw_pass_1
		_s_spray_proc = tmp.process_material as ParticleProcessMaterial
		tmp.free()
	var p := GPUParticles3D.new()
	p.amount = 160
	p.lifetime = 1.1
	p.one_shot = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 450.0
	p.process_material = _s_spray_proc.duplicate()
	p.draw_pass_1 = _s_spray_draw
	return p


## Прогрев: всё, чем рисуется лавина, один раз показать камере (при загрузке уровня).
## Возвращает узел — через пару кадров его удаляют.
static func prewarm_node() -> Node3D:
	var root := Node3D.new()
	root.name = "AvalanchePrewarm"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	var b := MeshInstance3D.new()
	b.mesh = quad
	b.material_override = body_material()
	root.add_child(b)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.02), Vector3.ZERO))
	mm.set_instance_custom_data(0, Color(0.01, 0.5, 0.0, 1.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = puff_material()
	root.add_child(mmi)
	var c := MeshInstance3D.new()
	c.mesh = chunk_meshes()[0]
	c.material_override = chunk_material()
	c.scale = Vector3.ONE * 0.02
	root.add_child(c)
	var sp := make_spray()
	FX.set_box(sp, Vector3.ONE)
	sp.scale = Vector3.ONE * 0.01
	root.add_child(sp)
	sp.set_deferred("emitting", true)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.22, 0.3, 0.42)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cr := MeshInstance3D.new()
	cr.mesh = quad
	cr.material_override = cm
	root.add_child(cr)
	return root
