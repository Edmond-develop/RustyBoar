extends SceneTree
var folder:String
func _initialize(): run.call_deferred()
func shot(label:String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)
	print(label," ",Time.get_ticks_msec())

func run():
	folder=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var network=root.get_node("Network")
	network.play_offline()
	await scene_changed
	var game=current_scene
	game.interact(1,true)
	print("accepted ",game.accepted)
	await shot("order")
	while not game.surface: await process_frame
	print("Generating surface ",Time.get_ticks_msec())
	var terrain=load("res://scenes/world/terrain.gd")
	while terrain._pending and terrain._pending.is_alive(): await process_frame
	print("Surface ready ",Time.get_ticks_msec())
	game.members[1].pos=game.HELM
	game.interact(1)
	game.distance=game.LENGTH-2.
	while game.entrance<0.: await process_frame
	for phase in [1.32,3.8,5.25,7.36,9.3]:
		while game.entrance<phase: await process_frame
		await shot("entry%d"%roundi(phase*10.))
	await scene_changed
	var land=current_scene.get_node("Landing")
	print("Scene ",Time.get_ticks_msec()," ",land.target)
	for phase in [1.9,4.5,6.1,7.8,8.96]:
		while land.t<phase: await process_frame
		await shot("base%d"%roundi(phase*10.))
	while network.arriving: await process_frame
	for i in 28: await process_frame
	await shot("ready")
	assert(current_scene.get_node("MainParcel") and network.local_player.camera.current and not network.local_player.input_blocked)
	print("PASS handover ",network.local_player.position)
	quit()
