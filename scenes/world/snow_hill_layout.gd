extends RefCounted
## План Снежной горы (шаги 139–142) — общий для рельефа (terrain.gd) и строителя (snow_hill.gd).
##
## С юга на север:
##   215…160    узкий проход по льду, перегорожен камнями — обход по тонкому льду (lake_rocks.gd)
##   160…146    уступ у края пропасти: нижняя станция подъёмника
##   146…62     ПРОПАСТЬ во всю ширину (дно ~-70); над ней — подъёмник-«турник»
##   62…-20     отвесная стена горы (260 м)
##   -20…-50    вершина (190 м): верхняя станция, стойка сноубордов, старт
##   -50…-2342  Открытая чаша, лесные траверсы и двухкилометровая погоня:
##              разгон и трамплин → вираж → длинный траверс через лес → шпилька → гребень над ущельями →
##              шпилька → траверс с комами (катятся сзади и наводятся) → трамплины → финиш.
##              С трассы можно съехать в лес и катиться напрямик (заблудиться).
##
## Трасса — ломаная с закруглёнными углами (PATH, радиусы R). Для любой точки — ближайшая точка трассы:
## расстояние поперёк (d, + справа по ходу), длина пути s, z этой точки (рельеф трассы — ровный поперёк).

const Z_FOOT := 160.0
const LEDGE_Y := 0.35
const CHASM_S := 146.0
const CHASM_N := 44.0
const CHASM_Y := -70.0
const CHASM_HALF_W := 720.0        ## Расширенная долина пропасти (~1.44 км в ширину)
const ASCENT_A := Vector2(250.0, 98.0)  ## Начало пологой тропы подъёма на дне пропасти
const ASCENT_B := Vector2(72.0, 152.0)   ## Выход тропы на южный уступ к подъёмнику
const Z_TOP := -20.0                ## край вершины (верх стены)
const Z_START := -52.0              ## стартовые ворота
const HILL_SHIFT := 1700.0         ## Насколько удлинена Снежная гора (северные зоны сдвинуты на эту величину)
const Z_END := -654.0 - HILL_SHIFT ## −2354: 4× длиннее склон и лес
const TOP_Y := 300.0
const END_Y := -2.5
const OPEN_Z := -640.0             ## До −640 по центру — гигантский чистый простор; дальше за ~240 м лес плавно сгущается
const FOREST_Z := -780.0           ## Вход в лесную трассу
const FOREST_END_Z := -1700.0      ## Выход из леса (к −1840 плавно сходит на нет перед участком глыб)
const OPEN_HALF_W := 2350.0        ## Полуширина максимальной открытой снежной чаши (~4.7 км в поперечнике)
const FAST_X := 420.0              ## Дальше этого от оси X трасса не влияет на рельеф (ускорение генерации)

## Подъёмник: трос с естественным провисанием (x = LIFT_X); перекладина на ROD ниже троса, ноги — на HANG ниже рук
const LIFT_X := 0.0
const ROD := 1.6
const HANG := 2.02
const CABLE := [Vector2(153.0, 4.0), Vector2(100.0, 57.0), Vector2(-22.0, 309.6), Vector2(-36.0, 303.62)]   ## (z, y троса)
const CABLE_SAG := [0.85, 4.2, 0.12]   ## провис пролётов, м
const TOWER_Z := 100.0

## Трасса: гигантский открытый склон с плавным предлесьем → вход в густой лес → два лесных траверса → склон комов → трамплины → финиш
const PATH := [
	Vector3(0.0, -50.0, 0.0),
	Vector3(0.0, -780.0, 55.0),
	Vector3(330.0, -960.0, 34.0),
	Vector3(-330.0, -1180.0, 34.0),
	Vector3(330.0, -1420.0, 34.0),
	Vector3(-280.0, -1660.0, 32.0),
	# Три широких разворота. Пары дуг по 48 м разделяют
	# четыре траверса и оставляют место для ухода от глыбы.
	Vector3(264.44, -1708.0, 48.0),
	Vector3(264.44, -1814.0, 48.0),
	Vector3(-264.44, -1846.0, 48.0),
	Vector3(-264.44, -1952.0, 48.0),
	Vector3(264.44, -1986.0, 48.0),
	Vector3(264.44, -2092.0, 48.0),
	Vector3(-154.0, -2170.0, 28.0),
	Vector3(40.0, -2295.0, 24.0),
	Vector3(0.0, -2342.0, 0.0),
]
const HALF_W := 24.0                ## полуширина трассы
const EDGE_W := 22.0                ## за краем трассы — переход к склону (насыпь/выемка)
const RIDGE_HALF := 4.5
const GULLY_D := 14.0

