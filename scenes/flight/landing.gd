extends Node3D
## Final descent runs over the real terrain. The lander stays at the meadow after touchdown.
const Craft:=preload("res://scenes/flight/courier.gd")
var craft:=Craft.new()
var target:Vector3
var camera:=Camera3D.new()
var mask:=ColorRect.new()
var t:=0.
var pilot
var was_blocked:=false
var layers:=[]
var dust:GPUParticles3D
var landed:=false
var pad_height:=0.
var started:=false
var _epoch_ms:=-1
var _best_rtt:=10000
var _correction:=0.
var _next_sample:=0.
var _offset:=0.
var stern:=preload("res://scenes/flight/stern.gd").new()
var helm:=preload("res://scenes/flight/helm.gd").new()
const HELM:=Vector3(0,.04,-3.08)
var captain:=0
var starting:=false
var countdown:=0.
var display:Label3D
var cells:Array[MeshInstance3D]=[]
var environment:Environment
var waiting:=Label.new()
var launching:=false
var climb:=0.
var boots: Array[MeshInstance3D]=[]

func _ready():
	if Network.is_online() and Network.arriving and not Network.quick_landing:
		Network.game_started.connect(_begin_descent,CONNECT_ONE_SHOT)
	pilot=Network.local_player
	was_blocked=pilot.input_blocked
	pilot.input_blocked=true
	pilot.get_node("FPView").process_mode=Node.PROCESS_MODE_DISABLED
	for c in get_parent().find_children("*","CanvasLayer",true,false):
		if c.visible:
			c.hide()
			layers.append(c)
	var terrain:=get_tree().get_first_node_in_group("terrain")
	target=get_parent().spawn_point+Vector3(10.,0.,12.6)
	var heights:=[]
	pad_height=-INF
	for x in [-4.86,4.86]:
		for z in [-5.8,4.]:
			var h:float=terrain.height_at(target.x+x,target.z+z)
			heights.append([x,z,h])
			pad_height=maxf(pad_height,h)
	target.y=pad_height+4.56
	for pt in heights:
		var ext:=MeshInstance3D.new()
		var cylinder:=CylinderMesh.new()
		cylinder.top_radius=.51
		cylinder.bottom_radius=.88
		cylinder.height=pad_height-pt[2]+.43
		var steel:=StandardMaterial3D.new()
		steel.albedo_color=Color("#16283f")
		steel.metallic=.6
		cylinder.material=steel
		ext.mesh=cylinder
		ext.position=Vector3(target.x+pt[0],pad_height-cylinder.height*.5+.1,target.z+pt[1])
		add_child(ext)
		boots.append(ext)
		ext.hide()
		var leg:=MeshInstance3D.new()
		var shaft:=CylinderMesh.new()
		shaft.material=steel
		shaft.top_radius=.29
		shaft.bottom_radius=.21
		shaft.height=target.y-ext.position.y
		leg.position.y=shaft.height*.5
		leg.mesh=shaft
		ext.add_child(leg)
	add_child(craft)
	craft.build(false)
	var drop:float=target.y+stern.HEIGHT-terrain.height_at(target.x,target.z+stern.SILL+9.3)+.14
	stern.length=Vector2(9.3,drop).length()
	stern.slope=atan2(drop,9.3)
	craft.add_child(stern)
	stern.build(true)
	craft.add_child(helm)
	helm.build()
	helm.hands.hide()
	for arm in helm.arms: arm.hide()
	helm.streaks.hide()
	environment=get_parent().get_node("WorldEnvironment").environment
	stern._lamp(Vector3(0,3.3,-2.),stern.ICE,6.).light_energy=1.5
	stern._lamp(Vector3(0,3.4,3.9),stern.GOLD,5.8).light_energy=1.3
	stern._part(Vector3(0,1.061,-4.49),Vector3(2.06,.63,.064),stern.INK,false,Vector3(-.49,0,0),stern)
	display=stern._caption(stern,Vector3(0,1.094,-4.416),"БОРЕЯ   /   НА СТОЯНКЕ",.0026)
	display.rotation.x=-.49
	display.modulate=Color("69eaff")
	for i in 32:
		var x:=(i-15.5)*.056
		var cell:MeshInstance3D=stern._part(Vector3(x,.919,-4.329),Vector3(.048,.038,.015),stern.PLATE,false,Vector3(-.49,0,0),stern)
		cells.append(cell)
	var header:=stern._caption(stern,Vector3(0,1.264,-4.501),"RB   /   07                ТЯГА    •    ВЫСОТА                БОРЕЯ",.00152)
	header.rotation.x=-.49
	header.modulate=Color("afdcff")
	for s in [-1,1]:
		stern._part(Vector3(1.165*s,.52,3.92),Vector3(.095,.94,3.64),stern.HULL,false,Vector3.ZERO,stern)
		stern._part(Vector3(1.165*s,1.,3.92),Vector3(.115,.062,3.64),stern.STRIPE,false,Vector3.ZERO,stern)
	stern._part(Vector3(0,.04,3.92),Vector3(2.38,.056,3.64),stern.PLATE,false,Vector3.ZERO,stern)
	Network.player_left.connect(_left)
	craft.position=target+Vector3(13.,83.,66.)
	add_child(camera)
	camera.fov=52.
	camera.far=3500.
	camera.make_current()
	var overlay:=CanvasLayer.new()
	overlay.layer=51
	add_child(overlay)
	overlay.add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	waiting.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	waiting.offset_left=-345.
	waiting.offset_right=345.
	waiting.offset_top=51.
	waiting.offset_bottom=92.
	waiting.add_theme_font_size_override("font_size",19)
	waiting.add_theme_constant_override("outline_size",6)
	overlay.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mask.color=Color(1.,1.,1.,1.)
	dust=FX.particles(Color(.78,.68,.45,.37),220,1.36,.15,1.7,5.1,Vector3.UP*.45,85.,false)
	FX.set_box(dust,Vector3(5.3,.24,4.7))
	dust.position=target-Vector3.UP*4.
	dust.visibility_aabb=AABB(Vector3(-16,-4,-16),Vector3(32,14,32))
	add_child(dust)
	dust.emitting=false
	if Network.quick_landing or not Network.arriving:
		t=9.31
	_pose()

