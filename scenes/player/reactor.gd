extends Node3D
## Only the controlling peer pays HP. Other peers trace the replicated aim
## through their own physics world and only damage players they control.
const RANGE_M := 72.0
const DPS := 80.0
const SECONDS := 5.0
var firing := false
var direction := Vector3.ZERO
var endpoint := Vector3.ZERO
var _remaining := 0.0
var _lock := false
var _strength := 0.0
var _robot_cooldown := 0.0
var _hit := false
var _strip: MeshInstance3D
var _glint: OmniLight3D
var _sparks: GPUParticles3D
var _mat: ShaderMaterial
var _owner

func _ready() -> void:
	_owner = get_parent()
	top_level = true
	set_process(false)

func _build() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/pilot_ray.gdshader")
	_strip = MeshInstance3D.new()
	_strip.mesh = QuadMesh.new()
	_strip.material_override = _mat
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strip)
	_glint = OmniLight3D.new()
	_glint.light_color = Color(.22,.8,1)
	_glint.omni_range = 2.8
	add_child(_glint)
	_sparks = FX.particles(Color(.46,.93,1), 46,.29,.019,1.7,6.8,Vector3.DOWN*7,105,false,true)
	_sparks.local_coords = false
	add_child(_sparks)

func receive(aim: Vector3) -> void:
	direction = aim.normalized() if aim.is_finite() else Vector3.ZERO
	_remaining = .16 if direction != Vector3.ZERO else 0.0

func source() -> Vector3:
	return _owner.suit.reactor.global_transform * Vector3(0,0,-.077)

func _trace(start: Vector3, finish: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(start,finish,0xffffffff,[_owner.get_rid()])
	q.hit_from_inside = true
	var result := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = result.get("position",finish)
	# Snow robots deliberately have collision_layer=0. Test their actual
	# capsule separately, clipped at the nearest physical obstruction.
	var axis := start.direction_to(finish)
	for bot in get_tree().get_nodes_in_group("snow_robot"):
		if not bot.alive(): continue
		var base: Vector3 = bot.global_position
		var pair := Geometry3D.get_closest_points_between_segments(start,end,base+Vector3.UP*.4,base+Vector3.UP*.84)
		var d2 := pair[0].distance_squared_to(pair[1])
		if d2 >= .38*.38: continue
		end = pair[0] - axis*minf(start.distance_to(pair[0]),sqrt(.38*.38-d2))
		result = {"position":end,"collider":bot}
	return result

func step(dt: float, active: bool) -> void:
	var p = _owner
	_robot_cooldown -= dt
	if p.is_local:
		if not p._held("reactor"): _lock = false
		firing = active and not _lock and p.health > 0.0 and not p.is_dead
	else:
		firing = _remaining > 0.0 and not p.is_dead
		_remaining -= dt
	if not firing:
		direction = Vector3.ZERO
		return
	var origin := source()
	if p.is_local:
		var eye: Vector3 = p.camera.global_position
		var target: Vector3 = eye - p.camera.global_basis.z * RANGE_M
		var aim: Vector3 = _trace(eye,target).get("position",target)
		# A wall behind the muzzle should not turn a third-person shot backwards.
		if (aim-origin).dot(-p.camera.global_basis.z) < 0: aim = target
		direction = origin.direction_to(aim)
		dt = minf(dt, SECONDS * p.health / p.max_health)
	var dest := origin + direction * RANGE_M
	var result := _trace(origin,dest)
	_hit = not result.is_empty()
	endpoint = result.get("position",dest)
	var obj = result.get("collider")
	if obj and obj.is_in_group("player") and obj.is_local:
		obj.take_damage(DPS*dt, "burn", endpoint)
	elif obj and obj.is_in_group("snow_robot") and p.is_local and _robot_cooldown <= 0.0:
		obj.request_hit(direction*10.0+Vector3.UP*2,p.peer_id,2)
		_robot_cooldown = .12
	if not _strip: _build()
	set_process(true)
	if p.is_local:
		p.health = maxf(0,p.health-p.max_health*dt/SECONDS)
		if p.health < .00001: p.health = 0.0
		p.health_changed.emit(p.health,p.max_health)
		p._wear_marks()
		if p.health <= 0:
			_lock = true
			firing = false
			direction = Vector3.ZERO
			p._die()

func _process(delta: float) -> void:
	_strength = move_toward(_strength,1.0 if firing else 0.0,delta*(17.0 if firing else 11.0))
	visible = _strength > 0
	_sparks.emitting = firing and _hit
	if not visible:
		set_process(false)
		return
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var origin := source()
	var axis := origin.direction_to(endpoint)
	var span := origin.distance_to(endpoint)
	_strip.visible = span > .01
	var side := axis.cross(cam.global_position-origin)
	if side.length_squared() < .00001: side = axis.cross(cam.global_basis.y)
	if _strip.visible and side.length_squared() > .000001:
		side = side.normalized()
		_strip.global_transform = Transform3D(Basis(side*.74,-axis*span,axis.cross(side)),(origin+endpoint)*.5)
	var fp: bool = _owner.fp_view and _owner.controlled
	_mat.set_shader_parameter("first_person",fp)
	_mat.set_shader_parameter("span",span)
	_mat.set_shader_parameter("power",_strength*(.68 if fp else 1.0))
	_glint.global_position = endpoint - axis*.22
	_glint.light_energy = (4.8 if _hit else 0.0)*_strength
	_sparks.global_position = endpoint - axis*.055
