extends SceneTree
var folder:String
var game
func _initialize(): run.call_deferred()
func shot(label:String):
	for i in 12: await process_frame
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
	pose(Vector3(-.25,.04,4.87),0.,-.07)
	await shot("bridge")
	game.accepted=true
	game.pilot=1
	await shot("helm")
	game.distance=94.
	await shot("rocks")
	game.distance=395.
	game.offset=Vector2(12.,-8.)
	await shot("flight")
	game.pilot=0
	game.breach=0
	await process_frame
	pose(Vector3(.81,.04,3.54),-PI*.5,.014)
	await shot("bay")
	game.members[1].step=3
	await process_frame
	pose(Vector3(9.7,.96,-3.15),PI*.5,-.05)
	await shot("eva")
	pose(Vector3(7.43,.67,-5.62),PI*.5,-.15)
	game.members[1].fix=true
	await shot("repair")
	game.members[1].fix=false
	game.members[1].step=0
	game.breach=-1
	for t in [.1,2.4,4.7,6.65,8.19]:
		game.entrance=t
		await shot("descent%d"%roundi(t*10))
	print("PASS flight views")
	quit()
