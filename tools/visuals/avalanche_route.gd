extends SceneTree
# Offline camera pass through the real valley. Use --audio-driver Dummy -- OUTPUT_DIR.
const FP := preload("res://scenes/player/fp_view.gd")
const W := preload("res://scenes/world/avalanche_layout.gd")
const Flow := preload("res://scenes/world/avalanche_flow.gd")
var cam:Camera3D
var folder:String

func _initialize():
	run.call_deferred()

func shot(label:String,pos:Vector3,target:Vector3):
	cam.global_position=pos
	cam.look_at(target)
	cam.make_current()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)

# Time a live descent without camera cuts, readback or screenshot encoding.
func measure(valley,layer,g,c:Vector3):
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for level in [2,0]:
		g.level=level
		g._apply()
		layer.clear()
		cam.position=c+Vector3(-38,6,24)
		cam.look_at(c+Vector3(24,4,0))
		cam.make_current()
		for i in 65: await process_frame
		var wave:=Flow.new()
		wave.setup_side(c.z,1.,7891)
		valley.add_child(wave)
		while wave.t<3.6: await process_frame
		var times:=PackedFloat32Array()
		var begin:=Time.get_ticks_usec()
		var prev:=begin
		while wave.t<7.7 and not wave.stopped:
			await process_frame
			var now:=Time.get_ticks_usec()
			times.append((now-prev)*.001)
			prev=now
		times.sort()
		print("AVALANCHE_FPS level=",level," frames=",times.size(),
			" fps=",snappedf(1000000.*times.size()/(prev-begin),.1),
			" p95_ms=",snappedf(times[floori(.95*times.size())],.01))
		wave.queue_free()
		await process_frame

func run():
	folder=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	seed(2081)
	var net=root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	while not current_scene.has_node("Graphics"): await process_frame
	var g=current_scene.get_node("Graphics")
	g.auto=false
	g.level=2
	g.fast=false
	g._apply()
	var p=net.local_player
	p.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for ui in current_scene.find_children("*","CanvasLayer",true,false): ui.hide()
	var layer=get_first_node_in_group("snow_layer")
	var valley=layer.get_parent()
	valley.set_physics_process(false)
	cam=Camera3D.new()
	cam.fov=52.
	root.add_child(cam)
	FP.enabled=false
	var c:=W.path_point(155.)
	c.y=layer.floor_at(c.x,c.z)+.4
	p.teleport_to(c)
	for i in 45: await physics_frame
	if "bench" in OS.get_cmdline_user_args():
		await measure(valley,layer,g,c)
		quit()
		return
	print("VALLEY ",p.global_position," depth ",layer.footing(c.x,c.z))
	await shot("valley",c+Vector3(-6,3,7),c+Vector3(10,2,-9))
	var flow:=Flow.new()
	flow.setup_side(c.z,1.,7891)
	valley.add_child(flow)
	flow.set_process(false)
	for i in 630:
		flow._process(1./30.)
		if i%2==0: await process_frame
		if flow.stopped: break
		if i in [139,204,256]:
			var front:=flow.front_center()
			print("FRONT ",front," particles ",flow._clumps.visible_instance_count)
			await shot("front"+str(i),front+Vector3(-42,6,30),front+Vector3.UP*4.)
			await shot("edge"+str(i),front+Vector3(-10,5.1,18),front+Vector3.UP*2.)
			await shot("crest"+str(i),front+Vector3(-15,3.8,6),front+Vector3.UP*3.2)
	flow.set_process(true)
	for i in 90: await physics_frame
	c.y=layer.floor_at(c.x,c.z)+.27
	p.teleport_to(c)
	for i in 45: await physics_frame
	print("BANK ",p.global_position," ",layer.footing(c.x,c.z)," effort ",p.snow.powder)
	Input.action_press("move_forward")
	for i in 184:
		await physics_frame
		if i in [45,118,180]:
			var foot:Vector3=p.global_position
			print("STEP ",foot," ",p.velocity," ",p.snow.powder," marks ",layer._prints.marks.size())
			await shot("walk"+str(i),foot+Vector3(2.5,1.52,-2.5),foot+Vector3.UP*1.05)
	Input.action_release("move_forward")
	var stop:Vector3=p.global_position
	var mid:Vector3=stop.lerp(c,.45)
	mid.y=layer.surface(mid.x,mid.z)
	await shot("trail",mid+Vector3(.32,1.87,1.31),mid)
	await shot("drift",stop+Vector3(-2,2.4,5),stop+Vector3.UP*.94)
	print("AVALANCHE_ROUTE_DONE")
	quit()
