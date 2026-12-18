extends Node3D
## Presentation only. Delivery and the score are committed by the host before begin().
const DURATION := 16.4
const ORBIT := 11.25
const MODEL := preload("res://assets/expedition/ascent.glb")
const Salute := preload("res://scenes/world/launch_salute.gd")
var ship: Node3D
var legs: Node3D
var door_a: Node3D
var door_b: Node3D
var port: Node3D
var starboard: Node3D
var receiver: Node3D
var hull: StaticBody3D
var cargo: Node3D
var start: Transform3D
var crew := []
var camera: Camera3D
var previous: Camera3D
var panels: Array[CanvasLayer] = []
var done: Callable
var salute: Salute
var jets: Array[MeshInstance3D] = []
var light: OmniLight3D
var key: OmniLight3D
var space: Environment
var elapsed := 0.0
var active := false
var was_paused := false
var dust:GPUParticles3D

func build(site: Vector3, pad: Vector3):
	set_process(false)
	set_process_input(false)
	process_mode = PROCESS_MODE_ALWAYS
	global_position = site
	var rig := MODEL.instantiate()
	add_child(rig)
	ship = rig.get_node("Ship")
	legs = rig.get_node("Skids")
	door_a = rig.get_node("HatchLeft")
	door_b = rig.get_node("HatchRight")
	for part in [legs,door_a,door_b]:
		part.reparent(ship,false)
	port = rig.get_node("Port")
	starboard = rig.get_node("Starboard")
	receiver = rig.get_node("Receiver")
	receiver.global_position = pad
	ship.position.y = .27
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = 490.
	var deck := CylinderShape3D.new()
	deck.height = .49
	deck.radius = 4.17
	_solid(deck, Vector3.ZERO)
	var tower := BoxShape3D.new()
	tower.size = Vector3(1.14,10.8,2.4)
	_solid(tower,Vector3(-3.78,5.4,0.))
	var fuselage := CylinderShape3D.new()
	fuselage.radius = 1.77
	fuselage.height = 15.6
	hull = _solid(fuselage,Vector3.UP*7.9)

