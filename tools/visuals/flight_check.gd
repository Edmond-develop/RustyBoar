extends SceneTree
# Test the production menu, simulated inputs and command validation. Pass host / guest for a LAN run.
var game
var net
var problems:=0
func _initialize(): run.call_deferred()

func check(ok:bool,label:String):
	print("OK " if ok else "FAIL ",label)
	if not ok: problems+=1

func run():
	net=root.get_node("Network")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		await online(args[0]=="host")
		return
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await scene_changed
	current_scene._on_solo()
	await scene_changed
	game=current_scene
	game.preloading=true
	game.set_physics_process(false)
	check(not game.accepted and game.pilot==0,"standing inside the ship")
	var m:Dictionary=game.members[1]
	var start:Vector3=m.pos
	m.pos=game.RACK
	game.systems.update(game,.75)
	check(game.systems.shutter.rotation.y>2.5,"suit shutter opens")
	m.pos=start
	game.systems.update(game,.75)
	check(is_zero_approx(game.systems.shutter.rotation.y),"suit shutter closes")
	var press:=InputEventAction.new()
	press.action="interact"
	press.pressed=true
	game._unhandled_input(press)
	check(game.terminal and not game.accepted,"open without accepting")
	press.action="ui_right"
	game._unhandled_input(press)
	check(game.panels[0].page==1,"switch page")
	press.action="use_item"
	var d=game.panels[0]
	var pointer:Vector2=d.cursor
	for hit in [[Vector2(784,43),2],[Vector2(51,205),4],[Vector2(1358,46),3]]:
		d.cursor=hit[0]
		game._unhandled_input(press)
		check(game.terminal and not game.accepted and d.page==hit[1],"console tab "+str(hit[1]))
	d.cursor=Vector2(836,215)
	game._unhandled_input(press)
	check(d.brightness==2 and d.glass_mesh.mesh.material.get_shader_parameter("strength")>1.3,"console brightness")
	d.cursor=Vector2(632,288)
	game._unhandled_input(press)
	check(not d.grid and game.terminal,"toggle orbit grid")
	d.cursor=pointer
	game._unhandled_input(press)
	check(game.accepted and not game.terminal,"accept using pointer")
	game.interact(1)
	check(game.pilot==0,"no remote pilot claim")
	drive(Vector2.RIGHT,.44)
	drive(Vector2.UP,1.4)
	game.interact(1)
	check(game.pilot==1,"walk to helm and claim")
	game.drift=Vector2(16.,-16.)
	game.systems.update(game,.25)
	for stick in game.systems.sticks:
		check(stick.rotation.x>.14 and stick.rotation.z<-.14,"flight stick follows lateral thrust")
	game.drift=Vector2.ZERO
	game.systems.update(game,.5)
	check(game.systems.sticks[0].rotation.length()<.001,"recenter stick")
	drive(Vector2.ZERO,6.)
	check(game.breach==0 and game.pilot==0,"collision locks helm")
	drive(Vector2.ZERO,1.)
	var parked:float=game.distance
	game.interact(1)
	check(game.pilot==1 and game.speed==0.,"diagnostics available with thrust locked")
	game.interact(1)
	for i in 3:
		game.breach=i
		game.repair=0.
		m.pos=game.LOCK
		game.airlock(1,game.EVA.STOW)
		drive(Vector2.ZERO,1.15)
		check(m.step==2 and m.cable,"independent tether without exiting")
		game.airlock(1,game.EVA.STOW)
		m.pos=game.RACK
		game.interact(1)
		check(m.step==1,"suit")
		m.pos=game.LOCK
		game.airlock(1,game.EVA.STOW)
		drive(Vector2.ZERO,1.15)
		check(m.step==2,"tether")
		check(game.occupant==0,"cannot skip chamber")
		m.pos=game.GATE
		game.interact(1)
		drive(Vector2.ZERO,.45)
		drive(Vector2.RIGHT,.96)
		drive(Vector2.ZERO,.5)
		check(game.chamber.lift==0. and not game.occupant and m.pos.x>3.,"walk inside and seal")
		game.interact(1)
		drive(Vector2.ZERO,.16)
		check(game.occupant==1 and game.pressure()==1. and m.pos.x>2.9,"isolated chamber")
		drive(Vector2.ZERO,1.1)
		check(m.step==3 and m.vel.x>6. and game.pressure()==0.,"egress impulse")
		drive(Vector2.RIGHT,6.)
		check(m.pos.distance_to(game.ANCHOR)<=game.TETHER+.01,"cable limit")
		drive(Vector2.ZERO,.7,true)
		check(game.repair==0.,"cannot repair from a distance")
		m.pos=game.patch(i)+Vector3(1.63*game.damage.side,.32,0)
		m.vel=Vector3.ZERO
		drive(Vector2.ZERO,.25,true)
		check(game.repair==0.,"cannot work facing away")
		drive(Vector2.ZERO,4.,true,true)
		var retained:float=game.repair
		drive(Vector2.ZERO,.5)
		check(retained>2.9 and game.repair==retained and game.breach==i,"retain partial work")
		drive(Vector2.ZERO,12.,true,true)
		check(game.breach==-1 and game.distance==parked,"full repair")
		m.pos=game.EXIT
		game.interact(1)
		drive(Vector2.ZERO,5.7)
		leave_lock(1)
		m.pos=game.RACK
		game.interact(1)
		check(m.step==0 and not m.suit,"manual suit removal")
	check(game.repairs==3,"all sectors")
	m.pos=game.HELM
	game.interact(1)
	check(game.pilot==1 and not game.systems.healthy() and game.speed==0.,"emergency instruments")
	game.interact(1)
	test_rescue(m)
	restore_engine_bus()
	game.distance=0.
	game.field.setup(game.course)
	game.offset=Vector2.ZERO
	m.pos=game.HELM
	game.interact(1)
	await process_frame
	# Change lanes before each cluster, centre up before the last ring.
	var path:=[Vector2(12.,9.),Vector2(11.,-4.),Vector2(-10.,5.),Vector2(10.,7.),Vector2(-8.,-6.),Vector2(-13.,-11.),Vector2(8.,-5.),Vector2(-8.,5.),Vector2(-9.,-10.),Vector2.ZERO]
	for step in 4800:
		if game.entrance>=0. or game.breach>=0: break
		var goal:Vector2=path[clampi(int((game.distance-33.)/151.),0,9)]
		var axis:Vector2=(goal-game.offset-game.drift*.18)*Vector2(.6,-.6)
		drive(axis.limit_length(),1./60.)
	print("final distance ",game.distance," offset ",game.offset)
	check(game.entrance==0. and game.breach<0,"collision-free route possible")
	# Drain the impact audio and queued frees after the accelerated simulation.
	game.queue_free()
	await process_frame
	await create_timer(.24).timeout
	print("Flight failures ",problems)
	quit(problems)

