extends Node3D
## Server simulation in ship coordinates. Local controls send intent, never damage or progress.
const Craft:=preload("res://scenes/flight/courier.gd")
const Screen:=preload("res://scenes/flight/display.gd")
const Space:=preload("res://scenes/flight/space.gd")
const Actor:=preload("res://scenes/player/player.tscn")
const LENGTH:=1540.
const Belt:=preload("res://scenes/flight/asteroids.gd")
const STRAFE:=22.
const STABILIZE:=82.
const GLANCE:=10.
var field:=Belt.new()
var _recoil:=Vector3.ZERO
var _impact_dir:=Vector3.ZERO
var _glide:=0.
const RADAR_RANGE:=154.
const LIMIT:=Vector2(26.,19.)
const DASH_TIME:=.32
const DASH_RANGE:=16.
const DASH_COOLDOWN:=3.
enum Drive { CRUISE, BRAKE, BOOST, REVERSE }
var drive:=Drive.CRUISE
var dash_cooldown:=0.
var _dash_left:=0.
var _dash_dir:=Vector2.ZERO
var _helm_axis:=Vector2.ZERO
var _stick:=Vector2.ZERO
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
var hatch:=Hatch.new()
var damage:={"grade":Hatch.SPLIT,"normal_speed":0.,"sealed":0,"warped":false,"loose":-1,"reseat":0.}
var patches:={}
var sight:=Control.new()
var bridge_lights:=[]
var alarm:=OmniLight3D.new()
var debris:GPUParticles3D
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
const CUT_TIME:=1.6
var cycle:=0.
var occupant:=0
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
var visor:=ShaderMaterial.new()
var loading:=Label.new()
var packs:={}
var preloading:=false
var surface:PackedScene

var _previous_aa:Viewport.ScreenSpaceAA

func _ready():
	_previous_aa=get_viewport().screen_space_aa
	if _previous_aa==Viewport.SCREEN_SPACE_AA_DISABLED and not get_viewport().use_taa:
		get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	Network.ensure_players()
	uid=multiplayer.get_unique_id()
	add_child(ship)
	ship.build(true)
	add_child(space)
	_course()
	field.setup(course)
	space.setup(field)
	ship.add_child(bay)
	bay.build_drone()
	hatch.shard=ship.stones[1]
	add_child(hatch)
	add_child(cam)
	cam.fov=75.
	cam.far=12000.
	cam.near=.042
	cam.make_current()
	add_child(plate)
	add_child(systems)
	systems.setup(ship)
	_screen_setup()
	boat.setup(self)
	add_child(deck)
	deck.build(self)
	deck.hide()
	_spawn()
	Network.player_left.connect(_left)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	Network.report_level_ready()

func _course():
	var rng:=RandomNumberGenerator.new()
	rng.seed=341
	for i in 9:
		var depth:=145.+i*151.
		var centers:=[Vector2(0,0),Vector2(-13,10),Vector2(12,-7),Vector2(-4,-12),Vector2(8,11),Vector2(0,1),Vector2(-15,7),Vector2(16,-9),Vector2(2,5)]
		var c:Vector2=centers[i]
		course.append(Vector4(c.x,c.y,depth,5.6+rng.randf()*2.6))
		for j in 5:
			var a:float=TAU*(j/5.+i*.07)
			var pos:=Vector2(cos(a)*32.,sin(a)*24.)
			if pos.distance_to(c)<20.: continue
			course.append(Vector4(pos.x,pos.y,depth+rng.randf_range(-18.,22.),rng.randf_range(3.,6.)))
	# Last passage narrows towards the landing corridor.
	for j in 8:
		var a:=TAU*j/8.
		course.append(Vector4(cos(a)*21.,sin(a)*21.,1440.,5.))

func _deck_lighting():
	var warm:=Color("#ff7b32")
	var cold:=Color("#bfd8ff")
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
	panels.append(Screen.mount(self,"lock",Vector3(2.84,2.94,3.55),2.68,.82,-PI*.5))
	panels.append(Screen.mount(self,"outside",Vector3(5.81,3.31,-2.26),1.11,.55,PI*.5))
	for i in 3:
		panels.append(Screen.mount(self,str(i),Vector3(5.86,1.12,-5.62+2.23*i),2.05,.72,PI*.5))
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
	overlay.add_child(loading)
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	loading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	loading.add_theme_font_size_override("font_size",33)
	loading.text="БОРЕЯ     /     Загрузка местности"
	loading.visible=false
	shutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shutter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shutter.color=Color(1.,.87,.74,0.)

func _spawn():
	var ids:=Network.players.keys()
	ids.sort()
	for i in ids.size():
		var id:int=ids[i]
		var pos:=Vector3(-1.73+i*1.16,.04,1.861 if i%2==0 else .914)
		members[id]={"pos":pos,"yaw":0.,"step":0,"vel":Vector3.ZERO,"fix":false,"lost":false,"cut":0.,"free_time":0.,"boost":0.,"origin":pos,"clip":0.,"reel":false}
		EVA.prepare(members[id])
		members[id].heat=0.
		members[id].trip=false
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

func _release_helm():
	nav.state.menu=false
	pilot=0
	speed=0.
	drift=Vector2.ZERO
	drive=Drive.CRUISE
	_dash_left=0.
	_helm_axis=Vector2.ZERO