## Склон горы по z (без трассы): просторный склон ~8–11° по всей 2.3 км длине, ниже — выкат к финишу
const SLOPE := [[-20.0, 300.0], [-45.0, 300.0], [-75.0, 292.0], [-340.0, 242.0], [-640.0, 188.0],
		[-960.0, 138.0], [-1300.0, 94.0], [-1660.0, 56.0], [-1960.0, 26.0], [-2210.0, 6.5],
		[-2320.0, -2.5], [-2360.0, -2.5]]

# --- построенная трасса (лениво, один раз) ---
static var _prims: Array = []        ## [тип 0 — отрезок: a, b, s0, len; тип 1 — дуга: c, r, a0, da, s0, len]
static var _total := 0.0
static var _samples: Array = []      ## каждые 2 м: [Vector2 pos, Vector2 tan]
static var _corners: Array[float] = []  ## кэш s каждого поворота PATH[i]
static var _z_bins: Array = []       ## пространственные корзины по Z (50 м) для быстрого near / hill_info
const _BIN_Z := 50.0
const _BIN_TOP := 20.0
const _BIN_COUNT := 52               ## от +20 до −2580


static func _build() -> void:
	if not _prims.is_empty():
		return
	var pts: Array[Vector2] = []
	var rads: Array[float] = []
	for p in PATH:
		pts.append(Vector2(p.x, p.y))
		rads.append(p.z)
	var cur := pts[0]
	var s := 0.0
	_corners = [0.0]
	for i in range(1, pts.size()):
		var a := (pts[i] - pts[i - 1]).normalized()
		var end := pts[i]
		var arc := []
		if i < pts.size() - 1 and rads[i] > 0.0:
			var b := (pts[i + 1] - pts[i]).normalized()
			var th := acos(clampf(a.dot(b), -1.0, 1.0))
			var t := rads[i] * tan(th * 0.5)
			var t1 := pts[i] - a * t
			var t2 := pts[i] + b * t
			var cr := a.x * b.y - a.y * b.x
			var nrm := Vector2(-a.y, a.x) * signf(cr)
			var c := t1 + nrm * rads[i]
			var a0 := (t1 - c).angle()
			var a1 := (t2 - c).angle()
			var da := wrapf(a1 - a0, -PI, PI)
			end = t1
			arc = [c, rads[i], a0, da]
		var ln := cur.distance_to(end)
		_prims.append([0, cur, end, s, ln])
		s += ln
		if not arc.is_empty():
			var al: float = absf(float(arc[3])) * float(arc[1])
			_prims.append([1, arc[0], arc[1], arc[2], arc[3], s, al])
			_corners.append(s + al * 0.5)
			s += al
			var c2: Vector2 = arc[0]
			cur = c2 + Vector2.from_angle(float(arc[2]) + float(arc[3])) * float(arc[1])
		else:
			_corners.append(s)
			cur = end
	_total = s
	var k := 0.0
	while k <= _total:
		_samples.append(_eval(k))
		k += 2.0
	_z_bins.resize(_BIN_COUNT)
	for bi in _BIN_COUNT:
		_z_bins[bi] = []
	var pad := HALF_W + WIDE_ADD + EDGE_W + 25.0
	for pi in _prims.size():
		var pr: Array = _prims[pi]
		var zlo: float
		var zhi: float
		if int(pr[0]) == 0:
			var a2: Vector2 = pr[1]
			var b2: Vector2 = pr[2]
			zlo = minf(a2.y, b2.y) - pad
			zhi = maxf(a2.y, b2.y) + pad
		else:
			var c3: Vector2 = pr[1]
			var r3: float = pr[2]
			zlo = c3.y - r3 - pad
			zhi = c3.y + r3 + pad
		var bi0 := clampi(int(floor((_BIN_TOP - zhi) / _BIN_Z)), 0, _BIN_COUNT - 1)
		var bi1 := clampi(int(floor((_BIN_TOP - zlo) / _BIN_Z)), 0, _BIN_COUNT - 1)
		for bi2 in range(bi0, bi1 + 1):
			(_z_bins[bi2] as Array).append(pi)


