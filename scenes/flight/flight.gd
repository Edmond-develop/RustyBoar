extends Node3D
## Server simulation in ship coordinates. Local controls send intent, never damage or progress.
const Craft:=preload("res://scenes/flight/courier.gd")
const Screen:=preload("res://scenes/flight/display.gd")
const Space:=preload("res://scenes/flight/space.gd")
const Actor:=preload("res://scenes/player/player.tscn")
const LENGTH:=1540.
const Belt:=preload("res://scenes/flight/asteroids.gd")
const STABILIZE:=25.
const GLANCE:=10.
var field:=Belt.new()
var _recoil:=Vector3.ZERO
var _impact_dir:=Vector3.ZERO
var _glide:=0.
const RADAR_RANGE:=154.
# Metres, +Z along the initial heading. The cockpit stays at the render origin.
const LAND_RADIUS:=540.
const AIR_DEPTH:=295.
const PLANET:=Vector3(0.,0.,LENGTH+LAND_RADIUS)
var attitude:=Basis.IDENTITY
# Body rates in radians per second, in the simulation's +Z forward frame.
var rates:=Vector3.ZERO
var roll_input:=0.
var gravity:=true
var gravity_delay:=0.
var stern:=preload("res://scenes/flight/stern.gd").new()
var helm:=preload("res://scenes/flight/helm.gd").new()

func flight_position()->Vector3:
	return Vector3(offset.x,offset.y,distance)

func altitude()->float:
	return flight_position().distance_to(PLANET)-LAND_RADIUS

func air_depth()->float:
	return clampf(1.-altitude()/AIR_DEPTH,0.,1.)

func relative_to_ship(point:Vector3)->Vector3:
	return attitude.transposed()*(point-flight_position())

const DASH_TIME:=.32
const DASH_RANGE:=16.
const DASH_COOLDOWN:=3.
enum Drive { CRUISE, BRAKE, BOOST, REVERSE }
var drive:=Drive.CRUISE
var dash_cooldown:=0.
var _dash_left:=0.
var _dash_dir:=Vector2.ZERO
var _helm_axis:=Vector2.ZERO
var _recaptured:=false
var deck:=preload("res://scenes/flight/deck.gd").new()
var _lower:=false
const Nav:=preload("res://scenes/flight/navigation.gd")
var nav:=Nav.new()
var _bow:=false
var _sector_view:=false
var _transition:=0.
var _resume_delay:=0.
const Hatch:=preload("res://scenes/flight/hatch.gd")
var damage:={"serial":0,"strike":Vector3.ZERO,"out":Vector3.RIGHT,"side":1.,"grade":Hatch.SPLIT,"sealed":0}
var sight:=Control.new()
var bridge_lights:=[]
var alarm:=OmniLight3D.new()
var debris:GPUParticles3D
var vestibule:=preload("res://scenes/flight/vestibule.gd").new()
var bay:=preload("res://scenes/flight/airlock.gd").new()
const EVA:=preload("res://scenes/flight/eva.gd")
const REPAIR_TIME:=10.8
const TETHER:=EVA.TETHER
const SFX:=preload("res://scripts/sfx.gd")
const ANCHOR:=EVA.ANCHOR
const EXIT:=EVA.EXIT
const GATE:=Vector3(1.95,.04,-2.26)
const Tug:=preload("res://scenes/flight/rescue.gd")
const DOCK:=Tug.DOCK
const CYCLE:=5.6
# Inbound motion stops as soon as the outer hatch seals, before the inner one opens.
const RETURN_START:=4.29
const RETURN_END:=2.24
const CUT_TIME:=1.6
var cycle:=0.
var occupant:=0
var chamber:={"owner":0,"lift":0.,"open":false,"back":false}
var returning:=false
var rescuer:=0
var passenger:=0
var tug_pos:=DOCK
var tug_vel:=Vector3.ZERO
var tug_aim:=Vector3.FORWARD
var terminal:=false
var impact:=0.
var contact:=Vector3.ZERO
var _focus:=0.
var boat:=Tug.new()
var power_store:=preload("res://scenes/flight/power_store.gd").new()
var systems:=preload("res://scenes/flight/systems.gd").new()
var guide:=false
var page:=0
var kick:=Vector2.ZERO
var _last_tension:=false
var _venting:=false
var _last_weld:=false
var _last_lost:=0
var _cable_recoil:={}
var _last_passenger:=0
var _last_occupant:=0
var _arc_timer:=0.
var _lock_sound:=false
var hud:=preload("res://scenes/flight/instruments.gd").new()
var vent:GPUParticles3D
const LOCK:=EVA.LOCK
const RACK:=EVA.RACK
const HELM:=Vector3(0.,0.,-3.08)
const ORDER:=Vector3(-2.21,0.,-.04)
var uid:int
var members:Dictionary={}
var actors:Dictionary={}
var commands:Dictionary={}
var accepted:=false
var pilot:=0
var offset:=Vector2.ZERO
var speed:=0.
var drift:=Vector2.ZERO
var distance:=0.
var breach:=-1
var repair:=0.
var repairs:=0
var entrance:=-1.
var quick_landing:=false
var course:Array[Vector4]=[]
var ship:=Craft.new()
var space:=Space.new()
var cam:=Camera3D.new()
var panels:=[]
var yaw:=.796
var pitch:=-.035
var _send:=0.
var _refresh:=0.
var _walking:=0.
var _shake:=0.
var _reaction:=0.
var _sent:=false
var _was_pilot:=false
var _last_step:=0
var _view_pos:=Vector3.ZERO
var _roll:=0.
var ropes:={}
var port_lights:=[]
var tool:Node3D
const Plate:=preload("res://scenes/flight/repair.gd")
var plate:=Plate.new()
var beam:=MeshInstance3D.new()
var flare:GPUParticles3D
var light:OmniLight3D
var shutter:=ColorRect.new()
var _detonated:=false
var visor:=ShaderMaterial.new()
var arrival: Node
var _landing_timeout:=false
var packs:={}
var preloading:=false
var surface:PackedScene

var _previous_aa:Viewport.ScreenSpaceAA

func _ready():
	if Network.departing:
		accepted=true
		var start:=PLANET+Space.DEPARTURE
		offset=Vector2(start.x,start.y)
		distance=start.z
		_resume_delay=2.2
	_previous_aa=get_viewport().screen_space_aa
	if _previous_aa==Viewport.SCREEN_SPACE_AA_DISABLED and not get_viewport().use_taa:
		get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	Network.ensure_players()
	uid=multiplayer.get_unique_id()
	add_child(ship)
	ship.build(true)
	ship.add_child(stern)
	stern.build(false)
	add_child(space)
	_course()
	field.setup(course)
	space.setup(field)
	ship.add_child(bay)
	bay.build_drone()
	ship.add_child(vestibule)
	vestibule.build(ship)
	add_child(cam)
	cam.fov=75.
	cam.far=12000.
	cam.near=.042
	cam.make_current()
	add_child(plate)
	add_child(systems)
	systems.setup(ship)
	ship.add_child(helm)
	helm.build()
	_screen_setup()
	boat.setup(self)
	add_child(deck)
	deck.build(self)
	add_child(power_store)
	power_store.build(self)
	_spawn()
	if Network.departing and members.has(Network.departing_pilot):
		pilot=Network.departing_pilot
		members[pilot].pos=HELM
		if pilot==uid: _view_pos=HELM
	Network.player_left.connect(_left)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	Network.report_level_ready()

func _course():
	var rng:=RandomNumberGenerator.new()
	rng.seed=341
	for i in 8:
		var depth:=145.+i*151.
		var centers:=[Vector2(0,0),Vector2(-13,10),Vector2(12,-7),Vector2(-4,-12),Vector2(8,11),Vector2(0,1),Vector2(-15,7),Vector2(16,-9)]
		var c:Vector2=centers[i]
		course.append(Vector4(c.x,c.y,depth,5.6+rng.randf()*2.6))
		for j in 5:
			var a:float=TAU*(j/5.+i*.07)
			var pos:=Vector2(cos(a)*32.,sin(a)*24.)
			if pos.distance_to(c)<20.: continue
			course.append(Vector4(pos.x,pos.y,depth+rng.randf_range(-18.,22.),rng.randf_range(3.,6.)))
	Belt.surround(course,PLANET)

func _deck_lighting():
	var warm:=Color("#ff963e")
	var cold:=Color("#ebecff")
	for row in [
		[Vector3(.12,3.34,-2.67),cold,3.2,6.3],
		[Vector3(-2.39,2.94,.85),cold,1.8,4.7],
		[Vector3(2.42,2.76,-.55),warm,2.3,4.6],
		[Vector3(2.94,2.52,2.02),warm,2.1,4.1],
		[Vector3(2.92,1.14,4.45),warm,1.56,3.1],
		[Vector3(2.26,3.14,6.12),warm,3.43,4.6],
		[Vector3(-2.78,2.46,3.27),cold,2.54,4.45],
		[Vector3(-2.61,1.89,6.01),cold,2.1,4.57],
		[Vector3(0.,3.74,4.3),Color("#e2e8ff"),2.18,5.3]]:
		var lum:=OmniLight3D.new()
		lum.position=row[0]
		lum.light_color=row[1]
		lum.light_energy=row[2]*.49
		lum.light_specular=.26
		lum.omni_range=row[3]
		lum.light_size=.052
		ship.add_child(lum)
		bridge_lights.append(lum)

