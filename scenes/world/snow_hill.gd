extends Node3D
## Снежная гора (шаги 139–142, вместо Ледяного каньона).
##
##  * Подъёмник-«турник» над пропастью: на настиле держи E — висишь на перекладине, несёт на вершину.
##  * Вершина (300 м): стойка сноубордов (E — взять доску), стартовые ворота.
##  * Склон горы на всю ширину в густом лесу; по нему — трасса-серпантин (snow_hill_layout.gd):
##    разгон и трамплин → траверс через лес (ёлки и брёвна прямо на трассе) → шпилька → длинный лесной
##    траверс → шпилька → погоня глыб за одним райдером →
##    шпилька → трамплины → финиш. С трассы можно уйти в лес и катиться напрямик.
##  * Сноуборд (climb 51): A/D — повороты, S — тормоз, W — присесть/разогнаться, Пробел — прыжок;
##    в воздухе A/D — вращение, W — захват. На скорости важен угол приземления.
##    Урон от ствола зависит от силы удара. Слетевшую доску можно подобрать (E).
##
## Рельеф — terrain._hill_height → HILL.hill_y.

const L := preload("res://scenes/world/snow_hill_layout.gd")
const SFX := preload("res://scripts/sfx.gd")
const CHECKPOINT := preload("res://scenes/world/checkpoint.gd")
const TOW_V := 11.5                 ## скорость троса, м/с (под увеличенную высоту подъёмника)
const BOARD_G := 9.8 * 2.0          ## тяжесть на доске (шаг 142: быстрее)
const MAX_V := 38.0
const SPIN_V := 5.6                 ## рад/с — вращение в воздухе

var _ter: Node
var _tow_len := 1.0
var _lift: AlpineLift
var _rider_bars: Array[MeshInstance3D] = []
var _hud: CanvasLayer
var _hud_speed: Label
var _hud_trick: Label
var _trick_t := 0.0
var _lift_status: Label
var _lift_progress: ProgressBar
var _hint: Label
var _hint_t := 0.0
var _rack_pos := Vector3.ZERO
var _spray: Dictionary = {}          ## игрок → CPUParticles3D
var _puff_mesh: QuadMesh
var _puff_curve: Curve
var _puff_ramp: Gradient
var _snow_mat: StandardMaterial3D
var _board_mesh: ArrayMesh
## гигантские преследующие глыбы после леса (автопилот гонится до BOULDER_LOCK_GAP, затем блокирует курс)
const BALLS := 5
const BALL_STRIDE := 8  # активность, XZ, радиус, отсечка, скорость XZ, номер запуска
const BALL_RADIUS := 0.94
const BALL_CHASE := 520.0            ## максимальная длина преследования, м
const BOULDER_LOCK_GAP := 6.0        ## за столько метров до райдера автопилот глыбы отключается (можно увернуться в последний миг!)
var _balls: Array = []               ## [{on, s, lat, r, v, run, locked, wx, wz, vx, vz, tx, tz, dodged, tpid}]
var _ball_nodes: Array = []          ## [AnimatableBody3D, MeshInstance3D, CollisionShape3D, CPUParticles3D]
var _ball_hit_cd := {}  # защита от двух глыб за один удар
var _ball_spawn_t := 0.0
var _ball_send_t := 0.0
var _chase_pid := 0
var _sync_tail := 0.0
var _active_balls := false
## брошенные доски (слетели при ударе): id → RigidBody3D
var _loose := {}
var _loose_n := 0
var _last_s := 0.0                   ## для тестов
var _env: Environment
var _base_fog := 0.0065
var _fog_k := 0.0
var _hill_camera: Camera3D
var _original_far := 0.0


func _ready() -> void:
	add_to_group("snow_hill")
	# шаг 144: перекладины райдеров ставлю ПОСЛЕ вида от 1-го лица (он двигает тело и камеру в кадре) — не дёргаются
	process_priority = 100
	_ter = get_tree().get_first_node_in_group("terrain")
	var we := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		_env = we.environment
		_base_fog = _env.fog_density
	_snow_mat = StandardMaterial3D.new()
	_snow_mat.albedo_color = Color(0.93, 0.96, 1.0)
	_snow_mat.roughness = 0.9
	_build_tow()
	var cd := Node3D.new()
	cd.set_script(preload("res://scenes/world/chasm_decor.gd"))
	cd.name = "ChasmDecor"
	add_child(cd)
	_build_chasm_bottom()
	_build_top()
	_build_course()
	_build_chase()
	_build_forest()
	_build_kickers()
	_build_balls()
	_build_hud()
	_checkpoints()


func _checkpoints() -> void:
	var b := L.lift_bottom()
	var fin := L.at(L.finish_s() + 12.0)
	var list := [[Vector3(b.x - 10.0, 0.0, b.z + 3.0), Vector3(22.0, 8.0, 12.0), "Пропасть", "Контрольная точка у подъёмника"],
		[Vector3(6.0, 0.0, -33.0), Vector3(36.0, 8.0, 22.0), "Вершина Снежной горы", "Контрольная точка — сноуборды у стойки"],
		[Vector3(fin.x, 0.0, fin.y), Vector3(50.0, 8.0, 24.0), "Выкат", "Контрольная точка — спуск позади"]]
	for cp in list:
		var a := Area3D.new()
		a.set_script(CHECKPOINT)
		a.name = "HillCheckpoint_%d" % int(cp[0].z)
		a.set("size", cp[1])
		a.set("title", cp[2])
		a.set("subtitle", cp[3])
		a.set("respawn_offset", Vector3(0.0, 0.6, 0.0))
		a.position = cp[0]
		add_child(a)


## Точка трассы: длина пути s, смещение поперёк d (+ вправо по ходу), на высоте рельефа
func _pt(s: float, d := 0.0) -> Vector3:
	var p := L.at(s)
	var t := L.dir(s)
	var q := p + Vector2(-t.y, t.x) * d
	return Vector3(q.x, _h(q.x, q.y), q.y)


## Направление трассы (в мире) на длине s
func _fw(s: float) -> Vector3:
	var t := L.dir(s)
	return Vector3(t.x, 0.0, t.y)


func _h(x: float, z: float) -> float:
	return _ter.height_at(x, z) if _ter else 0.0


func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _cyl(r: float, hgt: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = hgt
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = m
	return mi


func _box(sz: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = m
	return mi


## Отрезок-цилиндр между двумя точками
func _rod(a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var mi := _cyl(r, a.distance_to(b), m)
	add_child(mi)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return mi


func _sign(at: Vector3, text: String, col: Color, size := 30) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = size
	lb.outline_size = 8
	lb.modulate = col
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(lb)
	lb.global_position = at + Vector3.UP * 2.6
	var post := _cyl(0.06, 1.8, _mat(Color(0.35, 0.3, 0.25)))
	add_child(post)
	post.global_position = at + Vector3.UP * 0.9


# ---------------------------------------------------------------------------
#  Подъёмник-«турник» (шаг 140): трос над пропастью, на нём — перекладины. Держишь E — висишь
#  на перекладине, тебя несёт на вершину. Отпустил над пропастью — падаешь.
#  Трос: вверх — x = LIFT_X, обратно — на 3 м в стороне. Опоры: в пропасти и на краю вершины.
# ---------------------------------------------------------------------------

const AlpineLift := preload("res://scenes/world/alpine_lift.gd")
const LANE := AlpineLift.LANE
var _tower_ks := L.cable_tower_ks()
var _tow_loop: AudioStreamPlayer3D   ## гул каната под подъёмником
var _tow_wind_fx: GPUParticles3D     ## позёмка и порывы ветра на подъёме

func _cable(k: float, lane: float) -> Vector3:
	return _lift.point(k) + Vector3(lane * LANE, 0.0, 0.0)


## Цилиндр в SurfaceTool от a до b
static func _st_cyl(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg := 10) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := (u * cos(a0) + v * sin(a0)) * r
		var d1 := (u * cos(a1) + v * sin(a1)) * r
		_quad(st, a + d0, b + d0, b + d1, a + d1, col)
		_quad(st, a, a + d0, a + d1, a + d1, col)
		_quad(st, b, b + d1, b + d0, b + d0, col)


func _build_tow() -> void:
	_tow_len = L.cable_len()
	_lift = AlpineLift.new()
	_lift.name = "Northline"
	add_child(_lift)
	_lift.build(_ter)
	for upper in [false, true]:
		var station := L.lift_top() if upper else L.lift_bottom()
		var direction := -1.0 if upper else 1.0
		# Ветрозащита за пределами подхода к платформе.
		for side in [-1, 1]:
			for j in 5:
				var x: float = station.x + 1.5 + side * (13.5 + 2.8 * j)
				var z := station.z + direction * (2.1 + sin(float(j) * 2.2) * 3.0)
				var q := Vector3(x, _h(x, z), z)
				_tree(PINES[(j + side + 1) % PINES.size()], q, 2.2 + 0.45 * (j % 3), j * 2.37)


func _build_chasm_bottom() -> void:
	var sx := 12.0
	var sz := 110.0
	var sy := _h(sx, sz)
	_sign(Vector3(sx, sy, sz), "ДНО ПРОПАСТИ\nТропа наверх → по маячкам на восток", Color(0.7, 0.95, 1.0))
	var wl := OmniLight3D.new()
	wl.light_color = Color(1.0, 0.72, 0.35)
	wl.light_energy = 2.0
	wl.omni_range = 20.0
	wl.shadow_enabled = false
	wl.position = Vector3(sx, sy + 2.6, sz)
	add_child(wl)
	var pts: Array[Vector2] = []
	for i in 5:
		var u := float(i + 1) / 5.0
		pts.append(Vector2(24.0, 110.0).lerp(L.ASCENT_A, u))
	for j in range(1, 9):
		var t := float(j) / 8.0
		pts.append(L.ASCENT_A.lerp(L.ASCENT_B, t))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.08
	pole.bottom_radius = 0.1
	pole.height = 2.6
	pole.radial_segments = 6
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.48, 0.08)
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.45, 0.08)
	bm.emission_energy_multiplier = 2.2
	bm.roughness = 0.5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pole
	mm.instance_count = pts.size()
	for i in pts.size():
		var q: Vector2 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(q.x, _h(q.x, q.y) + 1.2, q.y)))
	var b_mmi := MultiMeshInstance3D.new()
	b_mmi.multimesh = mm
	b_mmi.material_override = bm
	b_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b_mmi.visibility_range_end = 260.0
	b_mmi.name = "ChasmTrailBeacons"
	add_child(b_mmi)


# ---------------------------------------------------------------------------
#  Вершина: стойка сноубордов, ворота; трасса: вешки, гребень, финиш
# ---------------------------------------------------------------------------

func board_mesh() -> ArrayMesh:
	if _board_mesh != null:
		return _board_mesh
	_board_mesh = make_board_mesh()
	return _board_mesh


## Доска 1.6 × 0.3 м: середина плоская, носы загнуты; сверху — тёмная с оранжевыми полосами, скользяк светлый
static func make_board_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 24
	var ln := 1.6
	var w := 0.3
	var th := 0.03
	var pts: Array[Vector3] = []
	for i in nx + 1:
		var u := float(i) / nx * 2.0 - 1.0          # −1…1 по длине
		var tip := smoothstep(0.76, 1.0, absf(u))
		var hw := w * 0.5 * (1.0 - 0.5 * pow(smoothstep(0.84, 1.0, absf(u)), 2.0)) * (1.0 - 0.06 * (1.0 - absf(u)))
		pts.append(Vector3(u * ln * 0.5, tip * tip * 0.12, hw))
	# шаг 143: яркая доска — синяя, по всей длине белая полоса, нос оранжевый (сразу видно, куда смотрит)
	var top_c := Color(0.08, 0.32, 0.85)
	var lane_c := Color(0.95, 0.97, 1.0)
	var nose_c := Color(1.0, 0.42, 0.05)
	var tail_c := Color(0.05, 0.16, 0.45)
	for i in nx:
		var a := pts[i]
		var b := pts[i + 1]
		var u := (float(i) + 0.5) / nx * 2.0 - 1.0
		var c := top_c
		if u > 0.7:
			c = nose_c
		elif u < -0.76:
			c = tail_c
		# три полосы поперёк: синяя | белая | синяя
		for k in 3:
			var f0: float = [-1.0, -0.28, 0.28][k]
			var f1: float = [-0.28, 0.28, 1.0][k]
			var cc := lane_c if (k == 1 and u > -0.76 and u <= 0.7) else c
			_quad(st, Vector3(a.x, a.y + th, a.z * f0), Vector3(b.x, b.y + th, b.z * f0), Vector3(b.x, b.y + th, b.z * f1), Vector3(a.x, a.y + th, a.z * f1), cc)
		_quad(st, Vector3(a.x, a.y, a.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, -b.z), Vector3(a.x, a.y, -a.z), Color(0.8, 0.82, 0.88))
		for sgn in [-1.0, 1.0]:
			var p0 := Vector3(a.x, a.y, a.z * sgn)
			var p1 := Vector3(b.x, b.y, b.z * sgn)
			_quad(st, p0, p1, p1 + Vector3.UP * th, p0 + Vector3.UP * th, Color(0.75, 0.75, 0.78))
	# торцы носов
	for e in [0, nx]:
		var q: Vector3 = pts[e]
		_quad(st, Vector3(q.x, q.y, -q.z), Vector3(q.x, q.y, q.z), Vector3(q.x, q.y + th, q.z), Vector3(q.x, q.y + th, -q.z), Color(0.75, 0.75, 0.78))
	# крепления: пятка-хайбэк и ремни
	for sx in [-0.27, 0.27]:
		_box_v(st, Vector3(sx, th + 0.02, 0.0), Vector3(0.2, 0.04, 0.26), Color(0.95, 0.5, 0.1))
		_box_v(st, Vector3(sx, th + 0.12, 0.12), Vector3(0.18, 0.2, 0.03), Color(0.2, 0.2, 0.22))
		_box_v(st, Vector3(sx, th + 0.08, -0.03), Vector3(0.21, 0.03, 0.06), Color(0.2, 0.2, 0.22))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


static func _box_v(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
	var h := sz * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	for f in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]:
		_quad(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]], col)