static func _eval(s: float) -> Array:
	for pr in _prims:
		if int(pr[0]) == 0:
			var s0: float = pr[3]
			var ln: float = pr[4]
			if s <= s0 + ln or pr == _prims[_prims.size() - 1]:
				var a: Vector2 = pr[1]
				var b: Vector2 = pr[2]
				var u := clampf((s - s0) / maxf(ln, 0.001), 0.0, 1.0)
				return [a.lerp(b, u), (b - a).normalized()]
		else:
			var s1: float = pr[5]
			var al: float = pr[6]
			if s <= s1 + al:
				var c: Vector2 = pr[1]
				var r: float = pr[2]
				var da: float = pr[4]
				var ang: float = float(pr[3]) + da * clampf((s - s1) / al, 0.0, 1.0)
				var pos := c + Vector2.from_angle(ang) * r
				var tn := Vector2.from_angle(ang + PI * 0.5 * signf(da))
				return [pos, tn]
	var last: Array = _prims[_prims.size() - 1]
	return [last[2], ((last[2] as Vector2) - (last[1] as Vector2)).normalized()]


static func total() -> float:
	_build()
	return _total


## Точка трассы (x, z) на длине s
static func at(s: float) -> Vector2:
	_build()
	var i := clampi(int(s / 2.0), 0, _samples.size() - 2)
	var u := clampf((s - i * 2.0) / 2.0, 0.0, 1.0)
	return (_samples[i][0] as Vector2).lerp(_samples[i + 1][0], u)


## Направление трассы (x, z) на длине s
static func dir(s: float) -> Vector2:
	_build()
	var i := clampi(int(s / 2.0), 0, _samples.size() - 2)
	var u := clampf((s - i * 2.0) / 2.0, 0.0, 1.0)
	return (_samples[i][1] as Vector2).lerp(_samples[i + 1][1], u).normalized()


## Ближайшие точки кусков трассы в Z-корзине: [d (поперёк, + справа по ходу), s, z точки трассы, внутри_участка]
static func near_all(x: float, z: float) -> Array:
	_build()
	var bi := clampi(int(floor((_BIN_TOP - z) / _BIN_Z)), 0, _BIN_COUNT - 1)
	var list_idx: Array = _z_bins[bi]
	if list_idx.is_empty():
		list_idx = range(_prims.size())
	var q := Vector2(x, z)
	var out := []
	for pi in list_idx:
		var pr: Array = _prims[int(pi)]
		var d := 0.0
		var s := 0.0
		var pz := 0.0
		var interior := false
		if int(pr[0]) == 0:
			var a: Vector2 = pr[1]
			var b: Vector2 = pr[2]
			var ab := b - a
			var ln: float = pr[4]
			var raw_u := (q - a).dot(ab) / maxf(ln * ln, 0.0001)
			interior = raw_u >= 0.0 and raw_u <= 1.0
			var u := clampf(raw_u, 0.0, 1.0)
			var p := a + ab * u
			var t := ab / maxf(ln, 0.001)
			var pd := (q - p).dot(Vector2(-t.y, t.x))       # «+» — справа по ходу
			d = q.distance_to(p) * (1.0 if pd >= 0.0 else -1.0)
			s = float(pr[3]) + u * ln
			pz = p.y
		else:
			var c: Vector2 = pr[1]
			var r: float = pr[2]
			var a0: float = pr[3]
			var da: float = pr[4]
			var ang := (q - c).angle()
			var rel := wrapf(ang - a0, -PI, PI) * signf(da)
			var lim := absf(da)
			interior = rel >= 0.0 and rel <= lim
			if not interior:
				# вне дуги — ближайший конец
				var e0 := c + Vector2.from_angle(a0) * r
				var e1 := c + Vector2.from_angle(a0 + da) * r
				if q.distance_to(e0) < q.distance_to(e1):
					rel = 0.0
				else:
					rel = lim
			var pa := a0 + rel * signf(da)
			var p2 := c + Vector2.from_angle(pa) * r
			var tn := Vector2.from_angle(pa + PI * 0.5 * signf(da))
			var pd2 := (q - p2).dot(Vector2(-tn.y, tn.x))
			d = q.distance_to(p2) * (1.0 if pd2 >= 0.0 else -1.0)
			s = float(pr[5]) + rel * r
			pz = p2.y
		out.append([d, s, pz, interior])
	return out


