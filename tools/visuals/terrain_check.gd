extends SceneTree
# Same route and per-frame camera motion for material comparisons. No frame cap.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_user_data_dir().path_join("terrain_checks")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot create output directory " + folder)
		quit(1)
		return
	seed(2081)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var net=root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	for i in 55: await process_frame
	var t=current_scene.get_node("TestTools")
	var p=net.local_player
	p.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	while not current_scene.has_node("Graphics"): await process_frame
	var gfx=current_scene.get_node("Graphics")
	gfx.auto=false
	gfx.level=2
	gfx._apply()
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.hide()
	var cam=Camera3D.new()
	cam.far=p.camera.far
	cam.fov=65
	root.add_child(cam)
	var file=FileAccess.open(folder.path_join("results.csv"),FileAccess.WRITE)
	if file == null:
		push_error("Cannot open results file")
		quit(1)
		return
	file.store_csv_line(["site","median_ms","p95_ms","draw_calls","triangles","gpu_mb"])
	var route = [0,1,2,15,17,20,27,32,34,36,37,41,43,44]
	if args.has("--repeat-forest"): route.append_array([20,20,20])
	for i in route:
		if p.is_dead: p.respawn()
		t._teleport(p,i)
		var pos=p.global_position
		var aim=Vector3(0,0,-1)
		if i in [15,32,37,43]: aim=Vector3(-.86,0,-.51)
		if i==41: aim=Vector3(.99,0,-.14)
		cam.position=pos+Vector3.UP*1.65+aim*1.1
		cam.look_at(pos+aim*7.+Vector3.UP*(.88 if i!=0 else .03))
		if i==1:
			cam.position=Vector3(7,1.08,2476)
			cam.look_at(Vector3(4,.05,2473))
		if i==2:
			cam.position=Vector3(-3.1,1.58,2333.65)
			cam.look_at(Vector3(-7.6,1.3,2327))
		cam.make_current()
		for j in 35: await process_frame
		var times=[]
		var prev=Time.get_ticks_usec()
		for j in 96:
			cam.rotation.y+=.0014*cos(j*.063)
			await process_frame
			var now=Time.get_ticks_usec()
			times.append((now-prev)*.001)
			prev=now
		times.sort()
		var row=[i,snappedf(times[48],.01),snappedf(times[91],.01),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576)]
		print("SAMPLE ",row," ",pos)
		file.store_csv_line(PackedStringArray(row))
		file.flush()
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(folder.path_join("%02d.jpg"%i),.97) != OK:
			push_error("Cannot write capture " + str(i))
			quit(1)
			return
	file.close()
	print("BENCH COMPLETE")
	quit()
