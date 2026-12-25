extends Node
## Вид от первого лица (шаг 59). L — переключить. Узел "FPView" в каждом дроне, работает у того,
## которым управляет человек за этим компьютером.
##
##  * Камера — в голове дрона, за стеклом шлема (голова и всё на ней скрыты только для своей камеры:
##    слой 20; другие игроки голову видят, тень от неё есть).
##  * Видно всё своё тело: посмотришь вниз — ноги, корпус, руки с посылкой, деталью или роботом над головой.
##    Тело всегда смотрит туда же, куда камера; ноги шагают в сторону движения (вбок, назад).
##  * Мягкое покачивание: камера едет за головой, но шаг сглажен; при приземлении — толчок вниз.
##  * В особых состояниях (бросили, кувырок, на руках у друга, лавина, сугроб, поломка, на пузе) —
##    тоже от первого лица: взгляд ведёт голова, мышь поворачивает его относительно головы.

const HIDE_LAYER := 1 << 19        ## слой 20: голова своего дрона (своя камера в FP его не рисует)
const ALL_LAYERS := 0xFFFFF

static var enabled := false        ## общий для всех дронов на этом компьютере (переселился в бота — вид тот же)

var p: CharacterBody3D             ## player.gd
var _active := false
var _eye := Vector3.ZERO
var _eye_y := 0.0
var _head_b := Basis.IDENTITY
var _follow_k := 0.0
var _spin_prev := Basis.IDENTITY
var _spin_now := Basis.IDENTITY
var _hide_t := 0.0
var _hidden := false
var _dip := 0.0
var _dip_v := 0.0
var _saved_near := 0.05
var _saved_pitch := Vector2(-70.0, 35.0)
var _buried_anchor := Vector3.ZERO
var _flow_tilt := Vector3.ZERO
var _rel_s := Vector3.ZERO             ## сглаженное положение глаза относительно дрона (лавина, капсула)
var _labels: Array[Label3D] = []       ## надписи посылки в руках (цена…) — для своей камеры спрятаны
var _label_parcel: Node = null
var phys_cam := Transform3D.IDENTITY     ## шаг 93: камера на шаге физики (без сглаживания между кадрами) — для рук


var _grip: Node3D
var _brace: Node3D
var _winch_tick := -1
var _reach := 0.0
var _start_look := Vector2.ZERO


func track_winch(grip: Node3D, brace: Node3D) -> void:
	if _reach <= 0.0 or _grip != grip:
		_start_look = Vector2(p.camera_pivot.rotation.x, p.camera_pivot.rotation.y)
	_grip = grip
	_brace = brace
	_winch_tick = Engine.get_physics_frames()


func _ready() -> void:
	p = get_parent() as CharacterBody3D
	process_physics_priority = 60          # после дрона и анимации скафандра
	process_priority = 60
	_root_prev = p.global_position
	_root_cur = p.global_position
	p.landed.connect(_on_landed)
	get_tree().physics_frame.connect(_restore_visual)


## Плавность при любой частоте экрана: физика идёт 60 раз в секунду, а кадров может быть больше —
## между шагами физики сдвигаю камеру и своё тело вместе на долю шага назад (как будто они двигаются
## непрерывно). Перед каждым шагом физики тело возвращается на место.
var _root_prev := Vector3.ZERO
var _root_cur := Vector3.ZERO
var _vis_root := Vector3.ZERO
var _vis_ready := false
var _last_proc_us := 0
var _vis_off := Vector3.ZERO
var _cam_off := Vector3.ZERO
var _eye_rel_prev := Vector3.ZERO
var _eye_rel_cur := Vector3.ZERO
var _eye_snap := true
var _crawl_heights := {}
var _axe_check := 0.0
var _axe_tuck := 0.0
var _axe_pull := 0.0
var _ph_prev := 0.0
var _ph_cur := 0.0
var _rk_prev := 0.0
var _rk_cur := 0.0
var _roll_prev := 0.0
var _roll_cur := 0.0
var _carve_roll := 0.0


func _restore_visual() -> void:
	if _vis_off != Vector3.ZERO and is_instance_valid(p) and p.visual:
		p.visual.global_position -= _vis_off
	_vis_off = Vector3.ZERO
	if _cam_off != Vector3.ZERO and is_instance_valid(p) and p.camera_pivot:
		p.camera_pivot.global_position -= _cam_off
	_cam_off = Vector3.ZERO