# Per-machine monotonic clocks need no synchronised system time. Estimate
# the offset from the fastest return trip, ignoring samples delayed by loading.
func _begin_descent():
	_epoch_ms=Time.get_ticks_msec()

@rpc("any_peer","call_remote","unreliable")
func _sample_clock(sent:int):
	if not multiplayer.is_server() or _epoch_ms<0 or not Network.arriving: return
	_clock_reply.rpc_id(multiplayer.get_remote_sender_id(),sent,Time.get_ticks_msec()-_epoch_ms)

@rpc("authority","call_remote","unreliable")
func _clock_reply(sent:int,elapsed:int):
	var now:=Time.get_ticks_msec()
	var rtt:=now-sent
	if rtt<0 or rtt>=_best_rtt or t>5.: return
	_best_rtt=rtt
	_correction=(elapsed+rtt*.5-(now-_epoch_ms))*.001

func _pose():
	var u:=clampf(t/7.56,0.,1.)
	var lift:=pow(1.-u,2.4)*82.+1.72*(1.-smoothstep(.72,1.,u))
	var sink:=maxf(0.,t-7.56)
	craft.position=target+Vector3(13.*pow(1.-u,3.),lift,66.*pow(1.-u,3.8))
	craft.rotation=Vector3(-.25*(1.-u),.23*(1.-u),.18*sin(u*7.)*(1.-u))
	var orbit:=smoothstep(0.,8.5,t)
	camera.position=craft.position+Vector3(24.-34.*orbit,8.+7.*(1.-orbit),-22.-9.*sin(orbit*PI))
	camera.look_at(craft.position+Vector3.UP*1.2)
	craft.power(.61*(1.-smoothstep(.14,.67,u)),(.69+.26*sin(PI*u))*(1.-smoothstep(0.,.61,sink)),.13*(1.-u),t)
	dust.emitting=lift<6. and sink<.24
	_gear(lift)

