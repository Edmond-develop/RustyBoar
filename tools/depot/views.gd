extends SceneTree
# Record in-engine frames for animation review at --fixed-fps 30.
var folder
var p
var cam
var n := 0

func _initialize():
	run.call_deferred()

func shot(file,origin,offset,aim,fov=55.):
	cam.make_current()
	cam.fov=fov
	cam.global_position=origin+offset
	cam.look_at(origin+aim)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(file+".jpg"),.97)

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
	var d=current_scene.get_node("Depots")
	print("SITES ",d.stations.size()," METAL ",d.metal.size())
	for s in d.stations:
		var pos=s.position
		p.teleport_to(pos+Vector3(0,.37,5.1))
		p.camera_pivot.rotation=Vector3.ZERO
		for i in 18: await physics_frame
		Input.action_press("move_forward")
		for i in 180:
			await physics_frame
			if (p.position-pos).z<.4: break
		Input.action_release("move_forward")
		print("ENTRY ",s.index," LOCAL ",p.position-pos," GROUND ",p.is_on_floor())
		p.teleport_to(pos+Vector3(1,.3,-1.7))
		for i in 30: await physics_frame
		print("SITE ",s.index," LOCAL ",p.position-pos," GROUND ",p.is_on_floor()," CP ",d.checkpoint)
		await shot("shop"+str(s.index),pos,Vector3(6,5.4,16),Vector3(2,2.4,-1),43.)
		if s.index==0:
			await shot("inside",pos,Vector3(-2,1.9,.45),Vector3(.1,1.72,-5.7),54.)
			d.menu.open(p)
			await shot("menu",pos,Vector3(1,2.1,3.8),Vector3(0,1.36,-5))
			d.menu.close()
			p.teleport_to(pos+Vector3(0,.15,6.7))
			p.set_sled(true)
			for i in 30: await physics_frame
			await shot("sled",p.global_position,Vector3(3.2,2.1,-3.3),Vector3(0,.86,-.35),37.)
			p.set_sled(false)
			p.teleport_to(pos+Vector3(-3.2,.12,-1.88))
			d.orders[1]={"at":0,"cost":150,"task":0,"progress":0.,"idle":0.,"strikes":0,"held":false}
			Input.action_press("interact")
			for i in 17: await physics_frame
			await shot("work",pos,Vector3(-.2,2.4,-3.96),Vector3(-3.2,1.14,-2.14),45.)
			Input.action_release("interact")
			d.free_worker(1)
	var bad=[]
	for m in d.metal:
		var q=PhysicsRayQueryParameters3D.create(m.position+Vector3.UP*2.,m.position-Vector3.UP*4.)
		var h=p.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty() or absf(h.position.y-m.position.y)>.35: bad.append([m.position,h.get("position",Vector3.ZERO)])
	print("SALVAGE OUTLIERS ",bad.size()," ",bad.slice(0,10))
	print("VIEWS COMPLETE")
	quit()
