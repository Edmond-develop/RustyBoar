extends Node3D
## Server simulation in ship coordinates. Local controls send intent, never damage or progress.
const Craft:=preload("res://scenes/flight/courier.gd")
const Screen:=preload("res://scenes/flight/display.gd")
const Space:=preload("res://scenes/flight/space.gd")
const Actor:=preload("res://scenes/player/player.tscn")
const LENGTH:=1540.
const RADIUS:=6.6
const REPAIR_TIME:=10.8
const TETHER:=12.
const ANCHOR:=Vector3(5.58,2.55,-.32)
const EXIT:=Vector3(7.32,2.77,-1.)
const LOCK:=Vector3(3.12,0.,4.51)
const RACK:=Vector3(3.1,0.,2.56)
const HELM:=Vector3(0.,0.,-3.08)
const ORDER:=Vector3(-2.22,0.,.9)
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
var systems:=preload("res://scenes/flight/engineering.gd").new()
var deck:=preload("res://scenes/flight/deck.gd").new()
var _lower:=false
var space:=Space.new()
var cam:=Camera3D.new()
var panels:=[]
var yaw:=0.
var pitch:=-.035
var _send:=0.
var _refresh:=0.
var _walking:=0.
var _shake:=0.
var _sent:=false
var _was_pilot:=false
var _last_step:=0
var _view_pos:=Vector3.ZERO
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
var _stick:=Vector2.ZERO
var _recaptured:=false
var ropes:={}
var port_lights:=[]
var tool:Node3D
const Hatch:=preload("res://scenes/flight/repair.gd")
var plate:=Hatch.new()
var damage:={"grade":Hatch.SPLIT,"normal_speed":0.,"sealed":0,"warped":false,"loose":-1,"reseat":0.}
var patches:={}
var sight:=Control.new()
var bridge_lights:=[]
var alarm:=OmniLight3D.new()
var debris:GPUParticles3D
var flare:GPUParticles3D
var light:OmniLight3D
var shutter:=ColorRect.new()
var visor:=ShaderMaterial.new()
var loading:=Label.new()
var packs:={}
var preloading:=false
var surface:PackedScene

func _ready():
	Network.ensure_players()
	uid=multiplayer.get_unique_id()
	add_child(ship)
	ship.build(true)
	add_child(space)
	_course()
	space.setup(ship.stones,course)
	add_child(cam)
	cam.fov=75.
	cam.far=8000.
	cam.near=.042
	cam.make_current()
	plate.shard=ship.stones[1]
	add_child(plate)
	_screen_setup()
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

