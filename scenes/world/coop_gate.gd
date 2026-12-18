extends Node3D
## Ворота в Ледяном валу — командное испытание «Живые зеркала».
##
## Луч отражается от сферического щита. В команде второй курьер направляет
## его в печать. В одиночку можно включить боковое зеркало, подойдя к нему.
## Хост управляет зарядом. Попадания и ожоги применяет владелец персонажа.
const KIT := preload("res://scenes/world/maze_kit.gd")
const CATCH_R := 1.6                ## Как далеко от центра дрона луч ещё отражается (м)
const BODY_H := 1.1                 ## Высота центра дрона над ногами (= высота луча)
const BURN_DPS := 10.0              ## Урон корпусу в секунду, пока дрон в луче
const SEAL_HALF := 1.4
const SEAL_FWD := 3.0               ## Печать вынесена вперёд от ворот (перед толщей вала)
const CHARGE_TIME := 4.0
const CHARGE_LEAK := 0.05           ## Сколько заряда утекает в секунду без луча
const SEND_INTERVAL := 0.1
const MAX_BOUNCES := 10
const MAX_DIST := 160.0

@export var gate_width := 9.0
@export var gate_height := 9.0
@export var beam_y := 1.1                        ## Высота луча (мировая) = высота центра дронов
@export var beacon_pos := Vector3.ZERO           ## Откуда выходит луч
@export var beacon_dir := Vector3(1, 0, 0)       ## Куда светит маяк
@export var zone := Rect2()                      ## Площадка (x, z) — где луч отражается от дронов
## Для бота-помощника: точка на луче маяка и точка за концом барьера
@export var bot_spot_a := Vector3.ZERO
@export var bot_spot_b := Vector3.ZERO

var charge := 0.0
var is_open := false
var chain: Array = []                            ## id дронов в цепочке (по порядку) — последний расчёт

var _seal_hit := false
var _lit := {}                                   ## id -> номер отражения (0 — первый)
var _hits := {}                                  ## id -> [откуда пришёл луч, направление луча]
var _door: AnimatableBody3D
var _relay: MeshInstance3D
var _relay_active := false
var _relay_hit := false
var _relay_light: OmniLight3D
var _seal_light: OmniLight3D
var _guide: Node3D
var _seal: Node3D
var _lift := 0.0
var _beam_parts: Array[MeshInstance3D] = []
var _hit_light: OmniLight3D
var _sparks: GPUParticles3D
var _send := 0.0
var _pulse := 0.0
var _auras := {}                                 ## узел дрона -> поле отражения
var _aura_mesh: SphereMesh


func _ready() -> void:
	add_to_group("coop_gate")
	_build_door()
	_build_seal()
	_build_beacon()
	_build_beam()
	_aura_mesh = SphereMesh.new()
	_aura_mesh.radius = 1.0
	_aura_mesh.height = 2.0
	_aura_mesh.radial_segments = 24
	_aura_mesh.rings = 12


# ---------------------------------------------------------------------------
#  Построение
# ---------------------------------------------------------------------------
func _build_door() -> void:
	_door = AnimatableBody3D.new()
	add_child(_door)
	KIT.show_part(_door, "Door")
	KIT.box(_door, Vector3(0, gate_height * 0.5, 0), Vector3(gate_width + 0.18, gate_height, 2.2))
	KIT.box(_door, Vector3(0, 1.15, 1.88), Vector3(2.42, 2.3, 1.68))
	var frame := StaticBody3D.new()
	add_child(frame)
	KIT.show_part(frame, "Lintel")
	for side in [-1, 1]:
		KIT.box(frame, Vector3(side * 5.2, 5, 0), Vector3(1.38, 10, 4.12))
	KIT.box(frame, Vector3(0, 9.76, 0), Vector3(11.76, 1.3, 3.76))


func _lamp(parent: Node3D, pos: Vector3, color: Color) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = 5.0
	lamp.position = pos
	parent.add_child(lamp)
	return lamp


func _build_seal() -> void:
	_seal = KIT.show_part(_door, "Iris", Vector3(0, beam_y - global_position.y, SEAL_FWD - 0.25))
	_seal_light = _lamp(_door, _seal.position + Vector3.BACK, Color(1, 0.38, 0.07))


