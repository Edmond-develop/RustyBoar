extends SceneTree
# Offline camera pass through the real mountain. Use --audio-driver Dummy -- OUTPUT_DIR.
const FP := preload("res://scenes/player/fp_view.gd")
const M:=preload("res://scenes/world/mountain_layout.gd")
var pilot
var cam:Camera3D
var folder:String

func _initialize():
	run.call_deferred()

func shot(label:String,pos:Vector3,target:Vector3):
	pilot.teleport_to(pos+Vector3.DOWN*4.)
	cam.global_position=pos
	cam.look_at(target)
	cam.make_current()
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)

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

	pilot=p
	p.set_physics_process(false)
	p.hide()
	cam=Camera3D.new()
	cam.fov=52.
	root.add_child(cam)
	FP.enabled=false
	var peak=get_first_node_in_group("mountain")
	while not peak.glacier or peak.glacier.pieces.is_empty(): await process_frame
	var foot:=Vector3(0,M.FOOT_Y,M.FOOT_ZN)
	await shot("wall",foot+Vector3(4,4,14),foot+Vector3.UP*12.)
	await shot("shelf",Vector3(2.,M.pitch_top(1)+2.,M.face_z(1)+2.5),Vector3(-1.,M.pitch_top(1),M.face_z(1)-1.))
	var s:=M.summit()
	for clock in [107.,299.65,413.,630.]:
		current_scene.elapsed=clock
		await shot("peak%d"%clock,s+Vector3(11,5,21),s+Vector3(-1,5,0))
	current_scene.elapsed=410.
	for i in 12: await process_frame
	pilot.torch_type="torch"
	pilot.torch_on=true
	await physics_frame
	await physics_frame
	assert(peak.night._lamps[pilot.peer_id].spot_range==68.)
	pilot.torch_type="flood"
	await physics_frame
	assert(peak.night._lamps[pilot.peer_id].spot_range==32.)
	var key:=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_T
	peak.night._unhandled_input(key)
	await physics_frame
	assert(not peak.night._lamps[pilot.peer_id].visible)
	pilot.show()
	pilot.teleport_to(peak.pad+Vector3(0,0,-3))
	var cargo=peak.main_parcel
	cargo.freeze=true
	cargo.global_position=peak.pad+Vector3.UP*.78
	cargo.linear_velocity=Vector3.ZERO
	peak._parcel_server()
	peak._parcel_server()
	var launch=peak.departure
	assert(launch.active)
	for shot_time in [0.35,1.8,3.54,4.94,6.12,7.38,8.35,9.52,10.94,11.67,13.63,16.0,16.6]:
		while launch.elapsed<shot_time and launch.active: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join("launch%d.jpg"%roundi(shot_time*100)),.97)
	assert(not paused and peak._final and cam.current and not cargo.visible)
	print("PASS ascent route")
	quit()