func _on_landed(fall_speed: float) -> void:
	if _active:
		_dip_v -= clampf(fall_speed * 0.05, 0.0, 0.7)


func _special() -> bool:
	# лавина несёт и сугроб — НЕ особое: смотрю мышью свободно, горизонт ровный (камера не следует за телом)
	return p.carried_by != null or p._tumble or p._flop_t > 0.0 or p.is_dead or p.belly or p._belly_k > 0.05 \
		or p.rescue_role == 2 or p.is_frozen


func _physics_process(delta: float) -> void:
	if p.controlled and not p.input_blocked and Input.is_action_just_pressed("view_toggle"):
		enabled = not enabled
	_root_prev = _root_cur
	_root_cur = p.global_position
	if not _vis_ready or (_root_cur - _root_prev).length() >= 3.0:
		_vis_root = _root_cur
		_vis_ready = true
	var want: bool = enabled and p.controlled and p.suit != null and p.suit.get("head") != null
	if want != _active:
		_set_active(want)
	if not _active:
		if _hidden and not p.controlled:
			_hide_head(false)
		if _label_parcel != null:
			_hide_parcel_labels(null)
		_eye_snap = true
		return
	_hide_parcel_labels(_held_parcel())
	_hide_t -= delta
	if _hide_t <= 0.0:
		_hide_t = 0.3                   # новые сосульки, иней на шлеме — тоже прячем
		_hide_head(true)
	var head: Node3D = p.suit.head
	var hx := head.global_transform.orthonormalized()
	var special := _special()
	# смотрю вниз — «наклоняюсь» вперёд над грудью (иначе вид закрывают свои плечи и грудь), видны ноги
	var down := smoothstep(0.15, 1.35, -float(p.camera_pivot.rotation.x)) if not special else 0.0
	var fwd_b := Basis(Vector3.UP, p.camera_pivot.global_rotation.y)
	# шаг 70: наклоняюсь дальше (0.35 м) — видно грудь, пояс, обе ноги и руки по бокам
	var eye := hx.origin + hx.basis * Vector3(0.0, 0.03, -0.06) + fwd_b * Vector3(0.0, 0.06 * down, -0.35 * down)
	# В глубоком снегу смотрю на стопы, а не за край следующего сугроба.
	var snow_look := down * smoothstep(0.06, 0.48, p.snow.powder) if not p.snow.busy() else 0.0
	if snow_look > 0.0:
		var above_feet: Vector3 = p.visual.global_position - fwd_b.z * 0.34
		eye.x = lerpf(eye.x, above_feet.x, snow_look)
		eye.z = lerpf(eye.z, above_feet.z, snow_look)
	if p.snow.swept:
		eye += fwd_b * Vector3(0.0, 0.16, -0.28)
	# шаг 106: кручу лебёдку / обвязываюсь — руки впереди, наплечники поднялись: глаз чуть вперёд и выше
	var mp0 := int(p.snow.get("mpose"))
	if mp0 in [28, 29, 53]:
		var back: Vector3 = p.visual.global_basis.z
		if mp0 == 53:
			eye = p.global_position + Vector3.UP * 1.56 + back * 0.09
		elif mp0 == 28:
			eye = p.global_position + Vector3.UP * 1.61 + back * 0.23
		else:
			# При сварке глаз над грудью. Пояс и плечи остаются в кадре при повороте.
			eye = p.global_position + Vector3.UP * 1.41 - back * 0.105 - p.visual.global_basis.x * 0.085
	if mp0 == 25 or mp0 == 26:
		var bf: Vector3 = -(p.visual.global_basis.z)
		bf.y = 0.0
		eye += bf.normalized() * 0.2 + Vector3.UP * 0.07       # еду полулёжа: глаз чуть выше и впереди — воротник и грудь не заслоняют
	# Отступ за плечи на подвесе: обе кисти и линия верёвки видны даже в узкой щели.
	var onto_snow := mp0 == 19 and int(p.snow.climb) == 14
	# У моста висим на открытом пространстве. Камера над грудью, без скрытия пояса.
	var bridge_fall := mp0 == 22 and int(p.snow.climb) in [16, 22]
	if bridge_fall:
		var hang_eye: Vector3 = p.global_position + Vector3.UP * 1.94 - p.visual.global_basis.z.normalized() * 0.095
		eye = hang_eye - fwd_b.z * (0.29 * down) + fwd_b.x * 0.075
	elif mp0 == 22 or onto_snow:
		var rope_eye: Vector3 = p.global_position + Vector3.UP * 1.49 + p.visual.global_basis.z * 0.18
		var weight := 1.0 - smoothstep(0.08, 0.62, float(p.snow.mpose_k)) if onto_snow else smoothstep(0.0, 0.25, float(p.snow._cl_t))
		eye = eye.lerp(rope_eye, weight)
	# шаг 123: вишу на ледорубах / вылезаю / на ноге друга — лицо у самой скалы: глаз отодвигаю от стены
	# (иначе камера оказывалась в скале — «вид под текстурой»), видно стену, ледорубы и руки
	var on_column := mp0 == 17 and int(p.snow.climb) == 8
	var on_face := int(p.snow.climb) == 3 and mp0 in [17, 32]
	var face_mantle: bool = mp0 == 19 and int(p.snow.climb) == 9 and p.snow._cl_data.has("k")
	if p.ice_axes and not on_column and not on_face and mp0 != 19:
		_axe_check -= delta
		if _axe_check <= 0.0:
			_axe_check = 0.075
			var from: Vector3 = p.global_position + Vector3.UP * 1.52
			var toward: Vector3 = -p.visual.global_basis.z
			var ray := PhysicsRayQueryParameters3D.create(from, from + toward * 1.1)
			ray.exclude = [p.get_rid()]
			var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
			_axe_tuck = 0.0 if hit.is_empty() else 1.0 - smoothstep(0.5, 1.05, from.distance_to(hit.position))
	else:
		_axe_tuck = 0.0
		_axe_check = 0.0
	p.suit.axe_close = move_toward(p.suit.axe_close, _axe_tuck, delta * 8.0)
	var pull := 0.2 * float(p.suit.axe_close) + (0.15 if mp0 == 18 and p.ice_axes else 0.0)
	_axe_pull = move_toward(_axe_pull, pull, delta * 2.8)
	eye += p.visual.global_basis.z * _axe_pull
	if on_face or face_mantle:
		# При взгляде вниз подаёмся над грудью, оставаясь в зазоре до скалы.
		var lean := smoothstep(0.18, 1.32, -float(p.camera_pivot.rotation.x))
		var face_eye: Vector3 = p.global_position + Vector3.UP * 1.92 + p.visual.global_basis.z * lerpf(0.18, -0.215, lean)
		if face_mantle:
			eye = face_eye.lerp(eye, smoothstep(0.16, 0.85, float(p.snow.mpose_k)))
		else:
			eye = eye.lerp(face_eye, smoothstep(0.0, 0.18, float(p.snow._cl_t)))
	elif on_column:
		var stable_eye: Vector3 = p.global_position + Vector3.UP * 2.04 + p.visual.global_basis.z * 0.56
		eye = eye.lerp(stable_eye, smoothstep(0.0, 0.22, float(p.snow._cl_t)))
	elif mp0 == 19 and int(p.snow.climb) == 9:
		var k := smoothstep(0.05, 0.78, float(p.snow.mpose_k))
		eye = (p.global_position + Vector3.UP * 2.04 + p.visual.global_basis.z * 0.56).lerp(eye, k)
	elif mp0 == 17 or (mp0 == 19 and not onto_snow) or mp0 == 32:
		var bz: Vector3 = p.visual.global_basis.z
		bz.y = 0.0
		eye += bz.normalized() * (0.42 if mp0 != 19 else 0.25) + Vector3.UP * 0.04
	# В стойке на доске при взгляде вниз подаёмся к носкам и передней ноге.
	if mp0 == 51:
		var bfz: Vector3 = -(p.visual.global_basis.z)
		bfz.y = 0.0
		var nose: Vector3 = p.visual.global_basis.x
		nose.y = 0.0
		eye -= fwd_b * Vector3(0.0, 0.06 * down, -0.35 * down)
		# глаз — над носками (корпус в стойке подан вперёд): таз остаётся за кадром, ноги растут из-под края
		eye += bfz.normalized() * (board_eye.x + 0.19 * down) + nose.normalized() * (board_eye.z + 0.44 * down) + Vector3.UP * board_eye.y
	# На подвесе глаз в шлеме, а не на дуге вокруг корпуса при повороте мыши.
	if mp0 == 50:
		eye = p.visual.global_transform * Vector3(0, 1.63, -0.055)
	# шаг 128: глаз отодвинут от стены — значит, он внутри своего корпуса/рюкзака: их своей камере не рисую (руки — рисую)
	# шаг 142: на подъёмнике руки целиком (без наплечника) — видно, как держишься; на доске руки не показываю
	# вовсе (вниз — ноги и доска, ничего не «висит в воздухе»)
	if p.legs_count() == 0 and not special and mp0 == 0 and not p.is_dead:
		# Keep the viewpoint low while clearing the shoulder on the pull stroke.
		eye += Vector3.UP*.032 + fwd_b.z*.053
	if on_face or face_mantle or bridge_fall:
		_hide_body(false)
	elif mp0 in [28, 50, 53] or _reach > 0.0 or mp0 == 22 or onto_snow or (mp0 in [17, 19] and int(p.snow.climb) in [8, 9]) or (mp0 == 18 and p.ice_axes):
		_hide_body(true, 2)
	elif mp0 == 51:
		_hide_body(true, 5)
	elif mp0 == 52:
		_hide_body(true, 3)
	elif mp0 == 17 or mp0 == 19 or mp0 == 32:
		_hide_body(true)
	else:
		_hide_body(snow_look > 0.01, 4)
	_follow_k = move_toward(_follow_k, 1.0 if special else 0.0, delta * 3.0)
	# покачивание шага сглажено (голова при ходьбе качается сильнее, чем приятно глазу).
	# Сглаживаю высоту головы ОТНОСИТЕЛЬНО ТЕЛА, а не в мире: иначе в прыжке и на подъёме
	# камера отставала вниз — внутрь корпуса.
	var base_y: float = p.visual.global_position.y
	# Follow the swimmer forward while keeping the horizon steady between strokes.
	if (p.is_swimming or p.is_diving) and not special:
		var offset:Vector3=fwd_b.transposed()*(eye-p.global_position)
		offset.x*=.32
		offset.z-=.035
		if p.is_swimming:
			offset.y=maxf(offset.y,float(p.float_depth)+.185)
		eye=p.global_position+fwd_b*offset
	if p.snow.powder>.01 and not special and p.is_grounded() and mp0==0:
		# Soften lateral head travel while the hips shift over the supporting boot.
		var weight:float=p.snow.powder
		var sway:float=(eye-p.global_position).dot(fwd_b.x)
		eye-=fwd_b.x*clampf(sway,-.12,.12)*weight*.55
		eye-=fwd_b.z*weight*.054
	var rel_y := eye.y - base_y
	if special or mp0 == 50 or absf(rel_y - _eye_y) > 0.4:
		_eye_y = rel_y
	else:
		_eye_y = lerpf(_eye_y, rel_y, clampf(delta * 12.0, 0.0, 1.0))
	# толчок при приземлении: пружинка (небольшая — тело и так приседает)
	_dip_v += (-_dip * 60.0 - _dip_v * 9.0) * delta
	_dip += _dip_v * delta
	_dip = clampf(_dip, -0.08, 0.04)
	var ey := base_y + _eye_y + _dip
	# страховка: глаз не ниже середины шлема — ниже уже воротник и грудь
	ey = clampf(ey, eye.y - 0.08, eye.y + 0.085)
	_eye = Vector3(eye.x, ey, eye.z)
	# несёт лавина / сижу в капсуле: глаз ещё и плавно тянется за головой (тело качается — камера нет)
	var rel := _eye - p.global_position
	# После оседания позы не наследуем дыхание и движения головы при раскопке.
	# Смещение при взгляде вниз и изменение уровня снега остаются независимыми.
	if p.snow.buried:
		if _buried_anchor == Vector3.ZERO:
			# Опора меняется с вала на грунт за один тик. Глаз продолжает с прежней высоты.
			_rel_s.y = rel.y if _eye_snap else _eye_rel_cur.y + _root_prev.y - _root_cur.y
		var lean := fwd_b * Vector3(0.0, 0.06 * down, -0.35 * down)
		if p.snow.buried_time < 0.5 or _buried_anchor == Vector3.ZERO:
			_buried_anchor = _eye - p.visual.global_position - lean
		rel = p.visual.global_position - p.global_position + _buried_anchor + lean
	else:
		_buried_anchor = Vector3.ZERO
	if p.snow.swept or p.snow.buried or int(p.snow.capsule) >= 0:
		var rate := 5.5 if p.snow.swept else (7.0 if p.snow.buried else 3.5)
		_rel_s = _rel_s.lerp(rel, clampf(delta * rate, 0.0, 1.0))
		_eye = p.global_position + _rel_s
		if p.snow.swept:
			_eye += Vector3(0.0, sin(float(p._time) * 5.2) * 0.085, 0.0)
	else:
		_rel_s = rel
	_head_b = hx.basis
	_spin_prev = _spin_now
	_spin_now = p._roll_basis if p.is_frozen else Basis.IDENTITY
	_eye_rel_prev = _eye_rel_cur
	_eye_rel_cur = _eye - _root_cur
	if _eye_snap or (_root_cur - _root_prev).length() >= 3.0:
		_eye_rel_prev = _eye_rel_cur
		_eye_snap = false
	var cur_ph := float(p.suit.get("_phase")) if p.suit != null else 0.0
	var cur_rk := clampf(Vector2(p.velocity.x, p.velocity.z).length() / 10.5, 0.0, 1.0) * float(p.suit.get("_amp")) \
		if (p.suit != null and p.is_on_floor() and p.legs_count() > 0 and _follow_k <= 0.001) else 0.0
	_ph_prev = _ph_cur
	_ph_cur = cur_ph
	_rk_prev = _rk_cur
	_rk_cur = cur_rk
	_roll_prev = _roll_cur
	var bank := float(p.snow.mpose_pt.x) * 0.095 if mp0 == 51 else 0.0
	_carve_roll = lerpf(_carve_roll, bank, 1.0 - exp(-7.0 * delta))
	_roll_cur = float(p.fp_roll) + _carve_roll
	# в кувырке и на руках у друга свои руки-ноги бывают у самого стекла — их не рисуем
	p.camera.near = lerpf(0.02, 0.14, _follow_k)
	_place(Vector3.ZERO, 1.0)
	phys_cam = p.camera.global_transform