func _left(id:int):
	if pilot==id: _release_helm()
	if actors.has(id):
		actors[id].queue_free()
		ropes[id].queue_free()
		actors.erase(id)
		packs[id].queue_free()
		if occupant==id: occupant=0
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

static func patch(i:int)->Vector3:
	return Vector3(5.73,.19,-5.62+i*2.23)

func outside_count()->int:
	var count:=0
	for m in members.values():
		if m.step==3: count+=1
	return count

func _unhandled_input(event:InputEvent):
	if entrance>=0. or not Network.in_game or not members.has(uid): return
	if event.is_action_pressed("bot_panel"):
		guide=not guide
		hud.queue_redraw()
		return
	if guide:
		if event.is_action_pressed("ui_cancel"): guide=false
		if event.is_action_pressed("ui_right") or event.is_action_pressed("use_item"): page=(page+1)%3
		if event.is_action_pressed("ui_left") or event.is_action_pressed("use_alt"): page=(page+2)%3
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
		_stick=Vector2.ZERO
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		_recaptured=true
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		_mouse_motion(event)
	elif event.is_action_pressed("interact"):
		if m.step!=3 and systems.near(m.pos)<0 and m.pos.distance_to(ORDER)<2.13 and uid!=pilot and uid!=rescuer and occupant!=uid:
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
	if multiplayer.is_server(): interact(multiplayer.get_remote_sender_id(),order)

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
	if not Network.in_game or entrance>=0. or not members.has(uid): return
	if terminal or guide or rescuer==uid or occupant==uid: return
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
	if below(members[uid]):
		if Input.is_action_just_pressed("flight_dash") and not _recaptured:
			if multiplayer.is_server(): systems.use(uid,members[uid].pos,true)
			else: _alternate.rpc_id(1)
		return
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
	if not pilot or id!=pilot or entrance>=0.: return
	if nav.state.u<1. and choice!=Nav.RETURN: return
	nav.select(choice)
	if nav.active():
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
	if m.step==3 or occupant==id or below(m) or m.clip>0.: return
	if action==EVA.STOW: EVA.station(m,true,false)
	elif not pilot and (EVA.at_lock(m.pos) or EVA.at_rack(m.pos)):
		if action==EVA.LEAVE and not occupant and boat.mode!=Tug.Mode.ALIGN:
			EVA.leave(m)
		elif action==EVA.RESCUE and not rescuer and not occupant:
			EVA.launch(members)
	_refresh=0.

@rpc("any_peer","call_remote","reliable")
func _alternate():
	var id:=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and entrance<0. and members.has(id) and below(members[id]): systems.use(id,members[id].pos,true)

func interact(id:int,order:=false):
	if not members.has(id) or entrance>=0. or occupant==id: return
	var m:Dictionary=members[id]
	var p:Vector3=m.pos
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
		if p.distance_to(EXIT)<1.55 and occupant==0 and boat.mode!=Tug.Mode.ALIGN:
			if m.quick: EVA.board(m)
			else: _cycle(id,true)
		elif not rescuer and m.suit and EVA.target(members).get("probe",Vector3.ZERO)==Vector3.ZERO:
			boat.begin(self,id)
	elif not m.cable and systems.lift(p):
		m.pos=Vector3(0.,.04 if below(m) else systems.LEVEL,5.15)
		m.vel=Vector3.ZERO
	elif below(m): systems.use(id,p)
	elif circuit>=0:
		systems.doors[circuit]=not systems.doors[circuit]
	elif not accepted and p.distance_to(ORDER)<2.13:
		accepted=true
	elif p.distance_to(LOCK)<1.42 and p.distance_to(LOCK)<p.distance_to(RACK):
		if m.cable:
			m.cable=false
			m.step=1 if m.suit else 0
		elif m.suit:
			m.vel=Vector3.ZERO
			m.clip=.001
		else: m.cable=true
	elif p.distance_to(RACK)<1.65:
		EVA.station(m,m.suit,false)
		if m.suit and m.cable: m.step=2
	elif m.step==2 and m.suit and m.cable and p.distance_to(GATE)<1.36 and occupant==0 and boat.mode!=Tug.Mode.ALIGN:
		_release_helm()
		m.quick=false
		_cycle(id,false)
	elif accepted and breach<0 and systems.healthy() and systems.faults()<2 and pilot==0 and outside_count()==0 and occupant==0 and p.distance_to(HELM)<1.75:
		pilot=id
		m.pos=HELM
		m.vel=Vector3.ZERO
	_refresh=0.

func _cycle(id:int,inbound:bool):
	occupant=id
	returning=inbound
	cycle=0.
	members[id].origin=members[id].pos
	members[id].vel=Vector3.ZERO
	members[id].fix=false

func phase()->float:
	if not occupant: return 0.
	return CYCLE-cycle if returning else cycle

func pressure()->float:
	return 1.-smoothstep(2.42,3.32,phase())

func _transit(m:Dictionary,dt:float):
	cycle+=dt
	var t:=phase()
	var inside:=Vector3(3.76,.11,-2.26)
	if t<2.54:
		var start:Vector3=GATE if returning else m.origin
		m.pos=start.lerp(inside,smoothstep(.57,1.82,t))
		m.step=2
		m.pos.y+=.36*smoothstep(2.15,2.54,t)
	elif t<3.36 or returning:
		m.step=3
		var k:=clampf((t-2.54)/.82,0.,1.)
		var end:Vector3=EXIT
		if returning: end=m.origin.lerp(EXIT,smoothstep(0.,1.68,cycle))
		m.pos=Vector3(3.76,1.99,-2.26).lerp(end,smoothstep(0.,1.,k) if returning else k*k)
	else:
		m.step=3
		m.boost=1.08
		m.vel=Vector3(7.58,.26,-.32)
		m.pos=EXIT

