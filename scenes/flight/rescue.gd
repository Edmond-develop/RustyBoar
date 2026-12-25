extends RefCounted
## Only the server advances the launch and recovery sequence.
enum Mode { PARKED, BOARD, FLIGHT, GRIP, ALIGN, EXIT }
const SFX:=preload("res://scripts/sfx.gd")
const DOCK:=Vector3(7.55,4.1,-4.7)
const EYE:=Vector3(0.,1.526,.215)
const GRIP:=Vector3(0.,.77,-2.14)
const LADDER:=Vector3(1.87,1.19,.28)
var mode:=Mode.PARKED
var elapsed:=0.
var origin:=Vector3.ZERO
var heading:=Vector3.FORWARD
var third:=false
var last:=Mode.PARKED
var canopy:Node3D
var jaws:=[]
var tug:Node3D
var seated:Node3D
var cockpit
const BURN_TIME:=1.68
const RECHARGE:=6.
const MIN_CHARGE:=.32
const TRIM_DECEL:=35.
enum ControlKey { BOOST, TRIM, LATCH }
var charge:=1.
var boost:=false
var trim:=false
var braking:=false
var panel_mode:=false
var focus:=0.
var approach:=0.
var entry_view:=Vector2.ZERO
var lamps:Array[MeshInstance3D]=[]
var keys:Array[Node3D]=[]
var flames:Array[MeshInstance3D]=[]
var exhaust:OmniLight3D
var hum:AudioStreamPlayer3D
var last_boost:=false
var last_trim:=false
var spool:=0.
var key_travel:=[0.,0.]

func _glass(vertices:PackedVector3Array,glass:Material):
	var pane:=MeshInstance3D.new()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,3]:
		st.add_vertex(vertices[i])
	st.generate_normals()
	pane.mesh=st.commit()
	pane.material_override=glass
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canopy.add_child(pane)

func assemble(rig:Node3D):
	tug=rig.get_node("Tug")
	for part in ["Seat","Canopy","BurnKey","TrimKey"]:
		rig.get_node(part).reparent(tug,false)
	for i in 2:
		var key:Node3D=tug.get_node("BurnKey" if i==0 else "TrimKey")
		key.position=Vector3(-.399 if i==0 else .399,1.044,-.372)
		keys.append(key)
	canopy=tug.get_node("Canopy")
	var glass:=StandardMaterial3D.new()
	glass.albedo_color=Color(.084,.212,.314,.063)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.roughness=.24
	glass.metallic_specular=.13
	_glass([Vector3(-.579,1.891,-.777),Vector3(.579,1.891,-.777),Vector3(.761,1.053,-1.114),Vector3(-.761,1.053,-1.114)],glass)
	_glass([Vector3(-.579,1.891,-.777),Vector3(.579,1.891,-.777),Vector3(.584,1.951,.423),Vector3(-.584,1.951,.423)],glass)
	for side in [-1,1]:
		_glass([Vector3(side*.739,.947,.613),Vector3(side*.584,1.951,.423),Vector3(side*.579,1.891,-.777),Vector3(side*.761,1.053,-1.114)],glass)
		rig.get_parent()._stencil(tug,"SAR   /   02",Vector3(side*.87,.881,-.03),side*PI*.5,.0019)
	var arm:Node3D=rig.get_node("Grab")
	arm.reparent(tug,false)
	jaws.append(arm)
	var second:=arm.duplicate() as Node3D
	tug.add_child(second)
	second.scale.x=-1.
	jaws.append(second)
	_jaws(0.)

func _jaws(amount:float):
	for i in 2:
		var side:=1.-i*2.
		jaws[i].position=Vector3(side*(.691-.095*amount),.49,-.47)
		jaws[i].rotation.y=side*lerpf(-.23,.025,amount)

