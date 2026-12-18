extends SceneTree
var folder
var p
var cam
func _initialize():
	run.call_deferred()

func photo(title, offset, target, fov=40):
	cam.fov=fov
	cam.global_position=p.visual.global_transform*offset
	cam.look_at(p.visual.global_transform*target)
	cam.make_current()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(title+".jpg"),.97)
	print(title," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func run():
	folder = OS.get_cmdline_user_args()[0]
	var net = root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	for i in 30: await physics_frame
	p=net.local_player
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible=false
	cam=Camera3D.new()
	root.add_child(cam)
	p.fp_view=false
	for i in 24: await physics_frame
	await photo("suit",Vector3(.68,1.42,-2.62),Vector3(0,.94,0))
	await photo("heart",Vector3(-.25,1.26,-1.34),Vector3(0,1.22,0),34)
	await photo("rear",Vector3(-1.1,1.55,2.1),Vector3(0,1.06,0),46)
	p.health=24
	await photo("low",Vector3(-.25,1.26,-1.34),Vector3(0,1.22,0),34)
	p.health=100
	p.camera_pivot.rotation.x = -.105
	Input.action_press("reactor")
	for i in 12: await physics_frame
	print("HP ",p.health," firing ",p.emitter.firing," source ",p.emitter.source()," end ",p.emitter.endpoint)
	await photo("beam",Vector3(2.85,1.72,-2.36),Vector3(0,1.15,-1.35),46)
	p.camera.make_current()
	for i in 8: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("third.jpg"),.97)
	Input.action_press("view_toggle")
	await physics_frame
	await physics_frame
	Input.action_release("view_toggle")
	print("FP enabled ",p.fp_view)
	for i in 18: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("first.jpg"),.97)
	Input.action_release("reactor")
	p.camera_pivot.rotation.x = -.25
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 41: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("run.jpg"),.97)
	Input.action_release("sprint")
	p._set_limbs_net(3)
	for i in 63: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("crawl.jpg"),.97)
	Input.action_press("view_toggle")
	for i in 3: await physics_frame
	Input.action_release("view_toggle")
	await photo("crawl_side",Vector3(1.82,.64,-1.34),Vector3(0,.41,-.5),39)
	Input.action_release("move_forward")
	quit()
