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
	var mountain=get_first_node_in_group("mountain")
	var c=current_scene.get_node("MainParcel")
	print("PAYLOAD ",c.position," same ",mountain.main_parcel==c," count ",get_nodes_in_group("shipment").size()," legacy ",current_scene.has_node("TestYard"))
	p.teleport_to(c.position+Vector3(-1.6,.15,1.85))
	p.camera_pivot.rotation=Vector3.ZERO
	for i in 12: await physics_frame
	await shot("case",c.position,Vector3(.53,.48,1.36),Vector3.ZERO,42.)
	p.teleport_to(c.position+Vector3(0,.15,1.25))
	for i in 12: await physics_frame
	p.grab_parcel(c)
	for i in 26: await physics_frame
	print("CARRIED ",p.held_parcel==c)
	await shot("carry",p.position,Vector3(2.42,1.7,-2.61),Vector3(0,1.08,-.32),38.)
	p._put_down()
	for i in 55: await physics_frame
	p.teleport_to(d.stations[0].position+Vector3(0,.1,-1.7))
	for i in 35: await physics_frame
	assert(c.position.z>2470 and c.revision==0 and d.checkpoint==0)
	print("BEFORE ",c.position," cp ",d.checkpoint)
	c.take_damage(110.)
	for i in 35: await physics_frame
	assert(c.revision==1 and d.near(c.position)==0 and c.price==c.base_price)
	print("CHECKPOINT ",c.position," ",d.near(c.position)," health ",c.price," rev ",c.revision)
	await shot("returned",c.position,Vector3(1.37,.68,2.1),Vector3(0,.51,0),52.)
	await shot("detail",c.position,Vector3(-.72,.4,1.25),Vector3.ZERO,40.)
	d.command(p,"buy","atlas",0)
	var buddy=load("res://scenes/player/player.tscn").instantiate()
	buddy.set_meta("bot_id",1001)
	buddy.name="1001"
	buddy.position=Vector3(-62,.19,1875)
	current_scene.add_child(buddy)
	p.teleport_to(Vector3(29,.38,1940))
	for i in 4: await physics_frame
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible=false
	d.menu.open(p,true)
	for i in 30: await process_frame
	var atlas=d.menu.panel.find_child("Atlas",true,false)
	while atlas.source: await process_frame
	await shot("atlas",p.position,Vector3(1,2.3,4),Vector3(0,1,0))
	atlas.show_route()
	for i in 30: await process_frame
	while atlas.source: await process_frame
	await shot("route",p.position,Vector3(1,2.3,4),Vector3(0,1,0))
	d.menu.close()
	print("VIEWS COMPLETE")
	quit()