func _mouse_motion(event:InputEventMouseMotion):
	if pilot==uid:
		_stick=(_stick+event.screen_relative*.022).limit_length()
	else:
		yaw=wrapf(yaw-event.relative.x*.00255,-PI,PI)
		pitch=clampf(pitch-event.relative.y*.00255,-1.43,1.43)

func _steering()->Vector2:
	var axis:=Input.get_vector("move_left","move_right","move_forward","move_back")
	if pilot!=uid: return axis
	if not axis.is_zero_approx():
		_stick=Vector2.ZERO
		return axis.limit_length()
	return _stick

@rpc("any_peer","call_remote","reliable")
func _request_dash(axis:Vector2):
	if multiplayer.is_server(): _dash(multiplayer.get_remote_sender_id(),axis)

func _dash(id:int,axis:Vector2):
	if nav.active() or not pilot or id!=pilot or systems.down(2) or dash_cooldown>0. or not axis.is_finite(): return
	_dash_dir=Vector2(axis.x,-axis.y).normalized() if axis.length()>.12 else _escape_direction()
	if offset.distance_to((offset+_dash_dir*DASH_RANGE).clamp(-LIMIT,LIMIT))<1.: return
	_dash_left=DASH_TIME
	dash_cooldown=DASH_COOLDOWN

# Neutral tap: prefer a full-length burst with the most clearance ahead.
func _escape_direction()->Vector2:
	var best:=-INF
	var direction:=Vector2.ZERO
	for i in 8:
		var unit:=Vector2.from_angle(i*TAU/8.)
		var target:=(offset+unit*DASH_RANGE).clamp(-LIMIT,LIMIT)
		if target.distance_to(offset)<1.: continue
		var clearance:=40.
		var blocked:=forecast(DASH_TIME+1.2,unit).index>=0
		for body in field.bodies:
			if body.broken: continue
			var stone:=body.center(field.clock+DASH_TIME)
			var dz:float=(stone.z-distance)*(-1. if speed<0. else 1.)
			if dz>=0. and dz<=RADAR_RANGE:
				clearance=minf(clearance,target.distance_to(Vector2(stone.x,stone.y))-body.radius-6.)
		var score:=clearance+target.distance_to(offset)*.25-target.length()*.1
		if blocked: score-=100.
		if score>best:
			best=score
			direction=unit
	return direction

@rpc("any_peer","call_remote","unreliable_ordered")
func _intent(axis:Vector2,heading:float,tilt:float,brake:bool,work:bool,rise:float,manual:bool,reel:bool,cut:bool):
	if not multiplayer.is_server() or not axis.is_finite() or not is_finite(heading) or not is_finite(tilt) or not is_finite(rise): return
	var id:=multiplayer.get_remote_sender_id()
	if members.has(id):
		commands[id]=[axis.limit_length(),heading,clampf(tilt,-1.43,1.43),brake,work,clampf(rise,-1.,1.),Time.get_ticks_msec(),manual,reel,cut]

@rpc("authority","call_remote","unreliable_ordered")
func _snapshot(payload:PackedByteArray):
	# A full crew, cockpit and engineering state exceed the single-packet budget.
	var state:Array=bytes_to_var(payload.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	var team:Dictionary=state[0]
	var course_state:Dictionary=state[1]
	boat.apply_snapshot(course_state.pod)
	systems.doors=course_state.doors
	systems.levels=course_state.levels
	occupant=course_state.occupant
	cycle=course_state.cycle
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
	distance=course_state.distance
	drift=course_state.drift
	repair=course_state.repair
	breach=course_state.breach
	entrance=course_state.entrance

func _physics_process(dt:float):
	if not Network.in_game: return
	_actions()
	var blocked:=terminal or guide
	var axis:=Vector2.ZERO if blocked else _steering()
	if not blocked and pilot==uid and not _recaptured and Input.is_action_just_pressed("flight_dash"):
		if multiplayer.is_server(): _dash(uid,axis)
		else: _request_dash.rpc_id(1,axis)
	_recaptured=false
	_stick*=exp(-dt*9.)
	if _stick.length_squared()<.0001: _stick=Vector2.ZERO
	var brake:=Input.is_action_pressed("sprint") or (pilot==uid and Input.is_action_pressed("use_alt"))
	var outside:bool=members[uid].step==3
	var working:=Input.is_action_pressed("interact") if outside or below(members[uid]) else Input.is_action_pressed("use_item")
	var input:=[axis,yaw,pitch,brake,not blocked and working,0. if blocked else Input.get_axis("quiet","jump"),Time.get_ticks_msec(),
		not blocked and outside and Input.is_action_pressed("use_item"),
		not blocked and Input.is_action_pressed("shake_ice"),not blocked and Input.is_action_pressed("rip")]
	_send-=dt
	if not multiplayer.is_server():
		if _send<=0. and entrance<0.:
			_send=.033
			_intent.rpc_id(1,axis,yaw,pitch,input[3],input[4],input[5],input[7],input[8],input[9])
		return
	commands[uid]=input
	if entrance>=0.:
		entrance+=dt
		if entrance>10.2 and not _sent:
			_sent=true
			Network.land_on_borea()
			return
	else:
		simulate(dt)
	if _send<=0. and Network.is_online():
		_send=.033
		var state:={"survey":nav.state,"burn":_dash_left,"dir":_dash_dir,"axis":_helm_axis,
			"clock":field.clock,"glide":_glide,"pilot":pilot,"accepted":accepted,"offset":offset,
			"speed":speed,"drive":drive,"cooldown":dash_cooldown,"distance":distance,"drift":drift,
			"repair":repair,"breach":breach,"entrance":entrance,"systems":systems.state,"damage":damage,
			"pod":boat.snapshot(),"cycle":cycle,"occupant":occupant,"returning":returning,"rescuer":rescuer,"passenger":passenger,
			"tug_pos":tug_pos,"tug_vel":tug_vel,"tug_aim":tug_aim,"impact":impact,"doors":systems.doors,"levels":systems.levels}
		_snapshot.rpc(var_to_bytes([members,state]).compress(FileAccess.COMPRESSION_DEFLATE))

func _on_target(pos:Vector3,heading:float,tilt:float)->bool:
	if breach<0: return false
	var to:=target_point()-pos-Vector3.UP*.14
	var aim:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt)*Vector3.FORWARD
	return aim.dot(to)>0. and aim.cross(to).length()<.13

