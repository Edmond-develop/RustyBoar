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
		await process_frame
		return
	print("OK ",label)

func run():
	net=root.get_node("Network")
	host=OS.get_cmdline_user_args()[0]=="host"
	if host:
		var enet:=ENetMultiplayerPeer.new()
		enet.set_bind_ip("127.0.0.1")
		if enet.create_server(23817,1)!=OK:
			quit(2)
			return
		root.multiplayer.multiplayer_peer=enet
		net.players={1:{"name":"Host","color":0}}
	else: net.join("127.0.0.1",23817)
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
	for i in 45: await physics_frame
	net.in_game=true
	for i in 25: await physics_frame
	if not host:
		p.teleport_to(d.stations[0].position+Vector3(0,.1,-2))
		for i in 20: await physics_frame
		d.send(p,"buy","heal")
	await wait_for(func():return d.cash==120,"client purchase")
	if not host:
		p.teleport_to(d.metal[0].position+Vector3.UP*.1)
		for i in 25: await physics_frame
		d.send(p,"pick","",0)
	await wait_for(func():return d.taken.has(0) and not d.metal[0].visible,"shared salvage")
	if not host:
		d.send(p,"sell")
	await wait_for(func():return d.cash==135,"client sale")
	if not host: p._die()
	await wait_for(func():return f.is_dead if host else p.is_dead,"client death")
	if host: d.send(p,"revive","",f.peer_id)
	await wait_for(func():return d.cash==90 and not f.is_dead and not p.is_dead,"paid revive")
	if not host: p.teleport_to(d.stations[0].position+Vector3(8.37,.1,-1.62))
	for i in 36: await physics_frame
	if host:
		d.safety.clear()
		p.visual.rotation.y=0.
		p._lift_call(f,true,Vector3.ZERO)
		for i in 30: await physics_frame
		p._lift_call(f,false,Vector3.ZERO)
	await wait_for(func():return d.pending.size()==1,"sale started")
	await wait_for(func():return d.cash==170 and d.orders.size()==1,"sale confirmed",8)
	if not host:
		await wait_for(func():return d.near(p.position)==1 and p.on_shift,"client transported")
		p.teleport_to(d.job_pos(d.orders[p.peer_id])+Vector3.UP*.1)
		Input.action_press("interact")
	await wait_for(func():return d.orders.values()[0].cost==120,"work verified")
	if not host: Input.action_release("interact")
	for i in 18: await physics_frame
	if host: d.send(p,"buyout","",f.peer_id)
	await wait_for(func():return d.cash==50 and d.orders.is_empty(),"buyout")
	for i in 35: await physics_frame
	p._die()
	await wait_for(func():return not p.is_dead and not f.is_dead and d.near(p.global_position)==1,"team revival",8.)
	print("NETWORK PASS")
	if host: await create_timer(.35).timeout
	net.in_game=false
	root.multiplayer.multiplayer_peer.close()
	quit()