func _screen_setup():
	panels.append(Screen.mount(self,"order",Vector3(-2.22,1.56,-.235),2.56,1.34))
	panels.append(Screen.mount(self,"radar",Vector3(0,1.02,-4.43),2.34,.81))
	panels.append(Screen.mount(self,"lock",Vector3(3.57,2.72,3.64),3.41,1.22,-PI*.5))
	panels.append(Screen.mount(self,"outside",Vector3(5.59,2.75,-1.15),3.13,1.05,PI*.5))
	for i in 3:
		panels.append(Screen.mount(self,str(i),Vector3(5.6,1.32,-5.62+2.23*i),2.19,.76,PI*.5))
		var dot:=OmniLight3D.new()
		dot.position=patch(i)+Vector3(.34,.14,0.)
		dot.omni_range=2.8
		dot.light_color=Color(1.,.11,.034)
		add_child(dot)
		port_lights.append(dot)
	for row in [[Vector3(0.,3.52,-2.16),Color(.57,.84,1.),3.8],[Vector3(-2.25,2.69,.75),Color(.15,.83,1.),1.56],[Vector3(2.87,2.95,4.14),Color(1.,.53,.21),4.3],[Vector3(-2.,3.3,5.),Color(.41,.72,1.),3.]]:
		var lum:=OmniLight3D.new()
		lum.position=row[0]
		lum.light_color=row[1]
		lum.light_energy=row[2]
		lum.omni_range=6.9
		add_child(lum)
		bridge_lights.append(lum)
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
	for j in 5:
		var bit:=MeshInstance3D.new()
		var barrel:=CylinderMesh.new()
		barrel.top_radius=[.067,.083,.045,.02,.014][j]
		barrel.bottom_radius=barrel.top_radius
		barrel.height=[.29,.11,.14,.12,.08][j]
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=[Color("#184777"),Color("#e4690d"),Color("#26364f"),Color("#d4e4ff"),Color("#53dfff")][j]
		mat.metallic=.61
		barrel.material=mat
		bit.mesh=barrel
		tool.add_child(bit)
		bit.rotation.x=-PI*.5
		bit.position.z=-[.14,.32,.41,.526,.617][j]
	tool.position=Vector3(.48,-.42,-.13)
	tool.rotation=Vector3(.17,.24,0.)
	flare=FX.particles(Color(.57,.95,1.),36,.42,.012,1.,2.8,Vector3.ZERO,69.,false,true)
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
	helmet.material=visor
	overlay.add_child(sight)
	sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sight.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sight.draw.connect(_draw_sight)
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
		var pos:=Vector3(-1.73+i*1.29,.04,2.04+absf(i-1)*.14)
		members[id]={"pos":pos,"yaw":0.,"step":0,"vel":Vector3.ZERO,"fix":false,"heat":0.,"trip":false}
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
		var pack:=MeshInstance3D.new()
		pack.mesh=ship.rig.get_node("Vacuum").mesh
		actor.visual.add_child(pack)
		pack.scale=Vector3(.81,.75,.81)
		pack.rotation.y=-PI*.5
		pack.position=Vector3(0.,.04,.43)
		pack.visible=false
		packs[id]=pack
		actors[id]=actor
		var rope:=MeshInstance3D.new()
		rope.mesh=ImmediateMesh.new()
		var wire:=StandardMaterial3D.new()
		wire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		wire.albedo_color=Color(1.,.65,.054)
		rope.material_override=wire
		add_child(rope)
		ropes[id]=rope
	_view_pos=members[uid].pos
	cam.make_current()

func _release_helm():
	pilot=0
	speed=0.
	drift=Vector2.ZERO
	drive=Drive.CRUISE
	_dash_left=0.

func _left(id:int):
	if pilot==id: _release_helm()
	if actors.has(id):
		actors[id].queue_free()
		ropes[id].queue_free()
		actors.erase(id)
		packs.erase(id)
		ropes.erase(id)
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
	if entrance>=0.: return
	if event.is_action_pressed("ui_cancel"):
		_stick=Vector2.ZERO
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		_recaptured=true
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		_mouse_motion(event)
	elif event.is_action_pressed("interact") and Network.in_game:
		if multiplayer.is_server(): interact(uid)
		else: _request.rpc_id(1)

	elif event.is_action_pressed("flight_dash") and Network.in_game and members.has(uid) and systems.below(members[uid].pos):
		if multiplayer.is_server(): systems.use(uid,members[uid].pos,true)
		else: _alternate.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func _alternate():
	var id:=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and entrance<0. and members.has(id): systems.use(id,members[id].pos,true)

@rpc("any_peer","call_remote","reliable")
func _request():
	if multiplayer.is_server(): interact(multiplayer.get_remote_sender_id())

func interact(id:int):
	if not members.has(id) or entrance>=0.: return
	var m:Dictionary=members[id]
	var p:Vector3=m.pos
	if pilot==id:
		_release_helm()
	elif m.step==3:
		if p.distance_to(EXIT)<1.62 and (breach<0 or (p+Vector3.UP*.1).distance_to(patch(breach))>2.32):
			m.step=0
			m.pos=LOCK-Vector3.RIGHT*.32
			m.vel=Vector3.ZERO
			m.fix=false
	elif m.step==0 and systems.lift(p):
		m.pos=Vector3(0.,.04 if systems.below(p) else systems.LEVEL,5.15)
		m.vel=Vector3.ZERO
	elif systems.below(p):
		systems.use(id,p)
	elif not accepted and p.distance_to(ORDER)<2.13:
		accepted=true
	elif breach>=0 and m.step==0 and p.distance_to(RACK)<1.84:
		m.step=1
	elif m.step in [1,2] and p.distance_to(LOCK)<1.72:
		if breach<0:
			m.step=0
		elif m.step==1:
			m.step=2
		else:
			m.step=3
			m.pos=EXIT
			m.vel=Vector3.ZERO
	elif accepted and breach<0 and systems.faults()<2 and pilot==0 and outside_count()==0 and p.distance_to(HELM)<1.75:
		pilot=id
		m.step=0
		m.pos=HELM
		m.vel=Vector3.ZERO
	_refresh=0.

