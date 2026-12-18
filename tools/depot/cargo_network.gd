extends SceneTree
# Run two headless instances with -- host and -- client on loopback.
var net
var host
var finished:=false
var d
var p
var f
var scene

func _initialize():
	run.call_deferred()

func wait_for(pred,label,limit:=6.):
	var until:=Time.get_ticks_msec()+int(limit*1000)
	while not pred.call() and Time.get_ticks_msec()<until:
		await physics_frame
	if not pred.call():
		print("FAIL ",label," cash ",d.cash if d else 0," pending ",d.pending if d else {}, " orders ",d.orders if d else {})
		quit(1)
		await create_timer(10.).timeout
		return
	print("OK ",label)

func run():
	net=root.get_node("Network")
	host=OS.get_cmdline_user_args()[0]=="host"
	if host:
		var enet:=ENetMultiplayerPeer.new()
		enet.set_bind_ip("127.0.0.1")
		if enet.create_server(23818,1)!=OK:
			quit(2)
			return
		root.multiplayer.multiplayer_peer=enet
		net.players={1:{"name":"Host","color":0}}
	else: net.join("127.0.0.1",23818)
	await wait_for(func():return net.players.size()==2,"lobby")
	scene=Node3D.new()
	scene.name="Test"
	root.add_child(scene)
	current_scene=scene
	d=load("res://scenes/depot/depots.gd").new()
	d.name="Depots"
	scene.add_child(d)
	for id in net.players:
		var who=load("res://scenes/player/player.tscn").instantiate()
		who.name=str(id)
		who.position=d.stations[0].position+Vector3(8.37,.1,-.38 if id==1 else -1.65)
		scene.add_child(who)
		if who.is_local: p=who
		else: f=who
	var c=load("res://scenes/props/pole.tscn").instantiate()
	c.name="MainParcel"
	c.position=d.stations[0].position+Vector3(0,.52,-2.3)
	scene.add_child(c)
	p.teleport_to(d.stations[0].position+Vector3(-.84 if host else .84,.08,-1.7))
	for i in 45: await physics_frame
	net.in_game=true
	for i in 35: await physics_frame
	if not host:
		d.send(p,"buy","atlas")
		p.grab_parcel(c)
	await wait_for(func():return c.holders.size()>=1 and d.cash==125,"remote carrier & map")
	if host: p.grab_parcel(c)
	await wait_for(func():return c.holders.size()==2 and p.held_parcel==c,"shared grip")
	for i in 16: await physics_frame
	if not host: c.take_damage(110.)
	await wait_for(func():return c.revision==1 and p.held_parcel==null and not c.is_held and c.price==1000 and d.near(c.position)==0,"remote break detaches both")
	for i in 42: await physics_frame
	if not host:
		d.menu.open(p,true)
		await process_frame
		var atlas=d.menu.panel.find_child("Atlas",true,false)
		await wait_for(func():return atlas.targets.size()==3,"crew and shipment")
		d.send(p,"buy","heal")
	if host:
		await wait_for(func():return d.cash==95,"observer ready",12.)
		p.teleport_to(d.landing(4,1))
	await wait_for(func():return d.checkpoint==4,"last store")
	for i in 22: await physics_frame
	if host:
		c.position=Vector3(95,-33,-3914)
		c.sleeping=false
	await wait_for(func():return c.revision==2 and d.near(c.position)==4,"one shared return")
	if not host:
		var atlas=d.menu.panel.find_child("Atlas",true,false)
		atlas.locate(c)
		await wait_for(func():return atlas.center.y < -4760.,"map updates from replicated return")
		d.menu.close()
		d.send(p,"buy","lamp")
		await wait_for(func():return d.cash==75,"final balance")
	else:
		await wait_for(func():return d.cash==75,"client acknowledged",10.)
	print("NETWORK PASS")
	if host: await create_timer(.6).timeout
	net.in_game=false
	root.multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	quit()