func _build_top() -> void:
	# шаг 143: стойка — прямо перед выходом с подъёмника, на пути к старту
	_rack_pos = Vector3(-5.5, 0.0, -44.0)
	_rack_pos.y = _h(_rack_pos.x, _rack_pos.z)
	var wood := _mat(Color(0.45, 0.3, 0.18))
	var rack := _box(Vector3(4.6, 0.12, 0.6), wood)
	add_child(rack)
	rack.global_position = _rack_pos + Vector3.UP * 1.25
	for sx in [-2.2, 2.2]:
		var leg := _box(Vector3(0.12, 1.3, 0.5), wood)
		add_child(leg)
		leg.global_position = _rack_pos + Vector3(sx, 0.65, 0.0)
	for i in 6:
		var b := MeshInstance3D.new()
		b.mesh = board_mesh()
		add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, 0.12), _rack_pos + Vector3(-1.8 + i * 0.72, 0.85, 0.22))
	# вывеска над стойкой и флажки — видно сразу, как сходишь с подъёмника
	var orange := _mat(Color(1.0, 0.45, 0.08))
	for sx in [-2.6, 2.6]:
		_rod(_rack_pos + Vector3(sx, 0.0, -0.2), _rack_pos + Vector3(sx, 3.6, -0.2), 0.07, orange)
	var banner := _box(Vector3(5.6, 0.8, 0.08), orange)
	add_child(banner)
	banner.global_position = _rack_pos + Vector3(0.0, 3.3, -0.2)
	var bl := Label3D.new()
	bl.text = "СНОУБОРДЫ  ·  E"
	bl.font_size = 72
	bl.outline_size = 10
	add_child(bl)
	bl.global_position = banner.global_position + Vector3(0.0, 0.0, 0.06)
	var bl2 := bl.duplicate() as Label3D
	add_child(bl2)
	bl2.global_position = banner.global_position + Vector3(0.0, 0.0, -0.06)
	bl2.rotation.y = PI
	_sign(_rack_pos + Vector3(-3.8, 0.0, 1.2),
		"СНОУБОРДЫ — E: взять доску\nA/D — повороты, S — тормоз\nW — разогнаться, L — вид\nПробел — прыжок, в воздухе:\nA/D — вращение, W — захват\nE на месте — снять доску", Color(0.6, 0.95, 1.0))


func _build_course() -> void:
	# вешки по краям трассы (оранжевые слева, синие справа)
	var mo := MultiMesh.new()
	var mb := MultiMesh.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.04
	pole.bottom_radius = 0.05
	pole.height = 2.2
	for mm in [mo, mb]:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pole
	var a: Array[Transform3D] = []
	var b: Array[Transform3D] = []
	var s_gate := L.open_end_s() - 16.0
	var fin_s := L.finish_s()
	var s := s_gate
	while s < fin_s:
		var rk := L.ridge_k(s)
		var w := L.half_w(s) - 1.0 if rk < 0.5 else L.RIDGE_HALF - 0.6
		for sd in [-1.0, 1.0]:
			var p := _pt(s, sd * w)
			var t := Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.0)
			if sd < 0.0:
				a.append(t)
			else:
				b.append(t)
		s += 18.0 if rk < 0.5 else 8.0
	mo.instance_count = a.size()
	mb.instance_count = b.size()
	for i in a.size():
		mo.set_instance_transform(i, a[i])
	for i in b.size():
		mb.set_instance_transform(i, b[i])
	for pair in [[mo, Color(1.0, 0.4, 0.05)], [mb, Color(0.15, 0.4, 1.0)]]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = pair[0]
		mi.material_override = _mat(pair[1])
		add_child(mi)
	# ворота въезда в лес в конце открытого склона (хорошо видны сверху со всей чаши)
	var gate_orange := _mat(Color(1.0, 0.42, 0.05))
	var gate_blue := _mat(Color(0.15, 0.4, 1.0))
	for gx in [-20.0, 20.0]:
		var gp := _pt(s_gate, gx)
		_rod(gp, gp + Vector3.UP * 5.2, 0.16, gate_orange if gx < 0.0 else gate_blue)
	var gl := Label3D.new()
	gl.text = "ЛЕСНАЯ ТРАССА ↓"
	gl.font_size = 110
	gl.outline_size = 10
	gl.modulate = Color(1.0, 0.9, 0.45)
	add_child(gl)
	gl.global_position = _pt(s_gate) + Vector3.UP * 4.8
	var gd := _fw(s_gate)
	gl.rotation.y = atan2(-gd.x, -gd.z)
	var gl2 := gl.duplicate() as Label3D
	add_child(gl2)
	gl2.rotation.y = gl.rotation.y + PI
	# таблички (справа и слева от трассы)
	_sign(_pt(L.open_end_s() + 18.0, L.HALF_W + 2.0), "ЛЕС\nДлинная лесная трасса! Ёлки и брёвна прямо на пути.\nОбъезжай (A/D), бревно — перепрыгни (Пробел)", Color(0.7, 1.0, 0.6))
	for i in [2, 3, 4, 5]:
		var sc := L.s_of_corner(i)
		_sign(_pt(sc - 75.0, -(L.HALF_W + 2.0)), "ШПИЛЬКА!\nКрутой поворот — тормози (S)", Color(1.0, 0.6, 0.3))
	var cs := L.chase_range()
	_sign(_pt(cs.x - 15.0, -(L.half_w(cs.x - 15.0) + 2.0)), "ОСТОРОЖНО: ОГРОМНЫЕ ГЛЫБЫ!\nПосле леса сорвались гигантские валуны.\nГлыбы преследуют одного райдера.\nНа последних 6 м уходи в сторону!", Color(1.0, 0.72, 0.25))
	# финиш
	var blue := _mat(Color(0.15, 0.4, 1.0))
	for sx in [-10.0, 10.0]:
		var p2 := _pt(fin_s, sx)
		_rod(p2, p2 + Vector3.UP * 4.6, 0.14, blue)
	var fl := Label3D.new()
	fl.text = "ФИНИШ"
	fl.font_size = 110
	fl.outline_size = 10
	add_child(fl)
	var f0 := _pt(fin_s)
	fl.global_position = f0 + Vector3.UP * 4.4
	var fd := _fw(fin_s)
	fl.rotation.y = atan2(fd.x, fd.z)


# ---------------------------------------------------------------------------
#  Лес. Одноцветные материалы заменены запечёнными оттенками коры,
#  хвои и снега. У каждого вида три варианта геометрии с общей осью ствола.
# ---------------------------------------------------------------------------

const NATURE := "res://assets/hill_nature/"
const PINES := ["spruce", "fir", "scots", "cedar", "young"]
const TRUNKS := { # радиус внизу и высота модели в Blender
	"spruce": Vector2(0.105, 3.55), "fir": Vector2(0.095, 3.86),
	"scots": Vector2(0.092, 3.30), "cedar": Vector2(0.12, 3.76),
	"young": Vector2(0.078, 2.40), "snag": Vector2(0.091, 2.70)
}
const DECOR := ["TreeStump_Snow", "Bush_Snow_1", "Bush_Snow_2", "Rock_Snow_3", "Rock_Snow_6"]
const CHUNK := 104.0
const TREE_RANGES := [0.0, 112.0, 238.0, 610.0]
var _nature := {}
var _chunks := {}


## Мелкий декор и поваленные брёвна.
func _nat(name: String) -> Mesh:
	if _nature.has(name):
		return _nature[name]
	var src: Mesh = load(NATURE + name + ".obj")
	var m := src.duplicate() as Mesh
	for i in m.get_surface_count():
		var sm := src.surface_get_material(i)
		var nm: String = sm.resource_name if sm else ""
		m.surface_set_material(i, _nat_mat(nm))
	_nature[name] = m
	return m


var _nat_mats := {}
func _nat_mat(nm: String) -> Material:
	if _nat_mats.has(nm):
		return _nat_mats[nm]
	var mt := StandardMaterial3D.new()
	match nm:
		"Snow":
			mt.albedo_color = Color(0.9, 0.93, 0.98)
			mt.roughness = 0.85
		"Green":
			mt.albedo_color = Color(0.07, 0.17, 0.1)
			mt.roughness = 0.95
		"Wood":
			mt.albedo_color = Color(0.25, 0.16, 0.1)
			mt.roughness = 0.95
		_:
			mt.albedo_color = Color(0.3, 0.31, 0.35)
			mt.roughness = 0.9
	_nat_mats[nm] = mt
	return mt


func _put(name: String, xf: Transform3D, col_r := 0.0) -> void:
	var key := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
	if not _chunks.has(key):
		_chunks[key] = {}
	var by_model: Dictionary = _chunks[key]
	if not by_model.has(name):
		by_model[name] = []
	by_model[name].append(xf)
	if col_r > 0.0:
		_put_trunk(xf.origin, col_r, 1.1)


var _trunk_body: StaticBody3D


func _put_trunk(base: Vector3, radius: float, height: float) -> void:
	if _trunk_body == null or _trunk_body.get_child_count() >= 64:
		_trunk_body = StaticBody3D.new()
		_trunk_body.add_to_group("hill_tree")
		add_child(_trunk_body)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	_trunk_body.add_child(col)
	col.global_position = base + Vector3.UP * (height * 0.5 - 0.1)


func _tree(name: String, at: Vector3, sc: float, yaw: float) -> void:
	var trunk: Vector2 = TRUNKS[name]
	var base := at + Vector3.DOWN * 0.15
	_put(name, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), base))
	_put_trunk(base, trunk.x * sc, trunk.y * sc * 0.88)


func _near_kicker(s: float) -> bool:
	for k in L.kickers_s():
		if absf(s - float(k)) < 24.0:
			return true
	return false


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14201
	var detail := ShaderMaterial.new()
	detail.shader = preload("res://shaders/alpine_tree.gdshader")
	detail.set_shader_parameter("grain", preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg"))
	var needles := _mat(Color.WHITE, 0.94)
	needles.vertex_color_use_as_albedo = true
	needles.cull_mode = BaseMaterial3D.CULL_DISABLED
	for name in TRUNKS:
		for lod in 3:
			var id := str(name, lod)
			_nature[id] = load("res://assets/alpine_forest/" + id + ".res")
	var open_end := L.open_end_s()
	var c5 := L.s_of_corner(5)
	var fin_s := L.finish_s()
	var x := -2385.0
	while x <= 2385.0:
		var outer := absf(x) > 560.0
		var step := 28.0 if outer else 16.0
		var jit := 12.0 if outer else 6.8
		var z := -44.0
		while z >= L.Z_END + 6.0:
			var px := x + rng.randf_range(-jit, jit)
			var pz := z + rng.randf_range(-jit, jit)
			z -= step
			var glade := rng.randf()
			var pick := rng.randi()
			var sc := rng.randf_range(4.0, 5.8) * (1.18 if outer else 1.0)
			var yaw := rng.randf() * TAU
			var keep := rng.randf()
			if absf(px) > L.side_limit(pz) + 6.0:
				continue                                # крутые внешние скалы
			var dens := L.forest_density(px, pz)
			if dens <= 0.001 or glade > dens * 0.88:
				continue                                # плавный рост плотности (0 → редкие ёлки → огромная тайга → выход к глыбам)
			sc *= lerpf(0.72, 1.0, smoothstep(0.0, 0.75, dens))
			var d := absf(px)
			var s := open_end + 20.0
			if d <= L.FAST_X:
				var nr: Array = L.near(px, pz)
				d = absf(float(nr[0]))
				s = nr[1]
				if s < open_end + 18.0 and d < L.half_w(s) + lerpf(24.0, 14.0, dens):
					continue                                # чистый коридор выезда к лесным воротам сквозь редкое предлесье
				if d < L.half_w(s) + 1.5:
					# на трассе: только в лесной части и редко
					if L.forest_k(s) < 0.5 or keep > 0.2 or _near_kicker(s):
						continue
				elif L.wide_k(s) > 0.3 and d < L.half_w(s) + 8.0:
					continue                                # широкий склон глыб — простор по краям
				if s > fin_s - 30.0 and d < 40.0:
					continue
			var y := _h(px, pz)
			var model: String = PINES[pick % PINES.size()]
			if pick % 11 == 0:
				model = "snag"
			elif absf(px) <= L.FAST_X and d < L.half_w(s) + 4.0:
				model = PINES[2 + pick % 2]  # на полотне только высокие кроны
			_tree(model, Vector3(px, y, pz), sc, yaw)
		x += step
	# по краям трассы в лесу — пни, кусты, камни (плавно начинаются у входа и тянутся по всему лесу)
	var s2 := open_end - 55.0
	while s2 < c5 + 30.0:
		var edge_p := lerpf(0.15, 0.44, smoothstep(open_end - 55.0, open_end + 85.0, s2))
		for sd in [-1.0, 1.0]:
			if rng.randf() < edge_p:
				var q := _pt(s2 + rng.randf_range(-6.0, 6.0), sd * (L.half_w(s2) + rng.randf_range(1.5, 6.0)))
				var dn: String = DECOR[rng.randi() % DECOR.size()]
				var dsc := rng.randf_range(1.2, 2.0)
				_put(dn, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * dsc), q + Vector3.DOWN * 0.1),
					0.0 if dn.begins_with("Bush") else 0.5 * dsc)
		s2 += 18.0
	# поваленные брёвна поперёк лесной трассы (перепрыгни — Пробел, или объедь)
	var corners_f := [L.s_of_corner(2), L.s_of_corner(3), L.s_of_corner(4), c5]
	for li in 22:
		var ls := lerpf(open_end + 55.0, c5 - 45.0, float(li) / 21.0)
		var near_turn := false
		for cs in corners_f:
			if absf(ls - float(cs)) < 45.0:
				near_turn = true
				break
		if near_turn:
			continue
		var dd := rng.randf_range(-13.0, 13.0)
		var q2 := _pt(ls, dd)
		var t := L.dir(ls)
		var lyaw := atan2(-t.y, t.x) + rng.randf_range(-0.3, 0.3)
		var lsc := rng.randf_range(2.0, 2.6)
		_put("WoodLog_Snow", Transform3D(Basis(Vector3.UP, lyaw).scaled(Vector3(lsc, 1.3, lsc)), q2 + Vector3.DOWN * 0.15))
		var body := StaticBody3D.new()
		body.add_to_group("hill_tree")
		body.set_meta("log", true)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6 * lsc, 0.6, 2.3 * lsc)
		cs.shape = bs
		body.add_child(cs)
		add_child(body)
		body.global_transform = Transform3D(Basis(Vector3.UP, lyaw), q2 + Vector3.UP * 0.2)
	# Небольшие секции: возле игрока всегда детальная модель. Для всех
	# дистанций одной группы один центр, без зазора при смене детализации.
	for key in _chunks:
		var center := Vector3((key.x + 0.5) * CHUNK, 0.0, (key.y + 0.5) * CHUNK)
		center.y = _h(center.x, center.z)
		var groups: Dictionary = _chunks[key]
		for name in groups:
			var arr: Array = groups[name]
			if not TRUNKS.has(name):
				var decor := _mm(_nat(name), arr, center)
				decor.visibility_range_end = 145.0
				continue
			for lod in 3:
				var mi := _mm(_nature[str(name, lod)], arr, center)
				mi.material_override = detail if lod == 0 else needles
				mi.visibility_range_begin = TREE_RANGES[lod]
				mi.visibility_range_end = TREE_RANGES[lod + 1]
				if lod > 0:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chunks.clear()