func _mouse_motion(event:InputEventMouseMotion):
	if pilot==uid:
		_stick=(_stick+event.screen_relative*.022).limit_length()
	else:
		yaw=wrapf(yaw-event.relative.x*.00255,-PI,PI)
		pitch=clampf(pitch-event.relative.y*.00255,-1.43,1.43)

func _steering()->Vector2:
	var axis:=Input.get_vector("move_left","move_right","move_forward","move_back")
	if pilot!=uid or not axis.is_zero_approx(): return axis
	return _stick

@rpc("any_peer","call_remote","reliable")
func _request_dash(axis:Vector2):
	if multiplayer.is_server(): _dash(multiplayer.get_remote_sender_id(),axis)

func _dash(id:int,axis:Vector2):
	if not pilot or id!=pilot or systems.down(2) or dash_cooldown>0. or not axis.is_finite(): return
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
		var blocked:=false
		var start:=Vector3(offset.x,offset.y,distance)
		var finish:=Vector3(target.x,target.y,distance+speed*DASH_TIME)
		for stone in course:
			var dz:float=(stone.z-distance)*(-1. if speed<0. else 1.)
			if dz< -16. or dz>RADAR_RANGE: continue
			var center:=Vector3(stone.x,stone.y,stone.z)
			if Geometry3D.get_closest_point_to_segment(center,start,finish).distance_to(center)<stone.w+RADIUS:
				blocked=true
			if dz>=0.:
				clearance=minf(clearance,target.distance_to(Vector2(stone.x,stone.y))-stone.w-RADIUS)
		var score:=clearance+target.distance_to(offset)*.25-target.length()*.1
		if blocked: score-=100.
		if score>best:
			best=score
			direction=unit
	return direction

@rpc("any_peer","call_remote","unreliable_ordered")
func _intent(axis:Vector2,heading:float,tilt:float,brake:bool,work:bool,rise:float,manual:bool):
	if not multiplayer.is_server() or not axis.is_finite() or not is_finite(heading) or not is_finite(tilt) or not is_finite(rise): return
	var id:=multiplayer.get_remote_sender_id()
	if members.has(id):
		commands[id]=[axis.limit_length(),heading,clampf(tilt,-1.43,1.43),brake,work,clampf(rise,-1.,1.),Time.get_ticks_msec(),manual]

@rpc("authority","call_remote","unreliable_ordered")
func _snapshot(team:Dictionary,course_state:Dictionary):
	members=team
	systems.state=course_state.systems
	damage=course_state.damage
	if breach<0 and course_state.breach>=0: _impact_fx()
	pilot=course_state.pilot
	accepted=course_state.accepted
	offset=course_state.offset
	speed=course_state.speed
	drive=course_state.drive
	dash_cooldown=course_state.cooldown
	distance=course_state.distance
	drift=course_state.drift
	repair=course_state.repair
	breach=course_state.breach
	entrance=course_state.entrance

