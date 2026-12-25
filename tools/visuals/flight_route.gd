extends SceneTree
var folder:String
var game
func _initialize(): run.call_deferred()
func shot(label:String):
	for i in 26: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)
	print(label)

func pose(p:Vector3,yaw:float,pitch:float):
	game.members[1].pos=p
	game._view_pos=p
	game.yaw=yaw
	game.pitch=pitch
	game._refresh=0.

func run():
	folder=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var network=root.get_node("Network")
	network.play_offline()
	await scene_changed
	game=current_scene
	game.preloading=true
	game.set_physics_process(false)
	await shot("order")
	pose(Vector3(.712,.04,-1.31),PI-.074,-.021)
	await shot("cargo")
	pose(Vector3(.939,.04,-1.785),PI-.119,-.011)
	await shot("deck")
	pose(Vector3(.18,.04,3.98),PI*.5,-.091)
	await shot("trays")
	pose(Vector3(.18,.04,3.56),-PI*.5,-.06)
	await shot("winch")
	pose(Vector3(1.43,.04,2.52),-PI*.5,-.076)
	for i in 58: await process_frame
	await shot("locker")
	pose(Vector3(.18,.04,.76),PI-.17,.819)
	await shot("roof")
	pose(Vector3(-1.73,.04,1.861),.796,0.)
	if OS.get_cmdline_user_args().has("bay"):
		pose(Vector3(.23,.04,6.42),0.,-.072)
		await shot("forward")
		game.queue_free()
		for i in 6: await process_frame
		quit()
		return
	game.guide=true
	for i in game.hud.PAGES.size():
		game.page=i
		await shot("book%d"%i)
	game.guide=false
	game.terminal=true
	game._focus=1.
	await shot("terminal")
	game.panels[0].page=1
	await shot("route")
	for page in [2,3,4]:
		game.panels[0].page=page
		await shot("mode%d"%page)
	game.terminal=false
	game._focus=0.
	game.panels[0].page=0
	var saved:Dictionary=game.systems.state.duplicate(true)
	pose(Vector3(0,.04,.55),PI,-.4)
	await shot("gate")
	game.interact(1)
	for i in 55: game.simulate(1./60.)
	pose(Vector3(0,.04,1.35),PI,-.64)
	await shot("steps")
	pose(Vector3(0,game.systems.LEVEL,5.51),PI,-.1)
	await shot("engineering")
	game.systems.impact(0,true,1)
	game.systems.impact(2)
	await shot("failure")
	for side in [-1,1]:
		pose(Vector3(side*2.675,game.systems.LEVEL,5.86),PI,-.19)
		await shot("bus" if side<0 else "coolant")
	game.systems.state=saved
	pose(Vector3(-.25,.04,6.12),0.,-.07)
	await shot("bridge")
	game.accepted=true
	game.pilot=1
	await shot("helm")
	game.navigate(1,game.Nav.MENU)
	await shot("survey")
	game.navigate(1,game.Nav.MENU)
	game.distance=94.
	await shot("rocks")
	game.speed=23.5
	game.drift=Vector2(12.,-7.)
	game.distance=395.
	game.offset=Vector2(12.,-8.)
	await shot("flight")
	game.drift=Vector2.ZERO
	game.speed=0.
	game.pilot=0
	game.breach=0
	game.impact=1.
	game.systems.impact(0,true,1)
	game.systems.doors[1]=true
	await process_frame
	await process_frame
	game._reaction=0.
	pose(Vector3(.38,.04,3.24),-PI*.5,-.076)
	await shot("bay")
	pose(Vector3(-1.39,.04,5.19),PI*.5,-.05)
	await shot("service")
	pose(Vector3(1.38,.04,2.52),-PI*.5,-.09)
	await shot("suit")
	game.members[1].suit=true
	game.members[1].cable=true
	game.members[1].step=2
	game.members[1].pos=game.GATE
	game.interact(1)
	for i in 168: game.simulate(1./60.)
	await shot("vent")
	for i in 180: game.simulate(1./60.)
	game.members[1].step=3
	game.members[1].vel=Vector3.ZERO
	await process_frame
	pose(Vector3(9.7,.96,-3.15),PI*.5,-.05)
	await shot("eva")
	pose(Vector3(11.,4.8,-6.2),PI*.5,-.11)
	await shot("pod")
	pose(Vector3(11.,4.8,-6.2),PI*.5,.16)
	await shot("sky")
	pose(Vector3(7.78,.11,-5.62),PI*.5,-.063)
	game.repair=game.REPAIR_TIME*.46
	game.members[1].fix=true
	await shot("repair")
	game.members[1].fix=false
	game.repair=game.REPAIR_TIME
	game.breach=-1
	await shot("sealed")
	game.members[1].step=3
	var victim:Dictionary=game.members[1].duplicate()
	victim.step=3
	victim.lost=true
	victim.pos=Vector3(18,3.,-4.7)
	game.members[2]=victim
	game.rescuer=1
	game.boat.mode=game.Tug.Mode.FLIGHT
	game.tug_pos=Vector3(13.,3.,-4.7)
	game.tug_aim=Vector3.RIGHT
	game.tug_vel=Vector3.RIGHT*4.
	var suit=game.ship.rig.get_node("Vacuum").duplicate()
	game.add_child(suit)
	suit.position=victim.pos-Vector3.UP*1.36
	suit.rotation.y=PI*.5
	suit.show()
	await shot("cockpit")
	game.boat.third=true
	await shot("rescue")
	game.tug_pos=Vector3(24.,10.,-38.)
	game.tug_aim=Vector3.FORWARD
	game.tug_vel=Vector3.FORWARD*28.
	victim.pos=game.tug_pos+Vector3(7.,2.8,-22.)
	suit.position=victim.pos-Vector3.UP*1.36
	game.boat.tug.transform=Transform3D(Basis.IDENTITY,game.tug_pos)
	game.boat.boost=true
	game.boat.charge=.71
	await shot("engines")
	game.boat.third=false
	await shot("burn")
	game.boat.boost=false
	game.boat.trim=true
	game.tug_vel=Vector3.FORWARD*1.4
	game.boat.panel_mode=true
	game.boat.cockpit.cursor=Vector2(860,362)
	await shot("precision")
	game.boat.panel_mode=false
	game.boat.trim=false
	await shot("sar")
	suit.queue_free()
	game.members.erase(2)
	game._park()
	game.EVA.prepare(game.members[1])
	game.members[1].step=0
	game.breach=-1
	for t in [.1,2.4,4.7,6.65,8.19]:
		game.entrance=t
		await shot("descent%d"%roundi(t*10))
	print("PASS flight views")
	quit()