func _mm(mesh: Mesh, arr: Array, center: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = arr.size()
	for i in arr.size():
		var xf: Transform3D = arr[i]
		mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - center))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
	mi.global_position = center
	return mi


# ---------------------------------------------------------------------------
#  Трамплины: вал из снега поперёк трассы, крутизна у кромки ~30°, синяя кромка
# ---------------------------------------------------------------------------

func _build_kickers() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.97, 1.0)
	m.roughness = 0.85
	var tex = load("res://assets/avalanche/snow_debris_color.jpg") if ResourceLoader.exists("res://assets/avalanche/snow_debris_color.jpg") else null
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.3, 0.3, 0.3)
	var ramps := [Vector2(L.chase_range().x + 707.0, 0.0), Vector2(L.chase_range().x + 1337.0, -6.0)]
	for kz in L.kickers_s():
		ramps.append(Vector2(kz, 0))
	for location in ramps:
		var s0: float = location.x
		var lane: float = location.y
		var small := s0 < L.chase_range().y
		var hgt := 1.65 if small else 2.6
		var ln := 8.0 if small else 7.5
		var half := 6.0 if small else 4.5
		var nu := 10
		var nv := 4
		var verts := PackedVector3Array()
		var idx := PackedInt32Array()
		for i in nu + 1:
			var u := float(i) / nu
			var prof := hgt * pow(u, 1.7)
			for j in nv + 1:
				var v := float(j) / nv * 2.0 - 1.0
				var edge := 1.0 - pow(absf(v), 6.0)
				var p := _pt(s0 - ln * 0.5 + u * ln, lane + v * half)
				verts.append(p + Vector3.UP * (prof * edge - 0.05))
		for i in nu:
			for j in nv:
				var a := i * (nv + 1) + j
				var b := a + 1
				var c := a + nv + 1
				var d := c + 1
				idx.append_array(PackedInt32Array([a, c, b, b, c, d]))
		var base := verts.size()
		var fwd := _fw(s0)
		for j in nv + 1:
			var tv: Vector3 = verts[nu * (nv + 1) + j]
			var bp := tv + fwd * 0.4
			verts.append(Vector3(bp.x, _h(bp.x, bp.z) - 0.3, bp.z))
		for j in nv:
			var a2 := nu * (nv + 1) + j
			idx.append_array(PackedInt32Array([a2, base + j, a2 + 1, a2 + 1, base + j, base + j + 1]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_INDEX] = idx
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_normals()
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)
		# синяя полоса по кромке
		var lip_c := _pt(s0 + ln * 0.5 - 0.12, lane)
		var lip := _box(Vector3(half * 2.0 - 0.6, 0.06, 0.25), _mat(Color(0.1, 0.35, 0.95)))
		add_child(lip)
		lip.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), lip_c + Vector3.UP * (hgt - 0.02))
		for sd in [-1.0, 1.0]:
			var fp := _pt(s0 + ln * 0.5, lane + sd * (half + 0.6))
			_rod(fp, fp + Vector3.UP * 2.0, 0.05, _mat(Color(1.0, 0.85, 0.1)))


# ---------------------------------------------------------------------------
#  Одна цель на всю погоню. После отсечки глыба движется по инерции.
# ---------------------------------------------------------------------------

const BOULDER_MODELS := [
	preload("res://assets/hill_chase/basalt.res"),
	preload("res://assets/hill_chase/shale.res"),
	preload("res://assets/hill_chase/gneiss.res"),
]
const ROCK_TEX := "res://assets/lake_boulders/rock_boulder_cracked/textures/rock_boulder_cracked_"


func _ensure_puff_res() -> void:
	if _puff_mesh != null:
		return
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.38, Color(1.0, 1.0, 1.0, 0.72))
	g.add_point(0.72, Color(1.0, 1.0, 1.0, 0.18))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.albedo_texture = tex
	pmat.albedo_color = Color(0.95, 0.97, 1.0, 0.85)
	pmat.vertex_color_use_as_albedo = true
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pmat.billboard_keep_scale = true
	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(1.0, 1.0)
	_puff_mesh.material = pmat
	_puff_curve = Curve.new()
	_puff_curve.add_point(Vector2(0.0, 0.35))
	_puff_curve.add_point(Vector2(0.32, 1.0))
	_puff_curve.add_point(Vector2(1.0, 1.55))
	_puff_ramp = Gradient.new()
	_puff_ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.15))
	_puff_ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_puff_ramp.add_point(0.16, Color(1.0, 1.0, 1.0, 0.85))


func _crag_material(rolling: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/snow_boulder.gdshader")
	mat.set_shader_parameter("albedo_tex", preload(ROCK_TEX + "diff_2k.jpg"))
	mat.set_shader_parameter("normal_tex", preload(ROCK_TEX + "nor_gl_2k.jpg"))
	mat.set_shader_parameter("rough_tex", preload(ROCK_TEX + "rough_2k.jpg"))
	mat.set_shader_parameter("rough_channel", 0)
	mat.set_shader_parameter("rolling", rolling)
	mat.set_shader_parameter("snow_amount", 0.68)
	mat.set_shader_parameter("tint", Color(0.63, 0.73, 0.84))
	mat.set_shader_parameter("carved", true)
	mat.set_shader_parameter("uv_scale", 2.0)
	return mat


# Низкие снегозадержатели, двухцветные флаги и скальные выходы.
# Локальная ось X направлена поперёк трассы, +Z — в сторону подъёма.
func _course_marker(barrier: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.012, 0.038, 0.084)
	var orange := Color(0.94, 0.075, 0.009)
	var snow := Color("eff9ff")
	if barrier:
		for x in [-3.6, 0.0, 3.6]:
			_box_v(st, Vector3(x, 0.24, 0), Vector3(0.24, 1.0, 0.42), steel)
		for y in [0.19, 0.51]:
			_box_v(st, Vector3(0, y, 0.15), Vector3(8.0, 0.27, 0.21), orange)
			for i in 12:
				var p := Vector3(-3.95 + i * 0.66, y - 0.135, 0.26)
				var u := Vector3(0.26, 0, 0)
				var v := Vector3(0.18, 0.27, 0)
				_quad(st, p, p + v, p + v + u, p + u, snow)
		_box_v(st, Vector3(0, 0.7, 0.12), Vector3(8.06, 0.12, 0.37), snow)
	else:
		_st_cyl(st, Vector3.DOWN * 0.4, Vector3.UP * 5.5, 0.085, steel, 6)
		for i in 3:
			_st_cyl(st, Vector3.UP * (0.6 + i), Vector3.UP * (1.1 + i), 0.09, orange, 6)
		# Вырез на свободной кромке и белая стрелка.
		var a := Vector3(0, 3.5, 0)
		var b := Vector3(0, 5.5, 0)
		var tip := Vector3(1.63, 4.3, 0.22)
		_quad(st, a, b, Vector3(2.4, 5.26, 0.32), tip, orange)
		_quad(st, a, tip, Vector3(2.4, 3.22, 0.32), a, orange)
		for face in [-0.025, 0.025]:
			for side in [-1, 1]:
				var q := Vector3(0.9, 4.48, 0.122 + face)
				var u := Vector3(0.42, 0, 0.057)
				var v := Vector3(-0.5, side * 0.59, -0.068)
				_quad(st, q, q + u, q + u + v, q + v, snow)
	st.generate_normals()
	var mat := _mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


# Растяжки перед сериями барьеров. Под провисом свободны 7 метров.
func _pennants() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var navy := Color(0.012, 0.034, 0.07)
	var red := Color(0.98, 0.075, 0.008)
	for x in [-22.0, 22.0]:
		_st_cyl(st, Vector3(x, -1, 0), Vector3(x, 10.1, 0), 0.14, navy, 6)
		for y in [0, 2, 4, 6, 8]:
			_st_cyl(st, Vector3(x, y, 0), Vector3(x, y + 1, 0), 0.15, red, 6)
	var prev := Vector3(-22, 10, 0)
	for i in range(1, 33):
		var u := i / 16.0 - 1.0
		var q := Vector3(u * 22, 8.0 + 2.0 * u * u, 0)
		_quad(st, prev, q, q + Vector3.UP * 0.052, prev + Vector3.UP * 0.052, navy)
		var tip := prev.lerp(q, 0.5) + Vector3(0.22, -1.0, -0.35)
		_quad(st, prev, prev.lerp(q, 0.85), tip, tip, [navy, red, Color.WHITE, red][i % 4])
		prev = q
	st.generate_normals()
	var mat := _mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


# Невысокие связки брёвен с открытыми спилами и сигнальными ремнями.
func _timber_stack() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var mid := Vector3(0, 0.56 if i == 2 else 0.17, [0.23, -0.23, 0.0][i])
		var offset := Vector3.RIGHT * (3.9 - i * 0.12)
		_st_cyl(st, mid - offset, mid + offset, 0.22, Color(0.16, 0.07, 0.032), 9)
		for side in [-1, 1]:
			var end: Vector3 = mid + side * offset
			_st_cyl(st, end, end + Vector3.RIGHT * 0.02 * side, 0.185, Color(0.78, 0.45, 0.2), 9)
			var strap: Vector3 = mid + Vector3.RIGHT * side * 2.86
			_st_cyl(st, strap - Vector3.RIGHT * 0.1, strap + Vector3.RIGHT * 0.1, 0.23, Color(1.0, 0.16, 0.01), 9)
	_box_v(st, Vector3(0, 0.77, 0), Vector3(7.32, 0.09, 0.32), Color(0.83, 0.94, 1.0))
	st.generate_normals()
	var mat := _mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


# Стрелки на внешнем краю каждой шпильки.
func _turn_marker() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.012, 0.026, 0.06)
	for x in [-2.4, 2.4]:
		_box_v(st, Vector3(x, 1.7, 0), Vector3(0.18, 5.2, 0.24), steel)
	_box_v(st, Vector3(0, 3.2, 0), Vector3(7.0, 2.8, 0.23), steel)
	_box_v(st, Vector3(0, 4.66, 0), Vector3(7.1, 0.16, 0.37), Color.WHITE)
	for i in 3:
		for side in [-1.0, 1.0]:
			var q := Vector3(-2.2 + i * 2.06, 3.2, 0.14)
			var u := Vector3.RIGHT * 0.82
			var v := Vector3(-0.88, 1.12 * side, 0)
			_quad(st, q, q + u, q + u + v, q + v, Color(1.0, 0.34, 0.015))
	st.generate_normals()
	var mat := _mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


# [метры от входа, поперечные смещения, брёвна вместо ограждения].
# Места в 720 и 1350 м можно взять с трамплина. Все ряды имеют объезд.
const CHASE_ROWS := [
	[92, [-12], false], [174, [8], true], [257, [-4, -12], false], [335, [5], false],
	[566, [-10, 10], true], [642, [1, 9], false], [720, [0], false],
	[810, [-8, -16], true], [913, [6, 14], false],
	[1172, [-4, 12], false], [1255, [3, 11], true], [1350, [-6], true],
	[1440, [0, -8], false], [1524, [-12, 9], false],
	[1766, [-7, 7], true], [1852, [0, 8], false], [1930, [-13, -5], true], [2000, [4, 12], false],
]


func _turn_side(s: float) -> float:
	return signf(L.dir(s - 42.0).cross(L.dir(s + 42.0)))