func _process(_delta: float) -> void:
	if not is_instance_valid(p) or not p.visible:
		return
	var now_us := Time.get_ticks_usec()
	var rdt := clampf(float(now_us - _last_proc_us) * 0.000001, 0.0005, 0.05) if _last_proc_us > 0 else 0.0166667
	_last_proc_us = now_us
	var step := _root_cur - _root_prev
	var step_len := step.length()
	var off := Vector3.ZERO
	var frac := 1.0
	if p.snow.mpose == 50 and step_len < 3.0:
		frac = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		_vis_root = _root_prev.lerp(_root_cur, frac)
		off = _vis_root - _root_cur
	elif step_len >= 3.0 or not _vis_ready:
		_vis_root = _root_cur
		_vis_ready = true
	else:
		var phys_hz := maxf(float(Engine.physics_ticks_per_second), 1.0)
		var vel := step * phys_hz
		var anchor := _root_cur - step * 0.5
		_vis_root += vel * rdt
		var pull := 3.5 if step_len > 0.004 else 18.0
		_vis_root = _vis_root.lerp(anchor, clampf(rdt * pull, 0.0, 1.0))
		var d_anc := _vis_root - anchor
		var max_d := maxf(step_len * 0.9, 0.06)
		if d_anc.length() > max_d:
			_vis_root = anchor + d_anc.normalized() * max_d
		off = _vis_root - _root_cur
		if step_len > 0.001:
			frac = clampf(1.0 + off.dot(step) / (step_len * step_len), 0.0, 1.0)
	if not _active:
		if not p.controlled:
			var cam := get_viewport().get_camera_3d()
			if cam == null or cam.global_position.distance_squared_to(_root_cur) > 48.0 * 48.0:
				if _vis_off != Vector3.ZERO and p.visual:
					p.visual.global_position -= _vis_off
					_vis_off = Vector3.ZERO
				return
		if p.visual:
			p.visual.global_position += off - _vis_off
		_vis_off = off
		if p.controlled and p.camera_pivot:
			p.camera_pivot.global_position += off - _cam_off
			_cam_off = off
		return
	if _cam_off != Vector3.ZERO and p.camera_pivot:
		p.camera_pivot.global_position -= _cam_off
		_cam_off = Vector3.ZERO
	if p.visual:
		p.visual.global_position += off - _vis_off
	_vis_off = off
	_place(off, frac)
	if p.suit != null and p.held_limb != null and is_instance_valid(p.held_limb) and int(p.act_mode) != 1:
		if float(p.held_limb.get("_fp_settle")) > 0.25 and p.suit.has_method("sync_fp_carry"):
			p.suit.sync_fp_carry(p.camera.global_transform.orthonormalized(), p.held_limb)
	if p.suit != null and p.suit.has_method("sync_fp_rope"):
		var view: Transform3D = p.camera.global_transform.orthonormalized()
		p.suit.sync_fp_rope(view)
		p.suit.sync_fp_guard(view)
	if _reach > 0.0 or _winch_tick == Engine.get_physics_frames():
		_winch_view(_delta)