func _build_beacon() -> void:
	var emitter := StaticBody3D.new()
	add_child(emitter)
	emitter.global_position = beacon_pos
	emitter.rotation.y = PI * 0.5
	KIT.show_part(emitter, "Emitter")
	KIT.box(emitter, Vector3(0, 0, -1.36), Vector3(2.34, 2.04, 2.58))
	_lamp(emitter, Vector3.BACK * 0.52, Color(1, 0.32, 0.055)).light_energy = 3.0
	_relay = KIT.show_part(self, "Relay", Vector3(40, 0.075, 8), -0.84)
	_relay_light = _lamp(_relay, Vector3(0, 1.55, 0.65), Color(0.06, 0.78, 1))
	_guide = Node3D.new()
	add_child(_guide)
	# Входной створ. Попадание по касательной под 45° направляет луч на север.
	var offset := CATCH_R / sqrt(2.0)
	_guide.global_position = bot_spot_a + Vector3(offset, 0, offset)
	for side in [-1, 1]:
		KIT.show_part(_guide, "Post", Vector3(side * 1.18, 0, 0)).scale = Vector3.ONE * 0.58
	var stand := StaticBody3D.new()
	_relay.add_child(stand)
	KIT.box(stand, Vector3(0, 0.2, 0), Vector3(2.1, 0.4, 1.55))
	KIT.box(stand, Vector3(0, 1.2, 0), Vector3(1.85, 1.68, 0.35))
	# Слой 1 нужен трассировке, поэтому для оптики исключаем стойку в trace().
	stand.name = "Stand"


func _build_beam() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/solar_ray.gdshader")
	var glow := CylinderMesh.new()
	glow.top_radius = 0.66
	glow.bottom_radius = 0.66
	glow.height = 1.0
	glow.radial_segments = 48
	glow.rings = 1
	glow.cap_top = false
	glow.cap_bottom = false
	glow.material = mat
	for k in MAX_BOUNCES + 2:
		var mi := MeshInstance3D.new()
		mi.mesh = glow
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_beam_parts.append(mi)
	_hit_light = OmniLight3D.new()
	_hit_light.top_level = true
	_hit_light.light_color = Color(1.0, 0.75, 0.4)
	_hit_light.light_energy = 2.0
	_hit_light.omni_range = 4.0
	add_child(_hit_light)
	_sparks = FX.particles(Color(1.0, 0.8, 0.4), 40, 0.5, 0.05, 1.5, 4.0, Vector3(0, -6, 0), 120.0, false, true)
	_sparks.top_level = true
	add_child(_sparks)


# ---------------------------------------------------------------------------
#  Дроны-зеркала
# ---------------------------------------------------------------------------
func in_zone(p: Vector3) -> bool:
	return zone.has_point(Vector2(p.x, p.z)) and absf(p.y - global_position.y) < 4.0


## Все дроны на площадке: [узел, id, центр корпуса]
func _reflectors() -> Array:
	var out := []
	if is_open:
		return out
	var nodes: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("coop_helper")
	for d in nodes:
		var n := d as Node3D
		if bool(n.get("is_dead")) or not in_zone(n.global_position):
			continue
		out.append([n, int(n.get("peer_id")), n.global_position + Vector3.UP * BODY_H])
	return out


func seal_center() -> Vector3:
	return Vector3(global_position.x, beam_y, global_position.z + SEAL_FWD)


## Зеркальное отражение от окружности в плоскости луча. Обратная функция
## нужна курьерам, чтобы тем же законом навести свой щит на следующую цель.
static func turn_for_offset(b: float) -> float:
	return signf(b if b != 0.0 else 1.0) * 2.0 * acos(clampf(absf(b) / CATCH_R, 0.0, 1.0))


static func offset_for_turn(angle: float) -> float:
	return signf(angle) * CATCH_R * cos(absf(angle) * 0.5)


## Сторона «вбок» от луча (для знака смещения)
static func side_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0.0, d.x)