func _draw_sight():
	if not members.has(uid): return
	var m:Dictionary=members[uid]
	var center:=sight.size*.5
	if not m.suit or not m.cable:
		var reserve:float=m.gas/EVA.PROPELLANT if m.suit else 1.-m.cold
		var color:=Screen.ALERT if reserve<.32 else (Screen.TEAL if m.suit else Screen.AMBER)
		for i in 16:
			var at:=Vector2(center.x+(i-7.5)*12.,sight.size.y*.91)
			sight.draw_line(at,at+Vector2(0.,9.),color if i<reserve*16. else Screen.WELL,7.)
	if not m.cable and not m.lost and m.pos.distance_to(EXIT)>3.:
		var home:=cam.to_local(EXIT)
		var dir:=Vector2(home.x,-home.y).normalized()
		if dir.is_zero_approx(): dir=Vector2.UP
		var at:=center+dir*center.y*.65
		if home.z<0. and cam.is_position_in_frustum(EXIT):
			at=cam.unproject_position(EXIT)-Vector2(0.,minf(125.,710./m.pos.distance_to(EXIT)))
			dir=Vector2.DOWN
		var color:=Screen.AMBER if m.probe!=Vector3.ZERO else Screen.TEAL
		sight.draw_polyline(PackedVector2Array([at-dir*11.+dir.orthogonal()*8.,at,at-dir*11.-dir.orthogonal()*8.]),color,3.,true)
	if not tool.visible or damage.grade==Hatch.SPLIT: return
	var col:=Screen.TEAL if _on_target(m.pos,yaw,pitch) else Screen.PAPER
	sight.draw_circle(center,2.4,col)
	sight.draw_arc(center,10.,0.,TAU,32,col,1.5,true)
	if m.heat>0.:
		sight.draw_arc(center,18.,-PI*.5,TAU*m.heat-PI*.5,48,Screen.ALERT if m.trip or m.heat>.72 else Screen.AMBER,4.,true)