func restore_engine_bus():
	var m:Dictionary=game.members[1]
	var e=game.systems
	check(e.down(0),"impact tripped machine room breaker")
	m.pos=e.POINTS[0]+Vector3.RIGHT*.91
	game.interact(1)
	check(e.state.held.has(1),"take replacement before descent")
	m.pos=Vector3(-2.675,e.LEVEL,5.85)
	m.vel=Vector3.ZERO
	for j in [0,1+e.state.fuse,1+e.state.fuse,0]:
		var v:Vector3=e.POINT[j]-m.pos-Vector3.UP*1.66
		game._service_press(1,atan2(-v.x,-v.z),asin(v.normalized().y))
	drive(Vector2.ZERO,1.)
	check(e.faults()==0,"bus isolated, replaced and tested")

func test_rescue(m:Dictionary):
	var friend:=m.duplicate(true)
	friend.pos=game.EXIT+Vector3.RIGHT*4.
	friend.step=3
	friend.suit=true
	friend.cable=true
	game.members[2]=friend
	m.pos=game.LOCK
	for tick in 105:
		game.commands[1]=[Vector2.ZERO,0.,0.,false,false,0.,Time.get_ticks_msec(),false,false,true]
		game.simulate(1./60.)
	check(friend.lost and game.lost_id()==2,"release cable")
	check(not game.rescuer,"no remote pilot")
	m.pos=game.RACK
	game.interact(1)
	m.pos=game.LOCK
	game.airlock(1,game.EVA.STOW)
	drive(Vector2.ZERO,1.1)
	m.pos=game.GATE
	game.airlock(1,game.EVA.LEAVE)
	drive(Vector2.ZERO,6.)
	check(m.step==3 and game.breach<0,"EVA without damage")
	m.pos=game.DOCK+game.Tug.LADDER
	game.interact(1)
	check(game.boat.mode==game.Tug.Mode.BOARD,"start boarding")
	drive(Vector2.ZERO,3.)
	check(game.rescuer==1 and m.pos.distance_to(game.DOCK)<1.5,"seated pilot")
	check(not game.boat.can_grip(game),"no long range capture")
	test_controls(friend)
	for trip in 2:
		for tick in 600:
			var delta:Vector3=(friend.pos if trip==0 else game.DOCK)-game.tug_pos
			var view:=delta.normalized()
			game.commands[1]=[Vector2(0,-.52 if delta.length()<4. else -1.),atan2(-view.x,-view.z),asin(view.y),delta.length()<6.,false,0.,Time.get_ticks_msec(),false]
			game.simulate(1./60.)
			if trip==0 and game.boat.can_grip(game): break
			if trip==1 and game.boat.can_dock(game): break
		press_pod("map")
		game.boat.cockpit.cursor=Vector2(1088,355)
		press_pod("use_item")
		# The headless simulation does not run the camera's per-frame mode transition.
		game.boat.panel_mode=false
		if trip==0:
			check(game.passenger==2,"panel capture on approach")
			drive(Vector2.ZERO,1.22)
			game.boat.control(game,1,game.Tug.ControlKey.BOOST)
			check(not game.boat.boost,"passenger interlock")
	drive(Vector2.ZERO,3.)
	check(game.occupant==2,"panel dock")
	drive(Vector2.ZERO,6.)
	check(not friend.lost and game.rescuer==0,"return crew")
	leave_lock(2)
	m.pos=game.EXIT
	game.interact(1)
	drive(Vector2.ZERO,5.8)
	leave_lock(1)
	game.members.erase(2)