func _winch_view(delta: float) -> void:
	if not is_instance_valid(_grip) or not is_instance_valid(_brace) or p.is_dead or p.snow.busy() or not p.suit.winch_free:
		_reach = 0.0
		return
	var mount := _brace.get_parent_node_3d().global_transform
	if mount.origin.distance_squared_to(p.global_position) > 12.25:
		_reach = 0.0
		return
	var turning := _winch_tick == Engine.get_physics_frames()
	_reach = move_toward(_reach, 1.0 if turning else 0.0, delta * (2.2 if turning else 2.85))
	if _reach <= 0.0:
		return
	# Наклон к механизму только для глаз. Поворот мышью относительно начального взгляда.
	var view: Transform3D = p.camera.global_transform
	var pitch := clampf(p.camera_pivot.rotation.x - _start_look.x, -0.5, 0.65)
	var yaw := clampf(wrapf(p.camera_pivot.rotation.y - _start_look.y, -PI, PI), -1.35, 1.35)
	var lift := _grip.global_position.y - mount.origin.y - 1.235
	var goal := mount * Transform3D(Basis.from_euler(Vector3(-0.685 + pitch, yaw, 0.0)), Vector3(0, 1.65 + lift * 0.039, 1.105))
	var k := smoothstep(0.0, 0.91, _reach)
	var eye := view.interpolate_with(goal, k)
	# Заходим над рукоятью, если нажали E вплотную к станине.
	var near := 1.0 - smoothstep(0.2, 0.95, (mount.affine_inverse() * view.origin).z)
	eye.origin.y += near * 0.16 * 4.0 * k * (1.0 - k)
	p.camera.global_transform = eye
	p.suit.sync_fp_winch(mount, _brace.global_position, _grip.global_position, _reach)