func _solid(shape:Shape3D, at:Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.position = at
	return body

func _engines():
	var cone := CylinderMesh.new()
	cone.top_radius = 1.
	cone.bottom_radius = .016
	cone.height = 1.
	cone.radial_segments = 24
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/exhaust.gdshader")
	cone.material = mat
	for j in 5:
		var jet := MeshInstance3D.new()
		jet.mesh = cone
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ship.add_child(jet)
		jet.position = Vector3(1.3 if j&1 else -1.3, .23, 1.3 if j&2 else -1.3) if j else Vector3.UP*.11
		jets.append(jet)
	light = OmniLight3D.new()
	light.light_color = Color(.31,.65,1.)
	light.omni_range = 11.
	ship.add_child(light)
	key = OmniLight3D.new()
	key.light_color = Color(1.,.86,.68)
	key.omni_range = 34.
	key.light_energy = 17.
	ship.add_child(key)
	key.position = Vector3(5,12,8)
	dust = GPUParticles3D.new()
	dust.amount = 156
	dust.lifetime = 1.05
	dust.visibility_aabb = AABB(Vector3(-13,-3,-13), Vector3(26,9,26))
	var source := ParticleProcessMaterial.new()
	source.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	source.emission_ring_axis = Vector3.UP
	source.emission_ring_radius = 1.6
	source.emission_ring_inner_radius = 1.25
	source.emission_ring_height = .19
	source.radial_velocity_min = 4.
	source.radial_velocity_max = 8.5
	source.gravity = Vector3.UP*1.4
	source.scale_min = .7
	source.scale_max = 1.32
	dust.process_material = source
	var puff := QuadMesh.new()
	puff.size = Vector2(3.2,2.14)
	var haze := ShaderMaterial.new()
	haze.shader = preload("res://shaders/launch_snow.gdshader")
	haze.set_shader_parameter("weather",preload("res://assets/expedition/weather.png"))
	puff.material = haze
	dust.draw_pass_1 = puff
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	dust.position.y = .61
	dust.emitting = false
	salute = Salute.new()
	add_child(salute)
	salute.setup()
	space = Environment.new()
	space.background_mode = Environment.BG_SKY
	space.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://shaders/orbital_sky.gdshader")
	sky.set_shader_parameter("weather",preload("res://assets/expedition/weather.png"))
	space.sky.sky_material = sky
	space.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	space.ambient_light_color = Color(.49,.69,1.)
	space.ambient_light_energy = .66
	space.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	space.glow_enabled = true

func begin(parcel:Node3D, callback:Callable):
	if active or elapsed > 0.: return
	active = true
	done = callback
	cargo = parcel
	start = cargo.global_transform
	for label in cargo.find_children("*","Label3D",true,false): label.hide()
	for ui in get_tree().current_scene.find_children("*","CanvasLayer",true,false):
		if ui.visible:
			panels.append(ui)
			ui.hide()
	for d in get_tree().get_nodes_in_group("player"):
		if not d.visible or d.is_dead: continue
		var model:Node3D = d.visual
		crew.append([model,model.transform,model.visible])
	previous = get_viewport().get_camera_3d()
	camera = Camera3D.new()
	camera.fov = 48.
	camera.far = 4000.
	add_child(camera)
	camera.make_current()
	was_paused = get_tree().paused
	get_tree().paused = true
	_engines()
	set_process(true)
	set_process_input(true)
	seek(0.)

func _process(delta:float):
	if elapsed + delta >= DURATION:
		complete()
	else:
		seek(elapsed + delta)

func _input(event:InputEvent):
	if active and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		complete()

func _board():
	var pad := to_local(receiver.global_position)
	var hatch := Vector3(1.05,7.15,0.)
	var rise := smoothstep(.1,2.05,elapsed)
	var arc := smoothstep(1.85,4.14,elapsed)
	var parcel := to_local(start.origin).lerp(pad+Vector3.UP*2.7,rise)
	parcel = parcel.lerp(hatch,arc) + Vector3.UP*1.53*sin(arc*PI)
	cargo.global_transform = Transform3D(Basis(Vector3.UP,rise*2.5+arc*PI)*start.basis,to_global(parcel))
	cargo.visible = arc < 1.
	# Move the suit only. Character bodies and the authoritative spawn points never move.
	for j in crew.size():
		var model:Node3D = crew[j][0]
		if not is_instance_valid(model): continue
		var k := smoothstep(2.22+j*.38/crew.size(),4.62+j*.6/crew.size(),elapsed)
		var rear := pad+Vector3(-2.51-j*.72,0.,-1.42)
		var seat := rear.lerp(hatch-Vector3.UP*.82,k)+Vector3.UP*1.75*sin(k*PI)
		model.visible = k < 1.
		model.global_transform = Transform3D(Basis(Vector3.UP,PI*.5),to_global(seat))
	return parcel

func seek(t:float):
	elapsed = t
	var target:Vector3 = _board()
	var door := smoothstep(.72,2.1,t)*(1.-smoothstep(5.23,5.92,t))
	door_a.position.z = door*.53
	door_b.position.z = -door*.53
	var retract := smoothstep(7.23,9.81,t)
	legs.scale = Vector3(1.-.19*retract,1.-.79*retract,1.-.19*retract)
	legs.position.y = 3.69*.79*retract
	var pull := smoothstep(4.61,6.43,t)
	port.position = Vector3(-1.56,0.,1.24)*pull
	starboard.position = Vector3(-1.56,0.,-1.24)*pull
	var burn := smoothstep(5.42,6.78,t)
	var dt := maxf(t-6.57,0.)
	var y := 3.4*dt*dt+.25*dt*dt*dt
	dust.emitting = t > 5.84 and t < 8.25
	salute.sample_at(t)
	for j in jets.size():
		var r := .285 if j else .78
		var length := maxf(.01,burn*(5.+smoothstep(0.,6.,y)*5.)*r*(1.+.055*sin(t*65.+j*3.1)))
		jets[j].visible = burn > 0.
		jets[j].position.y = (.23 if j else .11)-length*.5
		jets[j].scale = Vector3(r,length,r)
	light.light_energy = burn*(16.+sin(t*39.)*2.)
	light.position.y = maxf(-1.2,1.35-y)
	if t < ORBIT:
		camera.environment = null
		camera.far = 4000.
		ship.transform = Transform3D(Basis(Vector3.UP,.055*dt),Vector3.UP*(.27+y))
		var wide := smoothstep(.96,4.94,t)
		var lift := smoothstep(0.,4.7,dt)
		var initial := to_local(receiver.global_position)+Vector3(4.,2.05,4.6)
		var track := Vector3(16.-13.*lift,7.+y*.76,20.+9.*lift)
		camera.position = initial.lerp(track,wide)
		var aim := target.lerp(Vector3(0.,8.15+y,0.),wide)
		camera.look_at(to_global(aim))
	else:
		var u := clampf((t-ORBIT)/(DURATION-ORBIT),0.,1.)
		key.light_energy = 7.
		camera.environment = space
		camera.far = 260.
		camera.transform = Transform3D(Basis.IDENTITY, Vector3(0.,4008.,25.))
		var orientation := Basis(Vector3.FORWARD,.76)*Basis(Vector3.RIGHT,-.41-.56*u)
		var path := Vector3(-6.+u*24.,3999.+u*19.,-u*u*74.)
		ship.transform = Transform3D(orientation,path)

func complete():
	if not active: return
	active = false
	elapsed = DURATION
	set_process(false)
	set_process_input(false)
	ship.hide()
	hull.collision_layer = 0
	port.position = Vector3(-1.56,0.,1.24)
	starboard.position = Vector3(-1.56,0.,-1.24)
	cargo.hide()
	for row in crew:
		if is_instance_valid(row[0]):
			row[0].transform = row[1]
			row[0].visible = row[2]
	for layer in panels:
		if is_instance_valid(layer): layer.show()
	# Keep the pad, remove all launch-only effects.
	ship.queue_free()
	camera.queue_free()
	salute.queue_free()
	dust.queue_free()
	if is_instance_valid(previous): previous.make_current()
	get_tree().paused = was_paused
	if done.is_valid(): done.call()