func _process(dt:float):
	if not Network.in_game: return
	if launching:
		_launch(dt)
		return
	if landed and not Network.arriving:
		_boarding(dt)
		return
	if not started and not Network.quick_landing and Network.arriving:
		started=true
		t=0.
		if _epoch_ms<0: return
	if _epoch_ms<0:
		t+=minf(dt,.06)
	else:
		var now:=Time.get_ticks_msec()
		if not multiplayer.is_server() and t>=_next_sample and t<4.:
			_sample_clock.rpc_id(1,now)
			_next_sample=t+.45
		# Keep the timeline moving through frame stalls. Apply clock offsets
		# gradually, so a better sample never reverses the camera.
		var elapsed:=(now-_epoch_ms)*.001
		_offset=move_toward(_offset,_correction,dt*.24)
		t=maxf(t,elapsed+_offset)
	_pose()
	mask.color=Color(1.,1.,1.,1.-smoothstep(0.,.38,t))
	if t>=7.56 and not landed:
		landed=true
		craft.hull_collision()
	if t>=9.3:
		var ids:=Network.players.keys()
		ids.sort()
		var index:=ids.find(multiplayer.get_unique_id())
		pilot.teleport_to(target+Vector3((index%2*2-1)*1.74,.19,.4-floori(index/2.)*1.1))
		pilot.camera_pivot.rotation=Vector3(-.35,PI,0.)
		preload("res://scenes/player/fp_view.gd").enabled=true
		mask.hide()
		for c in layers:
			if is_instance_valid(c): c.show()
		pilot.get_node("FPView").process_mode=Node.PROCESS_MODE_INHERIT
		pilot.input_blocked=was_blocked
		pilot.camera.make_current()
		Network.arriving=false
		Network.quick_landing=false

func _crew()->Dictionary:
	var team:={}
	for id in Network.players:
		var person:=get_parent().get_node_or_null("Players/%d"%id)
		if not person: continue
		var p:Vector3=person.global_position-target
		if aboard(p) and not person.is_dead and not person.is_frozen and not person.downed:
			team[id]={"pos":p,"yaw":person.visual.global_rotation.y}
	return team

func aboard(p:Vector3)->bool:
	if p.y<-.12 or p.y>2.42 or p.z< -4. or p.z>stern.SILL-.36: return false
	return absf(p.x)<(3.21 if p.z<stern.FRONT else (1.34 if p.z<10.68 else 2.45))

func _boarding(dt:float):
	var uid:=multiplayer.get_unique_id()
	var p:Vector3=pilot.global_position-target
	var team:=_crew()
	stern.tick(dt,starting)
	stern.pose()
	waiting.text=""
	if captain==uid:
		_view(0.)
		waiting.text="R   Запустить двигатели      E   Встать"
		if team.size()!=Network.players.size(): waiting.text="На борту  %d / %d      E   Встать"%[team.size(),Network.players.size()]
	elif team.has(uid):
		waiting.text=stern.hint(p)
		if not captain and p.distance_to(HELM)<1.76: waiting.text="E   Занять штурвал"
	_gauge((3.-countdown)*.24 if starting else 0.)
	if starting:
		countdown=maxf(0.,countdown-dt)
		waiting.text="Взлёт через %d"%ceili(countdown)+("     R   Заглушить" if captain==uid else "")
		display.text="ЗАПУСК    /    %02d"%ceili(countdown)
		helm.spool.volume_db=-17.-countdown*5.
		helm.spool.pitch_scale=1.41-.19*countdown
		craft.power(0.,.24*(1.-countdown/3.),0.,countdown)
		if multiplayer.is_server():
			if team.size()!=Network.players.size() or not team.has(captain): _engine.rpc(false)
			elif countdown<=0. and stern.hatch==0.: _ignite.rpc()
	elif captain and not team.has(captain) and multiplayer.is_server(): _seat.rpc(0)

func _unhandled_input(event:InputEvent):
	if not landed or launching or Network.arriving or not Network.in_game: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var uid:=multiplayer.get_unique_id()
	var key:int=KEY_E if event.is_action_pressed("interact") else event.physical_keycode
	if captain==uid:
		if key not in [KEY_R,KEY_E]: return
	else:
		if pilot.input_blocked or key!=KEY_E: return
		var p:Vector3=pilot.global_position-target
		if not aboard(p): return
		if key==KEY_E and not stern.at_door(p) and p.distance_to(HELM)>=1.76: return
	get_viewport().set_input_as_handled()
	_command.rpc_id(1,key)

@rpc("any_peer","call_local","reliable")
func _command(key:int):
	if not multiplayer.is_server() or not landed or launching or Network.arriving or not Network.in_game: return
	var id:=multiplayer.get_remote_sender_id()
	var team:=_crew()
	if not team.has(id): return
	var p:Vector3=team[id].pos
	if captain==id:
		if key==KEY_R and (starting or team.size()==Network.players.size()):
			for m in team.values():
				if not starting and absf(m.pos.z-stern.GATE)<.53: return
			_engine.rpc(not starting)
		elif key==KEY_E and not starting: _seat.rpc(0)
	elif not starting:
		if key==KEY_E:
			if stern.at_door(p):
				for m in team.values():
					if absf(m.pos.z-stern.GATE)<.53: return
				_door.rpc(not stern.door)
			elif not captain and p.distance_to(HELM)<1.76: _seat.rpc(id)