func _place(off := Vector3.ZERO, frac := 1.0) -> void:
	var yaw: float = p.camera_pivot.global_rotation.y
	var pitch: float = p.camera_pivot.rotation.x
	var look := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var b := look
	# шаг 106: кручу лебёдку / обвязываюсь — тело стоит лицом к делу: взгляд не дальше ±80° от груди
	# (иначе камера смотрит себе в спину — видно рюкзак и наплечники изнутри)
	var mp := int(p.snow.get("mpose"))
	if _follow_k <= 0.001 and (mp == 25 or mp == 26 or mp == 27 or mp == 28 or mp == 29 or mp == 17 or mp == 32):
		var vy: float = p.visual.global_rotation.y
		var r0 := wrapf(yaw - vy, -PI, PI)
		var lim := 1.4
		if absf(r0) > lim:
			yaw = vy + clampf(r0, -lim, lim)
			p.camera_pivot.rotation.y = yaw
			look = Basis.from_euler(Vector3(pitch, yaw, 0.0))
			b = look
	if p.is_frozen:
		# Keep mouse yaw in the frozen frame, even when upside down.
		b = _spin_prev.slerp(_spin_now,frac) * look
	elif _follow_k > 0.001:
		# голова ведёт взгляд (кувыркаюсь — и камера со мной), мышь — поворот относительно головы
		var vis_yaw: float = p.visual.global_rotation.y
		var rel0 := wrapf(yaw - vis_yaw, -PI, PI)
		var rel_yaw := clampf(rel0, -1.3, 1.3)
		if absf(rel0) > 1.3 and _follow_k > 0.5:
			# мышь упёрлась в край обзора головы — держу и саму мышь (иначе за спиной взгляд «перескакивал»)
			p.camera_pivot.rotation.y = vis_yaw + rel_yaw
		var hb := _head_b * Basis.from_euler(Vector3(pitch * 0.7, rel_yaw, 0.0))
		b = Basis(look.get_rotation_quaternion().slerp(hb.get_rotation_quaternion(), smoothstep(0.0, 1.0, _follow_k)))
	# шаг 124: бегу — камера чуть «дышит» в такт шагам (крен с ноги на ногу и лёгкий кивок на касании), едва заметно
	var rk := lerpf(_rk_prev, _rk_cur, frac)
	if rk > 0.01:
		var ph := fposmod(_ph_prev + fposmod(_ph_cur - _ph_prev, 1.0) * frac, 1.0)
		b = b * Basis(Vector3(0.0, 0.0, 1.0), sin(TAU * ph-.28) * 0.007 * rk) * Basis(Vector3(1.0, 0.0, 0.0), cos(2.*TAU * ph-.44) * 0.003 * rk)
	if p.snow.swept:
		var tum := float(p._time)
		var tk := clampf(Vector2(p.velocity.x, p.velocity.z).length() / 12.0, 0.45, 1.35)
		var av_roll := (sin(tum * 3.1) * 0.24 + sin(tum * 8.3 + 0.6) * 0.08 + cos(tum * 14.0) * 0.04) * tk
		var av_pitch := (sin(tum * 2.4 + 0.7) * 0.14 + sin(tum * 6.9) * 0.05) * tk
		var av_yaw := sin(tum * 1.9 + 1.4) * 0.11 * tk
		_flow_tilt = Vector3(av_pitch, av_yaw, av_roll)
		b = b * Basis.from_euler(_flow_tilt)
	elif p.snow.buried and p.snow.buried_time < 0.35:
		# Однократно выравниваем горизонт при остановке вала, без новых колебаний.
		b = b * Basis.from_euler(_flow_tilt * (1.0 - smoothstep(0.0, 0.35, p.snow.buried_time)))
	else:
		_flow_tilt = Vector3.ZERO
	var roll_i := lerpf(_roll_prev, _roll_cur, frac)
	if absf(roll_i) > 0.0005:
		b = b * Basis(Vector3(0.0, 0.0, 1.0), roll_i)      # шаг 89: крен (тащит по снегу)
	var eye_pos := (_root_cur + off + _eye_rel_prev.lerp(_eye_rel_cur, frac)) \
		if (frac < 1.0 and (_root_cur - _root_prev).length() < 3.0) else _eye
	# При ползании голова опережает опору. Проверяем треугольник под
	# глазом после интерполяции, с учётом тряски и ближней плоскости.
	if p.is_frozen:
		var pivot := _root_cur + off + Vector3.UP * .88
		eye_pos = pivot + (eye_pos-pivot).limit_length(.36)
	elif p.legs_count() == 0 and SnowTerrain.basin_slope(_root_cur) and p._hill_ter is SnowTerrain:
		if _crawl_heights.size() > 48:
			_crawl_heights.clear()
		var cam: Camera3D = p.camera
		var lens := eye_pos + b.x * cam.h_offset + b.y * cam.v_offset
		var ground := SnowTerrain.Flanks.surface(p._hill_ter, lens.x, lens.z, _crawl_heights)
		var clearance := .18 + 3.0 * cam.near
		eye_pos.y += maxf(0., ground + clearance - lens.y)
	p.camera.global_transform = Transform3D(b, eye_pos)