func _screen_setup():
	panels.append(Screen.mount(self,"order",Vector3(-3.862,1.625,-.24),2.72,.884,PI*.5))
	panels.append(Screen.mount(self,"radar",Vector3(0,1.061,-4.49),2.048,.63))
	panels[1].glass_mesh.rotation.x=-.49
	panels.append(Screen.mount(self,"lock",Vector3(3.761,1.946,-3.225),.397,.699))
	panels.append(Screen.mount(self,"outside",Vector3(5.81,3.31,-2.26),1.11,.55,PI*.5))
	for i in 3:
		var dot:=OmniLight3D.new()
		dot.position=patch(i)+Vector3(.34,.14,0.)
		dot.omni_range=2.8
		dot.light_color=Color(1.,.11,.034)
		add_child(dot)
		port_lights.append(dot)
	_deck_lighting()
	alarm.light_color=Color("ff4819")
	alarm.omni_range=9.
	alarm.position=Vector3(1.,3.,-1.)
	add_child(alarm)
	debris=FX.particles(Color(1.,.51,.12),54,.65,.017,1.8,5.,Vector3.DOWN*6.,48.,true,true)
	debris.position=Vector3(2.42,3.54,-4.2)
	debris.process_material.direction=Vector3(-.6,-.65,.24)
	add_child(debris)
	tool=Node3D.new()
	cam.add_child(tool)
	for key in ["Driver","Socket"]:
		var part=ship.rig.get_node(key).duplicate()
		tool.add_child(part)
		part.show()
	tool.get_node("Socket").position.z=-.43
	tool.position=Vector3(.256,-.243,-.13)
	tool.rotation=Vector3(.17,.24,0.)
	var arc:=CylinderMesh.new()
	arc.radial_segments=12
	arc.top_radius=.006
	arc.bottom_radius=.011
	arc.height=1.
	var ion:=StandardMaterial3D.new()
	ion.albedo_color=Color("#bbf9ff")
	ion.emission_enabled=true
	ion.emission=Color("#4de6ff")
	ion.emission_energy_multiplier=5.
	arc.material=ion
	beam.mesh=arc
	beam.rotation.x=-PI*.5
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tool.add_child(beam)
	flare=FX.particles(Color(1.,.72,.27),86,.47,.008,1.,3.2,Vector3.ZERO,71.,false,true)
	flare.process_material.direction=Vector3.RIGHT
	add_child(flare)
	light=OmniLight3D.new()
	light.light_color=Color(.13,.74,1.)
	light.omni_range=3.
	add_child(light)
	var overlay:=CanvasLayer.new()
	overlay.layer=20
	add_child(overlay)
	var helmet:=ColorRect.new()
	overlay.add_child(helmet)
	helmet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	helmet.mouse_filter=Control.MOUSE_FILTER_IGNORE
	visor.shader=preload("res://scenes/flight/visor.gdshader")
	visor.set_shader_parameter("crystals",preload("res://assets/expedition/weather.png"))
	helmet.material=visor
	overlay.add_child(sight)
	sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sight.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sight.draw.connect(_draw_sight)

	overlay.add_child(hud)
	hud.flight=self
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	vent=FX.particles(Color(.83,.94,1.,.28),400,.74,.065,7.,19.,Vector3.ZERO,13.,false)
	FX.set_box(vent,Vector3(.1,.77,.71))
	vent.process_material.direction=Vector3.RIGHT
	vent.position=Vector3(5.44,2.,-2.26)
	vent.visibility_aabb=AABB(Vector3(-2,-5,-5),Vector3(22,10,10))
	Plate.mist(vent,1.24,Color(.75,.9,1.,.23))
	add_child(vent)
	overlay.add_child(shutter)
	shutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shutter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shutter.color=Color(1.,.87,.74,0.)
	if Network.departure_frame:
		var frame:=TextureRect.new()
		frame.texture=Network.departure_frame
		Network.departure_frame=null
		frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		overlay.add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fade:=frame.create_tween()
		fade.tween_interval(.12)
		fade.tween_property(frame,"modulate:a",0.,1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fade.tween_callback(frame.queue_free)

func _spawn():
	var ids:=Network.players.keys()
	ids.sort()
	for i in ids.size():
		var id:int=ids[i]
		var pos:=Vector3(-1.73+i*1.16,.04,1.49 if i%2==0 else .914)
		members[id]={"pos":pos,"yaw":0.,"step":0,"vel":Vector3.ZERO,"fix":false,"lost":false,"cut":0.,"free_time":0.,"boost":0.,"origin":pos,"clip":0.,"reel":false}
		members[id].lift=0.
		members[id].rise=0.
		EVA.prepare(members[id])
		var actor=Actor.instantiate()
		actor.name=str(id)
		actor.position=pos
		add_child(actor)
		actor.set_physics_process(false)
		actor.set_process(false)
		actor.set_process_unhandled_input(false)
		actor.collision_layer=0
		actor.collision_mask=0
		for node in actor.get_children():
			if node is CanvasLayer: node.hide()
			if node.name in ["FPView","SnowState","Rope","SpringArm3D"] or node is CanvasLayer:
				node.process_mode=Node.PROCESS_MODE_DISABLED
		actor.visual.visible=id!=uid
		var pack=ship.rig.get_node("Vacuum").duplicate()
		add_child(pack)
		pack.visible=false
		packs[id]=pack
		actors[id]=actor
		var rope:=MeshInstance3D.new()
		rope.mesh=ImmediateMesh.new()
		var wire:=StandardMaterial3D.new()
		wire.vertex_color_use_as_albedo=true
		wire.roughness=.54
		wire.metallic=.23
		wire.cull_mode=BaseMaterial3D.CULL_DISABLED
		rope.material_override=wire
		add_child(rope)
		ropes[id]=rope
	_view_pos=members[uid].pos
	cam.make_current()

@rpc("any_peer","call_remote","reliable")
func _gravity_switch():
	if multiplayer.is_server(): toggle_gravity(multiplayer.get_remote_sender_id())

func toggle_gravity(id:int):
	if not members.has(id) or gravity_delay>0. or entrance>=0. or systems.state.blast>0.: return
	var m:Dictionary=members[id]
	if m.step==3 or m.frozen or rescuer==id or occupant==id or m.clip>0.: return
	if pilot!=id and m.pos.distance_to(helm.SWITCH-Vector3.UP)>1.65: return
	gravity=not gravity
	gravity_delay=.65

func _float_crew(id:int,m:Dictionary,rise:float,dt:float):
	# Floor coordinates remain the reference for stairs and door collisions.
	if m.step==3 or id==occupant or id==rescuer or m.frozen:
		m.lift=0.
		m.rise=0.
		return
	var seated:=pilot==id
	var clearance:=2.17
	if seated: clearance=1.13
	elif below(m) or chamber.owner==id or systems.on_steps(m.pos): clearance=.48
	elif m.pos.z>10.9: clearance=1.36
	else:
		# Ease down before the shorter hatch lintel.
		clearance=lerpf(2.17,.87,smoothstep(6.32,7.98,m.pos.z))
	var h:float=m.lift
	var v:float=m.rise
	if gravity:
		v-=dt*5.4
	else:
		# A gentle push away from the floor. Inside the cabin, Space/Ctrl trim height.
		var target:=clearance*(.75 if seated else .68)
		if seated or absf(rise)<.1:
			v+=dt*((target-h)*3.1-v*1.35)
		else:
			v=move_toward(v,rise*1.47,dt*2.7)
	h+=v*dt
	if h<=0.:
		h=0.
		v=0.
	elif h>clearance:
		h=clearance
		v=minf(v,0.)
	m.lift=h
	m.rise=v

func _release_helm():
	pilot=0
	_stop_drive()

func _stop_drive():
	rates=Vector3.ZERO
	nav.state.menu=false
	_bow=false
	speed=0.
	drift=Vector2.ZERO
	drive=Drive.CRUISE
	_dash_left=0.
	_helm_axis=Vector2.ZERO
	roll_input=0.

func _left(id:int):
	if pilot==id: _release_helm()
	if actors.has(id):
		actors[id].queue_free()
		ropes[id].queue_free()
		actors.erase(id)
		packs[id].queue_free()
		if occupant==id: occupant=0
		if chamber.owner==id: _release_lock()
		if id==rescuer:
			if passenger:
				members[passenger].vel=Vector3(2.,0.,0.)
				members[passenger].free_time=65.
			_park()
		elif id==passenger:
			passenger=0
		packs.erase(id)
		ropes.erase(id)
		_cable_recoil.erase(id)
		members.erase(id)
		commands.erase(id)

func repair_slot(i:int)->int:
	return i+3 if i>=0 and damage.side<0. else i

func patch(i:int)->Vector3:
	return Vector3(5.73*damage.side,.19,-5.62+i*2.23)

func outside_count()->int:
	var count:=0
	for m in members.values():
		if m.step==3: count+=1
	return count

func _unhandled_input(event:InputEvent):
	if entrance>=0. or not Network.in_game or not members.has(uid) or systems.state.blast>0.: return
	if event.is_action_pressed("teleport") and multiplayer.is_server():
		quick_landing=true
		entrance=0.
		get_viewport().set_input_as_handled()
		return
	if members[uid].frozen:
		if event.is_action_pressed("ui_cancel"): Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		return
	if event.is_action_pressed("bot_panel"):
		guide=not guide
		hud.queue_redraw()
		return
	if guide:
		if event.is_action_pressed("ui_cancel"): guide=false
		if event.is_action_pressed("ui_right") or event.is_action_pressed("use_item"): page=(page+1)%hud.PAGES.size()
		if event.is_action_pressed("ui_left") or event.is_action_pressed("use_alt"): page=posmod(page-1,hud.PAGES.size())
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_J,KEY_0,KEY_KP_0] and not terminal:
		_stern_command.rpc_id(1,event.physical_keycode)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_H and not terminal:
		if multiplayer.is_server(): toggle_gravity(uid)
		else: _gravity_switch.rpc_id(1)
		return
	if event.is_action_pressed("view_toggle") and rescuer==uid:
		boat.third=not boat.third
		boat.panel_mode=false
		return
	if rescuer==uid and boat.mode==Tug.Mode.FLIGHT and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if _rescue_input(event): return
	var panel:Screen=panels[0]
	var m:Dictionary=members[uid]
	if terminal:
		var confirm:=event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")
		if event is InputEventMouseMotion:
			panel.cursor=(panel.cursor+event.relative*(1580./minf(get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y*16./9.))).clamp(Vector2.ZERO,panel.size-Vector2(12,12))
		elif event.is_action_pressed("ui_cancel"):
			terminal=false
		elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_right"):
			panel.page=(panel.page+1)%3 if panel.page<3 else 0
		elif event.is_action_pressed("ui_left"):
			panel.page=(panel.page+2)%3 if panel.page<3 else 2
		elif event.is_action_pressed("use_item"):
			confirm=panel.click()
		if confirm:
			if not accepted: _act(true)
			terminal=false
		if not event is InputEventMouseMotion: SFX.play(self,ORDER,"click",-9.)
		panel.refresh()
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		_recaptured=true
	elif below(m) and event.is_action_pressed("use_item") and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if multiplayer.is_server(): _service_press(uid,yaw,pitch)
		else: _engine_press.rpc_id(1,yaw,pitch)
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		_mouse_motion(event)
	elif event.is_action_pressed("interact"):
		if m.step!=3 and not systems.at_gate(m.pos) and systems.near(m.pos)<0 and m.pos.distance_to(ORDER)<2.13 and uid!=pilot and uid!=rescuer and occupant!=uid:
			terminal=true
			panel.refresh()
			SFX.play(self,ORDER,"click")
		else: _act(false)

