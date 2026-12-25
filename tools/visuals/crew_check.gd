extends SceneTree
## Launch two headless instances with --script res://tools/visuals/crew_check.gd
## and -- host / -- guest. Bind only to loopback; stage the crew at each station.
var game
var net
var host:=false
var id:int
func _initialize():
	if not OS.get_cmdline_user_args().has("host") and not OS.get_cmdline_user_args().has("guest"):
		quit(2)
		return
	host=OS.get_cmdline_user_args().has("host")
	timer.call_deferred()
	run.call_deferred()
func timer():
	await create_timer(55.).timeout
	print("TIMEOUT ",game.systems.state if is_instance_valid(game) else "setup")
	quit(2)
func look(j:int):
	var d:Vector3=game.systems.POINT[j]-game.members[id].pos-Vector3.UP*1.66
	game.yaw=atan2(-d.x,-d.z)
	game.pitch=asin(d.normalized().y)
func click(j:int):
	look(j)
	game._engine_press.rpc_id(1,game.yaw,game.pitch)
func run():
	net=root.get_node("Network")
	if host:
		var peer=ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		if peer.create_server(27919,1)!=OK:
			quit(2)
			return
		net.multiplayer.multiplayer_peer=peer
		net.players={1:{"name":"Pilot","color":0}}
		print("HOST_READY")
		while net.players.size()<2: await process_frame
		net.start_game()
	else:
		if net.join("127.0.0.1",27919)!=OK:
			quit(2)
			return
	await scene_changed
	game=current_scene
	game.preloading=true
	while not net.in_game: await process_frame
	var e=game.systems
	for who in game.members:
		if who!=1: id=who
	if host:
		game.members[1].pos=game.HELM
		game.accepted=true
		game.interact(1)
		var hit=game.Belt.Hit.new()
		hit.index=0
		hit.point=Vector3(1.,-.3,5.)
		hit.normal=Vector3.LEFT
		hit.load_speed=49.
		hit.closing=50.
		game._damage_ship(hit)
		assert(game.pilot==1 and e.faults()==3)
		game.members[id].pos=Vector3(-2.51,.04,2.74)
		while not e.state.held.has(id): await process_frame
		print("SERVER PICKUP")
		game.members[id].pos=Vector3(-2.675,e.LEVEL,5.86)
		while e.down(0): await process_frame
		assert(e.state.held.is_empty())
		print("SERVER REPLACED")
		game.members[id].pos=Vector3(2.675,e.LEVEL,5.86)
		while e.down(1): await process_frame
		print("SERVER COOL")
		game.members[id].pos=Vector3(0.,e.LEVEL,5.86)
		while e.down(2): await process_frame
		print("SERVER PHASE OK")
		await create_timer(.8).timeout
		assert(e.faults()==0 and game.pilot==0)
		e.impact(1)
		e.state.remaining=.7
	else:
		while e.faults()!=3: await process_frame
		assert(game.pilot==1)
		game._request.rpc_id(1,false)
		while not e.state.held.has(id) or game.members[id].pos.y>0.: await process_frame
		print("CLIENT PICKUP")
		var slot:int=1+e.state.fuse
		for action in [[0,e.ISOLATED],[slot,e.EMPTY],[slot,e.FITTED],[0,e.ONLINE]]:
			click(action[0])
			while e.state.stage[0]!=action[1]: await process_frame
		while game.members[id].pos.x<1.: await process_frame
		assert(e.state.held.is_empty())
		print("CLIENT COOL")
		look(4)
		Input.action_press("use_item")
		while e.state.temp>e.state.goal+1.: await process_frame
		Input.action_release("use_item")
		while game.members[id].pos.x>1.: await process_frame
		look(5)
		Input.action_press("use_item")
		while e.state.stage[2]!=e.ALIGN: await process_frame
		while absf(e.phase()-e.state.phase_goal)>1.: await process_frame
		Input.action_release("use_item")
		await create_timer(.22).timeout
		click(6)
		while e.faults()>0: await process_frame
		print("CLIENT REPAIRED")
	while e.state.blast<=0.: await process_frame
	print("BLAST")
	await scene_changed
	game=current_scene
	game.preloading=true
	while not net.in_game: await process_frame
	assert(game.members.size()==2 and game.systems.faults()==0 and game.breach<0 and not game.accepted)
	print("PASS RESTART ",game.uid)
	await create_timer(.4 if host else .18).timeout
	quit()
