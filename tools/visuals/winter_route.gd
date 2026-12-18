extends SceneTree
# godot --audio-driver Dummy --path . --resolution 1920x1080 --script tools/visuals/winter_route.gd -- OUTPUT_DIR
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
	if not args.has("gallery"):
		csv=FileAccess.open(folder.path_join("world.csv"),FileAccess.WRITE)
		if not csv:
			quit(1)
			return
		csv.store_csv_line(["level","site","avg_fps","p95_ms","p99_ms","frames_over_16ms","frames_over_33ms","draw_calls","triangles","gpu_mb"])
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.hide()
	var modes := [] if args.has("gallery") else [0,2,-1]
	for level in modes:
		graphics.level=maxi(level,0)
		graphics.fast=level<0
		graphics._apply()
		for i in [20,6,27,36,41]:
			if player.is_dead: player.respawn()
			current_scene.get_node("TestTools")._teleport(player,i)
			await sample(str(i),player.global_position,Vector3(.99,0,-.14) if i==41 else Vector3.FORWARD)
	graphics.level=2
	graphics.fast=false
	graphics._apply()
	for node in current_scene.find_children("*","Node3D",true,false):
		if not node.has_method("in_cabin") or not node.has_method("L"): continue
		var d=node.HALF_D
		var w=node.HALF_W
		var id=str(node.name)
		if w<5 and id!="Hut0": continue
		print("HOUSE ",id," ",node.floor_c)
		player.teleport_to(node.L(0,.3,d-1.))
		await shoot(id,node.L(-w*1.30,4.35,d+w*1.51+1.),node.L(0,2.11,d*.5))
		await shoot(id+"Inside",node.L(-1.,1.63,d-1.3),node.fire_pos+Vector3.UP*.71)
	for asset in ["ControlRoom","Mill","Met","Dispatch"]:
		var model=current_scene.find_child(asset,true,false) as MeshInstance3D
		if not model: continue
		var m:Transform3D=model.global_transform
		print("SHED ",asset," ",m.origin)
		var eye_pos:=Vector3(-3.2,2.2,3.8) if asset=="ControlRoom" else Vector3(4.5,2.8,6.7)
		await shoot(asset,m*eye_pos,m*Vector3(0,1.53,0))
		if asset=="ControlRoom":
			await shoot("Operator",m*Vector3(.14,1.6,3.82),m*Vector3(0,1.29,.34))
	for h in get_nodes_in_group("heat_source"):
		if h.has_node("Brazier") and h.global_position.z>2300.:
			var p=h.global_position
			player.teleport_to(p+Vector3.LEFT*4.)
			await create_timer(2.).timeout
			await shoot("Heat",p+Vector3(1.,1.48,1.8),p+Vector3.UP*.69)
			break
	var hill=get_first_node_in_group("snow_hill")
	var best:=INF
	var trunk:=Vector3.ZERO
	var height:=0.
	for cell in hill._canopy.cells.values():
		for v in cell:
			var dist=v[0].distance_squared_to(Vector3(8,124,-1067))
			if dist<best and v[2]>8. and v[2]<16. and abs(v[2]/v[1]-3.55/1.08)<.02:
				best=dist
				trunk=v[0]
				height=v[2]
	print("SPRUCE ",trunk," h ",height)
	player.teleport_to(trunk+Vector3.RIGHT*height*.3)
	var eye:=trunk+Vector3(5,2.4,height*1.09)
	eye.y=maxf(eye.y,land.height_at(eye.x,eye.z)+2.4)
	await create_timer(1.3).timeout
	await shoot("Tree",eye,trunk+Vector3.UP*height*.43)
	var close:=trunk+Vector3(1.,1.62,height*.37)
	close.y=maxf(close.y,land.height_at(close.x,close.z)+1.62)
	await shoot("Needles",close,trunk+Vector3.UP*3.1)
	await shoot("Bough",trunk+Vector3(1.7,5.6,-height*.35),trunk+Vector3.UP*3.64)
	if csv: csv.close()
	print("BENCH COMPLETE")
	quit()

func shoot(id:String,at:Vector3,target:Vector3):
	cam.position=at
	cam.look_at(target)
	cam.make_current()
	await create_timer(.61).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"),.97)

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