func setup(f):
	var rig:Node3D=f.ship.rig
	assemble(rig)
	seated=rig.get_node("Vacuum").duplicate()
	tug.add_child(seated)
	seated.rotation=Vector3.ZERO
	seated.scale=Vector3.ONE*.78
	seated.position=Vector3(0.,.186,-.094)
	for s in [-1,1]:
		seated.get_node("Arm"+str(s)).rotation.x=1.38
		seated.get_node("Leg"+str(s)).rotation.x=1.52
	cockpit=f.Screen.mount(f,"tug",Vector3(0.,1.082,-.771),1.04,.36)
	cockpit.cursor=Vector2(615.,249.)
	cockpit.glass_mesh.rotation.x=-.427
	cockpit.glass_mesh.reparent(tug,false)
	f.panels.append(cockpit)
	_engines(f)
	for i in 6:
		var light:=MeshInstance3D.new()
		var lens:=BoxMesh.new()
		lens.size=Vector3(.044,.008,.016)
		var led:=StandardMaterial3D.new()
		led.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		led.albedo_color=Color("#16ccff") if i<3 else (Color("#42ffac") if i==4 else Color("#ff8a17"))
		led.emission_enabled=true
		led.emission=led.albedo_color
		led.emission_energy_multiplier=3.
		lens.material=led
		light.mesh=lens
		light.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.position=Vector3(-.18+i*.062 if i<3 else .056+(i-3)*.062,1.808,-.621)
		canopy.add_child(light)
		lamps.append(light)

func _engines(f):
	var plasma:=ShaderMaterial.new()
	plasma.shader=preload("res://scenes/flight/rescue_plume.gdshader")
	plasma.set_shader_parameter("noise_tex",preload("res://assets/expedition/weather.png"))
	for i in 3:
		var jet:=MeshInstance3D.new()
		var cone:=CylinderMesh.new()
		cone.top_radius=1.
		cone.bottom_radius=.027
		cone.height=1.
		cone.material=plasma
		jet.mesh=cone
		jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.rotation.x=-PI*.5
		jet.position=Vector3((i-1)*1.194,.324 if i==1 else .226,0.)
		tug.add_child(jet)
		flames.append(jet)
	exhaust=OmniLight3D.new()
	exhaust.light_color=Color(.079,.531,1.)
	exhaust.omni_range=3.74
	exhaust.position=Vector3(.0,.32,2.739)
	tug.add_child(exhaust)
	var fill:=OmniLight3D.new()
	fill.position=Vector3(0.,1.494,-.244)
	fill.omni_range=1.272
	fill.light_color=Color("#b2d8ff")
	fill.light_energy=.403
	fill.light_specular=.18
	tug.add_child(fill)
	var rim:=OmniLight3D.new()
	rim.position=Vector3(3.12,2.72,2.31)
	rim.omni_range=6.
	rim.light_color=Color("#bcd9ff")
	rim.light_energy=3.6
	rim.light_specular=.48
	tug.add_child(rim)
	hum=SFX.loop(tug,"whirr",-24.,16.)

func _drive_effects(f,dt:float):
	if boost!=last_boost or trim!=last_trim:
		SFX.play(f,tug.position,"puff" if boost else "click",-4.,.71 if boost else 1.1)
	last_boost=boost
	last_trim=trim
	for i in 3: lamps[i].visible=charge>i/3.
	lamps[3].visible=boost
	lamps[4].visible=f.passenger!=0 or (mode==Mode.FLIGHT and can_grip(f))
	lamps[5].visible=trim or braking or f.lost_id()!=0
	focus=move_toward(focus,1. if panel_mode else 0.,dt*4.)
	var rpm:=clampf(f.tug_vel.length()/16.,0.,1.)
	var power:=0.
	if mode in [Mode.FLIGHT,Mode.GRIP,Mode.ALIGN]:
		power=1. if boost else .113+.54*rpm
	spool=lerpf(spool,power,1.-exp(-dt*12.))
	for j in 2:
		var active:=boost if j==0 else (trim or braking)
		key_travel[j]=move_toward(key_travel[j],1. if active else 0.,dt*10.)
		keys[j].position.y=1.044-.023*key_travel[j]
	if spool>.02 and not hum.playing: hum.play()
	elif spool<.01 and hum.playing: hum.stop()
	hum.pitch_scale=.62+spool*.84
	hum.volume_db=-27.+spool*14.
	exhaust.light_energy=spool*4.
	for i in 3:
		var jet:=flames[i]
		jet.visible=spool>.014
		var strength:=spool*(1.+.037*sin(Time.get_ticks_msec()*.064+i))
		var length:=maxf(.012,(3.18 if i==1 else 1.34)*strength)
		var r:=(.346 if i==1 else .132)*(.68+.32*spool)
		jet.scale=Vector3(r,length,r)
		jet.position.z=(2.332 if i==1 else 2.152)+length*.5


