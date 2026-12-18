extends RefCounted
## Лёд — готовые моно-сэмплы. Звуки механизмов синтезируются при первом запуске
## (щелчок, лязг металла, трещотка ключа, глухой стук камня, шипение пара, гул шестерён, скрип, цепь, колокольчик…).
## SFX.play(узел, точка, "clank") — звук в мире (3D), гаснет сам. SFX.loop(узел, "hiss") — зацикленный (пар, гул).

const RATE := 22050
static var _cache := {
	"embers": preload("res://assets/audio/field/embers.wav"),
	"ice_break": preload("res://assets/audio/field/ice_break.wav"),
	"ice_chip": preload("res://assets/audio/field/ice_chip.wav"),
	"ice_crack": preload("res://assets/audio/field/ice_crack.wav"),
	"ice_crack1": preload("res://assets/audio/field/ice_crack1.wav"),
	"ice_crack2": preload("res://assets/audio/field/ice_crack2.wav"),
	"ice_crack_hi": preload("res://assets/audio/field/ice_crack_hi.wav"),
	"ice_lock": preload("res://assets/audio/field/ice_lock.wav"),
	"ice_release": preload("res://assets/audio/field/ice_release.wav"),
	"plunge": preload("res://assets/audio/field/plunge.wav"),
	"snow0": preload("res://assets/audio/field/snow0.wav"),
	"snow1": preload("res://assets/audio/field/snow1.wav"),
	"snow2": preload("res://assets/audio/field/snow2.wav"),
	"snow3": preload("res://assets/audio/field/snow3.wav"),
	"stroke0": preload("res://assets/audio/field/stroke0.wav"),
	"stroke1": preload("res://assets/audio/field/stroke1.wav"),
	"stroke2": preload("res://assets/audio/field/stroke2.wav"),
	"stroke3": preload("res://assets/audio/field/stroke3.wav"),
	"submerge": preload("res://assets/audio/field/submerge.wav"),
	"surface": preload("res://assets/audio/field/surface.wav"),
	"thaw": preload("res://assets/audio/field/thaw.wav"),
}


static func prewarm() -> void:
	for n in ["click", "clank", "ratchet", "thunk", "hiss", "puff", "grind", "whirr", "creak", "chain", "ding", "spark", "whistle", "pump", "slide", "latch", "fail", "swish", "crunch", "snowslide", "rope", "gust", "ice_crack", "ice_crack_hi", "ice_break", "rock_grind", "rock_crush"]:
		stream(n)


