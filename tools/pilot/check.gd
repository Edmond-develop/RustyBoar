extends SceneTree
# Automated interaction and collision checks with real player scenes.
class Mountain extends Node:
	var clock:=0.
	func now(): return clock
	func say(_line): pass

var failed := 0
var net
var scene
var p
var buddy
func _initialize():
	run.call_deferred()

func verify(ok,label):
	if not ok: failed+=1
	print("OK " if ok else "FAIL ",label)

func box(pos,size):
	var body=StaticBody3D.new()
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=size
	body.add_child(col)
	body.position=pos
	scene.add_child(body)
	return body

func player(id,pos):
	var d=load("res://scenes/player/player.tscn").instantiate()
	d.name=str(id)
	if id!=1: d.set_meta("bot_id",id)
	d.position=pos
	scene.add_child(d)
	return d

func install(kind,who,slot):
	var manager=p._limb_manager()
	manager.spawn(buddy.peer_id,kind,Vector3.ZERO,1)
	var part=p.held_limb
	var start=p.position
	verify(part and p._repair_candidate()==who,kind+" recipient")
	Input.action_press("interact")
	for i in 25: await physics_frame
	verify(p.act_mode==1 and p.act_kind==slot,kind+" -> "+slot)
	Input.action_release("interact")
	for i in 3: await physics_frame
	verify(p.act_mode==0 and p.held_limb==part and not who.has_limb(slot),"cancel")
	Input.action_press("interact")
	for i in 216:
		await physics_frame
		if i==108 and who==p:
			var wrist=p.suit.torso.to_local(p.suit.hand_xform(1).origin)
			verify(wrist.z < -.21 and p.suit._wrench_slide.visible, "socket tool clears chest")
	Input.action_release("interact")
	for i in 4: await physics_frame
	verify(who.has_limb(slot) and p.held_limb==null and not is_instance_valid(part),"installed "+slot)
	if who==p: verify(start.distance_to(p.position)<.2,"self repair stationary")