func _rescue_input(event:InputEvent)->bool:
	var screen:Screen=boat.cockpit
	if not boat.third and event.is_action_pressed("map"):
		boat.panel_mode=not boat.panel_mode
		screen.refresh()
		return true
	if boat.panel_mode and event.is_action_pressed("ui_cancel"):
		boat.panel_mode=false
		return true
	if boat.panel_mode and event is InputEventMouseMotion:
		var gain:=1900./get_viewport().get_visible_rect().size.x
		screen.cursor=(screen.cursor+event.relative*gain).clamp(Vector2(15.,14.),screen.size-Vector2(20.,18.))
		screen.refresh()
		return true
	var key:=-1
	if event.is_action_pressed("use_item"):
		key=screen.rescue_hit() if boat.panel_mode else Tug.ControlKey.BOOST
	elif event.is_action_pressed("use_alt"):
		key=Tug.ControlKey.TRIM
	else: return false
	if key>=0:
		if multiplayer.is_server(): boat.control(self,uid,key)
		else: _rescue_command.rpc_id(1,key)
		SFX.play(self,tug_pos,"click",-6.)
		screen.refresh()
	return true

@rpc("any_peer","call_remote","reliable")
func _rescue_command(key:int):
	if multiplayer.is_server(): boat.control(self,multiplayer.get_remote_sender_id(),key)

func _act(order:bool):
	if multiplayer.is_server(): interact(uid,order)
	else: _request.rpc_id(1,order)

@rpc("any_peer","call_remote","reliable")
func _request(order:=false):
	if is_inside_tree() and Network.in_game and multiplayer.is_server(): interact(multiplayer.get_remote_sender_id(),order)

func lost_id()->int:
	for id in members:
		if members[id].lost and members[id].probe==Vector3.ZERO: return id
	return 0

func attached()->int:
	for id in members:
		if members[id].step==3 and members[id].cable and members[id].probe==Vector3.ZERO and not members[id].lost and id!=occupant and id!=rescuer: return id
	return 0

func _park():
	boat.reset()
	rescuer=0
	passenger=0
	tug_pos=DOCK
	tug_vel=Vector3.ZERO
	tug_aim=Vector3.FORWARD

func _actions():
	if not Network.in_game or entrance>=0. or not members.has(uid) or systems.state.blast>0.: return
	if terminal or guide or rescuer==uid or occupant==uid or members[uid].frozen: return
	if pilot==uid:
		var choice:=Nav.MENU-1
		if Input.is_action_just_pressed("atlas"): choice=Nav.MENU
		elif Input.is_action_just_pressed("eva_stow") and nav.active(): choice=Nav.RETURN
		elif nav.state.menu:
			for i in Nav.NAMES.size():
				if Input.is_action_just_pressed("cmd_%d"%(i+1)): choice=i
		elif nav.away() and Input.is_action_just_pressed("view_toggle"): _bow=not _bow
		if choice>=Nav.MENU:
			_bow=false
			if multiplayer.is_server(): navigate(uid,choice)
			else: _course_request.rpc_id(1,choice)
		return
	if below(members[uid]): return
	var action:=-1
	if Input.is_action_just_pressed("eva_exit"): action=EVA.LEAVE
	elif Input.is_action_just_pressed("eva_stow"): action=EVA.STOW
	elif Input.is_action_just_pressed("eva_rescue"): action=EVA.RESCUE
	if action<0: return
	if multiplayer.is_server(): airlock(uid,action)
	else: _airlock.rpc_id(1,action)

@rpc("any_peer","call_remote","reliable")
func _course_request(choice:int):
	if multiplayer.is_server(): navigate(multiplayer.get_remote_sender_id(),choice)

func navigate(id:int,choice:int):
	if not pilot or id!=pilot or entrance>=0. or systems.faults() or breach>=0: return
	if nav.state.u<1. and choice!=Nav.RETURN: return
	nav.select(choice)
	if nav.active():
		rates=Vector3.ZERO
		_helm_axis=Vector2.ZERO
		roll_input=0.
		speed=0.
		drift=Vector2.ZERO
		_dash_left=0.
		drive=Drive.BRAKE
	_refresh=0.

func below(m:Dictionary)->bool:
	return m.step!=3 and systems.below(m.pos)

@rpc("any_peer","call_remote","reliable")
func _airlock(action:int):
	if multiplayer.is_server(): airlock(multiplayer.get_remote_sender_id(),action)

func airlock(id:int,action:int):
	if entrance>=0. or not members.has(id) or pilot==id: return
	var m:Dictionary=members[id]
	if m.step==3 or occupant==id or below(m) or m.clip>0. or m.frozen: return
	if action==EVA.STOW:
		if EVA.at_lock(m.pos):
			if frozen_line() or patient(): return
			if m.cable:
				m.cable=false
				m.step=1 if m.suit else 0
			else:
				m.vel=Vector3.ZERO
				m.clip=.001
		elif EVA.at_rack(m.pos): EVA.station(m,true)
	elif EVA.at_lock(m.pos) or EVA.at_rack(m.pos):
		if action==EVA.LEAVE and not occupant and not patient() and boat.mode!=Tug.Mode.ALIGN:
			if not chamber.owner or (chamber.owner==id and not chamber.open and chamber.lift==0.):
				_cycle(id,false)
		elif action==EVA.RESCUE and not rescuer and not occupant:
			EVA.launch(members)
	_refresh=0.

@rpc("any_peer","call_remote","reliable")
func _engine_press(heading:float,tilt:float):
	if not is_inside_tree() or not Network.in_game or not multiplayer.is_server() or not is_finite(heading) or not is_finite(tilt): return
	_service_press(multiplayer.get_remote_sender_id(),heading,tilt)

func _service_press(id:int,heading:float,tilt:float):
	if entrance>=0. or not members.has(id) or not below(members[id]): return
	var aim:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,clampf(tilt,-1.43,1.43))*Vector3.FORWARD
	systems.press(members[id].pos,aim,id,members[id].lift)

@rpc("any_peer","call_local","reliable")
func _stern_command(key:int):
	if not multiplayer.is_server() or not Network.in_game or entrance>=0.: return
	var id:=multiplayer.get_remote_sender_id()
	if not members.has(id): return
	var m:Dictionary=members[id]
	if m.frozen or m.step==3 or occupant==id or rescuer==id: return
	# Temporary test shortcut for the occupant of the aft compartment.
	var test_dump:bool=key in [KEY_0,KEY_KP_0] and m.pos.z>stern.GATE and m.pos.y>=.035
	if (key==KEY_J and pilot==id) or test_dump:
		if stern.dump:
			if stern.hatch<1.: return
			for member in members.values():
				if member.step!=3 and member.pos.z>stern.GATE and member.pos.y>=.035: return
		stern.dump=not stern.dump
		stern.door=false
		SFX.play(self,HELM,"clank")
	_refresh=0.

func interact(id:int,order:=false):
	if not members.has(id) or entrance>=0. or occupant==id or systems.state.blast>0.: return
	var m:Dictionary=members[id]
	var p:Vector3=m.pos
	if m.frozen: return
	if order:
		if m.step!=3 and p.distance_to(ORDER)<2.13: accepted=true
		return
	if m.clip>0.: return
	var circuit:=systems.near(p)
	if pilot==id:
		_release_helm()
	elif rescuer==id: boat.action(self)
	elif m.step==3:
		if m.lost or m.towed or m.probe!=Vector3.ZERO: return
		if p.distance_to(EXIT)<1.55 and not chamber.owner and occupant==0 and boat.mode!=Tug.Mode.ALIGN:
			_cycle(id,true)
		elif not rescuer and m.suit and EVA.target(members).get("probe",Vector3.ZERO)==Vector3.ZERO:
			boat.begin(self,id)
	elif below(m): return
	elif stern.at_door(p):
		if not stern.dump and stern.hatch==0. and not m.cable:
			for other in members.values():
				if other.step!=3 and absf(other.pos.z-stern.GATE)<.42 and absf(other.pos.x)<1.4 and other.pos.y>=0.: return
			stern.door=not stern.door
			SFX.play(self,p,"slide")
	elif systems.at_gate(p) and not m.cable:
		systems.toggle_gate(members)
	elif circuit==0:
		systems.exchange(id,p)
	elif circuit>0:
		systems.doors[circuit]=not systems.doors[circuit]
	elif not accepted and p.distance_to(ORDER)<2.13:
		accepted=true
	elif EVA.at_lock(p):
		var victim:=patient()
		if victim and members[victim].thaw>=1.:
			var body:Dictionary=members[victim]
			EVA.prepare(body)
			body.pos=GATE+Vector3.BACK*.56
			body.vel=Vector3.ZERO
			body.step=0
		elif not victim and not occupant and boat.mode!=Tug.Mode.ALIGN:
			if not chamber.owner:
				chamber.owner=id
				chamber.open=true
			elif chamber.owner==id and not chamber.open:
				if chamber.back or sin(m.yaw)>.5:
					chamber.back=true
					chamber.open=true
				elif chamber.lift==0.:
					_cycle(id,false)
	elif p.distance_to(RACK)<1.65:
		EVA.station(m,m.suit)
	elif accepted and pilot==0 and occupant==0 and p.distance_to(HELM)<1.75 and (systems.faults()>0 or (breach<0 and outside_count()==0)):
		pilot=id
		m.pos=HELM
		m.vel=Vector3.ZERO
	_refresh=0.