func _set_active(on: bool) -> void:
	_active = on
	_reach = 0.0
	var cam: Camera3D = p.camera
	if on:
		_saved_near = cam.near
		_saved_pitch = Vector2(p.min_pitch_deg, p.max_pitch_deg)
		# камеру — из «пружины» (она двигает своих детей) прямо в дрона, сама по себе
		cam.reparent(p, false)
		cam.top_level = true
		cam.make_current()
		cam.near = 0.02
		cam.cull_mask = ALL_LAYERS & ~HIDE_LAYER
		p.min_pitch_deg = -84.0
		p.max_pitch_deg = 80.0
		p.camera_pivot.rotation.x = clampf(p.camera_pivot.rotation.x + 0.25, deg_to_rad(-84.0), deg_to_rad(80.0))
		_eye_y = p.suit.head.global_position.y - p.visual.global_position.y
		_follow_k = 1.0 if _special() else 0.0
		_hide_head(true)
		p.fp_view = true
	else:
		cam.top_level = false
		cam.reparent(p.spring_arm, false)
		cam.transform = Transform3D.IDENTITY
		if p.controlled:
			cam.make_current()
		cam.near = _saved_near
		cam.cull_mask = ALL_LAYERS
		p.min_pitch_deg = _saved_pitch.x
		p.max_pitch_deg = _saved_pitch.y
		p.camera_pivot.rotation.x = clampf(p.camera_pivot.rotation.x, deg_to_rad(_saved_pitch.x), deg_to_rad(_saved_pitch.y))
		_hide_body(false)
		_hide_head(false)
		p.fp_view = false


