extends SceneTree
# godot --audio-driver Dummy --path . --resolution 1920x1080 --script tools/visuals/world_bench.gd -- OUTPUT_DIR
var folder: String
var cam: Camera3D
var player
var graphics
var csv: FileAccess
var land

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else OS.get_user_data_dir().path_join("world_bench")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	seed(2081)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var net = root.get_node("Network")
	var start := Time.get_ticks_msec()
	net.play_offline(false)
	await scene_changed
	while not current_scene.has_node("Graphics"): await process_frame
	print("LOADED ms ",Time.get_ticks_msec()-start," size ",root.size)
	graphics=current_scene.get_node("Graphics")
	graphics.auto=false
	land=get_first_node_in_group("terrain")
	player=net.local_player
	player.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	cam=Camera3D.new()
	cam.fov=65
	root.add_child(cam)
	csv=FileAccess.open(folder.path_join("world.csv"),FileAccess.WRITE)
	if not csv:
		quit(1)
		return
	csv.store_csv_line(["level","site","avg_fps","p95_ms","p99_ms","frames_over_16ms","frames_over_33ms","draw_calls","triangles","gpu_mb"])
	for level in [0,2,-1]:
		graphics.level=maxi(level,0)
		graphics.fast=level<0
		graphics._apply()
		for i in [0,6,17,20,27,32,41]:
			if player.is_dead: player.respawn()
			current_scene.get_node("TestTools")._teleport(player,i)
			await sample(str(i), player.global_position,Vector3(.99,0,-.14) if i==41 else Vector3.FORWARD)
		if land.has_method("world_half_width"):
			for spot in [Vector2(470,2452),Vector2(-1720,1260),Vector2(5160,-960),Vector2(-6120,-2982),Vector2(1010,-3700),Vector2(-880,-4670)]:
				var pos=Vector3(spot.x,land.height_at(spot.x,spot.y)+.4,spot.y)
				player.teleport_to(pos)
				await sample("x"+str(int(spot.x)),pos,Vector3(-.66*signf(spot.x),0,.75 if spot.y in [-2982.,-4670.] else -.75))
	graphics._open()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("graphics.jpg"),.97)
	graphics._close()
	var d=get_first_node_in_group("depots")
	d.stock[player.peer_id]={"atlas":1}
	d.menu.open(player,true)
	await process_frame
	var atlas=d.menu.panel.find_child("Atlas",true,false)
	atlas.show_world()
	for i in 200:
		await process_frame
		if atlas.relief and not atlas.source and atlas.refresh_in<=0.: break
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("world.jpg"),.97)
	d.menu.close()
	csv.close()
	print("BENCH COMPLETE")
	quit()

func sample(site:String,pos:Vector3,aim:Vector3):
	await process_frame
	await process_frame
	cam.far=player.camera.far
	cam.position=pos+Vector3.UP*2.2+aim*1.1
	cam.look_at(pos+aim*8.+Vector3.UP*.7)
	cam.make_current()
	for i in 65: await process_frame
	var times=[]
	var missed=0
	var slow=0
	var begin=Time.get_ticks_usec()
	var prev=begin
	for i in 300:
		cam.rotation.y+=.003*cos(i*TAU/300.)
		await process_frame
		var now=Time.get_ticks_usec()
		var dt=(now-prev)*.001
		if dt>16.667: missed+=1
		if dt>33.333: slow+=1
		times.append(dt)
		prev=now
	times.sort()
	var row=[-1 if graphics.fast else graphics.level,site,snappedf(300000000./(prev-begin),.1),snappedf(times[284],.01),snappedf(times[296],.01),missed,slow,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576)]
	csv.store_csv_line(PackedStringArray(row))
	csv.flush()
	print("SAMPLE ",row)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("%d_%s.jpg"%[row[0],site]),.95)
