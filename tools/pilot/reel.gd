extends SceneTree
# Record in-engine frames for animation review at --fixed-fps 30.
var folder
var p
var cam
var n := 0

func _initialize():
	run.call_deferred()

func segment(label,frames,a,b,height,focus,fov):
	print(label," ",n," ",p.position," ",p.health)
	for i in frames:
		await process_frame
		if fov > 0:
			cam.make_current()
			cam.fov=fov
			var orbit=a.lerp(b,float(i)/frames)
			cam.global_position=p.global_position+orbit
			cam.look_at(p.global_position+Vector3(0,height,focus))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join("%04d.jpg"%n),.95)
		n+=1

func view():
	Input.action_press("view_toggle")
	for i in 3: await physics_frame
	Input.action_release("view_toggle")

func run():
	folder=OS.get_cmdline_user_args()[0]
	var net=root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	for i in 35: await physics_frame
	p=net.local_player
	p.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_"):
			InputMap.action_erase_events(action)
			if Input.is_action_pressed(action): Input.action_release(action)
	var gfx=current_scene.get_node_or_null("Graphics")
	while not gfx:
		await process_frame
		gfx=current_scene.get_node_or_null("Graphics")
	gfx.auto=false
	gfx.level=2
	gfx._apply()
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible=false
	cam=Camera3D.new()
	root.add_child(cam)
	if p.sitting: p._stand_up()
	p.camera_pivot.rotation.x=-.082
	await segment("chest",56,Vector3(-.69,1.34,-1.34),Vector3(.32,1.26,-1.52),1.2,0.,38)
	Input.action_press("reactor")
	await segment("beam",60,Vector3(2.16,1.56,-1.84),Vector3(3.43,1.83,-.2),1.08,-1.04,47)
	p.camera.make_current()
	await segment("third",30,Vector3.ZERO,Vector3.ZERO,0.,0.,0)
	await view()
	p.camera_pivot.rotation.x=-.09
	await segment("first",31,Vector3.ZERO,Vector3.ZERO,0.,0.,0)
	Input.action_release("reactor")
	await view()
	await segment("drained",29,Vector3(.27,1.21,-1.54),Vector3(.08,1.25,-1.33),1.22,0.,36)
	p.health=100
	p.teleport_to(Vector3(-7,.31,2480))
	p.camera_pivot.rotation=Vector3(-.15,0,0)
	for i in 25: await physics_frame
	Input.action_press("move_forward")
	await segment("walk",51,Vector3(1.69,1.23,-2.61),Vector3(2.76,1.36,-1.1),.93,0.,43)
	Input.action_press("sprint")
	await segment("run",32,Vector3(3.36,1.18,-.34),Vector3(2.7,.81,1.67),.99,-.26,41)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	current_scene.get_node("TestTools")._teleport(p,8)
	p.position.x-=9
	p.camera_pivot.rotation=Vector3(-.16,0,0)
	p.visual.rotation=Vector3.ZERO
	for i in 25: await physics_frame
	var cargo=load("res://scenes/props/parcel.tscn").instantiate()
	cargo.position=p.position+Vector3(0,.35,-.65)
	current_scene.add_child(cargo)
	cargo.request_pickup(1)
	for i in 12: await physics_frame
	Input.action_press("throw")
	await segment("load",25,Vector3(2.48,1.3,-1.42),Vector3(2.6,1.3,-.48),1.,-.1,45)
	Input.action_release("throw")
	await segment("throw",26,Vector3(2.6,1.3,-.48),Vector3(3.28,1.32,-.98),1.,-.85,45)
	cargo.queue_free()
	p.visual.rotation=Vector3.ZERO
	p._set_limbs_net(14)
	p._limb_manager().spawn(1,"arm_r",Vector3.ZERO,1)
	for i in 32: await physics_frame
	Input.action_press("interact")
	await segment("repair",108,Vector3(-1.57,1.32,-1.77),Vector3(-1.1,1.38,-1.52),1.21,0.,42)
	Input.action_release("interact")
	print("After repair ",p.limb_mask)
	p._set_limbs_net(3)
	for i in 34: await physics_frame
	p.camera_pivot.rotation=Vector3(-.16,0,0)
	Input.action_press("move_forward")
	await segment("crawl",65,Vector3(1.54,.59,-1.59),Vector3(1.64,.77,.26),.37,-.43,39)
	await view()
	p.camera_pivot.rotation.x=-.37
	await segment("crawl_fp",42,Vector3.ZERO,Vector3.ZERO,0.,0.,0)
	Input.action_release("move_forward")
	print("Finished ",n)
	quit()