func leave_lock(id:int):
	var m:Dictionary=game.members[id]
	check(m.step==1 and m.suit and game.chamber.owner==id and not game.chamber.open,"sealed return in suit")
	game.interact(id)
	for tick in 95:
		game.commands[id]=[Vector2.LEFT,0.,0.,false,false,0.,Time.get_ticks_msec()]
		game.simulate(1./60.)
	check(not game.chamber.owner and m.pos.x<2.31 and m.suit,"walk back to cabin")

func press_pod(action:StringName):
	var event:=InputEventAction.new()
	event.action=action
	event.pressed=true
	game._rescue_input(event)

func test_controls(friend:Dictionary):
	var pod=game.boat
	var target:Vector3=friend.pos
	var drift:Vector3=friend.vel
	friend.pos=game.DOCK+Vector3.FORWARD*120.
	friend.vel=Vector3.ZERO
	pod.control(game,2,game.Tug.ControlKey.BOOST)
	pod.control(game,1,game.Tug.ControlKey.LATCH)
	check(not pod.boost and pod.mode==game.Tug.Mode.FLIGHT,"pilot only and disabled latch")
	press_pod("map")
	pod.cockpit.cursor=Vector2(840,351)
	press_pod("use_item")
	check(pod.panel_mode and pod.trim,"panel trim button")
	press_pod("map")
	press_pod("use_item")
	for j in 60: pod.tick(game,1./60.,Vector3.FORWARD,Vector3.ZERO,false)
	check(pod.boost and not pod.trim and pod.charge<.5 and game.tug_vel.length()>31.,"boost thrust and charge")
	for j in 45: pod.tick(game,1./60.,Vector3.FORWARD,Vector3.ZERO,false)
	press_pod("use_item")
	check(not pod.boost and pod.charge<.03,"empty cell interlock")
	for j in 368: pod.tick(game,1./60.,Vector3.FORWARD,Vector3.ZERO,false)
	check(is_equal_approx(pod.charge,1.),"recharge")
	friend.pos=game.tug_pos+Vector3.FORWARD*28.
	press_pod("use_item")
	for j in 120: pod.tick(game,1./60.,Vector3.FORWARD,Vector3.ZERO,false)
	check(not pod.boost and pod.trim and game.tug_pos.z>friend.pos.z and game.tug_vel.length()<1.,"approach brake")
	friend.vel=Vector3(1.,.2,-.4)
	for j in 10: pod.tick(game,1./60.,Vector3.FORWARD,Vector3.ZERO,false)
	check(game.tug_vel.is_equal_approx(friend.vel),"trim matches drifting crew")
	press_pod("use_alt")
	check(not pod.trim,"exit trim")
	game.tug_pos=game.DOCK
	game.tug_vel=Vector3.ZERO
	pod.charge=1.
	friend.pos=target
	friend.vel=drift