func _release_lock():
	chamber.owner=0
	chamber.open=false
	chamber.back=false

func _walk_lock(id:int,p:Vector3,delta:Vector3,clipped:bool)->Vector3:
	var q:=p+delta
	if p.y>=.039 and (p.z>stern.FRONT or (q.z>stern.FRONT and stern.travel>.96 and absf(q.x)<.89 and not clipped)):
		return stern.walk(p,q)
	var in_door:bool=p.x>2.31
	if chamber.owner!=id or (not in_door and (chamber.lift<.98 or q.x<=2.31 or absf(q.z-LOCK.z)>.64)):
		q=systems.walk(p,delta,clipped)
		if chamber.owner==id and not EVA.at_lock(q): _release_lock()
		return q
	# Clear the inner leaf before sealing. Walking back requires reopening it.
	q.x=clampf(q.x,2.25 if chamber.open and chamber.lift>=.98 else 3.06,4.27)
	q.z=clampf(q.z,LOCK.z-.64,LOCK.z+.64)
	q.y=lerpf(LOCK.y,.21,smoothstep(2.31,2.98,q.x))
	if q.x<=2.31: _release_lock()
	elif not chamber.back and q.x>=3.06: chamber.open=false
	return q

func patient()->int:
	for id in members:
		var m:Dictionary=members[id]
		if m.frozen and m.step!=3 and id!=occupant: return id
	return 0

func frozen_line()->int:
	for id in members:
		var m:Dictionary=members[id]
		if m.frozen and m.step==3 and m.cable and id!=occupant: return id
	return 0

# Only a second crew member at the console can power the winch or heater.
func _recover(dt:float):
	var iced:=patient()
	var line:=frozen_line()
	if not iced and not line: return
	if iced: members[iced].warming=false
	if occupant or chamber.owner: return
	for id in members:
		var helper:Dictionary=members[id]
		if helper.frozen or helper.step==3 or not EVA.at_lock(helper.pos) or id==pilot: continue
		var cmd:Array=commands.get(id,[])
		if cmd.size()<8 or Time.get_ticks_msec()-int(cmd[6])>450: continue
		if iced and cmd[4]:
			var body:Dictionary=members[iced]
			var aim:=Basis(Vector3.UP,cmd[1])*Basis(Vector3.RIGHT,cmd[2])*Vector3.FORWARD
			if aim.dot((body.pos-helper.pos-Vector3.UP*(.56+helper.lift)).normalized())<.78: continue
			body.warming=true
			body.thaw=minf(1.,body.thaw+dt/EVA.WARM_TIME)
			return
		if not iced and line and cmd.size()>8 and cmd[8] and boat.mode!=Tug.Mode.ALIGN:
			var body:Dictionary=members[line]
			body.vel=Vector3.ZERO
			body.pos=body.pos.move_toward(EVA.reel_point(body),dt*6.5)
			if body.pos.distance_to(EXIT)<.12: _cycle(line,true)
			return

func _cycle(id:int,inbound:bool):
	if pilot: _stop_drive()
	occupant=id
	returning=inbound
	cycle=RETURN_END if chamber.owner==id else 0.
	if chamber.owner==id: _release_lock()
	members[id].origin=members[id].pos
	members[id].vel=Vector3.ZERO
	members[id].fix=false

func phase()->float:
	if not occupant: return 0.
	return maxf(RETURN_END,RETURN_START-cycle) if returning else cycle

func pressure()->float:
	return 1.-smoothstep(2.42,3.32,phase())

func _transit(m:Dictionary,dt:float):
	cycle+=dt
	var t:=phase()
	if returning:
		var berth:=EVA.RECOVERY if m.frozen else EVA.INSIDE
		var approach:Vector3=m.origin.lerp(EXIT,smoothstep(0.,RETURN_START-3.36,cycle))
		var k:=1.-smoothstep(2.54,3.36,t)
		# EVA coordinates are at the backpack, indoor coordinates at the feet.
		m.pos=approach.lerp(berth+Vector3.UP*1.52,k)
		return
	var inside:=Vector3(2.954,.196,-2.26)
	if m.origin.x>=3.06 and EVA.at_lock(m.origin): inside=m.origin
	if t<2.54:
		m.pos=m.origin.lerp(inside,smoothstep(.57,1.82,t))
		m.step=2
		m.pos.y+=.084*smoothstep(2.15,2.54,t)
	elif t<3.36:
		m.step=3
		var k:=clampf((t-2.99)/.37,0.,1.)
		m.pos=Vector3(inside.x,1.80,inside.z).lerp(EXIT,k*k)
	else:
		m.step=3
		m.pos=EXIT
		if m.cable:
			m.boost=1.08
			m.vel=Vector3(7.58,.26,-.32)
		else:
			m.boost=0.
			m.lost=true
			m.free_time=0.
			m.vel=EVA.DRIFT

func _arrive_in_lock(id:int):
	var m:Dictionary=members[id]
	m.cable=false
	m.route=[]
	m.lost=false
	m.free_time=0.
	m.towed=false
	m.probe=Vector3.ZERO
	m.reel=false
	m.boost=0.
	m.vel=Vector3.ZERO
	m.step=1 if m.suit else 0
	if m.frozen:
		m.pos=EVA.RECOVERY
		return
	m.cold=0.
	m.pos=EVA.INSIDE
	chamber.owner=id
	chamber.lift=0.
	chamber.open=false
	chamber.back=true

func _mouse_motion(event:InputEventMouseMotion):
	if pilot==uid: return
	yaw=wrapf(yaw-event.relative.x*.00255,-PI,PI)
	pitch=clampf(pitch-event.relative.y*.00255,-1.43,1.43)

func _steering()->Vector2:
	return Input.get_vector("move_left","move_right","move_forward","move_back")

static func _angular_rate(current:Vector3,axis:Vector2,roll:float,dt:float)->Vector3:
	# Thruster torque builds progressively. Counter-thrust damps released axes.
	var goal:=Vector3(axis.y*1.14,axis.x*1.31,roll*1.55)
	return current.lerp(goal,1.-exp(-dt*5.6))

static func _turn_step(rate:Vector3,dt:float)->Basis:
	if rate.length_squared()<.000001: return Basis.IDENTITY
	return Basis(rate.normalized(),rate.length()*dt)

func _rotate_helm(dt:float,axis:Vector2,roll:float):
	_helm_axis=axis
	roll_input=roll
	rates=_angular_rate(rates,axis,roll,dt)
	if rates.length_squared()<.000001:
		rates=Vector3.ZERO
		return
	var turn:=_turn_step(rates,dt)
	if nav.away():
		nav.state.att=(Basis(nav.state.att)*Basis.FLIP_Z*turn*Basis.FLIP_Z).orthonormalized().get_rotation_quaternion()
		return
	attitude=(attitude*turn).orthonormalized()
	# Retain world momentum as the pilot rotates the thrust axes.
	var local:=turn.transposed()*Vector3(drift.x,drift.y,speed)
	drift=Vector2(local.x,local.y)
	speed=local.z

@rpc("any_peer","call_remote","reliable")
func _request_dash(axis:Vector2):
	if multiplayer.is_server(): _dash(multiplayer.get_remote_sender_id(),axis)

func _dash(id:int,axis:Vector2):
	if nav.active() or not pilot or id!=pilot or systems.faults() or breach>=0 or dash_cooldown>0. or not axis.is_finite(): return
	_dash_dir=Vector2(axis.x,-axis.y).normalized() if axis.length()>.12 else _escape_direction()
	_dash_left=DASH_TIME
	dash_cooldown=DASH_COOLDOWN

# Neutral tap: prefer a full-length burst with the most clearance ahead.
func _escape_direction()->Vector2:
	var best:=-INF
	var direction:=Vector2.ZERO
	for i in 8:
		var unit:=Vector2.from_angle(i*TAU/8.)
		var target:=unit*DASH_RANGE
		var clearance:=40.
		var blocked:=forecast(DASH_TIME+2.,unit).index>=0
		for j in field.nearby(flight_position(),RADAR_RANGE+35.):
			var body:=field.bodies[j]
			if body.broken: continue
			var stone:=relative_to_ship(body.center(field.clock+DASH_TIME))
			var dz:=stone.z*(-1. if speed<0. else 1.)
			if dz>=0. and dz<=RADAR_RANGE:
				clearance=minf(clearance,target.distance_to(Vector2(stone.x,stone.y))-body.radius-6.)
		var score:=clearance
		if blocked: score-=100.
		if score>best:
			best=score
			direction=unit
	return direction

@rpc("any_peer","call_remote","unreliable_ordered")
func _intent(axis:Vector2,heading:float,tilt:float,brake:bool,work:bool,rise:float,manual:bool,reel:bool,cut:bool,roll:float):
	if not is_inside_tree() or not Network.in_game or not multiplayer.is_server() or not axis.is_finite() or not is_finite(heading) or not is_finite(tilt) or not is_finite(rise) or not is_finite(roll): return
	var id:=multiplayer.get_remote_sender_id()
	if members.has(id):
		commands[id]=[axis.limit_length(),heading,clampf(tilt,-1.43,1.43),brake,work,clampf(rise,-1.,1.),Time.get_ticks_msec(),manual,reel,cut,clampf(roll,-1.,1.)]

