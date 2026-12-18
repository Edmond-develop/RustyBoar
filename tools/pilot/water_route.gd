extends SceneTree
# In-world inspection with the regular renderer and the real player/camera rig.
# --audio-driver Dummy --script tools/pilot/water_route.gd -- OUTPUT_DIR
const FP := preload("res://scenes/player/fp_view.gd")
var p
var cam:Camera3D
var folder:String
var lake

func _initialize():
	run.call_deferred()

func advance(steps:int):
	for i in steps:
		p._update_visual(1./60.,Vector3.FORWARD,2.4,false)

func shot(label:String,pos:Vector3,target:Vector3):
	cam.global_position=pos
	cam.look_at(target)
	cam.make_current()
	for i in 8: await process_frame
	await save_frame(label)

func save_frame(label:String):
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
	p=net.local_player
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	lake=get_first_node_in_group("ice_lake")
	p._lake=lake
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.hide()
	cam=Camera3D.new()
	cam.fov=41.
	root.add_child(cam)
	FP.enabled=false
	for i in 4: await physics_frame
	var center:=Vector3.ZERO
	for hole in lake.circles:
		if hole.z>6. and abs(hole.x)<300. and hole.y>330.:
			center=Vector3(hole.x,lake.water_y(hole.y),hole.y)
			break
	print("WATER ",center)
	p.teleport_to(center-Vector3.UP*p.float_depth)
	p._enter_water()
	p._plunge_t=0.
	p._surface()
	p.velocity=Vector3.FORWARD*2.35
	advance(80)
	await create_timer(.97).timeout
	var side:=Vector3(1.98,.65,-2.36)
	for i in 5:
		await shot("swim"+str(i),center+side,center-Vector3.FORWARD*.03)
		for j in 15:
			advance(1)
			await physics_frame
	FP.enabled=true
	for i in 32:
		p.camera_pivot.rotation.x=-.41
		advance(1)
		await physics_frame
		if i in [9,20,30]: await save_frame("first"+str(i))
	FP.enabled=false
	for i in 3: await physics_frame
	p._leave_water_state()
	var bank:=center+Vector3.RIGHT*10.
	while lake.is_hole(bank.x,bank.z,2.): bank.x+=1.
	bank.y=lake.river_y(bank.z)+.03
	p.teleport_to(bank)
	p.velocity=Vector3.ZERO
	p.visual.rotation=Vector3.ZERO
	advance(60)
	p.frost=p.frost_max
	p._update_ice_mask()
	p._freeze_solid()
	var eye:=bank+Vector3(1.03,1.3,-3.93)
	for n in [15,14,10,24]:
		advance(n)
		await shot("ice"+str(n),eye,bank+Vector3.UP*1.03)
	p._break_progress=.73
	advance(3)
	await shot("fracture",eye,bank+Vector3.UP*1.03)
	FP.enabled=true
	for i in 12:
		p.camera_pivot.rotation.x=0.
		advance(1)
		p._update_visor()
		await physics_frame
	await save_frame("inside")
	p._break_free()
	advance(10)
	print("WATER COMPLETE")
	for node in current_scene.find_children("*","AudioStreamPlayer3D",true,false): node.stop()
	for i in 15: await process_frame
	quit()