# Keep the two-player flight snapshot below the ENet MTU.
func snapshot()->Vector4:
	var flags:=int(boost) | (int(trim)<<1) | (int(braking)<<2)
	return Vector4(mode,elapsed,charge,flags)

func apply_snapshot(state:Vector4):
	mode=int(state.x) as Mode
	elapsed=state.y
	charge=state.z
	var flags:=int(state.w)
	boost=(flags&1)!=0
	trim=(flags&2)!=0
	braking=(flags&4)!=0

func reset():
	boost=false
	trim=false
	braking=false
	charge=1.
	panel_mode=false
	mode=Mode.PARKED
	elapsed=0.

func begin(f,id:int):
	var m:Dictionary=f.members[id]
	if mode!=Mode.PARKED or m.lost or m.step!=3 or m.pos.distance_to(f.DOCK+LADDER)>2.24: return
	f.rescuer=id
	m.fix=false
	m.vel=Vector3.ZERO
	origin=m.pos
	mode=Mode.BOARD
	elapsed=0.

func can_dock(f)->bool:
	return f.tug_pos.distance_to(f.DOCK)<3.15 and f.tug_vel.length()<3. and f.occupant==0 and not f.chamber.owner

func can_grip(f)->bool:
	var victim:int=f.lost_id()
	if not victim or f.passenger: return false
	var m:Dictionary=f.members[victim]
	var socket:Vector3=f.tug_pos+Basis.looking_at(f.tug_aim,Vector3.UP)*GRIP
	return socket.distance_to(m.pos)<1.86 and (f.tug_vel-m.vel).length()<5.4

func can_boost(f)->bool:
	var victim:int=f.lost_id()
	return not f.passenger and charge>=MIN_CHARGE and (not victim or f.tug_pos.distance_to(f.members[victim].pos)>=5.)

func control(f,id:int,key:int):
	if not id or id!=f.rescuer or mode!=Mode.FLIGHT: return
	match key:
		ControlKey.BOOST:
			if boost: boost=false
			elif can_boost(f):
				boost=true
				trim=false
		ControlKey.TRIM:
			trim=not trim
			boost=false
		ControlKey.LATCH:
			if not f.lost_id() or f.passenger or can_grip(f): action(f)

func action(f):
	if mode!=Mode.FLIGHT: return
	if can_grip(f):
		f.passenger=f.lost_id()
		mode=Mode.GRIP
		origin=f.members[f.passenger].pos
	elif can_dock(f):
		mode=Mode.ALIGN
		origin=f.tug_pos
		heading=f.tug_aim
	else: return
	boost=false
	trim=false
	braking=false
	elapsed=0.
	f.tug_vel=Vector3.ZERO

# Reserve braking distance for a head-on approach, even if the burn just ended.
func _approaching(f,id:int)->bool:
	if not id or f.passenger or trim: return false
	var target:Dictionary=f.members[id]
	var separation:Vector3=target.pos-f.tug_pos
	var closing:float=(f.tug_vel-target.vel).dot(separation.normalized())
	return closing>5. and separation.normalized().dot(f.tug_aim)>.93 and separation.length()<3.8+closing*closing/(2.*TRIM_DECEL)