@rpc("authority","call_remote","unreliable_ordered")
func _snapshot(payload:PackedByteArray):
	if not is_inside_tree() or not Network.in_game: return
	# A full crew, cockpit and engineering state exceed the single-packet budget.
	var state:Array=bytes_to_var(payload.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	var team:Dictionary=state[0]
	var course_state:Dictionary=state[1]
	boat.apply_snapshot(course_state.pod)
	systems.doors=course_state.doors
	systems.levels=course_state.levels
	occupant=course_state.occupant
	cycle=course_state.cycle
	chamber=course_state.chamber
	returning=course_state.returning
	rescuer=course_state.rescuer
	passenger=course_state.passenger
	tug_pos=course_state.tug_pos
	tug_vel=course_state.tug_vel
	tug_aim=course_state.tug_aim
	impact=course_state.impact
	members=team
	nav.state=course_state.survey
	systems.state=course_state.systems
	damage=course_state.damage
	stern.travel=course_state.aft[0]
	stern.door=course_state.aft[1]
	stern.dump=course_state.aft[2]
	stern.hatch=course_state.aft[3]
	attitude=course_state.attitude
	field.clock=course_state.clock
	_glide=course_state.glide
	pilot=course_state.pilot
	accepted=course_state.accepted
	offset=course_state.offset
	speed=course_state.speed
	drive=course_state.drive
	dash_cooldown=course_state.cooldown
	_dash_left=course_state.burn
	_dash_dir=course_state.dir
	_helm_axis=course_state.axis
	rates=course_state.rates
	roll_input=course_state.roll
	gravity=course_state.gravity
	distance=course_state.distance
	drift=course_state.drift
	repair=course_state.repair
	breach=course_state.breach
	entrance=course_state.entrance

func _physics_process(dt:float):
	if not Network.in_game: return
	if systems.state.blast>0. and not multiplayer.is_server(): return
	_actions()
	var blocked:=terminal or guide
	var axis:=Vector2.ZERO if blocked else _steering()
	if not blocked and pilot==uid and not _recaptured and Input.is_action_just_pressed("flight_dash"):
		if multiplayer.is_server(): _dash(uid,axis)
		else: _request_dash.rpc_id(1,axis)
	_recaptured=false
	var roll:=0.
	if pilot==uid and not blocked and nav.manual():
		roll=float(Input.is_physical_key_pressed(KEY_Z))-float(Input.is_physical_key_pressed(KEY_X))
	var brake:=Input.is_action_pressed("sprint") or (pilot==uid and Input.is_action_pressed("use_alt"))
	var outside:bool=members[uid].step==3
	var working:=Input.is_action_pressed("interact") if outside else Input.is_action_pressed("use_item")
	var input:=[axis,yaw,pitch,brake,not blocked and working,0. if blocked else Input.get_axis("quiet","jump"),Time.get_ticks_msec(),
		not blocked and (Input.is_action_pressed("use_item") if outside else Input.is_action_pressed("use_alt")),
		not blocked and Input.is_action_pressed("shake_ice"),not blocked and Input.is_action_pressed("rip"),roll]
	_send-=dt
	if not multiplayer.is_server():
		if _send<=0. and entrance<0.:
			_send=.033
			_intent.rpc_id(1,axis,yaw,pitch,input[3],input[4],input[5],input[7],input[8],input[9],input[10])
		return
	commands[uid]=input
	if entrance>=0.:
		entrance+=dt
		if entrance>.13 and not _sent:
			_sent=true
			Network.land_on_borea(quick_landing)
			return
	else:
		simulate(dt)
		if systems.state.blast>=2.6:
			set_physics_process(false)
			Network.restart_level()
			return
	if _send<=0. and Network.is_online():
		_send=.033
		var state:={"aft":[stern.travel,stern.door,stern.dump,stern.hatch],"attitude":attitude,"survey":nav.state,"burn":_dash_left,"dir":_dash_dir,"axis":_helm_axis,"roll":roll_input,"rates":rates,"gravity":gravity,
			"clock":field.clock,"glide":_glide,"pilot":pilot,"accepted":accepted,"offset":offset,
			"speed":speed,"drive":drive,"cooldown":dash_cooldown,"distance":distance,"drift":drift,
			"repair":repair,"breach":breach,"entrance":entrance,"systems":systems.state,"damage":damage,
			"pod":boat.snapshot(),"cycle":cycle,"chamber":chamber,"occupant":occupant,"returning":returning,"rescuer":rescuer,"passenger":passenger,
			"tug_pos":tug_pos,"tug_vel":tug_vel,"tug_aim":tug_aim,"impact":impact,"doors":systems.doors,"levels":systems.levels}
		_snapshot.rpc(var_to_bytes([members,state]).compress(FileAccess.COMPRESSION_DEFLATE))

func _on_target(pos:Vector3,heading:float,tilt:float)->bool:
	if breach<0: return false
	var to:=target_point()-pos-Vector3.UP*.14
	var aim:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt)*Vector3.FORWARD
	return to.length()<2.45 and aim.dot(to)>0. and aim.cross(to).length()<.13

func _draw_sight():
	if not members.has(uid): return
	var m:Dictionary=members[uid]
	var center:=sight.size*.5
	if not m.suit:
		var reserve:float=1.-m.cold
		var color:=Screen.ALERT if reserve<.32 else Screen.AMBER
		for i in 16:
			var at:=Vector2(center.x+(i-7.5)*12.,sight.size.y*.91)
			sight.draw_line(at,at+Vector2(0.,9.),color if i<reserve*16. else Screen.WELL,7.)
	if not tool.visible: return
	var col:=Screen.TEAL if _on_target(m.pos,yaw,pitch) else Screen.PAPER
	sight.draw_circle(center,2.4,col)
	sight.draw_arc(center,10.,0.,TAU,32,col,1.5,true)

func simulate(dt:float):
	if systems.state.blast>0.:
		systems.tick(dt,members,commands)
		return
	gravity_delay=maxf(0.,gravity_delay-dt)
	dash_cooldown=maxf(0.,dash_cooldown-dt)
	_glide=maxf(0.,_glide-dt)
	if (not pilot or systems.faults()>0 or breach>=0) and not nav.away():
		field.clock+=dt
		if not _recoil.is_zero_approx():
			var next:=_recoil.move_toward(Vector3.ZERO,dt*48.)
			_translate((_recoil+next)*(.5*dt))
			_recoil=next
	if occupant:
		if returning or cycle<3.36:
			_transit(members[occupant],dt)
		else: cycle+=dt
		if returning and cycle>=RETURN_START-RETURN_END:
			_arrive_in_lock(occupant)
			occupant=0
			returning=false
		elif not returning and cycle>=CYCLE:
			occupant=0
	chamber.lift=move_toward(chamber.lift,float(chamber.open),dt*2.7)
	_recover(dt)
	stern.tick(dt)
	var staff:=0.
	for id in members:
		var m:Dictionary=members[id]
		var cmd:Array=commands.get(id,[])
		if cmd.is_empty() or Time.get_ticks_msec()-int(cmd[6])>450: cmd=[Vector2.ZERO,m.yaw,0.,false,false,0.,0]
		if stern.dump and m.step!=3 and m.pos.y>=.035 and m.pos.z>stern.FRONT:
			if m.pos.z<stern.GATE:
				m.pos.z=stern.FRONT
			else:
				m.pos.z=maxf(m.pos.z,stern.GATE+.54)
				if stern.hatch>.41:
					m.vel.z=move_toward(m.vel.z,14.,dt*43.)
					m.pos.z+=m.vel.z*dt
					m.pos.x=move_toward(m.pos.x,0.,dt*.64)
					if m.pos.z>=stern.SILL:
						m.pos+=Vector3(0,.82,.83)
						m.vel=Vector3(m.pos.x*.21,-.5,2.38)
						m.step=3
						m.cable=false
						m.lost=true
						m.free_time=0.
				continue
		_float_crew(id,m,cmd[5],dt)
		if not m.frozen: m.yaw=cmd[1]
		m.fix=false
		m.reel=false
		if m.clip>0.:
			m.clip+=dt/1.03
			if m.clip>=1.:
				m.clip=0.
				m.step=2
				m.cable=true
			continue
		if occupant==id and (returning or cycle<3.36): continue
		if m.frozen and m.step!=3: continue
		if pilot==id:
			if systems.faults()==0 and breach<0 and not occupant and not outside_count() and not patient():
				_fly(dt,cmd[0],cmd[3],cmd[5],cmd[10] if cmd.size()>10 else 0.)
			else:
				rates=Vector3.ZERO
			continue
		var pos:Vector3=m.pos
		var axis:Vector2=cmd[0]
		var turn:=Basis(Vector3.UP,cmd[1])
		var facing:=turn*Basis(Vector3.RIGHT,cmd[2])
		var thrust:Vector3=(facing*Vector3(axis.x,0,axis.y)+Vector3.UP*cmd[5]).limit_length()
		var vel:Vector3=m.vel
		if rescuer==id:
			boat.tick(self,dt,-facing.z,thrust,cmd[3])
			continue
		if m.step==3: EVA.expose(m,dt)
		if m.lost:
			m.free_time+=dt
			if passenger==id: continue
		if m.step==3:
			m.boost=maxf(0.,m.boost-dt)
			m.reel=not m.frozen and cmd.size()>8 and cmd[8] and m.cable and m.boost<=0.
			if m.cable and m.boost>0.:
				m.vel=vel.move_toward(thrust*3.65,dt*2.2)
				m.pos+=m.vel*dt
			else:
				EVA.advance(m,thrust,cmd[3] or m.reel,dt,boat.mode in [Tug.Mode.PARKED,Tug.Mode.BOARD,Tug.Mode.EXIT])
			if m.towed:
				if not occupant and not chamber.owner and not patient() and boat.mode!=Tug.Mode.ALIGN and m.pos.distance_to(EXIT)<.12:
					m.towed=false
					m.lost=false
					m.probe=Vector3.ZERO
					_cycle(id,true)
				continue
			if m.step!=3: continue
			if EVA.lost(m):
				if not m.cable: m.lost=true
				continue
			pos=m.pos
			vel=m.vel
			var trigger:bool=cmd.size()>7 and cmd[7]
			if breach>=0 and trigger and not m.lost and m.boost<=0. and pos.distance_to(patch(breach))<2.32:
				if _on_target(pos,cmd[1],cmd[2]):
					m.fix=true
					vel*=exp(-dt*12.)
					staff+=1.
		else:
			m.cold=maxf(0.,m.cold-dt*.42)
			var target:=attached()
			if cmd.size()>9 and cmd[9] and target and not lost_id() and EVA.at_lock(pos) and not members[target].frozen:
				m.cut+=dt
				if m.cut>=CUT_TIME:
					var freed:Dictionary=members[target]
					freed.lost=true
					freed.cable=false
					freed.free_time=0.
					freed.boost=0.
					freed.vel=(freed.pos-Vector3.UP*1.9).normalized()*EVA.DRIFT.length()
					m.cut=0.
			else: m.cut=0.
			var careful:bool=chamber.owner==id or systems.on_steps(pos) or systems.below(pos) or (systems.at_gate(pos) and systems.state.open)
			var desired:Vector3=turn*Vector3(axis.x,0.,axis.y)*(1.96 if careful else (5.7 if cmd[3] else 3.8))
			if not gravity and not careful:
				desired*=.58
				if axis.is_zero_approx(): vel*=exp(-dt*1.18)
				else: vel=vel.move_toward(desired,dt*4.2)
			else: vel=vel.move_toward(desired,dt*24.)
			pos=_walk_lock(id,pos,vel*dt,m.cable)
		m.pos=pos
		m.vel=vel
	systems.tick(dt,members,commands)
	if entrance<0.: systems.heat(dt,pilot!=0 and drive==Drive.BOOST)
	if systems.faults()>0 and (speed!=0. or drive==Drive.BOOST or _dash_left>0.): _stop_drive()
	if pilot and breach>=0 and systems.faults()==0: _release_helm()
	if staff>0:
		# One continuous pass. Losing the arc pauses at the last fused edge.
		var rate:float=[3.,1.79,1.42,1.13][damage.grade]
		repair=minf(REPAIR_TIME,repair+dt*rate*sqrt(staff))
		if repair>=REPAIR_TIME:
			damage.sealed|=1<<repair_slot(breach)
			repairs+=1
			breach=-1
			for member in members.values(): member.fix=false