func drive(axis:Vector2,seconds:float,working:=false,aim:=false):
	for j in roundi(60.*seconds):
		var view:=Vector3.FORWARD
		if aim and game.breach>=0: view=(game.target_point()-game.members[1].pos-Vector3.UP*.14).normalized()
		game.commands[1]=[axis,atan2(-view.x,-view.z),asin(view.y),false,working and game.members[1].step!=3,0.,Time.get_ticks_msec(),working and game.members[1].step==3]
		game.simulate(1./60.)

func online(host:bool):
	var port:=24594 if "alternate" in OS.get_cmdline_user_args() else 24593
	if host:
		check(net.host(port)==OK,"create host")
		while net.players.size()<2: await process_frame
		net.start_game()
	else:
		check(net.join("127.0.0.1",port)==OK,"join")
	await scene_changed
	game=current_scene
	var landing:bool="land" in OS.get_cmdline_user_args()
	game.preloading=not landing
	while not net.in_game: await process_frame
	check(game.members.size()==2,"two crew")
	var id:int=game.uid
	if host:
		while not game.accepted: await process_frame
		for other in game.members:
			if other!=1: game.members[other].pos=game.HELM
		while game.pilot==0: await process_frame
		check(game.pilot!=1,"remote pilot")
		game.members[1].pos=game.HELM
		game.interact(1)
		check(game.pilot!=1,"reject duplicate pilot")
		while game.breach<0: await process_frame
		for other in game.members:
			if other==1: continue
			var m:Dictionary=game.members[other]
			m.pos=game.RACK
			while m.step<1: await process_frame
			print("suited")
			m.pos=game.LOCK
			while m.step<2: await process_frame
			print("clipped")
			m.pos=game.GATE
			while m.step<3 or game.occupant: await process_frame
			print("outside")
			m.pos=game.patch(0)+Vector3(1.53*game.damage.side,.1,0.)
		while game.repair<.5: await process_frame
		check(game.breach==0 and game.pilot==0,"host receives remote repair")
		game.repair=game.REPAIR_TIME-.12
		while game.breach>=0: await process_frame
		game.members[1].pos=game.LOCK
		Input.action_press("rip")
		while not game.lost_id(): await process_frame
		Input.action_release("rip")
		var victim:int=game.lost_id()
		var crew:Dictionary=game.members[victim]
		var host_crew:Dictionary=game.members[1]
		host_crew.pos=game.RACK
		game.interact(1)
		host_crew.pos=game.LOCK
		game.airlock(1,game.EVA.STOW)
		while host_crew.step!=2: await process_frame
		host_crew.pos=game.GATE
		game.airlock(1,game.EVA.LEAVE)
		while game.occupant: await process_frame
		host_crew.pos=game.DOCK+game.Tug.LADDER
		game.interact(1)
		while game.boat.mode!=game.Tug.Mode.FLIGHT: await process_frame
		check(game.rescuer==1,"launch rescue")
		press_pod("use_item")
		await create_timer(.36).timeout
		check(game.boat.boost and game.boat.charge<.95,"pilot burn")
		press_pod("use_alt")
		await create_timer(.55).timeout
		press_pod("use_alt")
		for leg in 2:
			while true:
				var goal:Vector3=crew.pos if leg==0 else game.DOCK
				var delta:Vector3=goal-game.tug_pos
				if leg==0 and game.boat.can_grip(game): break
				if leg==1 and game.boat.can_dock(game): break
				var steer:Vector3=delta.normalized()
				game.yaw=atan2(-steer.x,-steer.z)
				game.pitch=asin(steer.y)
				if delta.length()<6.: Input.action_press("sprint")
				else: Input.action_release("sprint")
				Input.action_press("move_forward",.5 if delta.length()<4. else 1.)
				await process_frame
			Input.action_release("move_forward")
			game.interact(1)
			if leg==0:
				check(game.passenger==victim,"pick up crew")
				await create_timer(1.37).timeout
		Input.action_release("sprint")
		while crew.step!=1 or game.chamber.owner or game.rescuer: await process_frame
		check(game.rescuer==0 and game.occupant==0,"rescue complete")
		Input.action_press("shake_ice")
		while host_crew.pos.distance_to(game.EXIT)>1.3: await process_frame
		Input.action_release("shake_ice")
		game.interact(1)
		while game.occupant: await process_frame
		await process_frame
		await process_frame
		check(game.outside_count()==0 and host_crew.suit,"pilot reels back through lock")
		game.interact(1)
		while game.chamber.lift<.99: await process_frame
		game.yaw=PI*.5
		Input.action_press("move_forward")
		while game.chamber.owner==1: await process_frame
		Input.action_release("move_forward")
		crew.pos=game.systems.POINTS[0]+Vector3.RIGHT*.91
		crew.vel=Vector3.ZERO
		while not game.systems.state.held.has(victim): await process_frame
		crew.pos=Vector3(-2.675,game.systems.LEVEL,5.85)
		crew.vel=Vector3.ZERO
		while game.systems.faults(): await process_frame
		check(game.systems.faults()==0,"remote service operations accepted")
		await create_timer(.62).timeout
	else:
		game._request.rpc_id(1,true)
		while game.members[id].pos.distance_to(game.HELM)>1.: await process_frame
		game._request.rpc_id(1)
		while game.pilot!=id: await process_frame
		check(game.accepted,"accept and take helm on guest")
		while game.breach<0: await process_frame
		check(game.pilot==id and game.breach==0,"diagnostic helm replicated")
		game._request.rpc_id(1)
		while game.pilot: await process_frame
		for stage in [1,2,3]:
			await create_timer(.18).timeout
			if stage==2: game._airlock.rpc_id(1,game.EVA.STOW)
			elif stage==3: game._airlock.rpc_id(1,game.EVA.LEAVE)
			else: game._request.rpc_id(1)
			while game.members[id].step!=stage: await process_frame
		Input.action_press("use_item")
		while game.breach>=0:
			var view:Vector3=(game.target_point()-game.members[id].pos-Vector3.UP*.14).normalized()
			game.yaw=atan2(-view.x,-view.z)
			game.pitch=asin(view.y)
			await process_frame
		Input.action_release("use_item")
		check(game.repair>=game.REPAIR_TIME-.01,"repair replicated")
		while not game.members[id].lost: await process_frame
		check(game.lost_id()==id,"detachment replicated")
		var saw_burn:=false
		var saw_trim:=false
		while game.passenger!=id:
			saw_burn=saw_burn or (game.boat.boost and game.boat.charge<.99)
			saw_trim=saw_trim or (game.boat.trim and not game.boat.boost)
			await process_frame
		check(saw_burn and saw_trim,"remote burn, charge and trim")
		check(game.rescuer==1 and game.members[1].step==3,"capture and seated pilot replicated")
		while game.chamber.owner!=id: await process_frame
		check(game.members[id].suit and not game.members[id].lost,"rescued on guest")
		game._request.rpc_id(1)
		while game.chamber.lift<.99: await process_frame
		game.yaw=PI*.5
		Input.action_press("move_forward")
		while game.chamber.owner==id: await process_frame
		Input.action_release("move_forward")
		while game.systems.near(game.members[id].pos)!=0: await process_frame
		game._request.rpc_id(1)
		while not game.below(game.members[id]): await process_frame
		check(game.systems.state.held.has(id),"replacement replicated")
		var e=game.systems
		var slot:int=1+e.state.fuse
		for action in [[0,e.ISOLATED],[slot,e.EMPTY],[slot,e.FITTED],[0,e.ONLINE]]:
			var v:Vector3=e.POINT[action[0]]-game.members[id].pos-Vector3.UP*1.66
			game._engine_press.rpc_id(1,atan2(-v.x,-v.z),asin(v.normalized().y))
			while e.state.stage[0]!=action[1]: await process_frame
		check(e.faults()==0,"remote replacement and automatic test replicated")
		while not game.systems.healthy() or game.outside_count()>0: await process_frame
		check(game.systems.healthy(),"circuits replicated")
	if landing:
		print("Waiting for surface ",Time.get_ticks_msec())
		var terrain=load("res://scenes/world/terrain.gd")
		while not game.surface or (terrain._pending and terrain._pending.is_alive()): await process_frame
		print("Map prepared ",Time.get_ticks_msec())
		if host:
			game.members[1].pos=game.HELM
			game.interact(1)
			check(game.pilot==1,"helm released after full recovery")
			game.distance=game.LENGTH-.1
		await scene_changed
		check(current_scene.has_node("Landing"),"land on surface")
		while net.arriving: await process_frame
		check(net.players.size()==2 and net.in_game and net.local_player.camera.current and current_scene.has_node("MainParcel"),"both couriers on Borea")
		if host: await create_timer(2.).timeout
	print("LAN failures ",problems)
	quit(problems)