func _build_chase() -> void:
	var cr := L.chase_range()
	var turns := L.chase_turns()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5729
	var flags := []
	var fences := []
	var timber := []
	var arrows := []
	var gates := []
	var rocks := []
	var rock_body := StaticBody3D.new()
	add_child(rock_body)
	var foot := StaticBody3D.new()
	foot.add_to_group("hill_tree")
	foot.set_meta("log", true)
	add_child(foot)
	var shape := BoxShape3D.new()
	shape.size = Vector3(8.0, 0.8, 0.48)
	var log_shape := BoxShape3D.new()
	log_shape.size = Vector3(7.75, 0.82, 0.86)
	for row in CHASE_ROWS:
		var s: float = cr.x + row[0]
		var fw := _fw(s)
		var basis := Basis(fw.cross(Vector3.UP), Vector3.UP, -fw)
		if row[0] in [92, 566, 1172, 1766]:
			gates.append(Transform3D(basis, _pt(s - 38.0)))
		for offset in row[1]:
			var d := float(offset)
			var xf := Transform3D(basis, _pt(s, d))
			if row[2]:
				timber.append(xf)
			else:
				fences.append(xf)
			var col := CollisionShape3D.new()
			col.shape = log_shape if row[2] else shape
			foot.add_child(col)
			col.global_transform = xf.translated_local(Vector3(0, 0.38, 0 if row[2] else 0.08))
			var side := 1.0 if d >= 0.0 else -1.0
			if not row[1].has(int(d + side * 8.0)):
				var flag := basis.rotated(Vector3.UP, PI if side > 0 else 0.0)
				flags.append(Transform3D(flag.scaled(Vector3.ONE * 0.62), _pt(s, d + side * 4.1)))
	for i in turns.size():
		var side := _turn_side(turns[i])
		for dist in [-59.0, -33.0, -7.0, 22.0, 50.0]:
			var s: float = turns[i] + dist
			var fw := _fw(s)
			var sign_pos := _pt(s, -side * 38.0)
			var basis := Basis(fw.cross(Vector3.UP), Vector3.UP, -fw).rotated(Vector3.UP, side * 0.64)
			arrows.append(Transform3D(basis * Basis.from_scale(Vector3(side, 1, 1)), sign_pos))
			# Ширина панели выше головы, опоры по краям.
			for dx in [-2.4, 2.4]:
				_put_trunk(sign_pos + basis.x * dx, 0.13, 4.4)
	# Небольшие группы у краёв чередуются со свободными выездами.
	# Ближайшие стволы в 26 м от оси, оставляем место для объезда.
	for stand in [[128, -1], [215, 1], [317, -1], [602, 1], [767, -1], [875, 1],
			[1206, -1], [1296, 1], [1412, -1], [1490, 1], [1812, -1], [1890, 1], [1970, -1]]:
		var s0: float = cr.x + stand[0]
		var side := float(stand[1])
		for j in 4:
			var q := _pt(s0 + j * 5.5, side * [31.0, 26.0, 34.0, 29.0][j])
			var species: String = ["young", "scots", "fir", "spruce"][j]
			_tree(species, q, rng.randf_range(3.0, 4.1), rng.randf() * TAU)
	var s := cr.x
	while s < cr.y:
		var fw := _fw(s)
		for side in [-1.0, 1.0]:
			# Не загромождаем внутренние радиусы разворотов.
			var inside := false
			for i in turns.size():
				if absf(s - turns[i]) < 115.0 and side == _turn_side(turns[i]):
					inside = true
			if inside:
				continue
			var edge := L.half_w(s)
			var basis := Basis(fw.cross(Vector3.UP), Vector3.UP, -fw)
			flags.append(Transform3D(basis.rotated(Vector3.UP, PI if side > 0 else 0.0), _pt(s, side * (edge - 3.0))))
			if s - cr.x < 55.0 or cr.y - s < 65.0:
				continue
			var ridge := s + rng.randf_range(-15, 15)
			var offset: float = side * (edge + rng.randf_range(9, 23))
			for j in 4:
				var q := _pt(ridge + j * 5.0, offset + rng.randf_range(-4, 4))
				var r := rng.randf_range(2.2, 5.2) if j else rng.randf_range(5.5, 9.0)
				var size := Vector3(r, r * rng.randf_range(0.7, 1.65), r * 0.8)
				if absf(float(L.near(q.x, q.z)[0])) < 31.0 + r:
					continue
				var col := CollisionShape3D.new()
				var sh := SphereShape3D.new()
				sh.radius = r * 0.8
				col.shape = sh
				rock_body.add_child(col)
				col.global_position = q
				rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(size), q + Vector3.DOWN * 0.5))
			for j in 3:
				var q := _pt(ridge - 9.0 - j * 4.0, offset + rng.randf_range(-5, 5))
				var sc := rng.randf_range(2.5, 4.7)
				if absf(float(L.near(q.x, q.z)[0])) > 35.0:
					_tree(PINES[rng.randi() % PINES.size()], q, sc, rng.randf() * TAU)
		s += 54.0
	var center := _pt((cr.x + cr.y) * 0.5)
	_mm(_pennants(), gates, center)
	_mm(_timber_stack(), timber, center)
	_mm(_turn_marker(), arrows, center)
	_mm(_course_marker(true), fences, center)
	_mm(_course_marker(false), flags, center)
	var crags := _mm(preload("res://assets/hill_chase/outcrop.res"), rocks, center)
	crags.material_override = _crag_material(false)
	crags.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_balls() -> void:
	_ensure_puff_res()
	var mat := _crag_material(true)
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	for i in BALLS:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.add_to_group("hill_boulder")
		body.set_meta("ball_idx", i)
		body.collision_layer = 0
		body.collision_mask = 0
		body.visible = false
		add_child(body)
		body.global_position = Vector3(0.0, -900.0, 0.0)
		var mi := MeshInstance3D.new()
		var cs := CollisionShape3D.new()
		mi.mesh = BOULDER_MODELS[i % BOULDER_MODELS.size()]
		mi.material_override = mat
		mi.lod_bias = 0.55
		cs.shape = sphere
		cs.disabled = true
		body.add_child(mi)
		body.add_child(cs)
		var fx := CPUParticles3D.new()
		fx.amount = 24
		fx.lifetime = 0.85
		fx.emitting = false
		fx.local_coords = false
		fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fx.emission_sphere_radius = 2.0
		fx.direction = Vector3(0.0, 0.85, 0.25).normalized()
		fx.spread = 65.0
		fx.initial_velocity_min = 2.0
		fx.initial_velocity_max = 6.5
		fx.gravity = Vector3(0.0, -6.5, 0.0)
		fx.damping_min = 1.2
		fx.damping_max = 2.6
		fx.scale_amount_min = 1.1
		fx.scale_amount_max = 2.1
		fx.scale_amount_curve = _puff_curve
		fx.color_ramp = _puff_ramp
		fx.mesh = _puff_mesh
		body.add_child(fx)
		_ball_nodes.append([body, mi, cs, fx])
		_balls.append({"on": false, "s": 0.0, "lat": 0.0, "r": 3.0, "v": 0.0, "run": 0.0,
			"locked": false, "wx": 0.0, "wz": 0.0, "vx": 0.0, "vz": 0.0, "tx": 0.0, "tz": 0.0, "dodged": false, "tpid": 0, "serial": 0, "contacts": {}, "relative": {}})


## Кто на доске на участке гигантских преследующих глыб: [игрок, s, d, скорость]
func _riders_in_chase(players: Array) -> Array:
	var out := []
	var cr := L.chase_range()
	for d in players:
		if d.is_dead or d.get("snow") == null or d.snow.climb != 51:
			continue
		var p: Vector3 = (d as Node3D).global_position
		if p.z > L.FOREST_END_Z + 80.0 or p.z < L.Z_END - 10.0:
			continue
		var nr: Array = L.near(p.x, p.z)
		var s: float = nr[1]
		if s < cr.x - 25.0 or s > cr.y + 40.0 or absf(float(nr[0])) > L.half_w(s) + 35.0:
			continue
		out.append([d, s, float(nr[0]), Vector3(d.velocity.x, 0.0, d.velocity.z).length()])
	return out


func _chase_target(riders: Array, end: float) -> Array:
	# Пока цель на доске и в зоне, новые участники её не меняют.
	if _chase_pid != 0:
		for row in riders:
			if row[0].peer_id == _chase_pid:
				return row
		_chase_pid = 0
		# Старые глыбы не разворачиваются к следующему игроку.
		for b in _balls:
			if b.on:
				b.locked = true
		_ball_spawn_t = 1.5
	if _ball_spawn_t > 0.0 or riders.is_empty():
		return []
	var candidates := []
	var bots := []
	for row in riders:
		if float(row[1]) >= end - 50.0:
			continue
		if row[0].is_bot and not row[0].controlled:
			bots.append(row)
		else:
			candidates.append(row)
	if candidates.is_empty():
		candidates = bots
	if candidates.is_empty():
		return []
	var target: Array = candidates.pick_random()
	_chase_pid = target[0].peer_id
	return target


func _balls_server(delta: float, players: Array) -> void:
	var riders := _riders_in_chase(players)
	var cr := L.chase_range()
	_ball_spawn_t -= delta
	var tgt := _chase_target(riders, cr.y)
	if tgt.is_empty() and _sync_tail <= 0.0 and not _active_balls:
		return
	if _ball_spawn_t <= 0.0 and not tgt.is_empty() and float(tgt[1]) < cr.y - 50.0:
		for b in _balls:
			if not bool(b["on"]):
				var bs0 := maxf(float(tgt[1]) - 48.0, cr.x - 65.0)
				var bl0 := float(tgt[2])
				var p0 := _pt(bs0, bl0)
				var too_close := false
				for other in players:
					var rp_chk: Vector3 = other.global_position
					if Vector2(p0.x - rp_chk.x, p0.z - rp_chk.z).length() < 16.0:
						too_close = true
						break
				if too_close:
					break
				var f0 := _fw(bs0)
				var v0 := maxf(float(tgt[3]) + 8.0, 20.0)
				_reset_contacts(b, b.serial + 1)
				b["on"] = true
				b["s"] = bs0
				b["lat"] = bl0
				b["r"] = randf_range(2.6, 3.8)
				b["v"] = v0
				b["run"] = 0.0
				b["locked"] = false
				b["dodged"] = false
				b["tpid"] = _chase_pid
				b["wx"] = p0.x
				b["wz"] = p0.z
				b["vx"] = f0.x * v0
				b["vz"] = f0.z * v0
				SFX.play(self, p0 + Vector3.UP * 4.0, "snowslide", 3.5, 0.65)
				break
		_ball_spawn_t = randf_range(2.6, 4.2)
	var active := false
	var fin_z: float = L.at(cr.y + 90.0).y
	for b in _balls:
		if not bool(b["on"]):
			continue
		var wx: float = b["wx"]
		var wz: float = b["wz"]
		var vx: float = b["vx"]
		var vz: float = b["vz"]
		var r: float = b["r"]
		var v: float = b["v"]
		var locked: bool = b["locked"]
		if not locked:
			if not tgt.is_empty() and b.tpid == _chase_pid:
				var tpos: Vector3 = (tgt[0] as Node3D).global_position
				var to_t := Vector2(tpos.x - wx, tpos.z - wz)
				var center_dist := to_t.length()
				var surface_gap := center_dist - r * BALL_RADIUS
				if surface_gap <= BOULDER_LOCK_GAP or float(b["run"]) >= BALL_CHASE:
					# преследование отключается перед целью — дальше глыба летит строго прямо по инерции!
					b["locked"] = true
					locked = true
				else:
					var ds2 := maxf(float(tgt[1]) - float(b["s"]), 0.0)
					var want_v := clampf(float(tgt[3]) + (11.0 if ds2 > 16.0 else 5.5), 18.0, 46.0)
					v = move_toward(v, want_v, 14.0 * delta)
					var cur_dir := Vector2(vx, vz)
					cur_dir = cur_dir.normalized() if cur_dir.length() > 0.1 else Vector2(0.0, -1.0)
					var want_dir := to_t.normalized()
					if center_dist > 32.0:
						# издалека держит курс в сторону цели по склону
						var lead_s := float(tgt[1]) - minf(ds2 * 0.35, 16.0)
						var f := L.dir(lead_s)
						var ad := L.at(lead_s) + Vector2(-f.y, f.x) * float(tgt[2]) - Vector2(wx, wz)
						if ad.length() > 1.0:
							want_dir = ad.normalized()
					var ang_diff := wrapf(want_dir.angle() - cur_dir.angle(), -PI, PI)
					var max_turn := 3.4 * delta
					var new_dir := cur_dir.rotated(clampf(ang_diff, -max_turn, max_turn))
					vx = new_dir.x * v
					vz = new_dir.y * v
					var nr_b: Array = L.near(wx, wz)
					b["s"] = float(nr_b[1])
					b["lat"] = float(nr_b[0])
			else:
				v = move_toward(v, 22.0, 4.0 * delta)
				var nd := Vector2(vx, vz).normalized()
				if nd.length() < 0.1:
					nd = Vector2(0.0, -1.0)
				vx = nd.x * v
				vz = nd.y * v
				if float(b["run"]) >= BALL_CHASE * 0.5:
					b["locked"] = true
		else:
			# после отсечки курс больше не меняется — немного тормозит только через 30+ м
			if float(b["run"]) > BALL_CHASE:
				v = move_toward(v, 16.0, 2.5 * delta)
				var nd2 := Vector2(vx, vz).normalized()
				vx = nd2.x * v
				vz = nd2.y * v
		wx += vx * delta
		wz += vz * delta
		var step_d := Vector2(vx, vz).length() * delta
		b["wx"] = wx
		b["wz"] = wz
		b["vx"] = vx
		b["vz"] = vz
		b["v"] = v
		b["run"] = float(b["run"]) + step_d
		b["r"] = minf(r + 0.08 * delta, 4.4)
		if wz < fin_z or wz < L.Z_END + 18.0 or float(b["run"]) > BALL_CHASE + 160.0:
			b["on"] = false
		else:
			active = true
	# Несколько пустых пакетов после окончания погони на случай потери.
	_active_balls = active
	_sync_tail = 1.0 if active else _sync_tail - delta
	if _sync_tail <= 0.0:
		return
	_ball_send_t -= delta
	if _ball_send_t <= 0.0 and _online():
		_ball_send_t = 1.0 / 15.0
		var pk := PackedFloat32Array()
		for b in _balls:
			pk.append_array(PackedFloat32Array([
				1.0 if bool(b["on"]) else 0.0,
				float(b["wx"]),
				float(b["wz"]),
				float(b["r"]),
				1.0 if bool(b["locked"]) else 0.0,
				float(b.vx), float(b.vz), float(b.serial),
			]))
		_balls_sync.rpc(pk, _chase_pid)


@rpc("authority", "call_remote", "unreliable_ordered")
func _balls_sync(pk: PackedFloat32Array, target_pid: int) -> void:
	_chase_pid = target_pid
	for i in mini(_balls.size(), pk.size() / BALL_STRIDE):
		var b: Dictionary = _balls[i]
		var at := i * BALL_STRIDE
		var on := pk[at] > 0.5
		var pos := Vector2(pk[at + 1], pk[at + 2])
		var serial := int(pk[at + 7])
		if serial != b.serial:
			_reset_contacts(b, serial)
			b.on = false
		if on and (not b.on or pos.distance_squared_to(Vector2(b.wx, b.wz)) > 144.0):
			b.wx = pos.x
			b.wz = pos.y
			b.dodged = false
		b.on = on
		b.tx = pos.x
		b.tz = pos.y
		b.r = pk[at + 3]
		b.locked = pk[at + 4] > 0.5
		b.vx = pk[at + 5]
		b.vz = pk[at + 6]
		b.v = Vector2(b.vx, b.vz).length()
		b.age = 0.0


func _reset_contacts(b: Dictionary, serial: int) -> void:
	b.serial = serial
	b.contacts.clear()
	b.relative.clear()


# В системе координат райдера движется только шар. Сравниваем весь его
# путь за тик с осью капсулы (player.tscn: высота 1.75, радиус 0.54).
static func _swept_contact(a: Vector3, z: Vector3, radius: float) -> bool:
	var reach := radius * BALL_RADIUS + 0.54 + 0.06
	if a.distance_squared_to(z) > 144.0:
		a = z  # телепорт или сетевая коррекция
	if z.length_squared() > (reach + 1.21 + a.distance_to(z)) ** 2:
		return false
	if a.is_equal_approx(z):
		return z.distance_squared_to(Vector3.UP * clampf(z.y, 0.54, 1.21)) <= reach * reach
	var pair := Geometry3D.get_closest_points_between_segments(a, z, Vector3.UP * 0.54, Vector3.UP * 1.21)
	return pair[0].distance_squared_to(pair[1]) <= reach * reach