func tick(f,dt:float,aim:Vector3,thrust:Vector3,precision:bool):
	var m:Dictionary=f.members[f.rescuer]
	elapsed+=dt
	match mode:
		Mode.BOARD:
			var top:Vector3=f.DOCK+Vector3(.32,2.38,.1)
			m.pos=origin.lerp(top,smoothstep(.25,1.24,elapsed)).lerp(f.DOCK+EYE-Vector3.UP*.14,smoothstep(1.24,2.17,elapsed))
			if elapsed>2.86:
				mode=Mode.FLIGHT
				elapsed=0.
		Mode.FLIGHT:
			var turn:=Basis.looking_at(f.tug_aim,Vector3.UP).slerp(Basis.looking_at(aim,Vector3.UP),1.-exp(-dt*16.))
			f.tug_aim=-turn.z
			if absf(f.tug_aim.y)>.999: f.tug_aim=aim
			braking=precision
			var id:int=f.lost_id()
			if _approaching(f,id):
				trim=true
				boost=false
			if precision or f.passenger: boost=false
			if boost:
				charge=maxf(0.,charge-dt/BURN_TIME)
				if charge<=0.: boost=false
			else:
				charge=minf(1.,charge+dt/RECHARGE)
			var wanted:=thrust*(10. if f.passenger else 16.)
			var acceleration:=12. if f.passenger else 18.
			if boost:
				wanted=f.tug_aim*32.
				acceleration=39.
			elif trim or precision:
				wanted=thrust*(2.36 if trim else 4.)
				acceleration=TRIM_DECEL
				if trim and id and not f.passenger and f.tug_pos.distance_to(f.members[id].pos)<18.:
					wanted+=f.members[id].vel
			f.tug_vel=f.tug_vel.move_toward(wanted,dt*acceleration)
			f.tug_pos+=f.tug_vel*dt
			if f.tug_pos.x<f.DOCK.x:
				f.tug_pos.x=f.DOCK.x
				f.tug_vel.x=maxf(0.,f.tug_vel.x)
			if f.tug_pos.z>-.86 and f.tug_pos.x<9.5 and f.tug_pos.y<4.2 and f.tug_pos.y> -1.6:
				f.tug_pos.z=-.86
				f.tug_vel.z=minf(0.,f.tug_vel.z)
		Mode.GRIP:
			if elapsed>1.16: mode=Mode.FLIGHT
		Mode.ALIGN:
			var k:=smoothstep(0.,2.34,elapsed)
			f.tug_pos=origin.lerp(f.DOCK,k)+Vector3.RIGHT*sin(k*PI)*.57
			f.tug_aim=Basis.looking_at(heading,Vector3.UP).slerp(Basis.IDENTITY,k)*Vector3.FORWARD
			if elapsed>2.64:
				mode=Mode.EXIT
				elapsed=0.
				if f.passenger:
					var returning:int=f.passenger
					f.passenger=0
					f.members[returning].lost=false
					f._cycle(returning,true)
		Mode.EXIT:
			m.pos=(f.DOCK+EYE-Vector3.UP*.14).lerp(f.DOCK+Vector3(.32,2.38,.1),smoothstep(.59,1.43,elapsed)).lerp(f.DOCK+LADDER,smoothstep(1.43,2.42,elapsed))
			if elapsed>2.66:
				m.vel=Vector3.ZERO
				f._park()
				return
	if mode in [Mode.FLIGHT,Mode.GRIP,Mode.ALIGN]:
		m.pos=f.tug_pos+Basis.looking_at(f.tug_aim,Vector3.UP)*EYE-Vector3.UP*.14
		m.vel=f.tug_vel
	if f.passenger:
		var victim:Dictionary=f.members[f.passenger]
		var socket:Vector3=f.tug_pos+Basis.looking_at(f.tug_aim,Vector3.UP)*GRIP
		socket.x=maxf(6.53,socket.x)
		victim.pos=origin.lerp(socket,smoothstep(0.,.92,elapsed)) if mode==Mode.GRIP else socket
		victim.vel=f.tug_vel