func simulate(dt:float):
	dash_cooldown=maxf(0.,dash_cooldown-dt)
	_glide=maxf(0.,_glide-dt)
	if not pilot and not nav.away():
		field.clock+=dt
		if not _recoil.is_zero_approx():
			var next:=_recoil.move_toward(Vector3.ZERO,dt*48.)
			_translate((_recoil+next)*(.5*dt))
			_recoil=next
	if occupant:
		if returning or cycle<3.36:
			_transit(members[occupant],dt)
		else: cycle+=dt
		if cycle>=CYCLE:
			if returning:
				var member:Dictionary=members[occupant]
				EVA.prepare(member)
				member.step=0
				members[occupant].pos=GATE
			occupant=0
	var staff:=0.
	var precise:=false
	for id in members:
		var m:Dictionary=members[id]
		var cmd:Array=commands.get(id,[])
		if cmd.is_empty() or Time.get_ticks_msec()-int(cmd[6])>450: cmd=[Vector2.ZERO,m.yaw,0.,false,false,0.,0]
		m.yaw=cmd[1]
		m.fix=false
		m.heat=maxf(0.,m.heat-dt*.72)
		if m.heat<=0.: m.trip=false
		m.reel=false
		if m.clip>0.:
			m.clip+=dt/1.03
			if m.clip>=1.:
				m.clip=0.
				m.step=2
				m.cable=true
			continue
		if occupant==id and (returning or cycle<3.36): continue
		if pilot==id:
			_fly(dt,cmd[0],cmd[3],cmd[5])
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
		if m.lost and m.probe==Vector3.ZERO:
			m.free_time+=dt
			if passenger==id: continue
			if not m.quick and (members.size()==1 or (m.free_time>65. and not rescuer)):
				m.vel=(EXIT-pos).normalized()*9.
				m.pos=pos.move_toward(EXIT,9.*dt)
				if m.pos.distance_to(EXIT)<.5 and not occupant:
					m.lost=false
					_cycle(id,true)
			else: m.pos+=vel*dt
			continue
		if m.step==3:
			m.boost=maxf(0.,m.boost-dt)
			m.reel=cmd.size()>8 and cmd[8] and m.cable and m.boost<=0.
			if m.boost>0.:
				m.vel=vel.move_toward(thrust*3.65,dt*2.2)
				m.pos+=m.vel*dt
			else:
				EVA.advance(m,thrust,cmd[3] or m.reel,dt)
			if m.step!=3 or m.towed: continue
			if EVA.lost(m):
				if not m.cable: m.lost=true
				continue
			pos=m.pos
			vel=m.vel
			var precise_input:bool=cmd.size()>7 and cmd[7]
			if breach>=0 and not m.trip and pos.distance_to(patch(breach))<2.32:
				var focused:bool=precise_input and _on_target(pos,cmd[1],cmd[2])
				if focused or cmd[4]:
					m.fix=true
					vel*=exp(-dt*12.)
					staff+=1.
					if focused:
						precise=true
						if damage.grade!=Hatch.SPLIT:
							var welding:=Hatch.task(damage.grade,repair/REPAIR_TIME)==Hatch.WELD
							m.heat=minf(1.,m.heat+dt*(1.85 if welding else .84))
							m.trip=m.heat>=1.
		else:
			m.cold=maxf(0.,m.cold-dt*.42)
			if cmd[4]: systems.operate(systems.near(pos),dt,-facing.z,pos)
			var target:=attached()
			if cmd.size()>9 and cmd[9] and target and not lost_id() and pos.distance_to(LOCK)<1.55:
				m.cut+=dt
				if m.cut>=CUT_TIME:
					var freed:Dictionary=members[target]
					freed.lost=true
					freed.cable=false
					freed.quick=false
					freed.free_time=0.
					freed.vel=Vector3(2.4,.29,-.47)+freed.vel*.18
					m.cut=0.
			else: m.cut=0.
			var desired:Vector3=turn*Vector3(axis.x,0.,axis.y)*(5.7 if cmd[3] else 3.8)
			vel=vel.move_toward(desired,dt*24.)
			if systems.below(pos):
				m.pos=systems.walk(pos,vel*dt)
				m.vel=vel
				continue
			pos=(pos+vel*dt).clamp(Vector3(-3.64,.04,-3.49),Vector3(3.74,.04,6.85))
			for box in [Rect2(-4.2,-2.05,1.36,3.48),Rect2(3.09,-.55,1.5,7.8),Rect2(2.31,-4.,2.8,3.43),Rect2(-4.2,1.31,1.23,6.41)]:
				if box.has_point(pos_to_plane(pos)):
					var old:=pos_to_plane(m.pos)
					if old.x<=box.position.x or old.x>=box.end.x: pos.x=m.pos.x
					else: pos.z=m.pos.z
		m.pos=pos
		m.vel=vel
	systems.tick(dt,members,commands)
	if staff>0:
		var rate:float=[1.9,1.,.68][damage.grade]
		# A warped flange lifts at one corner under load. Only repeat the proof test.
		if damage.loose>=0:
			damage.reseat=minf(1.,damage.reseat+dt*sqrt(staff)*(1.55 if precise else .63))
			if damage.reseat>=1.:
				damage.loose=-1
				repair=.90*REPAIR_TIME
			return
		if damage.grade==Hatch.SPLIT: rate=1./(.68+.46*impact)
		elif precise and Hatch.task(damage.grade,repair/REPAIR_TIME)!=Hatch.PROOF: rate*=3.
		repair=minf(REPAIR_TIME,repair+dt*sqrt(staff)*rate)
		if damage.warped and repair>=.96*REPAIR_TIME:
			damage.warped=false
			damage.loose=[0,2,3,5][(breach+roundi(damage.normal_speed))%4]
			return
		if repair>=REPAIR_TIME:
			if damage.grade!=Hatch.SPLIT: damage.sealed|=1<<breach
			repairs+=1
			breach=-1
			for member in members.values(): member.fix=false

func target_point()->Vector3:
	if damage.grade!=Hatch.SPLIT: return Hatch.origin(breach)+Hatch.target(damage.grade,repair/REPAIR_TIME,damage.loose)
	return Plate.target(breach,repair/REPAIR_TIME)

func can_reach(pos:Vector3,aim:Vector3)->bool:
	var delta:=target_point()-pos-Vector3.UP*.14
	return delta.length()<2.45 and aim.dot(delta.normalized())>.93 and delta.cross(aim).length()<.127

static func pos_to_plane(pos:Vector3)->Vector2:
	return Vector2(pos.x,pos.z)

func _fly(dt:float,axis:Vector2,brake:bool,throttle:=0.):
	if nav.active():
		nav.advance(dt,axis,brake,throttle,systems.down(0) or systems.down(1))
		if not nav.active(): _resume_delay=1.2
		return
	# Give the pilot time to see the belt again before restoring cruise.
	if _resume_delay>0.:
		_resume_delay=maxf(0.,_resume_delay-dt)
		if axis.is_zero_approx() and throttle==0. and _dash_left==0.: return
		_resume_delay=0.
	while dt>.000001 and pilot:
		var step:=minf(dt,1./60.)
		if _dash_left>0.: step=minf(step,_dash_left)
		_drive_step(step,axis,brake,throttle)
		dt-=step
	field.clock+=dt