func _balls_process(delta: float, players: Array) -> void:
	var server := multiplayer.is_server()
	if server:
		_balls_server(delta, players)
	for i in _balls.size():
		var b: Dictionary = _balls[i]
		var nodes: Array = _ball_nodes[i]
		var body: AnimatableBody3D = nodes[0]
		var mi: MeshInstance3D = nodes[1]
		var cs: CollisionShape3D = nodes[2]
		var fx: CPUParticles3D = nodes[3]
		var on: bool = b["on"]
		if not on:
			if body.visible:
				var end_p := body.global_position
				body.visible = false
				fx.emitting = false
				cs.disabled = true
				body.collision_layer = 0
				body.global_position = Vector3(0.0, -900.0, 0.0)
				b["dodged"] = false
				if end_p.y > -500.0:
					SFX.play(self, end_p, "crunch", 2.0, 0.55)
			continue
		if not server:
			# До двух пропущенных обновлений прокатываем глыбу с её
			# серверной скоростью. Коррекцию позиции не учитываем в силе удара.
			b.age += delta
			var step := delta if b.age < 0.2 else 0.0
			var weight := 1.0 - exp(-18.0 * delta)
			b.wx = lerpf(b.wx, b.tx, weight) + b.vx * step
			b.wz = lerpf(b.wz, b.tz, weight) + b.vz * step
			b.tx += b.vx * step
			b.tz += b.vz * step
		var r: float = b["r"]
		var was_off := not body.visible
		var prev := body.global_position
		var wx: float = b["wx"]
		var wz: float = b["wz"]
		var pos := Vector3(wx, _h(wx, wz) + r * 0.9, wz)
		body.global_position = pos
		var mv := Vector3.ZERO if was_off else (pos - prev)
		mv.y = 0.0
		var rot_b := Basis.IDENTITY if was_off else mi.transform.basis.orthonormalized()
		if mv.length() > 0.01 and mv.length() < 8.0:
			var ax := mv.normalized().cross(Vector3.UP).normalized()
			if ax.length() > 0.01:
				rot_b = Basis(ax, -mv.length() / maxf(r * 0.9, 0.5)) * rot_b
		var xf := Transform3D(rot_b.scaled(Vector3.ONE * r), Vector3.ZERO)
		mi.transform = xf
		cs.scale = Vector3.ONE * r
		fx.position = Vector3(0.0, -r * 0.42, 0.0)
		fx.emission_sphere_radius = r * 0.72
		if was_off:
			cs.disabled = false
			body.collision_layer = 1
			body.visible = true
			fx.emitting = true
			b["dodged"] = false
		var mv_dir := Vector3(b.vx, 0.0, b.vz).normalized()
		if mv_dir.length() < 0.1:
			mv_dir = Vector3(0.0, 0.0, -1.0)
		for d in players:
			if not d.is_local or d.is_dead:
				continue
			var id: int = d.get_instance_id()
			var relative: Vector3 = pos - d.global_position
			var last: Vector3 = b.relative.get(id, relative)
			b.relative[id] = relative
			if b.contacts.has(id):
				continue
			if _swept_contact(last, relative, r):
				_boulder_hit(d, b, pos, mv_dir)
			elif d == Network.local_player and bool(b.get("locked", false)) and not bool(b.get("dodged", false)) and int(d.snow.climb) == 51:
				var rel := relative
				rel.y = 0.0
				if rel.dot(mv_dir) > r * 0.6 and rel.length() < r + 7.5:
					b["dodged"] = true
					_trick("Увернулся от глыбы!")


# Вход из проверки пути и из move_and_slide общий: один удар за запуск.
func _boulder_hit(d: Node3D, ball: Dictionary, b_pos: Vector3, mv_dir: Vector3) -> void:
	var id := d.get_instance_id()
	if ball.contacts.has(id) or d.is_dead or d._invuln_timer > 0.0:
		return
	ball.contacts[id] = true
	var now := Engine.get_physics_frames()
	if now < int(_ball_hit_cd.get(id, 0)):
		return
	_ball_hit_cd[id] = now + Engine.physics_ticks_per_second
	var speed: float = ball.v
	var r: float = ball.r
	var horiz_mv := Vector3(mv_dir.x, 0.0, mv_dir.z)
	horiz_mv = horiz_mv.normalized() if horiz_mv.length() > 0.05 else Vector3(0.0, 0.0, -1.0)
	var away := Vector3(d.global_position.x - b_pos.x, 0.0, d.global_position.z - b_pos.z)
	var away_dir := away.normalized() if away.length() > 0.1 else horiz_mv
	# Не оставляем сбитого под катящейся глыбой.
	var lateral := Vector3(-horiz_mv.z, 0.0, horiz_mv.x)
	if lateral.dot(away_dir) < 0.0:
		lateral = -lateral
	var push_dir := (horiz_mv * 0.6 + away_dir * 0.35 + lateral * 0.88).normalized()
	var min_clear := r * 0.95 + 0.65
	if away.length() < min_clear:
		var safe_x := b_pos.x + away_dir.x * min_clear
		var safe_z := b_pos.z + away_dir.z * min_clear
		d.global_position = Vector3(safe_x, maxf(d.global_position.y, _h(safe_x, safe_z) + 0.35), safe_z)
	var launch := push_dir * clampf(maxf(speed * 0.55, 14.0), 14.0, 22.0) + Vector3.UP * 6.5
	if int(d.snow.climb) != 52:
		knock(d, launch, true, true, b_pos)
	else:
		d.velocity = launch
	var hit_pt: Vector3 = d.global_position + Vector3.UP * 0.9
	var damage := clampf(40.0 + r * 4.0 + speed * 0.35, 54.0, 72.0)
	var hp: float = d.health
	d.take_damage(damage, "hit", hit_pt)
	SFX.play(self, hit_pt, "crunch", 3.0, 0.72)
	if d == Network.local_player:
		d.add_shake(0.85)
		say("Удар глыбы! Корпус −%d%%" % roundi(100.0 * (hp - d.health) / d.max_health), 2.5)