@rpc("authority","call_local","reliable")
func _door(open:bool):
	stern.door=open
	stern.SFX.play(self,target+Vector3.BACK*stern.GATE,"slide")

@rpc("authority","call_local","reliable")
func _seat(id:int):
	var uid:=multiplayer.get_unique_id()
	var old:=captain
	captain=id
	var person:=get_parent().get_node_or_null("Players/%d"%(id if id else old))
	if person: person.visible=id==0
	helm.hands.visible=id!=0
	if old!=uid and id!=uid: return
	pilot.input_blocked=id==uid
	pilot.get_node("FPView").process_mode=Node.PROCESS_MODE_DISABLED if id==uid else Node.PROCESS_MODE_INHERIT
	if id==uid:
		_view(0.)
		camera.make_current()
	else: pilot.camera.make_current()

@rpc("authority","call_local","reliable")
func _engine(on:bool):
	starting=on
	countdown=3.
	if on: stern.door=false
	else:
		helm.spool.volume_db=-45.
		craft.power(0.,0.,0.,0.)
		display.text="БОРЕЯ   /   НА СТОЯНКЕ"
	stern.dump_light.material_override=stern.mats[stern.MINT if on else stern.GOLD]
	stern.SFX.play(self,target+HELM,"clank",1.,.61)

func _left(id:int):
	if id==captain and multiplayer.is_server() and not launching:
		if starting: _engine.rpc(false)
		_seat.rpc(0)

@rpc("authority","call_local","reliable")
func _ignite():
	launching=true
	var start:=preload("res://scenes/flight/space.gd").DEPARTURE
	environment.sky.sky_material.set_shader_parameter("orbit_center",Basis.FLIP_Z*(-start))
	stern.hatch=0.
	stern.pose()
	get_parent().get_node("Terrain").stop_streaming()
	get_parent().get_node("Players").process_mode=Node.PROCESS_MODE_DISABLED
	get_parent().get_node("Players").hide()
	camera.make_current()
	waiting.text=""
	mask.show()
	for layer in layers:
		if is_instance_valid(layer): layer.hide()

func _gauge(level:float):
	for i in cells.size():
		var color:=stern.PLATE
		if i<level*cells.size(): color=stern.GOLD if i>25 else stern.MINT
		if cells[i].material_override!=stern.mats[color]: cells[i].material_override=stern.mats[color]

func _view(u:float):
	var vibration:=sin(PI*u)*.012
	camera.fov=75.+11.*sin(u*PI)-4.*smoothstep(.65,1.,u)
	camera.global_transform=craft.global_transform*Transform3D(Basis(Vector3.RIGHT,-.285+.17*smoothstep(0.,.57,u)-.185*smoothstep(.61,.99,u)),Vector3(sin(72.*climb)*vibration,1.8+.02*smoothstep(.8,1.,u)+vibration*sin(56.*climb),-2.67))

func _gear(lift:float):
	for foot in boots:
		foot.visible=lift<9.
		foot.position.y=pad_height-.115+lift+4.*smoothstep(1.,9.,lift)

func _launch(dt:float):
	climb+=dt
	var u:=clampf(climb/10.,0.,1.)
	var orbit:=smoothstep(.31,.94,u)
	var lift:=320.*pow(u,2.12)
	craft.position=target+Vector3(0,lift,-260.*u*u*u)
	_gear(lift)
	craft.rotation.x=.66*(smoothstep(.08,.47,u)-smoothstep(.48,.93,u))
	craft.rotation.z=.091*sin(TAU*u)
	craft.power(smoothstep(.12,.47,u),1.-orbit,0.,climb)
	dust.emitting=lift<7.
	_view(u)
	_gauge(.72+.28*sin(PI*u))
	helm.hiss.volume_db=-32.+18.*sin(PI*u)
	helm.spool.volume_db=-16.+6.*sin(PI*u)
	display.text="ВЫСОТА   /   %04d м"%roundi(lift)
	environment.sky.sky_material.set_shader_parameter("orbit",orbit)
	# Cull the surface during the cloud crossing, before the sky clears.
	camera.far=lerpf(3500.,51.,smoothstep(.285,.419,u))
	if u>.42: environment.fog_enabled=false
	var cloud:=smoothstep(.23,.41,u)*(1.-smoothstep(.41,.62,u))
	mask.color=Color(.84,.94,1.,cloud*.73)
	if u>=1. and multiplayer.is_server():
		set_process(false)
		Network.launch_from_borea()