# Integral of the burst's acceleration, coast and counter-burn. Evaluating
# endpoints keeps total travel at 16 metres even on a fractional last step.
static func _burst_progress(left:float)->float:
	var x:=clampf(1.-left/DASH_TIME,0.,1.)
	if x<.2: return x*x/.32
	if x>.8: return 1.-(1.-x)*(1.-x)/.32
	return (x-.1)/.8

func _thrust(pos:Vector3,vel:Vector3,dt:float,axis:Vector2,burn:float,dir:Vector2,glide:float)->Vector3:
	var brake:=drive==Drive.BRAKE
	var target:float=[28.,0.,52.,-14.][drive]
	if systems.down(1): target=minf(16.,target)
	var thrust:=83. if brake else (61. if vel.z>target or vel.z*target<0. else 34.)
	var forward:=move_toward(vel.z,target,dt*thrust)
	var side:=Vector2(vel.x,vel.y)
	var at:=Vector2(pos.x,pos.y)
	if burn>0.:
		side=dir*(DASH_RANGE*(_burst_progress(burn-dt)-_burst_progress(burn))/dt)
	else:
		# Use extra counter-thrust on reversal and leave fine control at rest.
		var desired:=Vector2(axis.x,-axis.y).limit_length()*(7. if brake else STRAFE)
		for k in 2:
			var room:=LIMIT[k]-signf(desired[k])*at[k]
			desired[k]=signf(desired[k])*minf(absf(desired[k]),sqrt(maxf(0.,2.*STABILIZE*room)))
		var accel:=STABILIZE if desired.is_zero_approx() else 105.
		if desired.dot(side)<0. or brake: accel=158.
		if glide>.24: accel*=.46
		side=side.move_toward(desired,accel*dt)
	var travel:=(at+side*dt).clamp(-LIMIT,LIMIT)-at
	return Vector3(travel.x/dt,travel.y/dt,maxf(forward,-pos.z/dt))

# Radar and automatic evasion use the same thrust limits as the pilot.
# Only extrapolate the current input, not a future change of direction.
func forecast(horizon:float,escape:=Vector2.ZERO)->Belt.Hit:
	var pos:=Vector3(offset.x,offset.y,distance)
	var vel:=Vector3(drift.x,drift.y,speed)
	var burn:=_dash_left if escape.is_zero_approx() else DASH_TIME
	var dir:=_dash_dir if escape.is_zero_approx() else escape
	var axis:=_helm_axis if escape.is_zero_approx() else Vector2.ZERO
	var elapsed:=0.
	while elapsed<horizon-.00001:
		# Match the helm step while accelerating, reversing or braking. Only
		# batch a straight coast; a long thrust step cuts corners on the radar.
		var dt:=minf(.2,horizon-elapsed)
		if burn>0. or not vel.is_equal_approx(_thrust(pos,vel,dt,axis,0.,dir,_glide-elapsed)):
			dt=minf(dt,1./60.)
			if burn>0.: dt=minf(dt,burn)
			vel=_thrust(pos,vel,dt,axis,burn,dir,_glide-elapsed)
		var hit:=field.sweep(pos,vel,dt,elapsed)
		if hit.index>=0:
			hit.time+=elapsed
			return hit
		pos+=vel*dt
		elapsed+=dt
		if burn>0.:
			burn=maxf(0.,burn-dt)
			if burn<=0.: vel=Vector3(0.,0.,vel.z)
	return Belt.Hit.new()

func _drive_step(dt:float,axis:Vector2,brake:bool,throttle:=0.):
	_helm_axis=axis
	drive=Drive.CRUISE
	if brake: drive=Drive.BRAKE
	elif throttle<-.5: drive=Drive.REVERSE
	elif throttle>.5 and not systems.down(0) and not systems.down(1): drive=Drive.BOOST
	var bursting:=_dash_left>0.
	var v:=_thrust(Vector3(offset.x,offset.y,distance),Vector3(drift.x,drift.y,speed),dt,axis,_dash_left,_dash_dir,_glide)
	_dash_left=maxf(0.,_dash_left-dt)
	v=_advance(v,dt)
	if not pilot: return
	speed=v.z
	drift=Vector2(v.x,v.y)
	if bursting and _dash_left<=0. and _glide<=0.: drift=Vector2.ZERO
	if distance>=LENGTH:
		distance=LENGTH
		entrance=0.
		_release_helm()

func _translate(delta:Vector3):
	offset=(offset+Vector2(delta.x,delta.y)).clamp(-LIMIT,LIMIT)
	distance=maxf(0.,distance+delta.z)

func _advance(v:Vector3,dt:float)->Vector3:
	# Consume residual time after a glancing blow, including a possible second contact.
	for iteration in 4:
		if dt<.000001: break
		var start:=Vector3(offset.x,offset.y,distance)
		var hit:=field.sweep(start,v,dt)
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
	breach=0 if hit.point.z>2.65 else (2 if hit.point.z< -3.4 else 1)
	damage.normal_speed=hit.closing
	damage.grade=Hatch.DENT if hit.load_speed<15. else (Hatch.PUNCTURE if hit.load_speed>=35. else Hatch.SPLIT)
	damage.sealed &= ~(1<<breach)
	damage.warped=damage.grade==Hatch.PUNCTURE and hit.closing>=48.
	damage.loose=-1
	damage.reseat=0.
	if damage.grade!=Hatch.DENT:
		systems.impact(breach,damage.grade==Hatch.PUNCTURE,roundi(hit.closing+field.bodies[hit.index].radius))
	impact=clampf(hit.load_speed/44.,.18,1.)
	systems.damage(impact,breach)
	repair=0.
	_glide=0.
	_recoil=hit.outgoing.limit_length(16.)
	_release_helm()