static func stream(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var s := _make(name)
	_cache[name] = s
	return s


## Не создаём источники для шагов и гребков игроков вне слышимости.
static func nearby(where: Node3D, pos: Vector3, key: String, db: float, distance: float, pitch := 1.) -> void:
	if not where.is_inside_tree(): return
	var camera := where.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(pos) > distance*distance: return
	play(where,pos,key,db,pitch,distance)


## Разовый звук в точке мира
static func play(where: Node, pos: Vector3, name: String, vol_db := 0.0, pitch := 1.0, range_m := 40.0) -> void:
	if where == null or not where.is_inside_tree():
		return
	var pl := AudioStreamPlayer3D.new()
	pl.stream = stream(name)
	pl.volume_db = vol_db
	# Сдерживаем усиление звука, когда слушатель почти касается льда.
	if name.begins_with("ice_") or name.begins_with("stroke") or name.begins_with("snow") or name in ["plunge","surface","submerge","thaw"]:
		pl.max_db = minf(-2.,vol_db + 1.0)
	pl.pitch_scale = pitch * randf_range(0.96, 1.04)
	pl.unit_size = 5.0
	pl.max_distance = range_m
	pl.attenuation_filter_cutoff_hz = 9000.0
	var parent := where.get_tree().current_scene
	if parent == null:
		parent = where.get_tree().root
	parent.add_child(pl)
	pl.global_position = pos
	pl.finished.connect(pl.queue_free)
	pl.play()
	# шаг 96: зацикленный звук разово — не даю ему гудеть вечно
	if (pl.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
		var tw := pl.create_tween()
		tw.tween_interval(0.6)
		tw.tween_callback(pl.queue_free)


## Зацикленный звук (сам решай, когда play/stop и какая громкость)
static func loop(parent: Node3D, name: String, vol_db := 0.0, range_m := 35.0) -> AudioStreamPlayer3D:
	var pl := AudioStreamPlayer3D.new()
	pl.stream = stream(name)
	pl.volume_db = vol_db
	pl.unit_size = 5.0
	pl.max_distance = range_m
	parent.add_child(pl)
	return pl


# ---------------------------------------------------------------------------

static func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var dur := 0.5
	var looped := false
	match name:
		"click": dur = 0.07
		"clank": dur = 0.75
		"ratchet": dur = 0.42
		"thunk": dur = 0.4
		"hiss": dur = 1.0; looped = true
		"puff": dur = 0.6
		"grind": dur = 0.8
		"whirr": dur = 1.0; looped = true
		"creak": dur = 0.7
		"chain": dur = 0.7
		"ding": dur = 1.4
		"spark": dur = 0.35
		"whistle": dur = 1.1
		"pump": dur = 0.45
		"slide": dur = 0.35
		"latch": dur = 0.18
		"fail": dur = 0.6
		"swish": dur = 0.3
		"crunch": dur = 0.5
		"snowslide": dur = 0.9
		"rope": dur = 0.45
		"gust": dur = 3.2
		"rock_grind": dur = 1.6; looped = true
		"rock_crush": dur = 1.4
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0          # фильтры шума
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match name:
			"click":
				v = nz * exp(-t * 160.0) * 0.8 + sin(TAU * 3100.0 * t) * exp(-t * 90.0) * 0.5
			"latch":
				v = nz * exp(-t * 120.0) * 0.6 + sin(TAU * 1900.0 * t) * exp(-t * 60.0) * 0.5
				var t2 := t - 0.07
				if t2 > 0.0:
					v += (rng.randf_range(-1.0, 1.0) * exp(-t2 * 140.0) * 0.7 + sin(TAU * 2600.0 * t2) * exp(-t2 * 70.0) * 0.6)
			"clank":
				# металл: негармонические обертоны с разным затуханием + удар
				var f0 := 410.0
				v = sin(TAU * f0 * t) * exp(-t * 7.0) * 0.45 + sin(TAU * f0 * 2.76 * t) * exp(-t * 11.0) * 0.3 \
					+ sin(TAU * f0 * 5.4 * t) * exp(-t * 18.0) * 0.2 + sin(TAU * f0 * 8.93 * t) * exp(-t * 30.0) * 0.12
				v += nz * exp(-t * 90.0) * 0.6
			"ratchet":
				# трещотка ключа: 8 щелчков
				var k := fmod(t, 0.05)
				v = rng.randf_range(-1.0, 1.0) * exp(-k * 260.0) * 0.7 + sin(TAU * 2400.0 * k) * exp(-k * 140.0) * 0.4
			"thunk":
				lp = lerpf(lp, nz, 0.08)
				v = sin(TAU * (95.0 - t * 60.0) * t) * exp(-t * 11.0) * 0.8 + lp * exp(-t * 25.0) * 2.2
			"hiss":
				lp = lerpf(lp, nz, 0.5)
				v = (nz - lp) * 0.55
				var fade := minf(minf(t, dur - t) / 0.05, 1.0)
				v *= lerpf(0.7, 1.0, fade)
			"puff":
				lp = lerpf(lp, nz, 0.45)
				v = (nz - lp) * 0.6 * sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 2.0)
			"grind":
				lp = lerpf(lp, nz, 0.3)
				var mod := 0.5 + 0.5 * sin(TAU * 38.0 * t)
				v = lp * 1.6 * mod + signf(sin(TAU * 112.0 * t)) * 0.18 * mod
				v *= minf(t / 0.03, 1.0) * minf((dur - t) / 0.15, 1.0)
			"whirr":
				# гул шестерён: пила + стук зубьев (частоты кратны 1 Гц — петля без щелчка)
				ph = fmod(t * 74.0, 1.0)
				v = (ph * 2.0 - 1.0) * 0.22 + sin(TAU * 148.0 * t) * 0.12
				var tk := fmod(t, 1.0 / 24.0)
				v += rng.randf_range(-1.0, 1.0) * exp(-tk * 400.0) * 0.25
			"creak":
				# скрип дерева/каната: тон «трётся» рывками 140…220 Гц
				var stick := 0.5 + 0.5 * sin(TAU * 23.0 * t + sin(TAU * 7.0 * t) * 3.0)
				ph = fmod(ph + (140.0 + 80.0 * stick) / RATE, 1.0)
				v = (ph * 2.0 - 1.0) * 0.35 * stick * sin(PI * clampf(t / dur, 0.0, 1.0)) + (nz - lp) * 0.08
				lp = lerpf(lp, nz, 0.2)
			"chain":
				var k2 := fmod(t, 0.037 + 0.01 * sin(t * 40.0))
				v = rng.randf_range(-1.0, 1.0) * exp(-k2 * 300.0) * 0.5 + sin(TAU * 3300.0 * k2) * exp(-k2 * 200.0) * 0.3
				v *= minf((dur - t) / 0.2, 1.0)
			"ding":
				v = sin(TAU * 880.0 * t) * exp(-t * 2.5) * 0.4 + sin(TAU * 1760.0 * t) * exp(-t * 4.0) * 0.2 \
					+ sin(TAU * 2640.0 * t) * exp(-t * 6.0) * 0.12 + sin(TAU * 1318.5 * t) * exp(-t * 3.0) * 0.2 * float(t > 0.12)
			"spark":
				var crack := 1.0 if rng.randf() < 0.012 else 0.0
				lp = lerpf(lp, crack * rng.randf_range(-1.0, 1.0), 0.6)
				v = (nz * 0.15 + lp * 3.0) * exp(-t * 6.0)
			"whistle":
				lp = lerpf(lp, nz, 0.4)
				var env := minf(t / 0.08, 1.0) * minf((dur - t) / 0.3, 1.0)
				v = (sin(TAU * 620.0 * t) * 0.3 + sin(TAU * 930.0 * t) * 0.2 + (nz - lp) * 0.25) * env
			"pump":
				lp = lerpf(lp, nz, 0.06)
				lp2 = lerpf(lp2, lp, 0.2)
				v = lp2 * 4.0 * sin(PI * t / dur) + sin(TAU * 70.0 * t) * 0.1 * sin(PI * t / dur)
			"slide":
				lp = lerpf(lp, nz, 0.25)
				v = lp * 1.4 * sin(PI * t / dur) + sin(TAU * (300.0 + 500.0 * t) * t) * 0.06
			"swish":
				# взмах ледорубом: воздух — шум, полоса частот уходит вверх и гаснет
				var cf := lerpf(0.06, 0.45, clampf(t / 0.18, 0.0, 1.0))
				lp = lerpf(lp, nz, cf)
				lp2 = lerpf(lp2, lp, cf)
				v = (lp - lp2) * 3.2 * pow(sin(PI * clampf(t / dur, 0.0, 1.0)), 1.6)
			"crunch":
				# снег ломается: россыпь мелких хрустов + глухой низ
				lp = lerpf(lp, nz, 0.35)
				var gr := 1.0 if rng.randf() < 0.04 * exp(-t * 4.0) + 0.004 else 0.0
				lp2 = lerpf(lp2, gr * rng.randf_range(-1.0, 1.0), 0.5)
				v = lp2 * 2.6 + lp * 0.5 * exp(-t * 6.0) + sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.35
			"snowslide":
				# тело волочёт по снегу: шорох с неровной силой, без тона
				lp = lerpf(lp, nz, 0.12)
				lp2 = lerpf(lp2, nz, 0.5)
				var am := (0.6 + 0.4 * sin(TAU * 5.0 * t + sin(TAU * 1.7 * t) * 2.0)) * minf(t / 0.06, 1.0) * minf((dur - t) / 0.3, 1.0)
				v = (lp * 1.7 + (lp2 - lp) * 0.35) * am
			"gust":
				# порыв ветра: шум через резонанс, тон гуляет 260…620 Гц, нарастает и спадает
				var env := sin(PI * clampf(t / dur, 0.0, 1.0))
				env = env * env
				var fc := 260.0 + 360.0 * (0.5 + 0.5 * sin(TAU * 0.35 * t + 1.3)) * env
				var w := TAU * fc / RATE
				var q := 0.985
				var y := 2.0 * q * cos(w) * lp - q * q * lp2 + nz * 0.06
				lp2 = lp
				lp = y
				v = clampf(y * 1.6, -1.0, 1.0) * env * 0.8
			"rope":
				# верёвка натянулась: шуршание оплётки и короткий скрип волокон
				lp = lerpf(lp, nz, 0.3)
				var ck := fmod(t, 0.031)
				v = (nz - lp) * 0.35 * exp(-t * 5.0) + rng.randf_range(-1.0, 1.0) * exp(-ck * 500.0) * 0.25 * exp(-t * 7.0) + lp * 0.6 * exp(-t * 9.0)
			"fail":
				ph = fmod(ph + (180.0 - t * 90.0) / RATE, 1.0)
				v = (1.0 if ph < 0.5 else -1.0) * 0.18 * exp(-t * 3.0) + nz * 0.15 * exp(-t * 12.0)
			"rock_grind":
				# тяжёлое скрежетание смыкающихся скал (бесшовная петля 1.6 с)
				lp = lerpf(lp, nz, 0.16)
				lp2 = lerpf(lp2, lp, 0.38)
				var g_mod := 0.62 + 0.38 * sin(TAU * 1.25 * t) * cos(TAU * 2.5 * t)
				var tect := sin(TAU * 32.5 * t) * 0.38 + sin(TAU * 65.0 * t) * 0.22 + (nz - lp) * 0.28 * g_mod
				var grit := 1.0 if rng.randf() < 0.028 else 0.0
				v = lp2 * 2.4 * g_mod + tect + grit * rng.randf_range(-0.4, 0.4)
			"rock_crush":
				# удар смыкающихся стен и осыпь породы
				lp = lerpf(lp, nz, 0.14)
				lp2 = lerpf(lp2, lp, 0.35)
				var slam := sin(TAU * (115.0 - 85.0 * clampf(t / 0.45, 0.0, 1.0)) * t) * exp(-t * 5.2) * 0.85
				var rubble := lp2 * 2.8 * exp(-t * 2.1) + (nz - lp) * 0.45 * exp(-t * 5.5)
				var crack_s := (exp(-t * 60.0) + (exp(-maxf(t - 0.08, 0.0) * 50.0) * 0.65 if t > 0.08 else 0.0)) * nz * 0.55
				v = slam + rubble + crack_s
		buf[i] = clampf(v, -1.0, 1.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(buf[i] * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w