## Ближайшая точка трассы: [d, s, z]
static func near(x: float, z: float) -> Array:
	var best: Array = []
	var bd := INF
	for e in near_all(x, z):
		if absf(float(e[0])) < bd:
			bd = absf(float(e[0]))
			best = e
	return best


## Высота склона по z (без трассы)
static func slope_y(z: float) -> float:
	var n := SLOPE.size()
	if z >= float(SLOPE[0][0]):
		return float(SLOPE[0][1])
	if z <= float(SLOPE[n - 1][0]):
		return float(SLOPE[n - 1][1])
	var i := 0
	while i < n - 2 and z < float(SLOPE[i + 1][0]):
		i += 1
	var z0: float = SLOPE[i][0]
	var z1: float = SLOPE[i + 1][0]
	var y0: float = SLOPE[i][1]
	var y1: float = SLOPE[i + 1][1]
	if absf(y1 - y0) < 0.01:
		return y0
	var ym: float = SLOPE[maxi(i - 1, 0)][1]
	var zm: float = SLOPE[maxi(i - 1, 0)][0]
	var yp: float = SLOPE[mini(i + 2, n - 1)][1]
	var zp: float = SLOPE[mini(i + 2, n - 1)][0]
	var t := (z - z0) / (z1 - z0)
	var dz := z1 - z0
	var m0 := (y1 - ym) / (z1 - zm) * dz if i > 0 else 0.0
	var m1 := (yp - y0) / (zp - z0) * dz if i + 2 < n else 0.0
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * m0 + (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * m1


# --- участки трассы по длине s ---
static func s_of_corner(i: int) -> float:
	## s середины закругления в точке PATH[i]
	_build()
	return float(_corners[clampi(i, 0, _corners.size() - 1)])


## Где кончается открытый верхний склон и начинается лесная трасса
static func open_end_s() -> float:
	return s_of_corner(1)


## Доступная полуширина горы на этой z: от 430 м у льда плавно раскрывается к пропасти (±720 м) и далее к лесной чаше (±2350 м), затем сужается к 400 м у финиша
static func side_limit(z: float) -> float:
	if z > 250.0:
		return 430.0
	if z > -10.0:
		return lerpf(CHASM_HALF_W, 430.0, smoothstep(85.0, 250.0, z))
	if z > -240.0:
		return lerpf(CHASM_HALF_W, OPEN_HALF_W, 1.0 - smoothstep(-240.0, -10.0, z))
	if z > -900.0:
		return OPEN_HALF_W
	if z > -1750.0:
		return lerpf(650.0, OPEN_HALF_W, smoothstep(-1750.0, -900.0, z))
	return lerpf(400.0, 650.0, smoothstep(-2280.0, -1750.0, z))


## Естественный плавный изгиб северного гребня и боковых заливов пропасти (в центре у канатки и на восточной рампе = 0)
static func rim_warp_z(x: float, z := 0.0) -> float:
	var ax := absf(x)
	if ax <= 135.0:
		return 0.0
	# На южной стене защищаем зону восточной рампы (x до 280, z > 60); на северном обрыве волны начинаются уже за ±135 м
	var north_only := 1.0 - smoothstep(10.0, 70.0, z)
	var min_x := lerpf(285.0, 135.0, north_only)
	var k := smoothstep(min_x, min_x + 260.0, ax)
	return k * (24.0 * sin(x * 0.0068 + 0.6) + 12.0 * cos(x * 0.015 - 0.5))


## Естественная изогнутая кромка начала редкого предлесья: ~−640 в центре, до ~−585 на флангах с волной
static func treeline_z(x: float) -> float:
	var wave := 18.0 * sin(x * 0.011) + 10.0 * sin(x * 0.031 + 1.1)
	return OPEN_Z + 55.0 * smoothstep(320.0, 2100.0, absf(x)) + wave


## Плавное нарастание плотности огромного леса (~−640..−880), сплошная тайга до −1700, затухание перед участком глыб (−1840)
static func forest_density(x: float, z: float) -> float:
	var tz := treeline_z(x)
	var t := 1.0 - smoothstep(tz - 210.0, tz, z)
	var tail := smoothstep(-1840.0, -1700.0, z)
	return t * (0.30 + 0.70 * t) * tail


## 1.0 на открытой чаше, плавно переходит в 0.0 в глубине леса и возвращается на участке глыб (где широкая долина)
static func open_k(x: float, z: float) -> float:
	var d := forest_density(x, z)
	var top := 1.0 - smoothstep(Z_START - 6.0, Z_TOP, z)
	if z < -1700.0:
		return top * (1.0 - smoothstep(0.15, 0.72, d))
	return top * (1.0 - smoothstep(0.15, 0.72, d))


## Лес прямо на трассе (объезжай ёлки и брёвна): только ПОСЛЕ открытой верхней долины и ДО участка глыб
static func forest_k(s: float) -> float:
	var c1 := s_of_corner(1)
	var c5 := s_of_corner(5)
	return smoothstep(c1 + 25.0, c1 + 65.0, s) * (1.0 - smoothstep(c5 - 50.0, c5 - 10.0, s))


## Гребень в начале третьего траверса: узкий верх, по бокам — ущелья
static func ridge_k(_s: float) -> float:
	return 0.0          # шаг 144: гребня с ущельями больше нет — там широкий склон


## Ущелья долго мелеют (дно всё время под уклон)
static func gully_k(_s: float) -> float:
	return 0.0


## Широкий склон после леса для манёвров от преследующих глыб
const CHASE_EXIT := 12
const WIDE_ADD := 22.0
static func wide_k(s: float) -> float:
	var c5 := s_of_corner(5)
	var exit_s := s_of_corner(CHASE_EXIT)
	return smoothstep(c5 + 20.0, c5 + 75.0, s) * (1.0 - smoothstep(exit_s - 65.0, exit_s - 15.0, s))


## Полуширина трассы на длине s
static func half_w(s: float) -> float:
	return HALF_W + WIDE_ADD * wide_k(s)


static func chase_range() -> Vector2:
	return Vector2(s_of_corner(5) + 45.0, s_of_corner(CHASE_EXIT) - 30.0)


static func chase_turns() -> Array[float]:
	var turns: Array[float] = []
	for corner in range(6, CHASE_EXIT, 2):
		turns.append((s_of_corner(corner) + s_of_corner(corner + 1)) * 0.5)
	return turns


static func kickers_s() -> Array[float]:
	var exit_s := s_of_corner(CHASE_EXIT)
	var fin := finish_s()
	return [minf(exit_s + 45.0, fin - 82.0), minf(exit_s + 85.0, fin - 40.0)]


static func finish_s() -> float:
	return total() - 45.0


## Один проход: [высота, поперечное расстояние до трассы, длина пути s]
static func hill_info(x: float, z: float) -> Array:
	var base := slope_y(z)
	var list := near_all(x, z)
	var acc := 0.0
	var wsum := 0.0
	var e0: Array = list[0]
	var bd := INF
	for e in list:
		var d := absf(float(e[0]))
		if d < bd:
			bd = d
			e0 = e
	for e in list:
		if not bool(e[3]) and e != e0:
			continue
		var d := absf(float(e[0]))
		var hw := half_w(float(e[1]))
		if d > hw + EDGE_W:
			continue
		var w := 1.0 - smoothstep(hw, hw + EDGE_W, d)
		acc += w * (slope_y(float(e[2])) - base)
		wsum += w
	var h := base + (acc / maxf(wsum, 1.0) if wsum > 0.0 else 0.0)
	var gk := gully_k(float(e0[1]))
	if gk > 0.0:
		var dx := absf(float(e0[0]))
		var rh := RIDGE_HALF + (1.0 - ridge_k(float(e0[1]))) * 9.0
		h -= GULLY_D * gk * smoothstep(rh, rh + 6.0, dx) * (1.0 - smoothstep(30.0, 40.0, dx))
	return [h, bd, float(e0[1])]


## Рельеф трассы (без шума): склон + трасса ровная поперёк, гребень/ущелья
static func hill_y(x: float, z: float) -> float:
	return float(hill_info(x, z)[0])


## Высота оси трассы на длине s
static func run_y_s(s: float) -> float:
	var p := at(s)
	return slope_y(p.y)


## Рельеф от льда до вершины: уступ → пропасть → стена (в центре для канатки отвеснее, по флангам мягкий гребень без пилообразных ступеней) → вершина
static func face_y(z: float, x := 0.0) -> float:
	var zw := z + rim_warp_z(x, z)
	if zw >= CHASM_S + 2.0:
		return LEDGE_Y
	if zw >= CHASM_S - 6.0:
		return lerpf(CHASM_Y, LEDGE_Y, smoothstep(CHASM_S - 6.0, CHASM_S + 2.0, zw))
	var s_soft := smoothstep(95.0, 290.0, absf(x))
	var chasm_n_eff := CHASM_N + 12.0 * s_soft
	if zw >= chasm_n_eff:
		return CHASM_Y
	var z_top_eff := Z_TOP - 28.0 * s_soft
	if zw >= z_top_eff:
		var t := (chasm_n_eff - zw) / (chasm_n_eff - z_top_eff)
		var curve_lift := lerpf(pow(t, 2.5), t * t * (3.0 - 2.0 * t) * 0.78 + pow(t, 2.0) * 0.22, s_soft)
		return CHASM_Y + (TOP_Y - CHASM_Y) * curve_lift
	return TOP_Y


## Река на дне пропасти (шаг 143): петляет вдоль пропасти; вода — RIVER_Y, русло глубже
const RIVER_Y := CHASM_Y - 1.6


static func river_z(x: float) -> float:
	return (CHASM_S + CHASM_N) * 0.5 + 12.0 * sin(x * 0.02) + 5.0 * sin(x * 0.051 + 1.0)


static func river_hw(x: float) -> float:
	return 6.5 + 2.0 * sin(x * 0.033 + 0.4)


# Одна система координат для подвеса, кистей и анимации других игроков.
static func hanger_basis(yaw: float, swing: float, roll: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, swing * 0.45) * Basis(Vector3.FORWARD, roll * 0.60)


static func cable_len() -> float:
	var s := 0.0
	for i in CABLE.size() - 1:
		s += (CABLE[i + 1] as Vector2).distance_to(CABLE[i])
	return s


## Возвращает (индекс пролёта, u внутри пролёта 0..1, длина пролёта)
static func cable_span(k: float) -> Vector3:
	var total_l := cable_len()
	var want := clampf(k, 0.0, 1.0) * total_l
	for i in CABLE.size() - 1:
		var a: Vector2 = CABLE[i]
		var b: Vector2 = CABLE[i + 1]
		var seg := a.distance_to(b)
		if want <= seg or i == CABLE.size() - 2:
			return Vector3(float(i), clampf(want / maxf(seg, 0.001), 0.0, 1.0), seg)
		want -= seg
	return Vector3(0.0, 0.0, 1.0)


## Нормализованные k промежуточных опор (для щелчка и вибрации на роликовых балансирах)
static func cable_tower_ks() -> Array[float]:
	var total_l := cable_len()
	var s0 := (CABLE[1] as Vector2).distance_to(CABLE[0])
	var s1 := (CABLE[2] as Vector2).distance_to(CABLE[1])
	return [s0 / total_l, (s0 + s1) / total_l]


static func _raw_cable_2d(want: float) -> Vector2:
	for i in CABLE.size() - 1:
		var a: Vector2 = CABLE[i]
		var b: Vector2 = CABLE[i + 1]
		var seg := a.distance_to(b)
		if want <= seg or i == CABLE.size() - 2:
			var u := clampf(want / maxf(seg, 0.001), 0.0, 1.0)
			return a.lerp(b, u) - Vector2(0.0, float(CABLE_SAG[i]) * 4.0 * u * (1.0 - u))
		want -= seg
	return CABLE[0]


static func cable_point(k: float, extra_sag := 0.0) -> Vector3:
	var total_l := cable_len()
	var want := clampf(k, 0.0, 1.0) * total_l
	# Сглаживание стыков на опорах (±3 м) — имитация длинных роликовых балансиров
	var p := _raw_cable_2d(want)
	var sp := cable_span(k)
	var i := int(sp.x)
	var u := sp.y
	if want > 2.5 and want < total_l - 2.5:
		var w := 3.2
		var p_m := _raw_cable_2d(maxf(want - w, 0.0))
		var p_p := _raw_cable_2d(minf(want + w, total_l))
		var smooth_p := (p_m + p + p + p_p) * 0.25
		# Работает мягко только вблизи вершин опор
		var edge := 0.0
		if i == 0 and u * sp.z > sp.z - 4.0:
			edge = smoothstep(sp.z - 4.0, sp.z, u * sp.z)
		elif i == 1 and u * sp.z < 4.0:
			edge = 1.0 - smoothstep(0.0, 4.0, u * sp.z)
		elif i == 1 and u * sp.z > sp.z - 3.0:
			edge = smoothstep(sp.z - 3.0, sp.z, u * sp.z)
		elif i == 2 and u * sp.z < 3.0:
			edge = 1.0 - smoothstep(0.0, 3.0, u * sp.z)
		p = p.lerp(smooth_p, edge * 0.75)
	if extra_sag != 0.0:
		var w_span := 1.0 if i == 1 else (0.35 if i == 0 else 0.05)
		p.y -= extra_sag * w_span * 4.0 * u * (1.0 - u)
	return Vector3(LIFT_X, p.y, p.x)


static func lift_bottom() -> Vector3:
	return Vector3(LIFT_X, LEDGE_Y, (CABLE[0] as Vector2).x)


static func lift_top() -> Vector3:
	return Vector3(LIFT_X, TOP_Y, (CABLE[CABLE.size() - 1] as Vector2).x)


## Тропа подъёма со дна пропасти (t=0 на дне, t=1 на уступе) и расстояние до её оси
static func ascent_info(x: float, z: float) -> Vector2:
	var ab := ASCENT_B - ASCENT_A
	var l2 := ab.length_squared()
	var t := clampf((Vector2(x, z) - ASCENT_A).dot(ab) / maxf(l2, 0.001), 0.0, 1.0)
	var proj := ASCENT_A + ab * t
	return Vector2(t, Vector2(x, z).distance_to(proj))


static func over_chasm(p: Vector3) -> bool:
	var zw := p.z + rim_warp_z(p.x, p.z)
	return zw < CHASM_S - 1.0 and zw > CHASM_N - 30.0 and p.y < face_y(p.z, p.x) + 300.0


static func on_hill(p: Vector3) -> bool:
	return p.z < Z_FOOT + 4.0 and p.z > Z_END - 6.0
