extends SceneTree
var scene
var failed := 0
func _initialize(): run.call_deferred()

func verify(ok,label):
	if not ok: failed+=1
	print("OK " if ok else "FAIL ",label)

func player(id,pos):
	var d=load("res://scenes/player/player.tscn").instantiate()
	d.name=str(id)
	if id!=1: d.set_meta("bot_id",id)
	d.position=pos
	scene.add_child(d)
	return d

func run():
	scene=Node3D.new()
	root.add_child(scene)
	current_scene=scene
	var d=load("res://scenes/depot/depots.gd").new()
	scene.add_child(d)
	var pos=d.stations[0].position
	var p=player(1,pos+Vector3(0,.1,-1))
	var f=player(1001,pos+Vector3(2,.1,-1))
	var c=load("res://scenes/props/pole.tscn").instantiate()
	c.position=pos+Vector3(0,.48,-2)
	scene.add_child(c)
	for i in 25: await physics_frame
	verify(c.price==1000 and get_nodes_in_group("shipment").size()==1,"unique payload")
	p.grab_parcel(c)
	await physics_frame
	verify(p.held_parcel==c and c.is_carried() and not c.is_lifted(),"solo")
	p._put_down()
	p.teleport_to(d.stations[1].position+Vector3(0,.1,-1.7))
	for i in 42: await physics_frame
	verify(d.near(c.position)==0 and c.revision==0 and c.price==1000,"leaving does not bring a parked capsule forward")
	p.teleport_to(pos+Vector3(0,.12,-1))
	d.checkpoint=0
	for i in 14: await physics_frame
	p.grab_parcel(c)
	await physics_frame
	f.grab_parcel(c)
	await physics_frame
	verify(f.held_parcel==c and c.is_lifted() and p._carry_mode()==3,"tandem")
	c.heat=.8
	for i in 35: await physics_frame
	verify(c.heat<.7,"stabilized")
	c.take_damage(120.)
	for i in 45: await physics_frame
	verify(not p.held_parcel and not f.held_parcel and not c.is_carried() and not c.freeze,"broken releases carriers")
	verify(c.price==1000 and c.revision==1 and d.near(c.position)==0,"repaired at first station")
	c.take_damage(10.)
	var partial=c.price
	d.checkpoint=4
	c.position=Vector3(120,180,-4736)
	c._support_y=c.position.y
	c.linear_velocity=Vector3.ZERO
	c.sleeping=false
	for i in 165: await physics_frame

	verify(c.price==partial and d.near(c.position)==4 and c.revision==2,"mountain return above sea level")
	p.teleport_to(c.position+Vector3(0,.01,1.1))
	for i in 18: await physics_frame
	p.grab_parcel(c)
	await physics_frame
	c.heat=1.
	p.is_sprinting=true
	p.velocity=Vector3(7,0,0)
	Input.action_press("sprint")
	Input.action_press("move_right")
	p._sprint_hold=.5
	for i in 4: await physics_frame
	Input.action_release("sprint")
	Input.action_release("move_right")
	verify(not c.is_carried() and c.price<partial,"thermal release")
	d.command(p,"buy","atlas",0)
	d.command(p,"buy","atlas",0)
	verify(d.stock.get(1,{}).get("atlas",0)==1 and d.cash==125,"map is a one-time purchase")
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_M
	key.pressed=true
	d.menu._input(key)
	for i in 12: await process_frame
	var atlas=d.menu.panel.find_child("Atlas",true,false)
	verify(atlas and atlas.targets.size()==3 and p.input_blocked,"M tracks both couriers and cargo")
	atlas.show_world()
	var world=load("res://scenes/world/frontier.gd")
	var all_visible:=true
	for site in world.CAMPS:
		if not Rect2(Vector2.ZERO,atlas.size).has_point(atlas.project(site)): all_visible=false
	verify(all_visible and atlas.zoom>0.,"world overview covers all 15 camps")
	atlas.show_route()
	for i in 4: await process_frame
	atlas.locate(c)
	await process_frame
	verify(atlas.focus==c and atlas.center.distance_to(Vector2(c.position.x,c.position.z))<1.,"focus cargo")
	d.menu._input(key)
	verify(not d.menu.visible and not p.input_blocked,"map restores control")
	var spare=load("res://scenes/props/pole.tscn").instantiate()
	spare.position=pos+Vector3(-3,.5,-2)
	d.checkpoint=-1
	scene.add_child(spare)
	spare.take_damage(200.)
	await process_frame
	verify(spare.revision==1 and d.near(spare.position)==0,"before first checkpoint uses origin")
	for i in 58: await physics_frame
	spare.position=pos+Vector3(-3,3.8,-2)
	spare.linear_velocity=Vector3.DOWN*4.
	spare.sleeping=false
	for i in 79: await physics_frame
	verify(spare.price>0 and spare.price<spare.base_price and spare.revision==1,"physical impact damages casing")
	spare.queue_free()
	c.server_deliver(c.global_transform)
	c.take_damage(500)
	c.server_return_to_path()
	await physics_frame
	verify(c.is_delivered and c.revision==2,"final delivery permanent")
	print("FAILURES ",failed)
	quit(failed)