func target_point()->Vector3:
	return Plate.target(breach,repair/REPAIR_TIME)*Vector3(damage.side,1.,1.)

func can_reach(pos:Vector3,aim:Vector3)->bool:
	var delta:=target_point()-pos-Vector3.UP*.14
	return delta.length()<2.45 and aim.dot(delta.normalized())>.93 and delta.cross(aim).length()<.127

static func pos_to_plane(pos:Vector3)->Vector2:
	return Vector2(pos.x,pos.z)

func _fly(dt:float,axis:Vector2,brake:bool,throttle:=0.,roll:=0.):
	if nav.active():
		if nav.manual():
			var left:=dt
			while left>.000001:
				var step:=minf(left,1./60.)
				_rotate_helm(step,axis,roll)
				left-=step
		nav.advance(dt,Vector2.ZERO,brake,throttle,systems.down(0) or systems.down(1))
		if not nav.active(): _resume_delay=1.2
		return
	# Give the pilot time to see the belt again before restoring cruise.
	if _resume_delay>0.:
		_resume_delay=maxf(0.,_resume_delay-dt)
		if axis.is_zero_approx() and roll==0. and throttle==0. and _dash_left==0.: return
		_resume_delay=0.
	while dt>.000001 and pilot and breach<0:
		var step:=minf(dt,1./60.)
		if _dash_left>0.: step=minf(step,_dash_left)
		_rotate_helm(step,axis,roll)
		_drive_step(step,brake,throttle)
		dt-=step
	field.clock+=dt

# Integral of the burst's acceleration, coast and counter-burn. Evaluating
# endpoints keeps total travel at 16 metres even on a fractional last step.
static func _burst_progress(left:float)->float:
	var x:=clampf(1.-left/DASH_TIME,0.,1.)
	if x<.2: return x*x/.32
	if x>.8: return 1.-(1.-x)*(1.-x)/.32
	return (x-.1)/.8

func _thrust(pos:Vector3,vel:Vector3,dt:float,burn:float,dir:Vector2,glide:float)->Vector3:
	var brake:=drive==Drive.BRAKE
	var target:float=[28.,0.,52.,-14.][drive]
	if systems.down(1): target=minf(16.,target)
	var thrust:=65. if brake else (42. if vel.z>target or vel.z*target<0. else 27.)
	var forward:=move_toward(vel.z,target,dt*thrust)
	var side:=Vector2(vel.x,vel.y)
	if burn>0.:
		side=dir*(DASH_RANGE*(_burst_progress(burn-dt)-_burst_progress(burn))/dt)
	else:
		# Lateral jets cancel slip gradually instead of translating on steering input.
		var accel:=74. if brake else STABILIZE
		if glide>.24: accel*=.46
		side=side.move_toward(Vector2.ZERO,accel*dt)
	var result:=Vector3(side.x,side.y,forward)
	# Quadratic drag in the dense lower layers acts on every component.
	var density:=1.-smoothstep(LAND_RADIUS,LAND_RADIUS+AIR_DEPTH,pos.distance_to(PLANET))
	return result/(1.+dt*.078*density*result.length())

# Radar and automatic evasion use the same thrust limits as the pilot.
# Only extrapolate the current input, not a future change of direction.
func forecast(horizon:float,escape:=Vector2.ZERO)->Belt.Hit:
	var pos:=Vector3(offset.x,offset.y,distance)
	var vel:=Vector3(drift.x,drift.y,speed)
	var burn:=_dash_left if escape.is_zero_approx() else DASH_TIME
	var dir:=_dash_dir if escape.is_zero_approx() else escape
	var axis:=_helm_axis
	var frame:=attitude
	var spin:=rates
	var elapsed:=0.
	while elapsed<horizon-.00001:
		# Match the helm step while accelerating, reversing or braking. Only
		# batch a straight coast; a long thrust step cuts corners on the radar.
		var dt:=minf(.2,horizon-elapsed)
		if burn>0. or not axis.is_zero_approx() or roll_input!=0. or not spin.is_zero_approx() or not vel.is_equal_approx(_thrust(pos,vel,dt,0.,dir,_glide-elapsed)):
			dt=minf(dt,1./60.)
			if burn>0.: dt=minf(dt,burn)
			spin=_angular_rate(spin,axis,roll_input,dt)
			if spin.length_squared()<.000001: spin=Vector3.ZERO
			var turn:=_turn_step(spin,dt)
			frame=(frame*turn).orthonormalized()
			vel=_thrust(pos,turn.transposed()*vel,dt,burn,dir,_glide-elapsed)
		var hit:=field.sweep(pos,frame*vel,dt,elapsed,-1,frame)
		if hit.index>=0:
			hit.time+=elapsed
			return hit
		pos+=frame*vel*dt
		elapsed+=dt
		if burn>0.:
			burn=maxf(0.,burn-dt)
			if burn<=0.: vel=Vector3(0.,0.,vel.z)
	return Belt.Hit.new()

func _drive_step(dt:float,brake:bool,throttle:=0.):
	drive=Drive.CRUISE
	if brake: drive=Drive.BRAKE
	elif throttle<-.5: drive=Drive.REVERSE
	elif throttle>.5 and not systems.down(0) and not systems.down(1): drive=Drive.BOOST
	var bursting:=_dash_left>0.
	var v:=_thrust(Vector3(offset.x,offset.y,distance),Vector3(drift.x,drift.y,speed),dt,_dash_left,_dash_dir,_glide)
	_dash_left=maxf(0.,_dash_left-dt)
	v=attitude.transposed()*_advance(attitude*v,dt)
	if not pilot or breach>=0: return
	speed=v.z
	drift=Vector2(v.x,v.y)
	if bursting and _dash_left<=0. and _glide<=0.: drift=Vector2.ZERO
	if altitude()<=0. and not outside_count() and not occupant and not patient():
		entrance=0.
		_release_helm()

func _translate(delta:Vector3):
	offset+=Vector2(delta.x,delta.y)
	distance+=delta.z

func _advance(v:Vector3,dt:float)->Vector3:
	# Consume residual time after a glancing blow, including a possible second contact.
	for iteration in 4:
		if dt<.000001: break
		var start:=Vector3(offset.x,offset.y,distance)
		var hit:=field.sweep(start,v,dt,0.,-1,attitude)
		if hit.index<0:
			_translate(v*dt)
			break
		field.resolve(hit,start,v)
		_translate(v*hit.time+hit.normal*minf(hit.depth+.003,.08))
		dt-=hit.time
		field.clock+=hit.time
		var rock:=field.bodies[hit.index]
		var point:=start+v*hit.time+hit.point
		var show_fx:=hit.load_speed>1.5 and (_glide<=.27 or hit.load_speed>=GLANCE)
		if show_fx: _impact_fx(hit.index,point,hit.normal,hit.load_speed)
		if Network.is_online():
			_rock_event.rpc(hit.index,rock.epoch,rock.velocity,rock.spin,rock.broken,point,hit.normal,hit.load_speed if show_fx else 0.)
		v=hit.outgoing
		_dash_left=0.
		if hit.load_speed<GLANCE:
			if show_fx: _glide=.42
			continue
		_damage_ship(hit)
		break
	field.clock+=dt
	return v

func _damage_ship(hit:Belt.Hit):
	var local_hit:=attitude.transposed()*hit.point
	breach=0 if local_hit.z>2.65 else (2 if local_hit.z< -3.4 else 1)
	damage.serial+=1
	damage.strike=Basis.FLIP_Z*local_hit+Vector3.UP*1.92
	damage.out=Basis.FLIP_Z*(attitude.transposed()*(-hit.normal))
	damage.side=-1. if local_hit.x<-.2 else 1.
	damage.grade=Hatch.severity(hit.load_speed)
	damage.sealed &= ~(1<<repair_slot(breach))
	if damage.grade!=Hatch.DENT:
		systems.impact(breach,damage.grade>=Hatch.PUNCTURE,roundi(hit.closing+field.bodies[hit.index].radius),damage.grade==Hatch.RUPTURE and members.size()>1)
	impact=clampf(hit.load_speed/49.,.18,1.)
	repair=0.
	_glide=0.
	_recoil=hit.outgoing.limit_length(16.)
	# Keep the crew's pilot at the instruments, with propulsion interlocked.
	if members.size()>1 and systems.faults()>0: _stop_drive()
	else: _release_helm()