# ---------------------------------------------------------------------------
#  HUD
# ---------------------------------------------------------------------------

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_hud_speed = Label.new()
	_hud_speed.add_theme_font_size_override("font_size", 26)
	_hud_speed.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_speed.add_theme_constant_override("outline_size", 6)
	# шаг 143: скорость — внизу справа (посередине внизу теперь видно доску)
	_hud_speed.anchor_left = 1.0
	_hud_speed.anchor_right = 1.0
	_hud_speed.anchor_top = 1.0
	_hud_speed.anchor_bottom = 1.0
	_hud_speed.offset_left = -300.0
	_hud_speed.offset_right = -40.0
	_hud_speed.offset_top = -90.0
	_hud_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_child(_hud_speed)
	_hud_trick = Label.new()
	_hud_trick.add_theme_font_size_override("font_size", 46)
	_hud_trick.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_hud_trick.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_trick.add_theme_constant_override("outline_size", 10)
	_hud_trick.anchor_left = 0.5
	_hud_trick.anchor_right = 0.5
	_hud_trick.anchor_top = 0.3
	_hud_trick.anchor_bottom = 0.3
	_hud_trick.offset_left = -400.0
	_hud_trick.offset_right = 400.0
	_hud_trick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_hud_trick)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -420.0
	_hint.offset_right = 420.0
	_hint.offset_top = -190.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_hint)
	# Индикация подъёма ниже ног, чтобы не перекрывать самого курьера.
	_lift_status = Label.new()
	_lift_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lift_status.offset_left = -290
	_lift_status.offset_right = 290
	_lift_status.offset_top = -76
	_lift_status.offset_bottom = -42
	_lift_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lift_status.add_theme_font_size_override("font_size", 18)
	_lift_status.add_theme_color_override("font_outline_color", Color("102333"))
	_lift_status.add_theme_constant_override("outline_size", 6)
	_lift_status.visible = false
	_hud.add_child(_lift_status)
	_lift_progress = ProgressBar.new()
	_lift_progress.show_percentage = false
	_lift_progress.step = 0.0
	_lift_progress.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lift_progress.offset_left = -192
	_lift_progress.offset_right = 192
	_lift_progress.offset_top = 2
	_lift_progress.offset_bottom = 8
	for style in ["background", "fill"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color("192936") if style == "background" else Color("ffac36")
		panel.set_corner_radius_all(3)
		_lift_progress.add_theme_stylebox_override(style, panel)
	_lift_status.add_child(_lift_progress)


func _trick(txt: String) -> void:
	_hud_trick.text = txt
	_trick_t = 1.8


func say(txt: String, t := 0.3) -> void:
	_hint.text = txt
	_hint_t = t


# ---------------------------------------------------------------------------
#  Каждый кадр
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_update_loose(delta)
	var players := get_tree().get_nodes_in_group("player")
	_lift.advance(delta * TOW_V, players)
	_balls_process(delta, players)
	var me: Node3D = Network.local_player
	for d in players:
		if not d.is_local or d.is_dead or d.get("snow") == null:
			continue
		if d.global_position.z > L.Z_FOOT + 30.0 or d.global_position.z < L.Z_END - 20.0:
			continue
		_local_player(d, d == me)
	_catch_up_bots()


## Перекладины тех, кто висит на подъёмнике. Ставлю каждый кадр отрисовки по ТЕЛУ (оно плавно сглажено
## между кадрами физики): руки и перекладина не «разъезжаются» — от 1-го лица ничего не дёргается
func _rider_bars_update() -> void:
	var n := 0
	for d2 in get_tree().get_nodes_in_group("player"):
		if d2.get("snow") != null and int(d2.snow.mpose) == 50:
			if n >= _rider_bars.size():
				_rider_bars.append(_lift.new_handle())
			var grip: Transform3D = d2.tow_grip_frame()
			var bar2 := _rider_bars[n]
			bar2.visible = true
			_lift.place_rider(bar2, grip, d2.snow.mpose_dir.z < 0.0)
			n += 1
	for i in range(n, _rider_bars.size()):
		_rider_bars[i].visible = false
	var loc := Network.local_player
	if loc == null or not is_instance_valid(loc) or int(loc.snow.mpose) != 50:
		_stop_tow_fx()


# В лесу на 630 м остаётся менее 2% контраста. При разворотах не
# отправляем на отрисовку соседние локации за несколько километров.
func _update_camera_range(cam: Camera3D) -> void:
	if cam == _hill_camera:
		return
	if is_instance_valid(_hill_camera):
		_hill_camera.far = _original_far
	_hill_camera = cam
	if cam:
		_original_far = cam.far
		cam.far = minf(_original_far, 630.0)


func _exit_tree() -> void:
	_update_camera_range(null)


func _process(delta: float) -> void:
	_rider_bars_update()
	_trick_t -= delta
	_hud_trick.visible = _trick_t > 0.0
	if _trick_t > 0.0:
		_hud_trick.modulate.a = clampf(_trick_t / 0.4, 0.0, 1.0)
	_hint_t -= delta
	var me = Network.local_player
	_lift_status.visible = is_instance_valid(me) and int(me.snow.mpose) == 50
	_hint.visible = _hint_t > 0.0 and not _lift_status.visible
	var riding: bool = me != null and is_instance_valid(me) and int(me.snow.climb) == 51
	var in_forest: bool = is_instance_valid(me) and me.global_position.z < L.OPEN_Z and L.on_hill(me.global_position)
	_update_camera_range(me.camera if in_forest else null)
	_hud_speed.visible = riding
	if riding:
		var speed := "%d км/ч" % roundi(Vector3(me.velocity.x, 0.0, me.velocity.z).length() * 3.6)
		var gap := INF
		if _chase_pid == me.peer_id:
			for b in _balls:
				if b.on:
					var offset := Vector2(b.wx - me.global_position.x, b.wz - me.global_position.z)
					if not b.locked or offset.dot(Vector2(me.velocity.x, me.velocity.z)) < 0.0:
						gap = minf(gap, offset.length() - b.r * BALL_RADIUS)
		_hud_speed.modulate = Color(1.0, 0.56, 0.2) if gap < 12.0 else Color.WHITE
		_hud_speed.text = ("ГЛЫБА  %d м\n" % maxi(0, roundi(gap)) if gap < 70.0 else "") + speed
	if _env == null:
		var we := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if we and we.environment:
			_env = we.environment
			_base_fog = _env.fog_density
	if _env != null:
		var want_fog := 0.0
		var deep_fog := 0.0
		if me != null and is_instance_valid(me):
			var mp: Vector3 = me.global_position
			if mp.z <= L.Z_FOOT + 25.0 and mp.z >= -320.0 and absf(mp.x) < 1200.0:
				want_fog = 1.0
				deep_fog = maxf(smoothstep(-10.0, -30.0, mp.y), smoothstep(140.0, 260.0, mp.y) * 0.86)
		if want_fog > 0.0 or _fog_k > 0.0:
			_fog_k = move_toward(_fog_k, want_fog, delta * 0.8)
			_env.fog_density = _base_fog * lerpf(1.0, lerpf(0.42, 0.14, deep_fog), smoothstep(0.0, 1.0, _fog_k))


func _local_player(d: Node3D, is_me: bool) -> void:
	var p := d.global_position
	var busy: bool = d.snow.busy()
	if L.on_hill(p):
		d.fall_limit_y = -130.0
	else:
		d.fall_limit_y = -20.0
	# падение в пропасть: мягкое приземление на твёрдое дно вместо мгновенной гибели
	if L.over_chasm(p) and p.y < -8.0 and not busy:
		d.impact_soft = true
		if not d.is_on_floor() and d.velocity.y < -22.0:
			d.velocity.y = move_toward(d.velocity.y, -22.0, get_physics_process_delta_time() * 48.0)
		if is_me and d.is_on_floor() and p.y < L.CHASM_Y + 14.0 and L.ascent_info(p.x, p.z).y > 24.0:
			say("Дно пропасти · Тропа наверх — по оранжевым маячкам на восток →", 0.25)
	elif p.y > -2.0 and d.impact_soft:
		d.impact_soft = false
	# подъёмник: снизу вверх (левый трос) и сверху вниз (правый возвратный трос) — держать E
	var dismount_ok := (Time.get_ticks_msec() * 0.001 - float(d.get_meta("tow_dismount_t", -9.0))) > 0.9
	var bot := L.lift_bottom()
	var top_down := L.lift_top() + Vector3(LANE, 0.0, 0.0)
	if not busy and dismount_ok and d.is_on_floor() and absf(p.x - bot.x) < 1.8 and absf(p.z - bot.z) < 2.8:
		if is_me:
			say("Держи E — подняться на вершину. Отпустишь — сорвёшься")
		if d._held("interact"):
			d.snow.start_scripted(50, self, {"k": clampf((bot.z - p.z) / _tow_len, 0.0, 0.015), "dir": 1, "lane": 0.0, "sw": 0.0, "swv": -0.25, "from": p})
			if is_me and d.fp_view:
				# от 1-го лица взгляд — вдоль троса вверх: видно перекладину с руками и вершину
				d.camera_pivot.rotation.y = 0.0
				d.camera_pivot.rotation.x = 0.5
			SFX.play(self, p + Vector3.UP * 2.0, "clank", -6.0, 1.1)
			return
	elif not busy and dismount_ok and d.is_on_floor() and absf(p.x - top_down.x) < 2.1 and absf(p.z - top_down.z) < 3.4:
		if is_me:
			say("Держи E — спуститься на канатке вниз")
		if d._held("interact"):
			d.snow.start_scripted(50, self, {"k": clampf(1.0 - (p.z - top_down.z) / _tow_len, 0.985, 1.0), "dir": -1, "lane": 1.0, "sw": 0.0, "swv": 0.25, "from": p})
			if is_me and d.fp_view:
				d.camera_pivot.rotation.y = PI
				d.camera_pivot.rotation.x = -0.35
			SFX.play(self, p + Vector3.UP * 2.0, "clank", -6.0, 0.95)
			return
	elif not busy and is_me and Vector2(p.x - bot.x - 1.5, p.z - bot.z).length() < 7.0:
		say("Подъёмник: встань под левым тросом (на настиле) и держи E", 0.2)
	elif not busy and is_me and p.z > L.Z_START + 8.0 and Vector2(p.x - top_down.x, p.z - top_down.z).length() < 6.5:
		say("Спуск вниз: встань на настил под правым тросом и держи E", 0.2)
	# стойка сноубордов
	if not busy and Vector2(p.x - _rack_pos.x, p.z - _rack_pos.z).length() < 3.0:
		if is_me:
			say("E — взять сноуборд")
		if d._just("interact"):
			start_board(d, Vector3.ZERO)
			return
	if busy:
		return
	# слетевшая доска рядом — E: встать на неё
	if not bool(d.get("is_bot")):
		for id in _loose.keys():
			var lb: RigidBody3D = _loose.get(id)
			if is_instance_valid(lb):
				var lp := lb.global_position
				if Vector2(lp.x - p.x, lp.z - p.z).length() < 3.4 and absf(lp.y - p.y) < 3.2:
					if is_me:
						say("E — встать на доску", 0.2)
					if d._just("interact"):
						if _online():
							_take_loose.rpc(int(id))
						else:
							_take_loose(int(id))
						start_board(d, Vector3.ZERO)
					return
	# на вершине без доски — подсказка
	if is_me and p.z < L.Z_TOP and p.z > L.Z_START - 4.0:
		say("Сноуборды — у оранжевой вывески впереди (E)", 0.2)


## Бот отстал (хозяин уехал на подъёмнике / на доске) — переношу к хозяину
func _catch_up_bots() -> void:
	if not multiplayer.is_server():
		return
	if Engine.get_physics_frames() % 30 != 0:
		return
	for b in get_tree().get_nodes_in_group("player"):
		if not bool(b.get("is_bot")) or b.is_dead:
			continue
		var bcl := int(b.snow.climb)
		if b.snow.busy() and bcl != 51:
			continue
		var br = b.get_node_or_null("Brain")
		if br == null or not br.has_method("_owner"):
			continue
		var o = br._owner()
		if o == null or o == b or not is_instance_valid(o):
			continue
		var op: Vector3 = (o as Node3D).global_position
		if not L.on_hill(op) or op.z > L.Z_FOOT - 4.0:
			continue
		var oc := int(o.snow.climb)
		var bd2 := (b as Node3D).global_position.distance_to(op)
		if bcl == 51:
			if oc == 51 and bd2 > 30.0:
				b.snow.end_scripted()
			else:
				continue
		if oc == 50:
			# хозяин на подъёмнике (вверх или вниз) — бот цепляется следом в том же направлении
			var odir := -1 if int(o.snow._cl_data.get("dir", 1)) < 0 else 1
			var olane := float(o.snow._cl_data.get("lane", 0.0 if odir > 0 else 1.0))
			var st_pos := (L.lift_bottom() if odir > 0 else L.lift_top()) + Vector3(olane * LANE, 0.0, 0.0)
			if b.global_position.distance_to(st_pos) > 3.5:
				b.teleport_to(st_pos + Vector3(0.0, 0.4, 0.0))
			var ok_val := float(o.snow._cl_data.get("k", 0.0 if odir > 0 else 1.0))
			var bk_val := maxf(ok_val - 0.06, 0.0) if odir > 0 else minf(ok_val + 0.06, 1.0)
			b.snow.start_scripted(50, self, {"k": bk_val, "dir": odir, "lane": olane, "sw": 0.0, "swv": -0.6 * float(odir), "from": st_pos})
			continue
		if (L.over_chasm(op) and op.y > L.CHASM_Y + 10.0) or (op.z < L.CHASM_S and op.z > L.Z_TOP and op.y > L.CHASM_Y + 10.0 and oc != 51):
			continue                      # хозяин в воздухе над пропастью — к нему не переносить
		if oc == 51 and bd2 > 10.0:
			var bk := Vector3(o.velocity.x, 0.0, o.velocity.z)
			bk = -bk.normalized() * 6.0 + Vector3(3.0, 0.0, 0.0) if bk.length() > 1.0 else Vector3(3.0, 0.0, 5.0)
			var to2 := op + bk
			to2.y = _h(to2.x, to2.z) + 0.3
			b.teleport_to(to2)
			start_board(b, Vector3(o.velocity.x, 0.0, o.velocity.z) * 0.9, float(o.snow._cl_data.get("h", 0.0)))
			continue
		if oc == 51 and bd2 <= 10.0:
			start_board(b, Vector3(o.velocity.x, 0.0, o.velocity.z) * 0.5, float(o.snow._cl_data.get("h", 0.0)))
			continue
		if bd2 > 32.0:
			var back := Vector3(o.velocity.x, 0.0, o.velocity.z)
			back = -back.normalized() * 4.0 if back.length() > 1.0 else Vector3(0, 0, 4.0)
			var to := op + back
			to.y = _h(to.x, to.z) + 0.4
			b.teleport_to(to)


# ---------------------------------------------------------------------------
#  Сноуборд и подъёмник: сценарии (snow_state.drive)
# ---------------------------------------------------------------------------

func start_board(d: Node3D, v: Vector3, heading := NAN) -> void:
	if d.snow.busy():
		d.snow.end_scripted()
	var h := heading
	if is_nan(h):
		if v.length() > 0.5:
			h = atan2(-v.x, -v.z)
		else:
			# нос — вниз по трассе
			var dp := d.global_position
			var nr: Array = L.near(dp.x, dp.z)
			var fwd := _fw(float(nr[1]) + 4.0)
			h = atan2(-fwd.x, -fwd.z)
	d.snow.start_scripted(51, self, {"h": h, "v": v, "air": false, "spin": 0.0, "grab": 0.0, "air_t": 0.0, "edge": 0.0})
	d.velocity = v
	if d == Network.local_player:
		say("A/D — кант    W — разгон    S — тормоз    Пробел — прыжок\nL — вид от первого или третьего лица", 3.0)


func knock(d: Node3D, impulse: Vector3, from_ball := false, lose_board := true, away_from := Vector3.INF) -> void:
	if not d.is_local or d.is_dead:
		return
	_spray_fx(d, false, Vector3.ZERO)
	var had := int(d.snow.climb) == 51 or bool(d.snow._cl_data.get("board", false))
	if int(d.snow.climb) == 52:
		return
	var prev_vel: Vector3 = d.velocity
	d.snow.end_scripted()
	var dropped := had and lose_board
	d.snow.start_scripted(52, self, {"v": impulse, "board": had and not lose_board, "lost": dropped})
	var dir0 := Vector3(impulse.x, 0.0, impulse.z)
	dir0 = dir0.normalized() if dir0.length() > 0.1 else Vector3.FORWARD
	d.snow.set_mpose(52, 0.0, Vector3.ZERO, dir0, true)
	d.velocity = impulse
	if dropped and not bool(d.get("is_bot")):
		_drop_loose_for(d, away_from, prev_vel if prev_vel.length() > 1.0 else impulse)
	SFX.play(self, d.global_position, "crunch", -2.0, 0.9)
	if d == Network.local_player:
		if d.has_method("add_shake"):
			d.add_shake(0.35)
		if from_ball:
			say("Огромная глыба сбила!", 1.5)


# Владельцы управляют своими персонажами. Первый заметивший контакт
# вычисляет обе скорости до того, как move_and_slide погасит встречный импульс.
func _rider_contact(d: Node3D, start: Vector3, incoming: Vector3) -> bool:
	for o in get_tree().get_nodes_in_group("player"):
		if o == d or o.is_dead or o.snow == null or o.snow.climb != 51:
			continue
		var gap: Vector3 = o.global_position - d.global_position
		if absf(gap.y) > 1.35 or gap.x * gap.x + gap.z * gap.z > 1.22 * 1.22:
			continue
		var n: Vector3 = o.global_position - start
		n.y = 0.0
		n = n.normalized()
		var a := Vector3(incoming.x, 0.0, incoming.z)
		var b := Vector3(o.velocity.x, 0.0, o.velocity.z)
		var closing := (a - b).dot(n)
		if closing < 1.6:
			continue
		# Одинаковые массы, коэффициент восстановления 0.30.
		var impulse := n * (0.65 * closing)
		var lift := Vector3.UP * clampf(1.0 + 0.16 * closing, 1.4, 4.4)
		var out_a := (a - impulse) * 0.78 + lift
		var out_b := (b + impulse) * 0.78 + lift
		if o.is_local:
			knock(o, out_b, false, true, start)
		else:
			_board_bump.rpc_id(o.get_multiplayer_authority(), d.peer_id, o.peer_id, out_b, start)
		knock(d, out_a, false, true, o.global_position)
		if d == Network.local_player or o == Network.local_player:
			_trick("Столкновение!")
		return true
	return false


@rpc("any_peer", "call_remote", "reliable")
func _board_bump(source_id: int, target_id: int, velocity: Vector3, contact: Vector3) -> void:
	var source := Network.find_player(source_id)
	var target := Network.find_player(target_id)
	if not source or not target or source.get_multiplayer_authority() != multiplayer.get_remote_sender_id():
		return
	# Ответный пакет той же пары приходит уже в состоянии 52.
	if not target.is_local or target.snow.climb != 51 or target.is_dead:
		return
	if not contact.is_finite() or not velocity.is_finite() or velocity.length() > MAX_V * 1.3:
		return
	if target.global_position.distance_to(contact) > 12.0 or source.global_position.distance_to(contact) > 12.0:
		return
	knock(target, velocity, false, true, contact)
	if target == Network.local_player:
		_trick("Столкновение!")


func drive(d: Node3D, kind: int, t: float, data: Dictionary, delta: float) -> void:
	match kind:
		50:
			_drive_tow(d, t, data, delta)
		51:
			_drive_board(d, t, data, delta)
		52:
			_drive_crash(d, t, data, delta)


func _update_tow_fx(d: Node3D, c: Vector3, on_abyss: bool, spd: float, wind_mag: float) -> void:
	if _tow_loop == null and is_inside_tree():
		_tow_loop = SFX.loop(self, "whirr", -18.0, 28.0)
	if _tow_loop != null:
		_tow_loop.global_position = c
		if not _tow_loop.playing:
			_tow_loop.play()
		_tow_loop.pitch_scale = clampf(spd / TOW_V * (1.08 if on_abyss else 0.92), 0.72, 1.3)
		_tow_loop.volume_db = lerpf(-24.0, -13.0, clampf(spd / TOW_V * (0.75 + wind_mag * 0.25), 0.0, 1.0))
	if _tow_wind_fx == null and is_inside_tree():
		_tow_wind_fx = FX.particles(Color(0.92, 0.96, 1.0, 0.55), 36, 1.1, 0.045, 5.0, 11.0, Vector3(0.0, -3.5, 0.0), 32.0, false)
		FX.set_box(_tow_wind_fx, Vector3(4.5, 2.5, 3.5))
		var pm := _tow_wind_fx.process_material as ParticleProcessMaterial
		pm.direction = Vector3(0.85, -0.25, 0.55).normalized()
		add_child(_tow_wind_fx)
	if _tow_wind_fx != null:
		_tow_wind_fx.global_position = d.global_position + Vector3(0.0, 1.5, -3.0)
		_tow_wind_fx.emitting = on_abyss or wind_mag > 0.45


func _stop_tow_fx() -> void:
	if _tow_loop != null and _tow_loop.playing:
		_tow_loop.stop()
	if _tow_wind_fx != null:
		_tow_wind_fx.emitting = false


func _drive_tow(d: Node3D, t: float, data: Dictionary, delta: float) -> void:
	if data.is_empty() or not data.has("k"):
		return
	var dt := maxf(delta, 0.001)
	var dir_s := -1 if int(data.get("dir", 1)) < 0 else 1
	var lane := float(data.get("lane", 0.0 if dir_s > 0 else 1.0))
	var k: float = float(data.get("k", 0.0))
	var sp := L.cable_span(k)
	var sp_idx := int(sp.x)
	var on_abyss := sp_idx == 1 and sp.y > 0.08 and sp.y < 0.92
	var is_ctrl := not bool(d.get("is_bot")) and (not _online() or d.is_multiplayer_authority())
	var me: bool = d == Network.local_player

	# Интерактив на тросе (вверх и вниз): WASD — баланс/раскачка маятника, Shift — группировка, Пробел — спрыгнуть
	var pump_in := 0.0
	var steer_in := 0.0
	var tuck := false
	var vault := false
	if is_ctrl and not bool(d.get("is_dead")):
		pump_in = Input.get_axis("move_back", "move_forward")
		steer_in = Input.get_axis("move_left", "move_right")
		tuck = Input.is_action_pressed("sprint")
		vault = t > 0.45 and Input.is_action_just_pressed("jump")

	# Оба направления принадлежат одной непрерывной петле.
	# Ускорение только на станции, группировка гасит раскачку.
	var v_cur := lerpf(1.0, TOW_V, smoothstep(0.0, 0.95, t))
	data["v"] = v_cur
	var k_prev := k
	k = clampf(k + float(dir_s) * v_cur * dt / _tow_len, 0.0, 1.0)
	data["k"] = k

	var sw := float(data.get("sw", 0.0))
	var swv := float(data.get("swv", 0.0))
	var roll := float(data.get("roll", 0.0))
	var rollv := float(data.get("rollv", 0.0))

	if t < dt * 1.5 and not bool(data.get("snatch_sfx", false)):
		data["snatch_sfx"] = true
		swv -= 0.35
		SFX.play(d, d.global_position + Vector3.UP * 2.0, "latch", -3.0, 1.05)
		SFX.play(d, d.global_position + Vector3.UP * 2.2, "rope", -4.0, 0.95)
	for ti in _tower_ks.size():
		var tk := _tower_ks[ti]
		var crossed := (k >= tk and k_prev < tk) if dir_s > 0 else (k <= tk and k_prev > tk)
		if crossed:
			swv += (-0.4 if ti == 0 else 0.52) * float(dir_s)
			rollv += randf_range(-0.18, 0.18)
			SFX.play(d, d.global_position + Vector3.UP * 3.0, "clank", -4.0, 0.92 if ti == 0 else 1.08)
			SFX.play(d, d.global_position + Vector3.UP * 3.2, "creak", -6.0, 1.0)
			if me and d.has_method("add_shake"):
				d.add_shake(0.045)

	# Каретка следует за тем же провисом, что и видимый трос.
	var c := _cable(k, lane)
	var k0 := clampf(k - 0.003 * dir_s, 0.0, 1.0)
	var k1 := clampf(k + 0.003 * dir_s, 0.0, 1.0)
	var dirv3 := _cable(k1, lane) - _cable(k0, lane)
	var dirv := Vector3(dirv3.x, 0.0, dirv3.z)
	dirv = dirv.normalized() if dirv.length() > 0.001 else (Vector3.FORWARD if dir_s > 0 else Vector3.BACK)
	var yaw := atan2(-dirv.x, -dirv.z)

	# Порывы бокового ветра над пропастью + физика 2-осевого маятника (WASD)
	var wind_gust := 0.0
	if on_abyss:
		wind_gust = (sin(t * 0.85) * 0.62 + sin(t * 2.15 + 1.4) * 0.42) * (0.55 if tuck else 1.0)
		if me and absf(wind_gust) > 0.80 and t - float(data.get("last_gust", -9.0)) > 4.2:
			data["last_gust"] = t
			SFX.play(d, d.global_position, "gust", -8.0, randf_range(0.92, 1.08), 60.0)
	var l_eff := L.ROD + L.HANG * 0.62
	var eq_pitch := (-0.11 if sp_idx == 1 else -0.02) * (0.75 if tuck else 1.0)
	swv += (-9.81 / l_eff * sin(sw - eq_pitch) - (1.45 if tuck else 0.82) * swv + pump_in * 3.3 + sin(t * 0.9) * 0.08) * dt
	swv -= 28.0 * (sw - clampf(sw, -0.4, 0.4)) * dt
	sw = clampf(sw + swv * dt, -0.6, 0.6)
	if absf(sw) >= 0.6:
		swv = 0.0
	rollv += (-9.81 / l_eff * sin(roll) - (1.7 if tuck else 1.05) * rollv + steer_in * 3.2 + wind_gust * 1.45) * dt
	rollv -= 36.0 * (roll - clampf(roll, -0.28, 0.28)) * dt
	roll = clampf(roll + rollv * dt, -0.46, 0.46)
	if absf(roll) >= 0.46:
		rollv = 0.0
	data["sw"] = sw
	data["swv"] = swv
	data["roll"] = roll
	data["rollv"] = rollv

	var grab := smoothstep(0.0, 0.56, t)
	var rod_basis := L.hanger_basis(yaw, sw * grab, roll * grab)
	var bar := c + rod_basis * (Vector3.DOWN * L.ROD)
	var feet := bar - Vector3.UP * L.HANG
	# первые доли секунды — тянусь к перекладине (с места на настиле)
	var from: Vector3 = data.get("from", feet)
	var pos := from.lerp(feet, grab)
	var vel := (pos - d.global_position) / dt
	d.global_position = pos
	d.velocity = vel
	d.snow.set_mpose(50, sw * grab, bar, Vector3(dirv.x, roll * grab, dirv.z), true)

	var prog := k if dir_s > 0 else (1.0 - k)
	if me:
		_update_tow_fx(d, c, on_abyss, v_cur, absf(wind_gust) + absf(roll) * 0.4)
		var pct := roundi(prog * 100.0)
		var mode_lbl := "Подъём" if dir_s > 0 else "Спуск"
		var tip := "WASD — баланс   Shift — группировка"
		if prog >= 0.965:
			tip = "Пробел — спрыгнуть на настил"
		elif absf(wind_gust) > 0.72:
			tip = "Порыв ветра!   Зажми Shift"
		_lift_status.text = "%s  %d%%    ·    Держи E    ·    %s" % [mode_lbl, pct, tip]
		_lift_progress.value = prog * 100.0

	var reached := (k >= 1.0) if dir_s > 0 else (k <= 0.0)
	var let_go: bool = t > 0.6 and not d._held("interact") and not bool(d.get("is_bot"))
	if reached or let_go or vault:
		if me:
			_stop_tow_fx()
		d.set_meta("tow_dismount_t", Time.get_ticks_msec() * 0.001)
		d.snow.end_scripted()
		d.snow.set_mpose(0)
		SFX.play(self, bar, "latch", -4.0, 0.88)
		if reached or (vault and prog >= 0.965):
			if dir_s > 0:
				var top := L.lift_top()
				if pos.y < top.y + 0.15:
					d.global_position = Vector3(pos.x, top.y + 0.25, minf(pos.z, top.z + 1.2))
				d.velocity = Vector3(rollv * 1.4, 2.2 if vault else 1.4, -7.2 if vault else -5.4)
				SFX.play(self, d.global_position, "crunch", -4.0)
				if me:
					say("Вершина! Сноуборды — прямо впереди, у оранжевой вывески (E)", 4.0)
			else:
				var bot_at := L.lift_bottom() + Vector3(lane * LANE, 0.0, 0.0)
				if pos.y < bot_at.y + 0.15:
					d.global_position = Vector3(pos.x, bot_at.y + 0.25, maxf(pos.z, bot_at.z - 0.8))
				d.velocity = Vector3(rollv * 1.4, 1.8 if vault else 1.1, 6.2 if vault else 4.6)
				SFX.play(self, d.global_position, "crunch", -4.0)
				if me:
					say("Нижняя станция — возврат к озеру", 3.2)
		else:
			var cab_tan := dirv3.normalized()
			d.velocity = cab_tan * (v_cur * 0.85) + Vector3(rollv * 1.4, maxf(swv * 0.9, 0.6) + (3.6 if vault else 0.0), swv * 1.8 * float(dir_s))
			SFX.play(self, d.global_position + Vector3.UP * 2.0, "swish", -4.0, 0.8)
			if me and L.over_chasm(d.global_position):
				say("Сорвался!", 2.0)


func _drive_board(d: Node3D, t: float, data: Dictionary, delta: float) -> void:
	var h: float = data["h"]
	var v: Vector3 = d.velocity
	var me_local: bool = d == Network.local_player
	var bot: bool = d.is_bot and not d.controlled
	var ax := 0.0
	var fw := false
	var brake := false
	if not bot:
		ax = (1.0 if d._held("move_right") else 0.0) - (1.0 if d._held("move_left") else 0.0)
		fw = d._held("move_forward")
		brake = d._held("move_back")
	else:
		# бот едет за хозяином: рулит на точку впереди (ось трассы, ближе к хозяину), обогнал — тормозит
		var bp := d.global_position
		var nb: Array = L.near(bp.x, bp.z)
		var bs: float = nb[1]
		var o = d.get_node("Brain")._owner() if d.has_node("Brain") else null
		var lat_t := 0.0
		if o and is_instance_valid(o):
			var op: Vector3 = (o as Node3D).global_position
			var no: Array = L.near(op.x, op.z)
			if float(no[1]) < bs - 6.0:
				brake = true
			var max_lat := lerpf(2100.0, L.half_w(bs) - 4.0, smoothstep(L.open_end_s() - 90.0, L.open_end_s() - 20.0, bs))
			lat_t = clampf(float(no[0]) + 3.0, -max_lat, max_lat) * (1.0 - L.gully_k(bs))
		var look := 10.0 + Vector3(v.x, 0.0, v.z).length() * 0.6
		var tp := _pt(bs + look, lat_t)
		var want := atan2(-(tp.x - bp.x), -(tp.z - bp.z))
		ax = clampf(wrapf(h - want, -PI, PI) * 3.0, -1.0, 1.0)
		if absf(wrapf(h - want, -PI, PI)) > 0.6 and Vector3(v.x, 0.0, v.z).length() > 14.0:
			brake = true                  # шпилька — притормаживаю
	var nrm: Array = L.near(d.global_position.x, d.global_position.z)
	data["s"] = nrm[1]
	data["d"] = nrm[0]
	var on_floor: bool = d.is_on_floor()
	var was_air: bool = data["air"]
	var hv := Vector3(-sin(h), 0.0, -cos(h))
	var speed := Vector3(v.x, 0.0, v.z).length()
	if on_floor:
		var n: Vector3 = d.get_floor_normal()
		var bd := (hv - n * hv.dot(n)).normalized()
		# move_and_slide обнуляет вертикаль на полу — возвращаю скорость в плоскость склона (той же горизонтали)
		# шаг 144: «поднимаю» горизонталь на склон ВЕРТИКАЛЬНО (то же направление и та же горизонтальная скорость).
		# Раньше проецировал по нормали — на крутом скорость поворачивалась вбок, кант её гасил: доска
		# «вязла» и останавливалась на крутых участках и шпильках.
		if not was_air and n.y > 0.2:
			v = Vector3(v.x, -(v.x * n.x + v.z * n.z) / n.y, v.z)
		# приземлился (подскок на кочке короче 0.22 с — не прыжок: без проверок и очков)
		if was_air and float(data["air_t"]) < 0.22 and not bool(data.get("jumped", false)):
			data["air"] = false
		elif was_air:
			data["air"] = false
			data["jumped"] = false
			var incoming: Vector3 = data.get("air_velocity", v)
			var tangent := incoming.slide(n)
			var hvel := Vector3(tangent.x, 0.0, tangent.z)
			var landing_speed := hvel.length()
			var error := 0.0
			if landing_speed > 1.0:
				var ang := hvel.normalized().angle_to(hv)
				error = minf(ang, PI - ang)  # свитч разрешён
			var impact := -n.dot(incoming)
			if _bad_landing(landing_speed, error, impact):
				knock(d, Vector3(v.x, 2.0, v.z) * 0.8, false, true, d.global_position + hvel)
				if me_local:
					_trick("Жёсткое приземление!")
				return
			# На небольшой скорости выравниваем доску по следу. На большой
			# часть поперечной скорости съедает короткое проскальзывание.
			if landing_speed > 1.0:
				var track := atan2(-hvel.x, -hvel.z)
				if hv.dot(hvel) < 0.0:
					h = wrapf(h + PI, -PI, PI)
				h = lerp_angle(track, h, 0.3 * smoothstep(10.0, 30.0, landing_speed))
				hv = Vector3(-sin(h), 0.0, -cos(h))
				bd = hv.slide(n).normalized()
				v = tangent * (1.0 - 0.22 * smoothstep(0.18, 1.48, error))
				data.steer = 0.0
			_landed(d, data)
			if me_local and impact > 6.0:
				d.add_shake(clampf((impact - 6.0) * 0.02, 0.0, 0.18))
		var g := Vector3(0.0, -BOARD_G * 1.3, 0.0)     # по склону тянет сильнее (быстрее катится)
		v += (g - n * g.dot(n)) * delta
		var vpar := v.dot(bd)
		# шаг 143: еду хвостом вперёд — доска «перекидывается» (нос всегда по ходу): A/D не путаются
		# шаг 144: медленно назад — не разворачиваю (раньше доска «сама поворачивалась»), просто гашу откат
		if vpar < 0.0 and vpar >= -4.0:
			var vb0 := vpar - vpar * exp(-8.0 * delta)
			v -= bd * vb0
		elif vpar < -4.0:
			h = wrapf(h + PI, -PI, PI)
		# Перекантовка занимает время. На большой скорости доска раньше
		# разворачивается поперёк движения, чем успевает повернуть райдер.
		var steer := move_toward(float(data.get("steer", 0.0)), ax, delta * (9.0 if ax == 0.0 else 6.5))
		data["steer"] = steer
		var fast := smoothstep(7.0, MAX_V, speed)
		var turn_rate := lerpf(2.35, 1.22, fast) * (1.13 if brake else 1.0)
		var dh := -steer * turn_rate * delta
		h += dh
		var grip := 0.22 if brake else lerpf(0.99, 0.68, fast)
		v = v.rotated(n, dh * grip)
		hv = Vector3(-sin(h), 0.0, -cos(h))
		bd = hv.slide(n).normalized()
		var lat := n.cross(bd).normalized()
		vpar = v.dot(bd)
		var slip := v.dot(lat)
		var vlat := slip * exp(-(3.4 if brake else 8.5) * delta)
		var drag := 0.18 + 0.0024 * vpar * vpar * (0.62 if fw else 1.0)
		drag += absf(slip) * 0.34 + steer * steer * speed * 0.052
		if brake:
			drag += 10.0 + speed * 0.16
		var fin_k := smoothstep(L.finish_s() + 5.0, L.finish_s() + 25.0, float(data.get("s", 0.0)))
		drag += 4.0 * fin_k             # за финишем — рыхлый снег, торможу
		vpar = signf(vpar) * maxf(absf(vpar) - drag * delta, 0.0)
		# Небольшой толчок на старте и помощь на пологих траверсах.
		# Набранная скорость сохраняется на выкате, в гору разгона нет.
		if not brake and fin_k < 0.5 and bd.y < 0.025:
			var cruise := 24.0 if fw else 12.0
			var assist := (5.8 if fw else 3.2) * (1.0 - smoothstep(cruise * 0.65, cruise, vpar))
			vpar += assist * delta
		var vn := minf(v.dot(n), 0.0)
		v = bd * vpar + lat * vlat + n * vn
		data["edge"] = -steer * lerpf(0.28, 1.0, smoothstep(0.0, 14.0, speed))
		# прыжок
		if (d._just("jump") if not bot else false):
			# Из приседа сильнее распрямляем ноги и дольше остаёмся в воздухе.
			v += n * (7.2 if fw else 6.0) + Vector3.UP * 1.5
			data["air"] = true
			data["spin"] = 0.0
			data["grab"] = 0.0
			data["air_t"] = 0.0
			data["jumped"] = true
			SFX.play(self, d.global_position, "swish", -6.0, 1.2)
		_spray_fx(d, speed > 4.0 and (brake or absf(slip) > 1.1 or absf(steer) > 0.6), v)
	else:
		if not was_air:
			data["air"] = true
			data["spin"] = 0.0
			data["grab"] = 0.0
			data["air_t"] = 0.0
		data["air_t"] = float(data["air_t"]) + delta
		v.y -= BOARD_G * delta
		# вращение и захват
		var sp := ax * SPIN_V * delta if data.get("jumped", false) or float(data.air_t) > 0.12 else 0.0
		h -= sp
		data["spin"] = float(data["spin"]) + sp
		if fw:
			data["grab"] = float(data["grab"]) + delta
		data["edge"] = lerpf(float(data["edge"]), 0.0, clampf(delta * 4.0, 0.0, 1.0))
		_spray_fx(d, false, v)
	var hs := Vector3(v.x, 0.0, v.z)
	if hs.length() > MAX_V:
		hs = hs.normalized() * MAX_V
		v.x = hs.x
		v.z = hs.z
	data["h"] = h
	var before := Vector3(v.x, 0.0, v.z).length()
	if data.air:
		data.air_velocity = v
	if me_local and d.controlled:
		var cy := atan2(-v.x, -v.z) if before > 3.0 else h
		var fpv: bool = d.fp_view
		var look_t := maxf(float(data.get("look_t", 0.0)) - delta, 0.0)
		data.look_t = look_t
		if look_t <= 0.0:
			# В полёте стабилизируем горизонт, на снегу смотрим в выход из дуги.
			var lead := 0.0 if data.air else float(data.edge) * 0.12
			var rate := 5.2 if fpv else 3.6
			d.camera_pivot.rotation.y = lerp_angle(d.camera_pivot.rotation.y, cy + lead, 1.0 - exp(-rate * delta))
			if fpv:
				var pitch := -0.46 + 0.10 * smoothstep(8.0, 32.0, before)
				if on_floor:
					pitch += clampf(atan2(v.y, maxf(before, 1.0)), -0.25, 0.14)
				d.camera_pivot.rotation.x = lerpf(d.camera_pivot.rotation.x, pitch, 1.0 - exp(-3.0 * delta))
		d.set_speed_fx(0.48 * smoothstep(8.0, MAX_V, before))
	d.velocity = v
	d.floor_snap_length = 0.9 if not bool(data["air"]) else 0.0
	var start := d.global_position
	d.move_and_slide()
	d.floor_snap_length = 0.1
	if _rider_contact(d, start, v):
		return
	# врезался (глыба, ёлка, бревно, камень, стена, трамплин боком)
	for ci in d.get_slide_collision_count():
		var col: KinematicCollision3D = d.get_slide_collision(ci)
		var cobj: Object = col.get_collider()
		if cobj is Node and cobj.is_in_group("hill_boulder"):
			var ball: Dictionary = _balls[cobj.get_meta("ball_idx")]
			_boulder_hit(d, ball, cobj.global_position, Vector3(ball.vx, 0.0, ball.vz))
			if d.snow.climb != 51:
				return
			continue
		# Игроки обрабатываются парой выше. Иначе движущееся тело
		# считалось стеной и первым падал только догоняющий.
		if cobj is Node and cobj.is_in_group("player"):
			continue
		var cn := col.get_normal()
		var tree := cobj is Node and (cobj as Node).is_in_group("hill_tree")
		if not tree and absf(cn.y) >= 0.58:
			continue
		var normal := Vector3(cn.x, 0.0, cn.z).normalized()
		var horizontal := Vector3(v.x, 0.0, v.z)
		var into := -horizontal.dot(normal)
		if into < 1.0:
			continue
		var tangent := horizontal + normal * into
		if into < 5.0 or (into < 9.0 and into < before * 0.32):
			# Скользящий контакт: срываем кант, оставляем скорость вдоль стены.
			d.velocity = tangent * 0.86 + normal * 1.4 + Vector3.UP * d.velocity.y
			data.h = atan2(-d.velocity.x, -d.velocity.z)
			data.steer = 0.0
			if me_local:
				d.add_shake(0.08)
			return
		var is_log := tree and (cobj as Node).has_meta("log")
		var kick := normal * minf(into * 0.27, 8.0) + tangent * 0.57
		knock(d, kick + Vector3.UP * clampf(into * 0.17, 1.3, 4.8), false, true, col.get_position())
		if tree and not is_log:
			_tree_hit(d, into, col.get_position())
		if me_local:
			_trick("Зацепил препятствие!" if is_log else "Удар! Доска слетела")
		return
	# поза (остальным — 10 раз в секунду): dir — нос доски, pt — (кант, присед, захват), k — 1 в воздухе
	var crouch := 0.0
	if fw and on_floor:
		crouch = 1.0
	var land_t: float = float(data.get("land", 0.0))
	if land_t > 0.0:
		crouch = maxf(crouch, land_t / 0.3)
		data["land"] = land_t - delta
	var real_air := bool(data["air"]) and (float(data["air_t"]) > 0.15 or bool(data.get("jumped", false)))
	var grab := 1.0 if (real_air and fw) else 0.0
	d.snow.set_mpose(51, 1.0 if real_air else 0.0, Vector3(float(data["edge"]), crouch, grab), Vector3(-sin(h), 0.0, -cos(h)), true)
	# конец: выкатился внизу и остановился / E на месте — снять доску
	var p := d.global_position
	var slow := Vector3(d.velocity.x, 0.0, d.velocity.z).length() < 2.0
	var bot_done := false
	if bot and slow and t > 2.0 and d.has_node("Brain"):
		var ow = d.get_node("Brain")._owner()
		bot_done = ow == null or not is_instance_valid(ow) or int(ow.snow.climb) != 51
	# бот застрял (ёлка, бревно) — переношу чуть дальше по трассе
	if bot:
		data["stuck"] = float(data.get("stuck", 0.0)) + delta if Vector3(d.velocity.x, 0.0, d.velocity.z).length() < 1.0 else 0.0
		if float(data["stuck"]) > 2.5:
			data["stuck"] = 0.0
			var np := _pt(float(data.get("s", 0.0)) + 9.0, clampf(float(data.get("d", 0.0)), -L.HALF_W + 3.0, L.HALF_W - 3.0) + randf_range(-3.0, 3.0))
			d.global_position = np + Vector3.UP * 0.4
			var f2 := _fw(float(data.get("s", 0.0)) + 12.0)
			data["h"] = atan2(-f2.x, -f2.z)
	var fin := float(data.get("s", 0.0)) > L.finish_s() + 8.0 and absf(float(data.get("d", 99.0))) < 40.0
	if bot_done or (fin and slow) or p.z < L.Z_END - 5.0 or (slow and t > 1.0 and not bot and d._just("interact")) or not L.on_hill(p) and p.z > L.Z_FOOT:
		_spray_fx(d, false, v)
		d.snow.end_scripted()
		d.snow.set_mpose(0)
		d.visual.rotation.y = h
		if me_local:
			var tt: float = t
			say("Финиш! Спуск за %d:%02d" % [int(tt) / 60, int(tt) % 60] if fin else "Доска снята", 4.0)


static func _bad_landing(speed: float, error: float, impact: float) -> bool:
	# Критичный угол плавно уменьшается от 76° до 44° на быстром спуске.
	var limit := lerpf(76.0, 44.0, smoothstep(20.0, MAX_V, speed))
	return impact > 24.0 or (speed >= 20.0 and error > deg_to_rad(limit))


func _landed(d: Node3D, data: Dictionary) -> void:
	data["land"] = 0.3
	var air_t: float = data["air_t"]
	var spin := absf(float(data["spin"]))
	var deg := int(round(spin / PI)) * 180
	var names: Array[String] = []
	if deg >= 180:
		names.append(str(deg))
	if float(data["grab"]) > 0.25:
		names.append("захват")
	if names.is_empty() and air_t > 1.0:
		names.append("полёт %.1f с" % air_t)
	SFX.play(self, d.global_position, "thunk", -4.0, 0.8)
	if not names.is_empty() and d == Network.local_player:
		_trick(" + ".join(names))


func _drive_crash(d: Node3D, t: float, data: Dictionary, delta: float) -> void:
	var v: Vector3 = d.velocity
	v.y -= BOARD_G * delta
	if d.is_on_floor():
		var n: Vector3 = d.get_floor_normal()
		var g := Vector3(0.0, -BOARD_G, 0.0)
		v += (g - n * g.dot(n)) * delta * 0.6
		var hs := Vector3(v.x, 0.0, v.z)
		hs = hs.move_toward(Vector3.ZERO, (9.0 + hs.length() * 0.5) * delta)
		v.x = hs.x
		v.z = hs.z
		if t > 0.15:
			_spray_fx(d, hs.length() > 2.0, v)
	d.velocity = v
	d.move_and_slide()
	var hv := Vector3(v.x, 0.0, v.z)
	var dirv: Vector3 = data.get("dir", Vector3.FORWARD)
	if hv.length() > 1.0:
		dirv = hv.normalized()
		data["dir"] = dirv
	# фаза кувырка: 0–1.1 кувырок, 1.1–1.45 лежу (пока несёт — лежу), 1.45–1.9 встаю
	var ph: float = data.get("ph", 0.0)
	var spd := Vector3(d.velocity.x, 0.0, d.velocity.z).length()
	if not (ph > 1.3 and ph < 1.45 and spd > 1.8 and t < 3.5):
		ph += delta
	data["ph"] = ph
	d.snow.set_mpose(52, ph, Vector3.ZERO, dirv, true)
	if ph >= 1.9:
		d.snow.end_scripted()
		d.snow.set_mpose(0)
		if bool(data.get("board", false)) and not bool(d.get("is_bot")):
			_drop_loose_for(d, Vector3.INF, Vector3.ZERO)
		if d == Network.local_player:
			if bool(data.get("lost", false)) or bool(data.get("board", false)):
				say("Доска упала рядом — подойди и подбери её (E)", 3.0)
			else:
				say("Встал. Отряхнулся.", 1.5)


# Берём компонент скорости поперёк ствола. Повреждение деталей
# обрабатывает тот же take_damage, что и при ударе глыбой.
func _tree_hit(d: Node3D, speed: float, at: Vector3) -> void:
	var damage := clampf(4.0 + (speed - 5.0) * 1.18, 4.0, 42.0)
	d.take_damage(damage, "hit", at)


func _drop_loose_for(d: Node3D, away_from: Vector3, v: Vector3) -> void:
	var bp := d.global_position
	var horiz := Vector3(v.x, 0.0, v.z)
	if away_from != Vector3.INF:
		var out := Vector3(bp.x - away_from.x, 0.0, bp.z - away_from.z)
		if out.length() > 0.05:
			bp += out.normalized() * 0.9
		elif horiz.length() > 0.1:
			bp -= horiz.normalized() * 0.9
	bp.y = maxf(bp.y + 0.75, _h(bp.x, bp.z) + 0.75)
	var fdir := horiz.normalized() if horiz.length() > 0.1 else Vector3.FORWARD
	var side := Vector3(-fdir.z, 0.0, fdir.x) * (-1.0 if randf() < 0.5 else 1.0)
	var bv := (fdir * 1.8 + side * randf_range(2.2, 4.0) if horiz.length() > 0.5 else side * 1.4) + Vector3.UP * 4.0
	_loose_n += 1
	var id := int(d.peer_id) * 1000 + _loose_n
	if _online():
		_spawn_loose.rpc(id, bp, bv)
	else:
		_spawn_loose(id, bp, bv)


func _online() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED \
		and multiplayer.get_peers().size() > 0


@rpc("any_peer", "call_local", "reliable")
func _spawn_loose(id: int, at: Vector3, vel: Vector3) -> void:
	if _loose.has(id):
		_take_loose(id)
	while _loose.size() >= 12:
		var oldest_id := int(_loose.keys()[0])
		_take_loose(oldest_id)
	var safe_at := Vector3(at.x, maxf(at.y, _h(at.x, at.z) + 0.35), at.z)
	var rb := RigidBody3D.new()
	rb.mass = 4.0
	rb.continuous_cd = true
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.linear_damp = 2.0
	rb.angular_damp = 3.5
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 0.22, 0.34)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.10, 0.0)
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = board_mesh()
	rb.add_child(mi)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = "СНОУБОРД · E"
	tag.font_size = 38
	tag.outline_size = 8
	tag.modulate = Color(1.0, 0.8, 0.25)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.top_level = true
	rb.add_child(tag)
	rb.physics_material_override = PhysicsMaterial.new()
	rb.physics_material_override.friction = 1.6
	rb.physics_material_override.bounce = 0.08
	add_child(rb)
	rb.global_position = safe_at
	tag.global_position = safe_at + Vector3.UP * 0.85
	rb.linear_velocity = vel
	var sgn := 1.0 if id % 2 == 0 else -1.0
	rb.angular_velocity = Vector3(4.5 * sgn, 6.0 * sgn, -3.5 * sgn)
	rb.set_meta("anchor", safe_at)
	rb.set_meta("age", 0.0)
	_loose[id] = rb


