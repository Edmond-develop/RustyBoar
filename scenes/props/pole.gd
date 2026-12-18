extends Parcel
## Single delivery on Borea. No checkpoint logic is shared with puzzle pieces.
const MODEL := preload("res://assets/depot/pole.glb")
const FALL := 16.
var heat := 0.
var returning := false
var _lock := 0.
var _support_y := 0.
var _free_pose := Transform3D.IDENTITY
var _last_speed := Vector3.ZERO
var _sync := 0.
var _sent := -1
var _phase := 0.
var _outer: Node3D
var _inner: Node3D
var _seed: Node3D
var _crystal := StandardMaterial3D.new()
var _sensors := StandardMaterial3D.new()
var _depots: Node

func _ready():
	tandem=true
	add_to_group("shipment")
	super._ready()
	_depots=get_tree().get_first_node_in_group("depots")
	_support_y=global_position.y
	_free_pose=global_transform
	var model:=MODEL.instantiate()
	add_child(model)
	var shell:=ShaderMaterial.new()
	shell.shader=preload("res://shaders/equipment.gdshader")
	shell.set_shader_parameter("patina",preload("res://assets/expedition/alloy.png"))
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.material_override=shell
		match String(part.name):
			"Gimbal": _outer=part
			"Orbit": _inner=part
			"Seed":
				_seed=part
				part.material_override=_crystal
			"Sensors": part.material_override=_sensors
	for m in [_crystal,_sensors]:
		m.emission_enabled=true
		m.roughness=.17
		m.metallic=.23
	_inner.reparent(_outer)
	holders_changed.connect(_transition)
	broken.connect(server_return_to_path)

func _transition():
	_last_speed=Vector3.ZERO
	if is_carried(): _support_y=global_position.y

func _process(dt):
	super._process(dt)
	var cam:=get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position)>10000.: return
	_phase+=dt*(1.15+heat*5.)
	_outer.rotation.x=.58*sin(_phase)
	_inner.rotation.y=_phase
	_seed.rotation=Vector3(.32*sin(_phase*.7),-_phase,.3*cos(_phase*.9))
	var glow:=Color("39ffe1").lerp(Color("ffbd39"),clampf(heat*1.6,0.,1.))
	glow=glow.lerp(Color("ff2813"),smoothstep(.59,.96,heat))
	_crystal.albedo_color=glow
	_crystal.emission=glow
	_crystal.emission_energy_multiplier=1.6+.7*sin(_phase*3.)
	var status:=Color("ff3920").lerp(Color("6bffe2"),get_condition())
	_sensors.albedo_color=status
	_sensors.emission=status
	_sensors.emission_energy_multiplier=2. if price>base_price*.4 else 1.6+1.5*sin(_phase*6.)

func can_be_grabbed_by(id: int) -> bool:
	return not returning and _lock<=0. and not is_delivered and not holders.has(id) and holders.size()<2

func _physics_process(dt):
	_lock=maxf(0.,_lock-dt)
	if is_delivered or returning: return
	if multiplayer.is_server():
		if is_carried():
			var d=Network.find_player(holders[0])
			if d:
				if d.is_on_floor(): _support_y=d.global_position.y+.9
				var v:=Vector3(d.velocity.x,0,d.velocity.z)
				var turning:=maxf(0.,v.length()-3.)*(_last_speed.normalized()-v.normalized()).length()
				_last_speed=v
				if is_lifted():
					heat-=dt*.35
				else:
					heat+=dt*(.24 if d.is_sprinting and v.length()>3. else -.145)
					heat+=.017*turning
		else:
			heat-=dt*.36
			if freeze: _support_y=global_position.y
		heat=clampf(heat,0.,1.)
		if heat>=1. and is_carried():
			# Thermal cut-out opens the grips. A short lock prevents instant re-grab.
			_server_release(global_transform,_last_speed*.26+Vector3.UP*1.45)
			_lock=1.9
			_server_damage(12.)
		_sync-=dt
		var amount:=roundi(heat*100.)
		if amount!=_sent and _sync<=0. and Network.in_game and Network.is_online():
			_sent=amount
			_sync=.125
			_temperature.rpc(amount,revision,_lock)
		if returning: return
	super._physics_process(dt)

@rpc("authority","call_remote","unreliable_ordered")
func _temperature(amount: int,seq: int,lock: float):
	if seq==revision:
		heat=amount*.01
		_lock=lock

func _server_damage(percent: float):
	if is_delivered or returning or not is_finite(percent) or percent<=0.: return
	heat=minf(1.,heat+percent*.008)
	super._server_damage(percent)

func _integrate_forces(state: PhysicsDirectBodyState3D):
	# A courier teleport beside a parked rigid body can produce a single
	# kinematic sweep at hundreds of m/s. Preserve genuine throws and falls.
	if freeze or is_delivered or is_carried(): return
	if state.linear_velocity.length_squared()>6400. and _prev_velocity.length_squared()<1600.:
		state.transform=_free_pose
		state.linear_velocity=_prev_velocity
		state.angular_velocity=Vector3.ZERO
	_free_pose=state.transform

func _detect_impacts(delta: float):
	# A launch or a change of current is not a collision.
	if get_contact_count()>0:
		super._detect_impacts(delta)
	else:
		_damage_cooldown-=delta
		_prev_velocity=linear_velocity

func _check_lost():
	if returning or freeze or _floating: return
	if global_position.y<lost_y or global_position.y<_support_y-FALL:
		server_return_to_path()
	elif absf(linear_velocity.y)<.22:
		_support_y=global_position.y

func server_return_to_path():
	if not multiplayer.is_server() or returning or is_delivered: return
	returning=true
	# Finish the current hit, release or collision callback before detaching.
	_return.call_deferred()

func _return():
	if not is_inside_tree() or is_delivered: return
	var xf:=_start_xform
	if _depots and _depots.checkpoint>=0:
		xf=Transform3D(Basis.IDENTITY,_depots.stations[_depots.checkpoint].global_position+Vector3(0,.39,-3.67))
	var mtn=get_tree().get_first_node_in_group("mountain")
	if mtn:
		if mtn.face and mtn.face.basket_load:
			mtn.face.basket_load=false
			mtn.face._basket_sync_all(true)
		if mtn.spires and mtn.spires.cab_load:
			mtn.spires.cab_load=false
			mtn.spires._cab_sync(true)
	_reset.rpc(xf,revision+1,base_price if price<=0 else price)

@rpc("authority","call_local","reliable")
func _reset(xf: Transform3D,seq: int,condition: int):
	revision=seq
	_stop_floating()
	_set_holders([])
	for player in get_tree().get_nodes_in_group("player"):
		if player.is_local and player.rope and player.rope.target==self: player.rope._detach()
	global_transform=xf
	_free_pose=xf
	_net_pos=xf.origin
	_net_rot=xf.basis.get_rotation_quaternion()
	linear_velocity=Vector3.ZERO
	angular_velocity=Vector3.ZERO
	_prev_velocity=Vector3.ZERO
	freeze=not multiplayer.is_server()
	sleeping=false
	_support_y=xf.origin.y
	_damage_cooldown=.65
	_lock=.45
	heat=0.
	_sent=0
	_soak_t=0.
	price=condition
	returning=false
	_update_label()
	price_changed.emit(price)
	reset_physics_interpolation()
