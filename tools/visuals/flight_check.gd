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
	game.interact(1)
	check(game.accepted,"accept at spawn")
	game.interact(1)
	check(game.pilot==0,"no remote pilot claim")
	drive(Vector2.RIGHT,.44)
	drive(Vector2.UP,1.4)
	game.interact(1)
	check(game.pilot==1,"walk to helm and claim")
	drive(Vector2.ZERO,6.)
	check(game.breach==0 and game.pilot==0,"collision locks helm")
	var parked:float=game.distance
	game.interact(1)
	check(game.pilot==0,"cannot bypass damage")
	for i in 3:
		game.breach=i
		game.repair=0.
		m.pos=game.LOCK
		game.interact(1)
		check(m.step==0,"no unsuited exit")
		m.pos=game.RACK
		game.interact(1)
		check(m.step==1,"suit")
		m.pos=game.LOCK
		game.interact(1)
		check(m.step==2,"tether")
		game.interact(1)
		check(m.step==3,"egress")
		drive(Vector2.RIGHT,6.)
		check(m.pos.distance_to(game.ANCHOR)<=game.TETHER+.01,"cable limit")
		drive(Vector2.ZERO,.7,true)
		check(game.repair==0.,"cannot repair from a distance")
		m.pos=game.patch(i)+Vector3(1.63,.32,0)
		m.vel=Vector3.ZERO
		drive(Vector2.ZERO,4.,true)
		var retained:float=game.repair
		drive(Vector2.ZERO,.5)
		check(retained>3.9 and game.repair==retained and game.breach==i,"retain partial work")
		drive(Vector2.ZERO,7.2,true)
		check(game.breach==-1 and game.distance==parked,"full repair")
		m.pos=game.EXIT
		game.interact(1)
		check(m.step==0 and game.outside_count()==0,"return via airlock")
	check(game.repairs==3,"all sectors")
	game.distance=0.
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
	print("Flight failures ",problems)
	quit(problems)

func drive(axis:Vector2,seconds:float,working:=false):
	for j in roundi(60.*seconds):
		game.commands[1]=[axis,0.,0.,false,working,0.,Time.get_ticks_msec()]
		game.simulate(1./60.)

func online(host:bool):
	if host:
		check(net.host(24593)==OK,"create host")
		while net.players.size()<2: await process_frame
		net.start_game()
	else:
		check(net.join("127.0.0.1",24593)==OK,"join")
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
			m.pos=game.LOCK
			while m.step<3: await process_frame
			m.pos=game.patch(0)+Vector3(1.53,.1,0.)
		while game.repair<.5: await process_frame
		check(game.breach==0 and game.pilot==0,"host receives remote repair")
		game.repair=game.REPAIR_TIME-.02
		while game.breach>=0: await process_frame
		await create_timer(.62).timeout
	else:
		game._request.rpc_id(1)
		while game.members[id].pos.distance_to(game.HELM)>1.: await process_frame
		game._request.rpc_id(1)
		while game.pilot!=id: await process_frame
		check(game.accepted,"accept and take helm on guest")
		while game.breach<0: await process_frame
		check(game.pilot==0 and game.breach==0,"collision replicated")
		for stage in [1,2,3]:
			await create_timer(.18).timeout
			game._request.rpc_id(1)
			while game.members[id].step!=stage: await process_frame
		Input.action_press("interact")
		while game.breach>=0: await process_frame
		Input.action_release("interact")
		check(game.repair>=game.REPAIR_TIME-.01,"repair replicated")
	if landing:
		var terrain=load("res://scenes/world/terrain.gd")
		while not game.surface or (terrain._pending and terrain._pending.is_alive()): await process_frame
		print("Map prepared ",Time.get_ticks_msec())
		if host:
			for m in game.members.values(): m.step=0
			game.pilot=1
			game.distance=game.LENGTH-.1
		await scene_changed
		check(current_scene.has_node("Landing"),"land on surface")
		while net.arriving: await process_frame
		check(net.players.size()==2 and net.in_game and net.local_player.camera.current and current_scene.has_node("MainParcel"),"both couriers on Borea")
		if host: await create_timer(2.).timeout
	print("LAN failures ",problems)
	quit(problems)