func _held_parcel() -> Node:
	if int(p.get("_vis_mode")) == 0:
		return null
	var hp: Node = p.held_parcel
	if hp == null or not is_instance_valid(hp):
		hp = p.get("_vis_parcel")
	if hp == null or not is_instance_valid(hp):
		return null
	return hp


## Надписи над посылкой у меня в руках (цена, «тяжёлая»…) — на скрытый слой, другие их видят
func _hide_parcel_labels(parcel: Node) -> void:
	if parcel == _label_parcel:
		return
	for l in _labels:
		if is_instance_valid(l):
			l.layers = 1
	_labels.clear()
	_label_parcel = parcel
	if parcel == null:
		return
	for l in parcel.find_children("*", "Label3D", true, false):
		var lb := l as Label3D
		lb.layers = HIDE_LAYER
		_labels.append(lb)


## Голову (и подпись над дроном) — на отдельный слой, его своя камера в FP не рисует
func _hide_head(on: bool) -> void:
	_hidden = on
	var layer := HIDE_LAYER if on else 1
	if p.suit and p.suit.get("head"):
		_set_layers(p.suit.head, layer)
		var col: Node = p.suit.torso.get_node_or_null("Collar") if p.suit.get("torso") else null
		if col:
			_set_layers(col, layer)
	for c in p.get_children():
		if c is Label3D:
			(c as Label3D).layers = layer


