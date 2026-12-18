extends SceneTree
# Run with --script tools/visuals/route.gd -- <output_directory>
var folder: String
var sheet := Image.create_empty(1600, 1800, false, Image.FORMAT_RGB8)
func _initialize():
	run.call_deferred()

func run():
	if OS.get_cmdline_user_args().is_empty():
		printerr("Pass an output directory after --")
		quit(1)
		return
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	seed(2081)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var net = root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	var t = current_scene.get_node("TestTools")
	var p = net.local_player
	var gfx = null
	while not gfx:
		await process_frame
		gfx = current_scene.get_node_or_null("Graphics")
	gfx.auto = false
	gfx.level = 2
	gfx._apply()
	for layer in current_scene.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	for i in 60:
		await process_frame
	var file = FileAccess.open(folder.path_join("results.csv"), FileAccess.WRITE)
	file.store_csv_line(["id","location","fps","median_ms","p95_ms","max_ms","draw_calls","triangles","gpu_mb","x","y","z"])
	var cam = Camera3D.new()
	cam.far = p.camera.far
	cam.fov = 65
	root.add_child(cam)
	# Verify the printed area and operate E via the input pipeline, before leaving the base.
	var guides = current_scene.get_node("TrailGuides")
	var size_errors = 0
	var max_line = 0.0
	for board in guides.boards:
		for ink in board.get_children():
			if ink is Label3D:
				var bound = ink.get_aabb()
				max_line = maxf(max_line,bound.size.x)
				if bound.size.x > 3.04 or bound.size.y*.5+absf(ink.position.y-1.719) > 1.0: size_errors += 1
		print("Board ",board.name," ",board.global_position)
	print("Printed ",guides.boards.size()," max line ",max_line," errors ",size_errors)
	if p.is_dead: p.respawn()
	t._teleport(p,0)
	var first = guides.boards[0]
	p.teleport_to(first.global_position + Vector3(0,.27,2.4))
	cam.fov = 58
	cam.global_position=first.global_position+Vector3(.32,1.52,2.78)
	cam.look_at(first.global_position + Vector3.UP*1.59)
	cam.make_current()
	for i in 45: await process_frame
	print("Read access ",p.global_position," near ",guides.nearest(p)," sitting ",p.sitting," climb ",p.snow.climb)
	var failed: bool = size_errors != 0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for action in ["printed","read","closed"]:
		if action != "printed":
			for press in [true,false]:
				var key = InputEventKey.new()
				key.physical_keycode=KEY_E
				key.keycode=KEY_E
				key.pressed=press
				Input.parse_input_event(key)
				for i in 3: await physics_frame
		for i in 8: await process_frame
		if is_instance_valid(guides._sheet) != (action=="read") or p.input_blocked != (action=="read"):
			failed = true
		print("Board action ",action," open ",is_instance_valid(guides._sheet)," blocked ",p.input_blocked," dead ",p.is_dead)
		await RenderingServer.frame_post_draw
		var shot = root.get_texture().get_image()
		shot.save_jpg(folder.path_join(action+".jpg"),.96)
	cam.fov = 65
	for i in t.LOCATIONS.size():
		if p.is_dead: p.respawn()
		t._teleport(p,i)
		var pos: Vector3 = p.global_position
		var aim = Vector3(0,0,-1)
		if i in [3,7,15,28,29,39,42,45]: aim = Vector3(-0.88,0,-0.47)
		if i==4: aim = Vector3(0.7,0,-0.714)
		cam.global_position=pos-aim*4.9+Vector3.UP*2.15
		cam.look_at(pos+aim*5.0+Vector3.UP*1.25)
		cam.make_current()
		for j in 18: await process_frame
		var times: Array[float]=[]
		var prev=Time.get_ticks_usec()
		var start=prev
		for j in 48:
			cam.rotation.y += 0.002
			await process_frame
			var now=Time.get_ticks_usec()
			times.append((now-prev)*.001)
			prev=now
		times.sort()
		var row = [i,t.LOCATIONS[i][0],snappedf(48000000.0/(prev-start),0.1),snappedf(times[24],.01),snappedf(times[45],.01),snappedf(times[-1],.01),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576),pos.x,pos.y,pos.z]
		print(row)
		file.store_csv_line(PackedStringArray(row))
		file.flush()
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(folder.path_join("%02d.jpg"%i),0.95)
		img.resize(320,180,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img,Rect2i(0,0,320,180),Vector2i((i%5)*320,(i/5)*180))
		if i%5==4: sheet.save_jpg(folder.path_join("sheet.jpg"),0.92)
	file.close()

	print("Outpost bodies ",current_scene.get_node("Expedition").get_child_count())
	var cp = current_scene.get_node("Camp/Checkpoint")
	t._teleport(p,2)
	p.global_position = cp.global_position + Vector3(-3.2,0.2,1.3)
	for j in 18: await physics_frame
	var ev = InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_H
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cp._unhandled_input(ev)
	print("Light activated ",cp._work.visible)
	for level in [0,1,2]:
		gfx.level=level
		gfx._apply()
		for j in 35: await process_frame
		print("Preset ",level," ",root.scaling_3d_scale)
	cam.fov = 58
	for shot in [
		["beacon",Vector3(-1,1.56,2331.6),Vector3(-4.2,1.7,2327)],
		["crawler",Vector3(10,1.45,2332),Vector3(9.6,1.47,2325.4)],
		["camp",Vector3(-4,1.67,2336.2),Vector3(-8.8,1.65,2327.4)],
		["lake",Vector3(15,1.8,2278),Vector3(21,2.1,2250)],
		["cargo",Vector3(7.46,0.65,2472.25),Vector3(6.6,.41,2470)],
		["boards",Vector3(-5,302,-40),Vector3(-5.5,300.9,-44)],
	]:
		cam.global_position=shot[1]
		cam.look_at(shot[2])
		cam.make_current()
		for j in 16: await process_frame
		await RenderingServer.frame_post_draw
		var shot_img = root.get_texture().get_image()
		shot_img.save_jpg(folder.path_join(shot[0]+".jpg"),.96)
	cp._unhandled_input(ev)
	print("Light deactivated ", not cp._work.visible)

	var motion = FileAccess.open(folder.path_join("motion.csv"), FileAccess.WRITE)
	motion.store_csv_line(["id","frames","fps","p95_ms","p99_ms","max_ms","over_16ms","over_33ms"])
	cam.fov = 65
	for id in [2,4,6,20,28,34,45,46]:
		if p.is_dead: p.respawn()
		t._teleport(p,id)
		var center: Vector3 = p.global_position + Vector3.UP*1.35
		cam.position = center + Vector3(0,1.3,4.0)
		cam.look_at(center + Vector3.FORWARD*4.0)
		cam.make_current()
		for j in 64: await process_frame
		var samples: Array[float] = []
		var start = Time.get_ticks_usec()
		var prev = start
		var late = 0
		var spike = 0
		while prev-start < 4000000:
			var u = (prev-start)/4000000.0
			cam.position = center + Vector3(sin(u*TAU)*1.25,1.3,4.0-u*2.0)
			cam.look_at(center + Vector3(sin(u*TAU)*3.2,0,-4.0))
			await process_frame
			var now=Time.get_ticks_usec()
			samples.append((now-prev)*.001)
			if now-prev > 16667: late += 1
			if now-prev > 33333: spike += 1
			prev=now
		samples.sort()
		var n = samples.size()
		var row = [id,n,snappedf(n*1000000.0/(prev-start),.1),snappedf(samples[ceili(n*.95)-1],.01),snappedf(samples[ceili(n*.99)-1],.01),snappedf(samples[-1],.01),late,spike]
		print("Motion ",row)
		motion.store_csv_line(PackedStringArray(row))
		motion.flush()
	motion.close()
	for key in ["avalanche","boulder"]:
		current_scene._shown[key] = 0
		for j in 5:
			current_scene._banner_t = -1
			current_scene._banner_at = -100
			current_scene.warn_hazard(key)
		print("Limit ",key," ",current_scene._shown[key])
		if current_scene._shown[key] != 2:
			failed = true
	print("Guide checks passed ",not failed)
	quit(1 if failed else 0)