func _physics_process(dt:float):
	if not Network.in_game: return
	var axis:=_steering()
	if pilot==uid and not _recaptured and Input.is_action_just_pressed("flight_dash"):
		if multiplayer.is_server(): _dash(uid,axis)
		else: _request_dash.rpc_id(1,axis)
	_recaptured=false
	_stick*=exp(-dt*9.)
	if _stick.length_squared()<.0001: _stick=Vector2.ZERO
	var brake:=Input.is_action_pressed("sprint") or (pilot==uid and Input.is_action_pressed("use_alt"))
	var input:=[axis,yaw,pitch,brake,Input.is_action_pressed("interact"),Input.get_axis("quiet","jump"),Time.get_ticks_msec(),Input.is_action_pressed("flight_dash") and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED]
	_send-=dt
	if not multiplayer.is_server():
		if _send<=0. and entrance<0.:
			_send=.033
			_intent.rpc_id(1,axis,yaw,pitch,input[3],input[4],input[5],input[7])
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
		_snapshot.rpc(members,{"pilot":pilot,"accepted":accepted,"offset":offset,"speed":speed,"drive":drive,"cooldown":dash_cooldown,"distance":distance,"drift":drift,"repair":repair,"breach":breach,"entrance":entrance,"systems":systems.state,"damage":damage})

func _on_target(pos:Vector3,heading:float,tilt:float)->bool:
	if breach<0: return false
	var to:=Hatch.origin(breach)+Hatch.target(damage.grade,repair/REPAIR_TIME,damage.loose)-pos-Vector3.UP*.14
	var aim:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt)*Vector3.FORWARD
	return aim.dot(to)>0. and aim.cross(to).length()<.13

func _draw_sight():
	if not members.has(uid) or breach<0: return
	var m:Dictionary=members[uid]
	var center:=sight.size*.5
	var col:=Screen.TEAL if _on_target(m.pos,yaw,pitch) else Screen.PAPER
	sight.draw_circle(center,2.4,col)
	sight.draw_arc(center,10.,0.,TAU,32,col,1.5,true)
	if m.heat>0.:
		sight.draw_arc(center,18.,-PI*.5,TAU*m.heat-PI*.5,48,Screen.ALERT if m.trip or m.heat>.72 else Screen.AMBER,4.,true)

func simulate(dt:float):
	dash_cooldown=maxf(0.,dash_cooldown-dt)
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
		if pilot==id:
			_fly(dt,cmd[0],cmd[3],cmd[5])
			continue
		var pos:Vector3=m.pos
		var axis:Vector2=cmd[0]
		var turn:=Basis(Vector3.UP,cmd[1])
		var vel:Vector3=m.vel
		if m.step==3:
			var desired:Vector3=turn*Basis(Vector3.RIGHT,cmd[2])*Vector3(axis.x,0,axis.y)+Vector3.UP*cmd[5]
			vel=vel.move_toward(desired.limit_length()*3.2,dt*6.4)
			pos+=vel*dt
			pos=pos.clamp(Vector3(6.34,-2.85,-7.),Vector3(15.,7.,-.91))
			pos=ANCHOR+(pos-ANCHOR).limit_length(TETHER)
			var hit:=pos+Vector3.UP*.1
			if breach>=0 and not m.trip and hit.distance_to(patch(breach))<2.32:
				var focused:bool=cmd.size()>7 and cmd[7] and _on_target(pos,cmd[1],cmd[2])
				if focused or cmd[4]:
					m.fix=true
					vel*=exp(-dt*12.)
					staff+=1.
					if focused:
						precise=true
						var welding:=Hatch.task(damage.grade,repair/REPAIR_TIME)==Hatch.WELD
						m.heat=minf(1.,m.heat+dt*(1.85 if welding else .84))
						m.trip=m.heat>=1.
		else:
			var desired:Vector3=turn*Vector3(axis.x,0.,axis.y)*(5.7 if cmd[3] else 3.8)
			vel=vel.move_toward(desired,dt*24.)
			if systems.below(pos):
				m.pos=systems.walk(pos,vel*dt)
				m.vel=vel
				continue
			var bound:=3.74 if m.step!=2 else 3.48
			pos=(pos+vel*dt).clamp(Vector3(-3.64,.04,-3.49),Vector3(bound,.04,6.85))
			for box in [Rect2(-3.96,-1.42,3.56,2.08),Rect2(3.09,1.49,1.5,4.25),Rect2(-2.1,5.48,4.2,2.)]:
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
		if precise and Hatch.task(damage.grade,repair/REPAIR_TIME)!=Hatch.PROOF: rate*=3.
		repair=minf(REPAIR_TIME,repair+dt*sqrt(staff)*rate)
		if damage.warped and repair>=.96*REPAIR_TIME:
			damage.warped=false
			damage.loose=[0,2,3,5][(breach+roundi(damage.normal_speed))%4]
			return
		if repair>=REPAIR_TIME:
			damage.sealed|=1<<breach
			repairs+=1
			breach=-1
			for member in members.values(): member.fix=false