func _update_loose(delta: float) -> void:
	if _loose.is_empty():
		return
	var me = Network.local_player
	for id in _loose.keys():
		var lb: RigidBody3D = _loose.get(id)
		if lb == null or not is_instance_valid(lb):
			_loose.erase(id)
			continue
		var age := float(lb.get_meta("age", 0.0)) + delta
		lb.set_meta("age", age)
		var gp := lb.global_position
		if age > 600.0:
			var anyone_near := false
			for d in get_tree().get_nodes_in_group("player"):
				if is_instance_valid(d) and (d as Node3D).global_position.distance_to(gp) < 80.0:
					anyone_near = true
					break
			if not anyone_near:
				_take_loose(int(id))
				continue
		var gy := _h(gp.x, gp.z)
		if gp.y < gy - 0.12:
			gp.y = gy + 0.22
			lb.global_position = gp
			if lb.linear_velocity.y < 0.0:
				lb.linear_velocity.y = 0.0
			lb.linear_velocity.x *= 0.65
			lb.linear_velocity.z *= 0.65
		var anchor: Vector3 = lb.get_meta("anchor", gp)
		var horiz := Vector2(gp.x - anchor.x, gp.z - anchor.z)
		var hdist := horiz.length()
		if hdist > 8.0 or (age > 0.65 and gp.y <= gy + 0.45):
			lb.linear_velocity.x = move_toward(lb.linear_velocity.x, 0.0, 24.0 * delta)
			lb.linear_velocity.z = move_toward(lb.linear_velocity.z, 0.0, 24.0 * delta)
		if hdist > 14.0:
			var clamped := horiz.normalized() * 14.0
			var nx := anchor.x + clamped.x
			var nz := anchor.z + clamped.y
			lb.global_position = Vector3(nx, _h(nx, nz) + 0.22, nz)
			lb.linear_velocity = Vector3.ZERO
			lb.angular_velocity = Vector3.ZERO
		var tag := lb.get_node_or_null("Tag") as Label3D
		if tag != null:
			tag.global_position = lb.global_position + Vector3.UP * 0.85
			tag.visible = me != null and is_instance_valid(me) and not me.is_dead and me.global_position.distance_to(lb.global_position) < 35.0