func run():
	net=root.get_node("Network")
	scene=Node3D.new()
	root.add_child(scene)
	current_scene=scene
	box(Vector3(0,-.5,0),Vector3(32,1,32))
	p=player(1,Vector3(0,.01,0))
	buddy=player(1001,Vector3(0,.01,-5))
	for i in 10: await physics_frame
	p._set_limbs_net(14)
	await install("arm_r",p,"arm_l")
	verify(p.suit.sleeve("arm_l").get_shader_parameter("base_color")==buddy.player_color,"donor enamel")
	buddy.position=Vector3(0,0,-1.05)
	buddy._set_limbs_net(7)
	await install("leg_r",buddy,"leg_r")
	var third=player(1002,Vector3(7,.01,0))
	buddy._set_limbs_net(13)
	p._limb_manager().spawn(1002,"arm_l",Vector3.ZERO,1)
	Input.action_press("interact")
	for i in 219: await physics_frame
	Input.action_release("interact")
	verify(buddy.has_limb("arm_r") and not p.held_limb,"third-party donor")
	third.queue_free()
	p.position=Vector3.ZERO
	buddy.position=Vector3(0,0,-4)
	buddy._invuln_timer=0.
	p.camera_pivot.rotation=Vector3.ZERO
	p.visual.rotation=Vector3.ZERO
	for i in 12: await physics_frame
	var wall=box(Vector3(0,1.3,-1.5),Vector3(3,3,.2))
	for i in 2: await physics_frame
	Input.action_press("reactor")
	for i in 30: await physics_frame
	verify(abs(p.health-90)<.01 and buddy.health==100 and abs(p.emitter.endpoint.z+1.4)<.02,"wall blocks beam, 0.5s drain")
	Input.action_release("reactor")
	wall.queue_free()
	for i in 4: await physics_frame
	verify(not p.emitter.firing and abs(p.health-90)<.01,"release")
	buddy.health=100
	Input.action_press("reactor")
	for i in 30: await physics_frame
	Input.action_release("reactor")
	print("Target health ",buddy.health," cost ",100-p.health)
	verify(abs(buddy.health-60)<.1,"80 damage/s")
	for i in 4: await physics_frame
	buddy.queue_free()
	# Only locally controlled victims are damaged by a replicated aim.
	var echo=player(1004,Vector3(0,0,-3))
	echo.is_local=false
	echo.set_physics_process(false)
	echo.visual.rotation.y=PI
	p._invuln_timer=0.
	var before_echo=p.health
	echo.emitter.receive(echo.emitter.source().direction_to(p.global_position+Vector3.UP))
	for i in 12: echo.emitter.step(1./60.,false)
	verify(not echo.emitter.firing and p.health<before_echo and echo.health==100.,"remote aim expires")
	echo.queue_free()
	p.input_blocked=true
	Input.action_press("reactor")
	for i in 4: await physics_frame
	verify(not p.emitter.firing,"menus suppress fire")
	Input.action_release("reactor")
	p.input_blocked=false
	p.health=p.max_health
	Input.action_press("reactor")
	for i in 299: await physics_frame
	verify(not p.is_dead and p.health<.34,"299/300")
	await physics_frame
	verify(p.health==0 and p.is_dead,"5 seconds to empty")
	for i in 12: await physics_frame
	p.respawn()
	await physics_frame
	verify(p.health==100 and not p.emitter.firing,"held through respawn")
	Input.action_release("reactor")
	await physics_frame
	var robot=load("res://scenes/world/snow_robot.gd").new()
	robot.position=Vector3(0,0,-6)
	scene.add_child(robot)
	robot._set_state(robot.S.CHASE,0,0)
	robot.set_physics_process(false)
	p.camera_pivot.rotation=Vector3(-.092,0,0)
	for i in 10: await physics_frame
	Input.action_press("reactor")
	for i in 3: await physics_frame
	Input.action_release("reactor")
	verify(not robot.alive(),"snow robot")
	robot.queue_free()
	var cargo=load("res://scenes/props/parcel.tscn").instantiate()
	cargo.position=p.position+Vector3(0,.35,-.65)
	scene.add_child(cargo)
	cargo.request_pickup(1)
	for i in 10: await physics_frame
	Input.action_press("throw")
	for i in 27: await physics_frame
	Input.action_release("throw")
	for i in 6: await physics_frame
	verify(not p.held_parcel and p.suit._throw_t>0. and cargo.linear_velocity.length()>2.,"charged parcel throw")
	cargo.queue_free()
	p._set_limbs_net(3)
	Input.action_press("move_forward")
	for i in 90: await physics_frame
	verify(p.position.z < -.5 and p.suit.pelvis.position.y < .45 and p.suit.hand_point(0).is_finite(),"crawl")
	p._set_limbs_net(14)
	p.ice_mask=2
	verify(not p.can_swing(0) and not p.can_swing(1),"frozen and missing arms cannot grip")
	p.ice_mask=0
	var face=load("res://scenes/world/mountain_face.gd").new()
	scene.add_child(face)
	face._bn.append(FastNoiseLite.new())
	face.mtn=Mountain.new()
	scene.add_child(face.mtn)
	var spires=load("res://scenes/world/mountain_spires.gd").new()
	scene.add_child(spires)
	spires.mtn=face.mtn
	spires.surfs.append({"kind":"wall","top":20.,"c":Vector3.ZERO,"n":Vector3.BACK,"t":Vector3.RIGHT,"icy":false})
	spires._chips=GPUParticles3D.new()
	spires.add_child(spires._chips)
	for arm in 2:
		p._set_limbs_net(12 | (1<<arm))
		var key="use_item" if arm==0 else "use_alt"
		Input.action_press(key)
		var y=face.M.pitch_base(0)+1.
		var data={"ax":face._grips(p,y),"k":0,"x":0.0,"y":y,"swt":0.,"sw":-1,"tgt":0.,"last":arm}
		verify(is_nan(data.ax[1-arm]) and spires._holding(p,arm) and not spires._holding(p,1-arm),"only working axe")
		var before=p.stamina
		for i in 50: face.drive(p,3,i/60.,data,1./60.)
		verify(data.y>y+.24 and p.stamina<before and is_nan(data.ax[1-arm]),"solo climb "+key)
		for i in 30:
			if int(data.sw)<0: break
			Input.action_release("move_forward")
			face.drive(p,3,1.,data,1./60.)
		face.mtn.clock=6.+face.GUST_WARN+.7
		Input.action_press("quiet")
		verify(not face._hazards(p,data,[false,false],1./60.,false) and data.hold,"braced against gust")
		Input.action_release("quiet")
		verify(face._hazards(p,data,[false,false],1./60.,false),"unprotected gust")
		face.mtn.clock=0.
		Input.action_press("move_forward")
		p.position=Vector3(0,0,.45)
		var spike={"s":0,"a":0.,"last_a":0.,"ax":[NAN,NAN],"sw":-1,"swt":0.,"tgt":0.,"one_t":0.,"jolt":0.,"from":p.position,"contacts":[Vector3.INF,Vector3.INF]}
		spike.ax[arm]=2.05
		for i in 62: spires.drive(p,8,i/60.,spike,1./60.)
		verify(spike.ax[arm]>2.4 and is_nan(spike.ax[1-arm]) and p.position.y>.22,"spire climb "+key)
		Input.action_release(key)
	Input.action_release("move_forward")
	scene.process_mode=Node.PROCESS_MODE_DISABLED
	for i in 135: await physics_frame
	print("Failures ",failed)
	quit(failed)