func update(f,dt:float):
	if last!=mode:
		panel_mode=false
		SFX.play(f,tug.position,"slide" if mode in [Mode.BOARD,Mode.EXIT] else "latch",0.,.83)
		if mode==Mode.BOARD:
			third=false
			entry_view=Vector2(f.yaw,f.pitch)
		if mode==Mode.FLIGHT and last==Mode.BOARD and f.rescuer==f.uid:
			f.yaw=0.
			f.pitch=0.
		last=mode
	var k:=0.
	if mode==Mode.BOARD: k=smoothstep(.0,.83,elapsed)*(1.-smoothstep(2.07,2.83,elapsed))
	if mode==Mode.EXIT: k=smoothstep(.0,.64,elapsed)*(1.-smoothstep(1.87,2.58,elapsed))
	canopy.position=Vector3(0.,.425*smoothstep(0.,.52,k),2.02*smoothstep(.22,1.,k))
	seated.visible=f.rescuer!=0 and (third or f.rescuer!=f.uid) and mode not in [Mode.BOARD,Mode.EXIT]
	var clamp_k:=smoothstep(.46,1.14,elapsed) if mode==Mode.GRIP else (1. if f.passenger else 0.)
	_jaws(clamp_k)
	tug.position=tug.position.lerp(f.tug_pos,1.-exp(-dt*21.))
	tug.basis=tug.basis.slerp(Basis.looking_at(f.tug_aim,Vector3.UP),1.-exp(-dt*17.))
	_drive_effects(f,dt)
	# Lean toward the windscreen to keep the grapple visible over the dashboard.
	var near_target:=0.
	if mode==Mode.FLIGHT and f.rescuer==f.uid:
		var id:int=f.lost_id()
		var target:Vector3=f.members[id].pos if id and not f.passenger else DOCK
		if id and not f.passenger or elapsed>1.:
			near_target=1.-smoothstep(4.,13.,f.tug_pos.distance_to(target))
	approach=lerpf(approach,near_target,1.-exp(-dt*9.))

func camera(f):
	var riding:=mode in [Mode.FLIGHT,Mode.GRIP,Mode.ALIGN]
	if not riding:
		f.yaw=0.
		var seated_view:=smoothstep(1.38,2.38,elapsed) if mode==Mode.BOARD else 1.-smoothstep(.0,1.2,elapsed)
		f.pitch=lerpf(-.48*sin(PI*clampf(elapsed/2.7,0.,1.)),-.22,seated_view)
		if mode==Mode.BOARD:
			var face_forward:=smoothstep(.0,1.42,elapsed)
			f.yaw=lerp_angle(entry_view.x,0.,face_forward)
			f.pitch=lerpf(entry_view.y,f.pitch,face_forward)
		f.cam.position=f.members[f.uid].pos+Vector3.UP*.14
		f.cam.rotation=Vector3(f.pitch,f.yaw,0.)
		return
	if mode==Mode.ALIGN:
		f.yaw=atan2(-f.tug_aim.x,-f.tug_aim.z)
		f.pitch=asin(f.tug_aim.y)
	if third:
		f.cam.fov=55.+spool*4.
		var eye:=tug.to_global(Vector3(4.72,3.63,5.03))
		if eye.x<6.45:
			eye.y+=1.36*(6.45-eye.x)
			eye.x=6.45
		f.cam.position=eye
		f.cam.look_at(tug.to_global(Vector3(0.,.59,-.613)))
	else:
		var zoom:=smoothstep(0.,1.,focus)
		var lens:=deg_to_rad(lerpf(38.+spool*2.7,18.,zoom))
		var fit:=maxf(1.,1.54/maxf(.86,f.get_viewport().get_visible_rect().size.aspect()))
		f.cam.fov=rad_to_deg(2.*atan(tan(lens)*fit))
		var lean:=approach*(1.-zoom)
		var eye:=EYE+Vector3(0.,.177,-.156)*lean
		f.cam.transform=tug.transform*Transform3D(Basis(Vector3.RIGHT,lerpf(-.22,-.427,zoom)-lean*.142),eye)