@rpc("authority","call_remote","reliable")
func _rock_event(i:int,time:float,v:Vector3,w:Vector3,split:bool,point:Vector3,normal:Vector3,load_speed:float):
	field.bodies[i].reset_motion(time,v,w,split)
	if load_speed>0.: _impact_fx(i,point,normal,load_speed)

func _impact_fx(i:int,point:Vector3,normal:Vector3,load_speed:float):
	space.eject(i,point,normal,load_speed)
	contact=Basis.FLIP_Z*(point-Vector3(offset.x,offset.y,distance))+Vector3.UP*1.92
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
		var sealed:bool=bool(damage.sealed & (1<<i))
		if sealed and not patches.has(i):
			var patch_node:=Hatch.new()
			add_child(patch_node)
			patch_node.update_plate(i,Hatch.SPLIT,1.,false)
			patches[i]=patch_node
		if patches.has(i): patches[i].visible=sealed and entrance<0. and not _lower

func _wire(id:int,m:Dictionary):
	var cable:MeshInstance3D=ropes[id]
	var mesh:=cable.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if _lower or (not m.cable and not m.lost and not m.clip) or rescuer==id: return
	if m.lost and (m.quick or m.free_time>=.68):
		_cable_recoil.erase(id)
		return
	var start:=ANCHOR if m.step==3 else Vector3(3.64,1.,4.68)
	var tip:Vector3=packs[id].position+packs[id].basis*Vector3(0.,1.06,.51)
	if id==uid: tip=m.pos+Vector3.UP*(-.37 if m.step==3 else 1.03)
	if m.clip>0.: tip=start.lerp(tip,maxf(.012,smoothstep(.04,.77,m.clip)))
	if m.lost:
		if not _cable_recoil.has(id): _cable_recoil[id]=tip
		var snap:float=m.free_time/.68
		tip=Vector3(_cable_recoil[id]).lerp(start,snap*snap)+Vector3.UP*sin(PI*snap)*.61
	else: _cable_recoil.erase(id)
	var slack:=clampf(1.-start.distance_to(tip)/TETHER,.03,1.)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev:=start
	var time:=Time.get_ticks_msec()*.002
	var side:=Vector3.BACK
	for i in range(1,41):
		var u:=i/40.
		var sag:=Vector3(.32,-.58,.08)
		if m.clip>0.: sag*=m.clip
		if m.step==3: sag=Vector3(.43,.34*sin(time+u*5.),.48*cos(time*.7+u*4.))-m.vel*.083
		var p:=start.lerp(tip,u)+sag*sin(u*PI)*slack
		if prev.is_equal_approx(p): continue
		var axis:=(p-prev).normalized()
		if absf(axis.dot(side))>.99: side=Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT
		side=axis.cross(side).cross(axis).normalized()
		var a:=side*.022
		var b:=axis.cross(a)
		for j in 8:
			var r:=a*cos(j*TAU/8.)+b*sin(j*TAU/8.)
			var s:=a*cos((j+1)*TAU/8.)+b*sin((j+1)*TAU/8.)
			mesh.surface_set_color(Color("#202734") if (i+j)%4==0 else (Color("#ffb13b") if i%7 else Color("#fff9eb")))
			mesh.surface_set_normal((r+s).normalized())
			for v in [prev+r,p+r,p+s,prev+r,p+s,prev+s]: mesh.surface_add_vertex(v)
		prev=p
	mesh.surface_end()

