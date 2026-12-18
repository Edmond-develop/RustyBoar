extends Node3D
## Хост взводит плиту. Каждый владелец применяет импульс только к своим телам.
const KIT := preload("res://scenes/world/maze_kit.gd")
const WARN := 0.62
const ECHO := 1.48
var spikes := false
var elapsed := -1.0
var teeth: MeshInstance3D
var light: OmniLight3D
var burst: GPUParticles3D
var cooldown := 0.0


func _ready() -> void:
	KIT.show_part(self, "Vent")
	if spikes:
		teeth = KIT.show_part(self, "Teeth", Vector3.DOWN * 1.95)
		teeth.visible = false
	else:
		KIT.show_part(self, "Post", Vector3(1.34, 0, 0), 0.0).scale = Vector3.ONE * 0.4


func _physics_process(dt: float) -> void:
	if elapsed < 0.0:
		if not multiplayer.is_server():
			return
		cooldown -= dt
		if cooldown > 0.0:
			return
		cooldown = 0.08
		for p in get_tree().get_nodes_in_group("player"):
			if not p.is_dead and p.global_position.distance_squared_to(global_position) < 1.85 * 1.85:
				_arm.rpc()
				break
		return

	var prev := elapsed
	elapsed += dt
	var t := elapsed - WARN
	light.light_energy = (1.7 + sin(elapsed * 29.0)) if t < 0.0 or (not spikes and elapsed < ECHO) else 0.0
	if prev < WARN and elapsed >= WARN:
		_strike(1.0)
	if spikes:
		teeth.visible = t >= 0.0 and t < 0.85
		var amount := smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.38, 0.85, t))
		teeth.position.y = -1.95 * (1.0 - amount)
	elif prev < ECHO and elapsed >= ECHO:
		_strike(0.78)
	if elapsed >= 2.0:
		elapsed = -1.0
		cooldown = 5.0
		light.visible = false


@rpc("authority", "call_local", "reliable")
func _arm() -> void:
	elapsed = 0.0
	if not light:
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.19, 0.035)
		light.omni_range = 4.2
		light.position.y = 0.55
		add_child(light)
		burst = FX.particles(Color(0.62, 0.91, 1.0), 56, 0.65, 0.056, 3.0, 7.3, Vector3.DOWN * 9.81, 46)
		add_child(burst)
	light.visible = true


func _strike(power: float) -> void:
	burst.restart()
	var radius := 1.45 if spikes else 3.1
	for p in get_tree().get_nodes_in_group("player"):
		if not p.is_local or p.is_dead:
			continue
		var v: Vector3 = p.global_position - global_position
		if v.y > (1.42 if spikes else 2.1) or v.y < -0.5:
			continue
		v.y = 0.0
		if v.length() > radius:
			continue
		var strength := power * lerpf(9.0, 4.0, smoothstep(0.0, radius, v.length()))
		var dir := v.normalized() if v.length() > 0.05 else global_basis.z
		p.receive_hit(dir, strength, p.global_position + Vector3.UP * 0.35, "pierce" if spikes else "hit")
	if multiplayer.is_server():
		for cargo in get_tree().get_nodes_in_group("parcel"):
			if not cargo is Parcel or cargo.is_held or cargo.freeze:
				continue
			var v: Vector3 = cargo.global_position - global_position
			if v.length() < radius:
				var falloff := 1.0 - smoothstep(0.0, radius, v.length())
				cargo.apply_central_impulse((v.normalized() + Vector3.UP) * power * falloff * 6.0)