## шаг 143: глаз на доске (к носкам, вверх, к носу доски)
static var board_eye := Vector3(0.12, 0.3, -0.35)
var _body_hidden := false
var _body_mode := 1
## mode 1 — прячу и плечо целиком (рука от локтя); 2 — только толстую «мышцу» у плеча (рука цельная);
## 3 — руки целиком
## 4 — при взгляде вниз в снегу оставляем видимым пояс, к которому крепятся ноги
## 5 — на доске оставляем ноги целиком и прячем руки
func _hide_body(on: bool, mode := 1) -> void:
	if p.suit == null or p.suit.get("torso") == null:
		return
	if on == _body_hidden and (not on or mode == _body_mode):
		return
	if _body_hidden and on and mode != _body_mode:
		_hide_body(false)
	_body_hidden = on
	_body_mode = mode
	var layer := HIDE_LAYER if on else 1
	var keep: Array = []
	for am in p.suit.get("_arms"):
		keep.append(am["upper"])
	var torso: Node3D = p.suit.torso
	for c in torso.get_children():
		if c == p.suit.head or c.name == "Collar" or c in keep:
			continue
		var has_arm := false
		for u in keep:
			if c.is_ancestor_of(u):
				has_arm = true
		if has_arm:
			# в узле есть рука — прячу только его собственные меши, а не детей-рук
			for cc in c.get_children():
				if cc is VisualInstance3D and not (cc in keep):
					(cc as VisualInstance3D).layers = layer
			continue
		_set_layers(c, layer)
	if torso is VisualInstance3D:
		(torso as VisualInstance3D).layers = layer
	# плечи (наплечники, бицепс) — у самой камеры, закрывают пол-экрана: прячу их собственные меши, предплечья и кисти остаются
	for u in keep:
		var idx := 0
		for cc in (u as Node).get_children():
			if cc is VisualInstance3D:
				if mode != 2 or idx == 1 or not on:
					(cc as VisualInstance3D).layers = layer
				idx += 1
	for am2 in p.suit.get("_arms"):
		for key in ["fore", "hand"]:
			var nd: Node = am2.get(key)
			if nd != null:
				_set_layers(nd, layer if (mode in [3, 5] or not on) else 1)
	var pel: Node = p.suit.get("pelvis")
	if pel and (not on or mode != 4):
		for cc in pel.get_children():
			if cc is VisualInstance3D:
				(cc as VisualInstance3D).layers = 1 if mode == 5 else layer
			elif cc is Node3D:
				# моток верёвки и снаряжение на поясе — у самой камеры, прячу
				_set_layers(cc, layer)
	# В кувырке колени проходят у самого глаза.
	for lg in p.suit.get("_legs"):
		var th: Node = lg.get("thigh")
		if th != null:
			_set_layers(th, layer if (mode == 3 or not on) else 1)
	# шланг от рюкзака к шлему — проходит у самого глаза
	var hose = p.suit.get("_hose")
	if hose != null:
		for hm in hose:
			(hm as VisualInstance3D).layers = layer
	# Голова вложена в шею. Восстановление слоя торса рекурсивно затрагивает
	# и шлем, поэтому в FP сразу исключаем его из кадра, не ждём таймера.
	if _active and not on:
		_hide_head(true)


func _set_layers(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = layer
	for c in n.get_children():
		_set_layers(c, layer)