static func pos_to_plane(pos:Vector3)->Vector2:
	return Vector2(pos.x,pos.z)

func _fly(dt:float,axis:Vector2,brake:bool,throttle:float):
	drive=Drive.CRUISE
	var target:=28.
	if brake:
		drive=Drive.BRAKE
		target=0.
	elif throttle<-.5:
		drive=Drive.REVERSE
		target=-14.
	elif throttle>.5 and not systems.down(0) and not systems.down(1):
		drive=Drive.BOOST
		target=52.
	if systems.down(1): target=minf(16.,target)
	speed=move_toward(speed,target,dt*(68. if brake or speed>target else 32.))
	distance=maxf(0.,distance+speed*dt)
	if distance==0. and speed<0.: speed=0.

	var prev:=offset
	var bursting:=_dash_left>0.
	if bursting:
		var step:=minf(dt,_dash_left)
		offset+=_dash_dir*(DASH_RANGE*step/DASH_TIME)
		_dash_left-=step
	else:
		var desired:=Vector2(axis.x,-axis.y)*20.
		drift=drift.move_toward(desired,dt*(115. if desired.is_zero_approx() else 88.))
		offset+=drift*dt
	offset=offset.clamp(-LIMIT,LIMIT)
	drift=(offset-prev)/dt
	if bursting and _dash_left==0.: drift=Vector2.ZERO
	for stone in course:
		if absf(stone.z-distance)>18.: continue
		var delta:=Vector3(offset.x-stone.x,offset.y-stone.y,distance-stone.z)
		if delta.length_squared()<pow(RADIUS+stone.w,2.):
			# Project the contact onto the three longitudinal service stations.
			var normal:=delta.normalized()
			breach=0 if normal.z<-.74 else (2 if normal.z>.35 else 1)
			var lateral:=(offset-prev)/dt
			var closing:=maxf(0.,-Vector3(lateral.x,lateral.y,speed).dot(normal))
			damage.normal_speed=closing
			damage.grade=Hatch.DENT if closing<14. else (Hatch.PUNCTURE if closing>=36. else Hatch.SPLIT)
			damage.sealed &= ~(1<<breach)
			damage.warped=closing>=48.
			damage.loose=-1
			damage.reseat=0.
			if damage.grade!=Hatch.DENT:
				systems.impact(breach,damage.grade==Hatch.PUNCTURE,roundi(closing+stone.w))
			repair=0.
			# Clear the impact on the side we were travelling towards.
			distance=stone.z+(-20. if speed<0. else 20.)
			_release_helm()
			_impact_fx()
			return
	if distance>=LENGTH:
		distance=LENGTH
		entrance=0.
		_release_helm()