func _process(dt:float):
	if not members.has(uid): return
	_refresh-=dt
	_shake=maxf(0.,_shake-dt)
	var local:Dictionary=members[uid]
	var flying:=pilot==uid
	var vacuum:bool=local.step==3
	var aboard:=rescuer==uid
	if not flying or not nav.away() or nav.state.menu: _bow=false
	if _was_pilot!=flying: _stick=Vector2.ZERO
	if _lower!=below(local):
		_lower=not _lower
		_view_pos=local.pos
		yaw=0.
		pitch=-.04
		_refresh=0.
	deck.update_deck(systems,dt,_lower and entrance<0.,_refresh<=0.)
	bay.update_drone(members,dt)
	systems.update(self,dt)
	boat.update(self,dt)
	var taut:bool=vacuum and local.cable and not aboard and not local.lost and local.pos.distance_to(ANCHOR)>TETHER-.42
	if taut and not _last_tension: SFX.play(self,cam.position,"rope",-5.,.8)
	_last_tension=taut
	var transfer:=occupant==uid and (returning or cycle<3.36)
	var t:=phase()
	ship.rig.get_node("Inner").position.y=3.*smoothstep(.0,.71,t)*(1.-smoothstep(1.63,2.24,t))
	ship.rig.get_node("Outer").position.y=2.31*smoothstep(2.42,3.04,t)*(1.-smoothstep(4.29,5.4,t))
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
		elif local.step==0:
			yaw=0.
			pitch=0.
		_refresh=0.
		if not transfer: _view_pos=local.pos
	if _was_pilot!=flying:
		_was_pilot=flying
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
			var show_panel:bool=not _lower and entrance<0.
			match panel.kind:
				"radar", "order", "lock": show_panel=show_panel and not vacuum
				"outside": show_panel=show_panel and vacuum
				"tug": show_panel=show_panel and (vacuum or rescuer!=0)
				_: show_panel=show_panel and vacuum and not aboard and panel.kind==str(breach)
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
		actor.visible=below(m)==_lower
		actor.position=actor.position.lerp(m.pos,1.-exp(-dt*22.))
		actor.visual.rotation.y=m.yaw
		if pack.visible:
			var afloat:bool=m.step==3
			pack.position=actor.position-Vector3.UP*(1.46 if afloat else .0)
			pack.rotation=Vector3(.23 if afloat else .0,m.yaw,sin(m.free_time)*.39 if m.lost else .0)
			var gait:=sin(Time.get_ticks_msec()*.008)*minf(.62,m.vel.length()*.15)
			for side in [-1,1]:
				pack.get_node("Arm"+str(side)).rotation.x=(1.34 if m.fix else .56+.12*gait) if afloat else -side*gait
				pack.get_node("Leg"+str(side)).rotation.x=(-.25+side*.12) if afloat else side*gait
		if id!=uid and not m.suit:
			actor.frost=m.cold*actor.frost_full
			actor.velocity=m.vel
			actor._update_visual(dt,m.vel.normalized(),m.vel.length(),false)
		_wire(id,m)
		working=working or m.fix
	ship.rig.get_node("Vacuum").visible=not local.suit
	visor.set_shader_parameter("suit",1. if local.suit and not aboard else 0.)
	visor.set_shader_parameter("cold",local.cold)
	sight.visible=vacuum and not aboard and not guide and not transfer
	if sight.visible: sight.queue_redraw()
	tool.visible=vacuum and not local.towed and not aboard and breach>=0 and not local.lost and not transfer and local.boost<=0.
	var split:bool=breach>=0 and damage.grade==Hatch.SPLIT
	var weld:=plate.update_plate(breach if split else -1,repair/REPAIR_TIME,working,impact)
	var tip:=hatch.update_plate(-1 if split else breach,damage.grade,repair/REPAIR_TIME,tool.visible and _on_target(local.pos,yaw,pitch),damage.loose,damage.reseat)
	if not split:
		weld=tip
		working=working and Hatch.task(damage.grade,repair/REPAIR_TIME)==Hatch.WELD
	flare.emitting=working
	light.visible=working
	if working:
		flare.position=weld
		light.position=flare.position+Vector3.RIGHT*.05
		light.light_energy=1.36+sin(Time.get_ticks_msec()*.066)*.96
	_damage_lights()
	if entrance<0.:
		space.survey(nav,_lower)
		if _sector_view!=nav.away():
			_sector_view=nav.away()
			_transition=.42
		_transition=maxf(0.,_transition-dt)
	space.update_world(distance,offset,speed,dt)
	if entrance>=0.:
		for a in actors.values(): a.hide()
		ship.hide()
		systems.hide()
		for cable in ropes.values(): cable.hide()
		for panel in panels: panel.glass_mesh.hide()
		hud.hide()
		space.entry(entrance,cam)
		shutter.color=Color(.006,.027,.093,smoothstep(8.12,9.76,entrance))
		loading.visible=entrance>9.11
		loading.modulate.a=smoothstep(9.11,9.86,entrance)
		return
	if accepted and not preloading:
		preloading=true
		ResourceLoader.load_threaded_request(Network.level_scene)
	if preloading and not surface and ResourceLoader.load_threaded_get_status(Network.level_scene)==ResourceLoader.THREAD_LOAD_LOADED:
		surface=ResourceLoader.load_threaded_get(Network.level_scene)
		SnowTerrain.prepare_surface(surface)
	_view_pos=_view_pos.lerp(local.pos,1.-exp(-dt*31.))
	_walking+=dt*local.vel.length()*2.2
	var bob:=.031*sin(_walking)*minf(1.,local.vel.length()*.33) if not vacuum else .015*sin(Time.get_ticks_msec()*.002)
	var eye:=_view_pos+Vector3(0.,(.14 if vacuum else 1.66)+bob,0.)
	_roll=lerpf(_roll,-drift.x*.004,1.-exp(-dt*6.))
	if flying:
		eye=Space.HELM_EYE+Vector3.FORWARD*12. if _bow else Vector3(0.,1.89,-3.018)
		pitch=space.sector.ELEVATION if _bow else (-.11 if nav.away() and not nav.state.menu else -.249)
		yaw=0.
	if transfer:
		yaw=-PI*.5 if not returning else PI*.5
		pitch=0.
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
	cam.fov=rad_to_deg(lens)
	var mouse:Node3D=ship.rig.get_node("Mouse")
	var cursor:Vector2=panels[0].cursor/panels[0].size-Vector2(.5,.5)
	mouse.position=Vector3(-3.47+cursor.y*.21*focus,.901,-1.195-cursor.x*.21*focus)
	var j:=Time.get_ticks_msec()*.063
	var shock:=_shake*_shake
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


func _exit_tree():
	get_viewport().screen_space_aa=_previous_aa
	if not Network.arriving:
		SnowTerrain.cancel_surface()