@rpc("authority","call_remote","reliable")
func _rock_event(i:int,time:float,v:Vector3,w:Vector3,split:bool,point:Vector3,normal:Vector3,load_speed:float):
	field.moving[i]=true
	field.bodies[i].reset_motion(time,v,w,split)
	if load_speed>0.: _impact_fx(i,point,normal,load_speed)

func _impact_fx(i:int,point:Vector3,normal:Vector3,load_speed:float):
	space.eject(i,point,normal,load_speed)
	contact=Basis.FLIP_Z*relative_to_ship(point)+Vector3.UP*1.92
	normal=attitude.transposed()*normal
	kick=Vector2(normal.x*.105,normal.y*.105-.085)
	systems.burst.position=contact
	systems.burst.process_material.direction=Basis.FLIP_Z*normal
	systems.burst.restart()
	SFX.play(self,contact,"rock_crush",6.,.94-clampf(load_speed/210.,0.,.32))
	SFX.play(self,HELM,"clank",1.,.55)
	_impact_dir=normal
	_shake=clampf(.065+load_speed*.015,.09,.73)
	_refresh=0.
	if load_speed>=15.: debris.restart()

func _damage_lights():
	var pulse:=.5+.5*sin(Time.get_ticks_msec()*.005)
	alarm.visible=breach>=0 and not _lower
	alarm.light_energy=(.6+damage.grade)*(.6+pulse*2.)
	for bulb in bridge_lights:
		var strength:float=bulb.get_meta("rated",bulb.light_energy)
		if not bulb.has_meta("rated"): bulb.set_meta("rated",strength)
		bulb.light_energy=strength*(.42 if systems.down(0) else 1.)
	for i in 3:
		port_lights[i].light_energy=(.62+pulse*.66) if breach==i else 0.
		port_lights[i].position.x=6.07*damage.side

func _wire(id:int,m:Dictionary):
	var cable:MeshInstance3D=ropes[id]
	var mesh:=cable.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if (not m.cable and not m.lost and not m.clip) or rescuer==id or (m.lost and m.frozen): return
	if m.lost and (m.free_time>=.68 or (occupant==id and not returning)):
		_cable_recoil.erase(id)
		return
	var start:=ANCHOR if m.step==3 else EVA.WINCH
	var tip:Vector3=packs[id].position+packs[id].basis*Vector3(0.,1.06,.51)
	if id==uid: tip=m.pos+Vector3.UP*(-.37 if m.step==3 else 1.03+m.lift)
	if m.clip>0.: tip=start.lerp(tip,maxf(.012,smoothstep(.04,.77,m.clip)))
	if m.lost:
		if not _cable_recoil.has(id): _cable_recoil[id]=tip
		var snap:float=m.free_time/.68
		tip=Vector3(_cable_recoil[id]).lerp(start,snap*snap)+Vector3.UP*sin(PI*snap)*.61
	else: _cable_recoil.erase(id)
	var routed:bool=m.step==3 and m.cable and not m.route.is_empty()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if routed:
		_wire_span(mesh,start,EXIT,m,0.)
		start=EXIT
		for point:Vector3 in m.route:
			_wire_span(mesh,start,point,m,0.)
			start=point
	_wire_span(mesh,start,tip,m,.04 if routed else clampf(1.-start.distance_to(tip)/TETHER,.03,1.))
	mesh.surface_end()

func _wire_span(mesh:ImmediateMesh,start:Vector3,tip:Vector3,m:Dictionary,slack:float):
	if start.is_equal_approx(tip): return
	var prev:=start
	var time:=Time.get_ticks_msec()*.002
	var side:=Vector3.BACK
	var spans:=clampi(ceili(start.distance_to(tip)/.93),2,64) if m.step==3 else 10
	var prev_radius:=.010
	for i in spans*4:
		var step:=i%4
		var u:float=(floorf(i*.25)+[.88,.9,.98,1.][step])/spans
		var sag:=Vector3(.32,-.58,.08)
		if m.clip>0.: sag*=m.clip
		if m.step==3: sag=Vector3(.43,.34*sin(time+u*5.),.48*cos(time*.7+u*4.))-m.vel*.083
		var p:=start.lerp(tip,u)+sag*sin(u*PI)*slack
		if prev.is_equal_approx(p): continue
		var axis:=(p-prev).normalized()
		if absf(axis.dot(side))>.99: side=Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT
		side=axis.cross(side).cross(axis).normalized()
		var radius:=.014 if m.step==3 and step in [1,2] else .010
		var a:=side
		var b:=axis.cross(a)
		var collar:bool=m.step==3 and step!=0
		for j in 8:
			var r:=a*cos(j*TAU/8.)+b*sin(j*TAU/8.)
			var s:=a*cos((j+1)*TAU/8.)+b*sin((j+1)*TAU/8.)
			var color:=Color("#292c37") if j%2==0 else Color("#373b44")
			if collar:
				color=Color("#878c97") if step==2 else Color("#151921")
				if step==2 and i%12==6 and j%2==0: color=Color("#e58d29")
			mesh.surface_set_color(color)
			mesh.surface_set_normal((r+s).normalized())
			for v in [prev+r*prev_radius,p+r*radius,p+s*radius,prev+r*prev_radius,p+s*radius,prev+s*prev_radius]: mesh.surface_add_vertex(v)
		prev_radius=radius
		prev=p

func _prepare_arrival():
	if not preloading:
		preloading=true
		ResourceLoader.load_threaded_request(Network.level_scene)
	if not surface and ResourceLoader.load_threaded_get_status(Network.level_scene)==ResourceLoader.THREAD_LOAD_LOADED:
		surface=ResourceLoader.load_threaded_get(Network.level_scene)
		arrival=surface.instantiate()
		if arrival.has_method("prepare_arrival"):
			arrival.prepare_arrival()

func take_arrival() -> Node:
	# On an immediate shortcut the renderer may still be serving mesh work
	# for the landing pad. Keep pumping frames until the worker has finished.
	while not arrival and ResourceLoader.load_threaded_get_status(Network.level_scene)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	_prepare_arrival()
	while arrival and arrival.has_method("base_busy") and arrival.base_busy():
		await get_tree().process_frame
	if arrival and arrival.has_method("finish_arrival"):
		arrival.finish_arrival()
	var prepared:=arrival
	arrival=null
	return prepared