@rpc("any_peer", "call_local", "reliable")
func _take_loose(id: int) -> void:
	var rb = _loose.get(id)
	_loose.erase(id)
	if rb != null and is_instance_valid(rb):
		(rb as Node).queue_free()


## Снег из-под канта
func _spray_fx(d: Node3D, on: bool, v: Vector3) -> void:
	_ensure_puff_res()
	var sp: CPUParticles3D = _spray.get(d)
	if sp == null or not is_instance_valid(sp):
		sp = CPUParticles3D.new()
		sp.amount = 36
		sp.lifetime = 0.65
		sp.local_coords = false
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sp.emission_sphere_radius = 0.35
		sp.spread = 35.0
		sp.initial_velocity_min = 2.8
		sp.initial_velocity_max = 5.6
		sp.gravity = Vector3(0.0, -7.0, 0.0)
		sp.damping_min = 1.0
		sp.damping_max = 2.2
		sp.scale_amount_min = 0.35
		sp.scale_amount_max = 0.85
		sp.scale_amount_curve = _puff_curve
		sp.color_ramp = _puff_ramp
		sp.mesh = _puff_mesh
		add_child(sp)
		_spray[d] = sp
	sp.emitting = on
	if on:
		sp.global_position = d.global_position + Vector3.UP * 0.15
		var back := -Vector3(v.x, 0.0, v.z).normalized()
		sp.direction = (back * 0.4 + Vector3.UP * 0.8 + Vector3(-back.z, 0.0, back.x) * 0.6).normalized()