## Пустить луч. Возвращает точки ломаной; заполняет _lit, _hits, chain, _seal_hit.
func trace() -> Array[Vector3]:
	var refl := _reflectors()
	var pts: Array[Vector3] = [beacon_pos]
	var o := beacon_pos
	var d := Vector3(beacon_dir.x, 0.0, beacon_dir.z).normalized()
	_relay_hit = false
	_lit.clear()
	_hits.clear()
	chain.clear()
	_seal_hit = false
	if is_open:
		return pts
	var skip: Array[RID] = [(_relay.get_node("Stand") as StaticBody3D).get_rid()]
	for r in refl:
		if r[0] is CollisionObject3D:
			skip.append((r[0] as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	var used := {}
	for bounce in MAX_BOUNCES:
		var best_t := MAX_DIST
		var best: Array = []
		var best_b := 0.0
		for r in refl:
			if used.has(r[0]):
				continue
			var c: Vector3 = r[2]
			var t := (c - o).dot(d)
			if t < 0.3 or t - CATCH_R > best_t:
				continue
			var off := c - (o + d * t)
			var b := off.dot(side_of(d))
			if absf(b) < CATCH_R and absf(off.y) < 1.0:
				var entry := maxf(0.15, t - sqrt(maxf(0.0, CATCH_R * CATCH_R - b * b)))
				if entry >= best_t:
					continue
				best_t = entry
				best = r
				best_b = b
		# Зеркало ловит отражение, только если путь до него не перекрыт.
		var mirror := _relay.global_position
		mirror.y = beam_y
		if _relay_active and not _relay_hit and not chain.is_empty() and d.z < -0.1:
			var mt := (mirror.z - o.z) / d.z
			if mt > 0.2 and mt < best_t and absf(o.x + d.x * mt - mirror.x) < 1.0:
				best_t = mt
				best = ["relay"]
		var den := d.z
		if (_relay_hit or chain.size() >= 2) and absf(den) > 0.001:
			var st := (seal_center().z - o.z) / den
			if st > 0.2 and st < best_t:
				var sp := o + d * st
				if absf(sp.x - seal_center().x) < SEAL_HALF and d.z < 0.0:
					best_t = st
					best = ["seal"]
		var q := PhysicsRayQueryParameters3D.create(o + d * 0.05, o + d * best_t, 1)
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			pts.append(hit["position"])
			break
		if best.is_empty():
			pts.append(o + d * best_t)
			break
		if best[0] is String:
			if best[0] == "relay":
				_relay_hit = true
				pts.append(mirror)
				o = mirror
				d = mirror.direction_to(seal_center())
				continue
			pts.append(o + d * best_t)
			_seal_hit = true
			break
		var c := o + d * best_t
		var id: int = best[1]
		pts.append(c)
		_lit[id] = bounce
		_hits[id] = [o, d, c]
		chain.append(id)
		used[best[0]] = true
		d = d.rotated(Vector3.UP, turn_for_offset(best_b))
		# Устойчивый захват узкой мишени при точном шаге. Стены всё равно проверяет raycast.
		var target := mirror if _relay_active and bounce == 0 else seal_center()
		if (_relay_active or bounce > 0) and d.dot(c.direction_to(target)) > 0.976:
			d = c.direction_to(target)
		o = c
	return pts


# ---------------------------------------------------------------------------
#  Каждый кадр
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_pulse += delta
	var solo := Network.players.size() <= 1
	if _relay.visible != solo:
		_relay.visible = solo
		(_relay.get_node("Stand") as StaticBody3D).collision_layer = 1 if solo else 0
		_relay_active = false
	if solo and not _relay_active:
		var me := Network.local_player
		if me and not me.is_dead and me.global_position.distance_to(_relay.global_position) < 3.2:
			_relay_active = true
			get_tree().call_group("level", "show_banner", "Зеркало включено", "Встань между двумя огнями у луча")
	_guide.visible = not is_open
	_relay_light.light_energy = (3.0 if _relay_active else 1.3 + sin(_pulse * 4.0)) if not is_open else 0.0
	var pts := trace()
	if multiplayer.is_server():
		_host_step(delta)
	_update_auras(delta)
	_local_burn(delta)
	# луч
	for k in _beam_parts.size():
		var part := _beam_parts[k]
		if k < pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var seg := a.distance_to(b)
			part.visible = seg > 0.01
			var dir := (b - a) / maxf(seg, 0.001)
			var x := Vector3.UP.cross(dir).normalized()
			if x.length() < 0.5:
				x = Vector3.RIGHT
			var bas := Basis(x, dir, x.cross(dir).normalized())
			var w := 1.0 + 0.035 * sin(_pulse * 8.0 + k)
			part.global_transform = Transform3D(bas.scaled_local(Vector3(w, seg, w)), (a + b) * 0.5)
		else:
			part.visible = false
	var end := pts[pts.size() - 1]
	_hit_light.visible = not is_open
	_hit_light.global_position = end
	_sparks.global_position = end
	_sparks.emitting = not is_open
	# печать
	_seal_light.light_energy = 0.6 + charge * 4.0 + (1.5 if _seal_hit else 0.0)
	_seal.rotation.z += delta * (0.23 + charge * 3.8)
	if is_open:
		_lift = minf(_lift + delta / 2.5, 1.0)
		_door.position.y = -smoothstep(0.0, 1.0, _lift) * (gate_height + 0.3)


## Силовое поле корпуса: вспыхивает, когда дрон в луче
func _update_auras(_delta: float) -> void:
	for node in _auras.keys():
		if not is_instance_valid(node) or not is_instance_valid(_auras[node]):
			_auras.erase(node)
			continue
		_auras[node].visible = false
	for node in get_tree().get_nodes_in_group("player"):
		var id := int(node.get("peer_id"))
		if not _lit.has(id):
			continue
		if not _auras.has(node) or not is_instance_valid(_auras[node]):
			var mi := MeshInstance3D.new()
			mi.mesh = _aura_mesh
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/reflector.gdshader")
			mi.material_override = mat
			mi.scale = Vector3.ONE * CATCH_R
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var light := _lamp(mi, Vector3.ZERO, Color(1.0, 0.28, 0.055))
			light.light_energy = 1.65
			node.add_child(mi)
			_auras[node] = mi
		var field: MeshInstance3D = _auras[node]
		field.visible = true
		field.global_position = Vector3(node.global_position.x, beam_y, node.global_position.z)
		var normal := field.global_position.direction_to(_hits[id][2])
		field.material_override.set_shader_parameter("contact", normal)


## Луч жжёт свой дрон (и ботов-курьеров у хоста); подсказка внизу экрана
func _local_burn(delta: float) -> void:
	for b in get_tree().get_nodes_in_group("player"):
		if b.get("is_bot") and b != Network.local_player and _lit.has(int(b.get("peer_id"))):
			var at: Vector3 = (b as Node3D).global_position + Vector3.UP * BODY_H
			at += at.direction_to(_hits[int(b.get("peer_id"))][2]) * 0.3
			b.take_damage(BURN_DPS * delta, "burn", at)
	var me: Node3D = Network.local_player
	if me == null or is_open or not in_zone(me.global_position):
		return
	var id := int(me.get("peer_id"))
	if _lit.has(id):
		var hit_at: Vector3 = me.global_position + Vector3.UP * BODY_H
		hit_at += hit_at.direction_to(_hits[id][2]) * 0.3
		me.take_damage(BURN_DPS * delta, "burn", hit_at)
		me.add_shake(0.04)


func _host_step(delta: float) -> void:
	if not is_open:
		if _seal_hit:
			charge = minf(charge + delta / CHARGE_TIME, 1.0)
			if charge >= 1.0:
				_open.rpc()
		else:
			charge = maxf(charge - delta * CHARGE_LEAK, 0.0)
	_send -= delta
	if _send <= 0.0:
		_send = SEND_INTERVAL
		_state.rpc(charge)


@rpc("authority", "call_remote", "unreliable_ordered")
func _state(new_charge: float) -> void:
	charge = new_charge


@rpc("authority", "call_local", "reliable")
func _open() -> void:
	if is_open:
		return
	is_open = true
	charge = 1.0
	var me = Network.local_player
	if me and me.global_position.distance_to(global_position) < 80.0:
		me.add_shake(0.3)
	get_tree().call_group("level", "show_banner", "Луч дошёл до печати!", "Ледяной вал открыт — путь на север свободен")


# ---------------------------------------------------------------------------
#  Для бота-помощника (только у хоста). Бот встаёт либо на луч маяка (точка A)
#  и отражает его на игрока (или в точку B), либо — если луч уже ловит игрок —
#  за конец барьера (точка B) и отражает луч в печать. Целится бот, как и игрок, —
#  смещаясь вбок от линии луча.
# ---------------------------------------------------------------------------
func _bot_role(bot: Node) -> int:
	var human := false
	if not chain.is_empty():
		var first = Network.find_player(int(chain[0]))
		human = first != null and not first.get("is_bot")
	var want := 1 if human else 0
	for b in get_tree().get_nodes_in_group("player"):
		if b != bot and b.get("is_bot") and int(b.get("_claimed_slot")) == 0:
			want = 1
	var cur := int(bot.get("_claimed_slot"))
	if cur < 0 or cur == want:
		bot.set_meta("role_wait", 0.0)
		return want
	var waited: float = bot.get_meta("role_wait", 0.0) + 0.4
	bot.set_meta("role_wait", waited)
	return want if waited >= 2.0 else cur


## Куда боту встать: в свою точку, но со сдвигом поперёк луча — чтобы отражение ушло к цели
func bot_target(bot: Node3D, _owner_node: Node3D) -> Vector3:
	if is_open:
		return Vector3.INF
	var role := _bot_role(bot)
	bot.set("_claimed_slot", role)
	var id := int(bot.get("peer_id"))
	var spot := bot_spot_a if role == 0 else bot_spot_b
	var o: Vector3
	var d: Vector3
	if _hits.has(id):
		o = _hits[id][0]
		d = _hits[id][1]
	elif role == 0:
		o = beacon_pos
		d = Vector3(beacon_dir.x, 0, beacon_dir.z).normalized()
	else:
		return spot            # ждём, пока луч дойдёт
	var target: Vector3
	if role == 0:
		target = bot_spot_b + Vector3.UP * BODY_H
		for p in get_tree().get_nodes_in_group("player"):
			var pn := p as Node3D
			if in_zone(pn.global_position) and not bool(pn.get("is_dead")) and not pn.get("is_bot") and pn.global_position.z < spot.z - 3.0:
				target = pn.global_position + Vector3.UP * BODY_H
				break
	else:
		target = seal_center()
	# точка на линии луча возле своей точки; если оттуда отражение упрётся
	# в торос — сдвигаемся вдоль луча, пока путь до цели не станет чистым
	var t0 := (spot + Vector3.UP * BODY_H - o).dot(d)
	var best := Vector3.INF
	for k in 25:
		var shift := (float((k + 1) / 2) * 0.6) * (1.0 if k % 2 == 1 else -1.0)
		var t := t0 + shift
		if t < 1.0:
			continue
		var on_line := o + d * t
		var out := target - on_line
		out.y = 0.0
		var angle := d.signed_angle_to(out.normalized(), Vector3.UP)
		var b := offset_for_turn(angle)
		var pos := on_line + side_of(d) * b + d * sqrt(maxf(0.0, CATCH_R * CATCH_R - b * b))
		if best == Vector3.INF:
			best = pos
		if not in_zone(Vector3(pos.x, global_position.y, pos.z)):
			continue
		if _clear_path(pos, target):
			best = pos
			break
	return Vector3(best.x, spot.y, best.z)


## Свободен ли путь луча от точки (на высоте луча) до цели
func _clear_path(from: Vector3, to: Vector3) -> bool:
	var a := Vector3(from.x, to.y, from.z)
	var e := to - (to - a).normalized() * 1.2     # саму печать/ворота не считаем помехой
	var ex: Array[RID] = []
	for n in get_tree().get_nodes_in_group("player"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	# три параллельных луча: с запасом, чтобы не чиркать по краю тороса
	var sd := side_of((e - a).normalized()) * 0.4
	for k in [0.0, 1.0, -1.0]:
		var q := PhysicsRayQueryParameters3D.create(a + sd * k, e + sd * k, 1)
		q.exclude = ex
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return false
	return true


func bot_work(_bot: Node3D, _delta: float) -> void:
	pass


func bot_release(_bot: Node) -> void:
	pass