func _impact_fx():
	_shake=[.26,.51,.73][damage.grade]
	_refresh=0.
	if damage.grade!=Hatch.DENT: debris.restart()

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
	if m.step<2: return
	var start:=ANCHOR if m.step==3 else Vector3(3.64,1.,4.68)
	var tip:Vector3=actors[id].position+Vector3.UP*(.33 if m.step==3 else 1.07)
	var slack:=clampf(1.-start.distance_to(tip)/TETHER,.03,1.)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev:=start
	for i in range(1,17):
		var u:=i/16.
		var p:=start.lerp(tip,u)+Vector3(.32,-.4,.08)*sin(u*PI)*slack
		var axis:=(p-prev).normalized()
		var a:=axis.cross(Vector3.FORWARD)
		if a.length()<.05: a=axis.cross(Vector3.RIGHT)
		a=a.normalized()*.018
		var b:=axis.cross(a)
		for j in 5:
			var r:=a*cos(j*TAU/5.)+b*sin(j*TAU/5.)
			var s:=a*cos((j+1)*TAU/5.)+b*sin((j+1)*TAU/5.)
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
	if _last_step!=local.step:
		_last_step=local.step
		if vacuum:
			yaw=PI*.5
			pitch=-.57
		elif local.step==0:
			yaw=0.
			pitch=0.
		_refresh=0.
		_view_pos=local.pos
	if _was_pilot!=flying:
		_was_pilot=flying
		_stick=Vector2.ZERO
		_refresh=0.
		yaw=0.
		pitch=-.23 if breach>=0 else -.11
	if _lower!=systems.below(local.pos):
		_lower=not _lower
		_view_pos=local.pos
		yaw=0.
		pitch=-.04
		_refresh=0.
	deck.update_deck(systems,dt,_lower and entrance<0.,_refresh<=0.)
	if _refresh<=0.:
		_refresh=.06 if _lower else (.08 if flying or vacuum else .24)
		for panel in panels:
			if _lower: break
			if panel.kind=="radar" or (panel.kind=="order" and not flying and not vacuum) or (panel.kind=="lock" and not vacuum and not flying) or (vacuum and panel.kind not in ["order","lock"]):
				panel.refresh()
	var working:=false
	for id in members:
		if not actors.has(id): continue
		var m:Dictionary=members[id]
		var actor=actors[id]
		packs[id].visible=m.step>0
		if systems.below(actor.position)!=systems.below(m.pos): actor.position=m.pos
		actor.visible=_lower==systems.below(m.pos)
		actor.position=actor.position.lerp(m.pos,1.-exp(-dt*22.))
		actor.visual.rotation.y=m.yaw
		if id!=uid:
			actor.velocity=m.vel
			actor._update_visual(dt,m.vel.normalized(),m.vel.length(),false)
		_wire(id,m)
		working=working or m.fix
	ship.rig.get_node("Vacuum").visible=local.step==0
	visor.set_shader_parameter("suit",1. if local.step>0 else 0.)
	tool.visible=vacuum
	sight.visible=vacuum and breach>=0 and local.pos.distance_to(patch(breach))<2.52
	if sight.visible: sight.queue_redraw()
	var fastener:=plate.update_plate(breach,damage.grade,repair/REPAIR_TIME,sight.visible and _on_target(local.pos,yaw,pitch),damage.loose,damage.reseat)
	var welding:=working and Hatch.task(damage.grade,repair/REPAIR_TIME)==Hatch.WELD
	flare.emitting=welding
	light.visible=welding
	if welding:
		flare.position=fastener
		light.position=flare.position
		light.light_energy=2.5+sin(Time.get_ticks_msec()*.066)*1.6
	_damage_lights()
	if entrance<0.: space.belt.visible=not _lower
	space.update_world(distance,offset,speed,dt)
	if entrance>=0.:
		for a in actors.values(): a.hide()
		ship.hide()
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
	if flying:
		eye=Space.HELM_EYE
		pitch=-.21
		yaw=0.
	var j:=Time.get_ticks_msec()*.063
	cam.position=eye+Vector3(sin(j),cos(j*1.6),0.)*_shake*.24
	cam.rotation=Vector3(pitch,yaw,_shake*.059*sin(j))
	if vacuum and local.fix and cam.is_position_in_frustum(fastener):
		var aim:=cam.to_local(fastener)-tool.position
		tool.basis=Basis.looking_at(aim,Vector3.UP)
		tool.scale=Vector3(1.,1.,maxf(.04,aim.length()/.656))
	else:
		tool.basis=Basis.from_euler(Vector3(.17,.24,0.))
	shutter.color=Color(1.,.12,.025,_shake*.45)


func _exit_tree():
	if not Network.arriving:
		SnowTerrain.cancel_surface()