func _process(dt:float):
	_prepare_arrival()
	if entrance>=0. and not _landing_timeout:
		# Protect both peers before the last atmospheric frames, not only
		# once the scene change RPC has already arrived.
		_landing_timeout=true
		Network.set_loading_timeout(true)
	if not members.has(uid): return
	_refresh-=dt
	_shake=maxf(0.,_shake-dt)
	var local:Dictionary=members[uid]
	var flying:=pilot==uid
	var vacuum:bool=local.step==3
	if local.frozen: guide=false
	var aboard:=rescuer==uid
	if not flying or not nav.away() or nav.state.menu or systems.faults()>0: _bow=false
	_lower=below(local)
	power_store.sync()
	deck.update_deck(systems,dt,entrance<0.,_refresh<=0.)
	bay.update_drone(members,dt)
	systems.update(self,dt)
	stern.pose()
	helm.sync(self,dt)
	boat.update(self,dt)
	ship.shell.flight_state(speed)
	ship.shell.update_damage(breach,damage,repair/REPAIR_TIME,dt)
	var taut:bool=vacuum and local.cable and not aboard and not local.lost and EVA.length_used(local)>TETHER-.42
	if taut and not _last_tension: SFX.play(self,cam.position,"rope",-5.,.8)
	_last_tension=taut
	var transfer:=occupant==uid and (returning or cycle<3.36)
	var t:=phase()
	vestibule.sync(self,dt,t)
	ship.rig.get_node("Outer").position.y=2.31*smoothstep(2.25,2.79,t)*(1.-smoothstep(4.29,5.4,t))
	var gust:=not returning and t>2.42 and t<3.54
	if gust and not _venting:
		SFX.play(self,EXIT,"puff",3.,.61)
		SFX.play(self,EXIT,"hiss",-3.,1.26)
	_venting=gust
	vent.emitting=gust
	vent.amount_ratio=pressure()
	if _last_lost!=lost_id():
		_last_lost=lost_id()
		SFX.play(self,LOCK,"chain",1.)
	if _last_passenger!=passenger:
		_last_passenger=passenger
		SFX.play(self,cam.position,"latch")
	if occupant!=_last_occupant:
		_last_occupant=occupant
		SFX.play(self,GATE,"slide" if occupant else "latch",-2.,.75)
	if local.clip>0. and not _lock_sound: SFX.play(self,LOCK,"chain",-4.,.88)
	_lock_sound=local.clip>0.
	_arc_timer-=dt
	if local.fix and _arc_timer<=0.:
		SFX.play(self,cam.position,"spark",-9.,1.15)
		_arc_timer=.137
	if _last_weld and not local.fix: SFX.play(self,cam.position,"puff",-11.,1.3)
	_last_weld=local.fix
	hud.queue_redraw()
	if _last_step!=local.step:
		if local.step in [1,2]: SFX.play(self,local.pos,"latch",-4.)
		_last_step=local.step
		if vacuum and not transfer:
			yaw=PI*.5
			pitch=-.57
		elif chamber.owner==uid and chamber.back:
			yaw=PI*.5
			pitch=0.
		elif local.step==0:
			yaw=0.
			pitch=0.
		_refresh=0.
		if not transfer: _view_pos=local.pos
	if _was_pilot!=flying:
		_was_pilot=flying
		if flying: _view_pos=HELM+Vector3.UP*local.lift
		_refresh=0.
		_reaction=1.04 if breach>=0 else 0.
		yaw=0.
		pitch=-.11
	if _reaction>0.:
		_reaction=maxf(0.,_reaction-dt)
		yaw=-.33*(1.-smoothstep(.0,.74,_reaction))
		pitch=-.11-.1*smoothstep(.84,1.48,_reaction)
	if _refresh<=0.:
		_refresh=.06 if _lower else (.08 if flying or vacuum else .24)
		for panel in panels:
			var show_panel:bool=entrance<0.
			match panel.kind:
				"radar", "order": show_panel=show_panel and not vacuum
				"lock": show_panel=show_panel and (not vacuum or transfer)
				"outside": show_panel=show_panel and vacuum
				"tug": show_panel=show_panel and (vacuum or rescuer!=0)
			panel.glass_mesh.visible=show_panel
			if show_panel and (not flying or panel.kind=="radar"): panel.refresh()
	var working:=false
	for id in members:
		if not actors.has(id): continue
		var m:Dictionary=members[id]
		var actor=actors[id]
		var pack:Node3D=packs[id]
		pack.visible=m.suit and id!=uid and entrance<0. and (id!=rescuer or boat.mode in [Tug.Mode.BOARD,Tug.Mode.EXIT])
		actor.visual.visible=not m.suit and id!=uid and id!=rescuer
		actor.visible=true
		actor.position=actor.position.lerp(m.pos+Vector3.UP*m.lift-Vector3.UP*(1.46 if m.step==3 and not m.suit else 0.),1.-exp(-dt*22.))
		actor.visual.rotation.y=m.yaw
		actor.rotation.z=m.lift*.13*sin(Time.get_ticks_msec()*.0017+id%12)
		if pack.visible:
			var afloat:bool=m.step==3
			pack.position=actor.position-Vector3.UP*(1.46 if afloat else .0)
			pack.rotation=Vector3(.23 if afloat else .0,m.yaw,sin(m.free_time)*.39 if m.lost else actor.rotation.z)
			var gait:=sin(Time.get_ticks_msec()*.008)*minf(.62,m.vel.length()*.15)
			for side in [-1,1]:
				pack.get_node("Arm"+str(side)).rotation.x=(1.34 if m.fix else .56+.12*gait) if afloat else -side*gait
				pack.get_node("Leg"+str(side)).rotation.x=(-.25+side*.12) if afloat else side*gait
		if id!=uid and not m.suit:
			actor.frost=m.cold*actor.frost_full
			actor.is_frozen=m.frozen
			actor._break_progress=m.thaw
			actor.velocity=m.vel
			# Loading spikes must not destabilise the remote crew pose.
			actor._update_visual(minf(dt,.05),m.vel.normalized(),m.vel.length() if m.lift<.05 else 0.,false)
		_wire(id,m)
		working=working or m.fix
	ship.rig.get_node("Vacuum").visible=not local.suit
	visor.set_shader_parameter("suit",1. if local.suit and not aboard else 0.)
	visor.set_shader_parameter("cold",local.cold*(1.-.6*local.thaw))
	sight.visible=vacuum and not local.frozen and not aboard and not guide and not transfer
	if sight.visible: sight.queue_redraw()
	tool.visible=vacuum and not local.frozen and not local.towed and not aboard and breach>=0 and not local.lost and not transfer and local.boost<=0.
	var weld:=plate.update_plate(breach,repair/REPAIR_TIME,working,impact)
	flare.emitting=working
	light.visible=working
	if working:
		flare.position=weld
		flare.process_material.direction=Vector3.RIGHT*damage.side
		light.position=flare.position+Vector3.RIGHT*.05*damage.side
		light.light_energy=1.36+sin(Time.get_ticks_msec()*.066)*.96
	_damage_lights()
	if entrance<0.:
		space.survey(nav,false)
		if _sector_view!=nav.away():
			_sector_view=nav.away()
			_transition=.42
		_transition=maxf(0.,_transition-dt)
	space.update_world(self,dt)
	if entrance>=0.:
		hud.hide()
		shutter.color=Color.WHITE
		return
	_view_pos=_view_pos.lerp(local.pos+Vector3.UP*local.lift,1.-exp(-dt*31.))
	_walking+=dt*local.vel.length()*2.2
	var bob:=.031*sin(_walking)*minf(1.,local.vel.length()*.33) if not vacuum else .015*sin(Time.get_ticks_msec()*.002)
	var eye:=_view_pos+Vector3(0.,(.14 if vacuum else 1.66)+bob,0.)
	_roll=lerpf(_roll,clampf(drift.x*.0018+rates.y*.044,-.08,.08) if flying else local.lift*.045*sin(Time.get_ticks_msec()*.0017+uid%12),1.-exp(-dt*6.))
	if flying:
		eye=Space.HELM_EYE+Vector3.FORWARD*12. if _bow else Vector3(0.,1.82+_view_pos.y,-2.67)
		pitch=space.sector.ELEVATION if _bow else (-.18 if nav.away() and not nav.state.menu else -.30-_view_pos.y*.39)
		yaw=0.
	if flying and systems.faults():
		eye=Vector3(0.,1.78+_view_pos.y,-3.23)
		pitch=-.30-_view_pos.y*.46
	if transfer:
		yaw=-PI*.5 if not returning else PI*.5
		pitch=-.056 if not returning else 0.
		eye=local.pos+Vector3.UP*(.14 if vacuum else 1.66)
	elif vacuum and local.boost>0.:
		yaw=-PI*.5-PI*smoothstep(.04,1.05,1.08-local.boost)
		pitch=-.39*smoothstep(.13,1.05,1.08-local.boost)
		_roll+=local.boost*dt*.82
	_focus=move_toward(_focus,1. if terminal else 0.,dt*3.4)
	var focus:=smoothstep(0.,1.,_focus)
	eye=eye.lerp(Vector3(-1.86,1.62,-.24),focus)
	# Preserve the complete frame on narrower aspect ratios.
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	var fit:=maxf(1.,(16./9.)/maxf(.75,aspect))
	var lens:=lerpf(2.*atan(tan(deg_to_rad(35.5))*fit) if flying else deg_to_rad(75.),2.*atan(tan(deg_to_rad(24.5))*fit),focus)
	cam.fov=rad_to_deg(2.*atan(tan(deg_to_rad(30.))*fit)) if flying and systems.faults() else rad_to_deg(lens)
	var j:=Time.get_ticks_msec()*.063
	if flying and not _bow and not systems.faults():
		var engine:=helm.power
		cam.fov+=engine*10.5
		eye+=Vector3(.004*sin(j*1.14),.006*cos(j*.73),.082+.004*sin(j))*engine
		pitch+=engine*(.036+.002*sin(j*.54))
	if transfer and not returning: cam.fov+=17.*smoothstep(.7,1.84,t)*(1.-smoothstep(3.,3.36,t))
	var mouse:Node3D=ship.rig.get_node("Mouse")
	var cursor:Vector2=panels[0].cursor/panels[0].size-Vector2(.5,.5)
	mouse.position=Vector3(-3.47+cursor.y*.21*focus,.901,-1.195-cursor.x*.21*focus)
	var shock:=_shake*_shake
	if flying and not nav.away():
		var rush:=space.buffet
		eye+=Vector3(sin(j*.53),cos(j*.73),sin(j*.37))*rush*.029
		pitch+=rush*(.006*sin(j*.91)+.012*sin(j*.28))
		_roll+=rush*.009*sin(j*.34)
	cam.position=eye+Vector3(sin(j),cos(j*1.6),sin(j*.37))*shock*.113
	var oscillation:=sin(j*.39)*shock
	cam.rotation=Vector3(pitch+kick.y*oscillation,lerp_angle(yaw,PI*.5,focus)+kick.x*oscillation,_roll+shock*.077*sin(j*.47))*Vector3(1.-focus,1.,1.-focus)
	if aboard: boat.camera(self)
	if vacuum and local.fix and cam.is_position_in_frustum(weld):
		var aim:=cam.to_local(weld)-tool.position
		tool.basis=Basis.looking_at(aim,Vector3.UP)
		var socket:Node3D=tool.get_node("Socket")
		socket.scale.z=clampf((aim.length()-.47)/.228,.3,1.14)
		var nozzle:=.43+.228*socket.scale.z
		beam.visible=aim.length()>nozzle
		beam.position.z=-(nozzle+aim.length())*.5
		beam.scale.y=maxf(.001,aim.length()-nozzle)
		beam.scale.x=.8+.23*sin(j)
		socket.rotation.z=0.
	else:
		beam.visible=false
		tool.get_node("Socket").scale=Vector3.ONE
		tool.basis=Basis.from_euler(Vector3(.17,.24,0.))
	shutter.color=Color(.006,.026,.076,smoothstep(0.,.42,_transition)) if _transition>0. else Color(1.,.12,.025,_shake*.45)
	if not nav.away() and altitude()<13.:
		shutter.color=Color(.84,.94,1.,1.-smoothstep(0.,13.,altitude()))

	if systems.state.blast>0.: _detonate(systems.state.blast)

func _detonate(t:float):
	if not _detonated:
		_detonated=true
		_shake=1.6
		systems.burst.position=cam.position-cam.basis.z*1.6
		systems.burst.process_material.direction=cam.basis.z
		systems.burst.restart()
		SFX.play(self,systems.burst.position,"rock_crush",3.,.58)
		SFX.play(self,cam.position,"thunk",3.,.45)
	var fade:=smoothstep(.42,1.52,t)
	shutter.color=Color(1.,.31,.04,.45).lerp(Color(1.,.93,.74,1.),smoothstep(.08,.39,t)).lerp(Color.BLACK,fade)

func _exit_tree():
	get_viewport().screen_space_aa=_previous_aa
	if arrival:
		if arrival.has_method("cancel_arrival"):
			arrival.cancel_arrival()
		arrival.free()
