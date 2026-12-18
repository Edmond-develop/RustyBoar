extends SceneTree
var scene
var failed := 0

func _initialize():
	run.call_deferred()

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
	var p=player(1,pos+Vector3(0,.1,-2))
	var f=player(1001,pos+Vector3(3,.1,-2))
	for i in 16: await physics_frame
	verify(d.stations.size()==5 and d.checkpoint==0 and p.is_on_floor(),"station and checkpoint")
	d.menu.open(p)
	for k in 6:
		d.menu.choose(k)
		await process_frame
	d.menu.close()
	verify(not p.input_blocked,"menu")
	var initial=d.cash
	d.command(p,"sell","",0)
	d.command(p,"pick","",0)
	d.command(p,"buy","unknown",0)
	verify(d.cash==initial and d.taken.is_empty(),"reject invalid and distant requests")
	p.position=d.metal[0].position
	d.command(p,"pick","",0)
	d.command(f,"pick","",0)
	d.command(p,"sell","",0)
	d.command(p,"sell","",0)
	verify(d.cash==initial+15 and d.taken.size()==1,"metal credited once")
	p.teleport_to(pos+Vector3(0,.1,-2))
	d.command(p,"buy","sled",0)
	d.command(p,"buy","sled",0)
	d.command(p,"buy","heal",0)
	d.command(p,"use","sled",0)
	verify(p.gear.has("sled") and d.cash==15 and d.stock[1].size()==1,"wallet and sled")
	Input.action_press("move_forward")
	for i in 23: await physics_frame
	Input.action_release("move_forward")
	verify(p.velocity.length()>1.,"sled acceleration")
	d.command(p,"use","sled",0)
	verify(not p.gear.has("sled") and not p._sled.visible,"dismount")
	d.cash=500
	d.command(p,"buy","stun",0)
	d.command(p,"use","stun",0)
	verify(f.gear.has("stun"),"stun nearest")
	for i in 185: await physics_frame
	verify(not f.gear.has("stun"),"stun recovery")
	f._die()
	for i in 325: await physics_frame
	verify(f.is_dead,"single death waits")
	d.command(p,"revive","",1001)
	d.command(p,"revive","",1001)
	verify(not f.is_dead and d.cash==425,"paid revival once")
	d.safety.clear()
	p.teleport_to(pos+Vector3(8.37,.1,-.38))
	f.teleport_to(pos+Vector3(8.37,.1,-2))
	p.visual.rotation=Vector3.ZERO
	for i in 20: await physics_frame
	verify(d.pending.is_empty(),"walking through bay is safe")
	p._lift_call(f,true,Vector3.ZERO)
	p._lift_call(f,false,Vector3.ZERO)
	for i in 36: await physics_frame
	verify(d.pending.has(1001),"put down starts countdown")
	f.teleport_to(pos+Vector3(8.37,.05,.92))
	for i in 4: await physics_frame
	verify(d.pending.is_empty() and d.cash==425,"exit cancels")
	p.visual.rotation=Vector3.ZERO
	p._lift_call(f,true,Vector3.ZERO)
	p._lift_call(f,false,Vector3.ZERO)
	for i in 292: await physics_frame
	verify(d.cash==425 and not f.on_shift,"no early sale")
	for i in 16: await physics_frame
	verify(d.cash==505 and f.on_shift and d.near(f.position)==1 and d.checkpoint==0,"sale to next store")
	if f.on_shift:
		f.teleport_to(d.stations[1].position+Vector3(2,.05,-2))
		d.orders[1001].idle=19.99
		for i in 4: await physics_frame
		verify(f.gear.has("stun"),"idle slap")
		d.orders[1001].idle=19.99
		for i in 4: await physics_frame
		verify(f.limb_mask!=15,"idle penalty")
		f.teleport_to(d.job_pos(d.orders[1001])+Vector3.UP*.1)
		for i in 170: await physics_frame
		verify(d.orders[1001].cost==120,"cleaning discount")
		d.command(p,"buyout","",1001)
		verify(d.cash==385 and not d.orders.has(1001),"remote buyout")
	for i in 20: await physics_frame
	p.teleport_to(d.landing(4,1))
	for i in 14: await physics_frame
	verify(d.checkpoint==4,"highest checkpoint")
	var before=d.cash
	p._die()
	f._die()
	for i in 210: await physics_frame
	verify(not f.is_dead and not p.is_dead and d.cash==before and d.near(f.position)==4 and d.near(p.position)==4,"wipe free at latest shop")
	d.command(p,"buy","arm_r",0)
	d.command(p,"use","arm_r",0)
	verify(is_instance_valid(p.held_limb) and p.held_limb.kind=="arm_r","real spare arm")
	p._drop_limb(Vector3.ZERO)
	d.cash=5000
	var tested=0
	for key in d.Catalog.ITEMS:
		p.teleport_to(d.stations[4].position+Vector3(0,.15,-2.))
		f.teleport_to(d.stations[4].position+Vector3(1.7,.15,-2.))
		d.safety.clear()
		if key=="thaw": p.frost=.5
		if key=="heal": p.health=45.
		if key!="sled": d.command(p,"buy",key,0)
		d.command(p,"use",key,0)
		await physics_frame
		var ok=not d.stock[1].has(key)
		if key in d.Catalog.TORCHES:
			var money=d.cash
			d.command(p,"buy",key,0)
			ok=d.stock[1].get(key,0)==1 and p.torch_type==key and p.torch_on and d.cash==money
		elif key=="atlas":
			ok=d.stock[1].get("atlas",0)==1
		elif key=="sled":
			ok=p.gear.has("sled")
			d.command(p,"use",key,0)
		elif key.begins_with("leg") or key.begins_with("arm_"):
			ok=ok and p.held_limb!=null and p.held_limb.kind==key
			if p.held_limb: p._drop_limb(Vector3.ZERO)
		elif key=="heal": ok=ok and p.health==90.
		elif key=="thaw": ok=ok and p.frost<=.01
		elif key=="bounce": ok=ok and f.velocity.y>8.
		else: ok=ok and (f if d.Catalog.ITEMS[key][2]==3 else p).gear.has(key)
		if ok: tested+=1
		else: print("ITEM FAILED ",key)
	verify(tested==d.Catalog.ITEMS.size(),"all catalogue entries activated: "+str(tested))
	p.gear.clear()
	f.gear.clear()
	d.orders[f.peer_id]={"at":4,"cost":150,"task":0,"progress":0.,"idle":0.,"strikes":0,"held":false}
	f.teleport_to(d.landing(4,f.peer_id))
	d.cash=0
	for i in 1450:
		await physics_frame
		if d.orders.is_empty(): break
	if not d.orders.is_empty(): print("JOB",d.orders, f.position-d.stations[4].position," movement ",f.work_move," vel ",f.velocity)
	verify(d.orders.is_empty() and d.cash==0,"work off entire debt at final station")
	await physics_frame
	verify(not f.has_meta("shift_parts"),"worker contact restored after shift")
	print("FAILED COUNT ",failed)
	quit(failed)
