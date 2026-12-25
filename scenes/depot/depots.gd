extends Node3D
## Server owns the wallet, inventory, checkpoints and work orders.
## Movement/health still belong to each player, as in player.gd.
const Station := preload("res://scenes/depot/station.gd")
const Catalog := preload("res://scenes/depot/catalog.gd")
const Salvage := preload("res://scenes/depot/salvage.gd")
const Menu := preload("res://scenes/depot/store_ui.gd")
const REVIVE := 45
const PAY := 80
const RATE := 15
const PRICE := 150
const SALE_TIME := 5.
const JOB_TIME := 2.5
const IDLE := 20.
const SITES := [
	Vector3(-12,.23,1893),Vector3(-12,-2.27,-2338),Vector3(-12,.51,-3404),
	Vector3(-13,1.07,-4397),Vector3(-43,180.46,-4762.2)]
var stations := []
var metal := []
var cash := 150
var checkpoint := -1
var stock := {}
var scrap := {}
var taken := {}
var new_pickups := PackedInt32Array()
var orders := {}
var pending := {}
var safety := {}
var waiting := {}
var wipe := 0.
var tick := 0.
var dirty := false
var menu
var radar: Label3D

func _ready():
	add_to_group("depots")
	for k in SITES.size():
		var s := Station.new()
		s.name = "Station_%02d"%(k+1)
		s.position = SITES[k]
		if k==0: s.position.y += IceRiver.river_y(s.position.z)
		add_child(s)
		s.build(k)
		stations.append(s)
		# A visible sample beside each forecourt.
		add_metal(s.position+Vector3(4,-.17,2.1))
	# A streamed arrival seeds the route once the maze and lake exist.
	if not Network.arriving or get_parent().has_node("ZoneA_IceRiver/IceRiver"):
		seed_route.call_deferred()
	radar = Station.sign_at(self,"",Vector3.ZERO,.21)
	radar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	radar.no_depth_test = true
	radar.hide()
	menu = Menu.new()
	menu.depot = self
	add_child(menu)

func seed_route():
	var count := 0
	for pos in Salvage.route(get_tree()):
		add_metal(pos)
		count += 1
		if Network.arriving and count % 16 == 0:
			await get_tree().process_frame

func add_metal(pos: Vector3):
	var m := Station.put(self,"Salvage",pos,94.)
	m.rotation.y = metal.size()*2.4
	metal.append(m)
	if taken.has(metal.size()-1): m.hide()

func online() -> bool:
	return Network.is_online() and Network.in_game

func sheltered(pos: Vector3) -> bool:
	for s in stations:
		var a: Vector3=pos-s.position
		if absf(a.y)>3. or a.z>1. or a.z< -8.2: continue
		if absf(a.x)<6.2 or (a.x>6.2 and a.x<10.5 and a.z> -5.2): return true
	return false

func near(pos: Vector3) -> int:
	for s in stations:
		var a: Vector3 = pos-s.position
		if absf(a.x)<6.2 and absf(a.y)<3 and a.z>=-8.2 and a.z<3.6:
			return s.index
	return -1

func nearest(pos: Vector3, limit: float) -> int:
	var best := -1
	var d := limit*limit
	for i in metal.size():
		if taken.has(i): continue
		var r := pos.distance_squared_to(metal[i].position)
		if r<d:
			d=r
			best=i
	return best

func interact(p) -> bool:
	var i := nearest(p.global_position,2.35)
	if i<0: return false
	send(p,"pick","",i)
	return true

func send(p, action: String, key := "", number := 0):
	if multiplayer.is_server():
		command(p,action,key,number)
	elif online():
		request.rpc_id(1,action,key,number)

@rpc("any_peer","call_remote","reliable")
func request(action: String,key: String,number: int):
	if multiplayer.is_server() and online():
		command(Network.find_player(multiplayer.get_remote_sender_id()),action,key,number)

func command(p,action: String,key: String,number: int):
	if not is_instance_valid(p) or p.is_dead: return
	var id: int = p.peer_id
	if orders.has(id):
		if action == "work": orders[id].held = number==1
		return
	if p.gear.has("stun") or p.carried_by: return
	var at_shop := near(p.global_position)>=0
	var bag: Dictionary = stock.get(id,{})
	match action:
		"pick":
			if number<0 or number>=metal.size() or taken.has(number): return
			var reach := 8. if p.gear.has("magnet") else 2.6
			if p.global_position.distance_to(metal[number].position)>reach: return
			taken[number]=true
			if online(): new_pickups.append(number)
			metal[number].hide()
			scrap[id]=scrap.get(id,0)+1
			if not p.gear.has("magnet"): effect(id,"reach")
		"sell":
			if not at_shop or scrap.get(id,0)<1: return
			cash+=scrap[id]*RATE
			scrap[id]=0
		"revive":
			var f = Network.find_player(number)
			if not f or not f.is_dead or f==p or cash<REVIVE or waiting.has(number) or orders.has(number): return
			cash-=REVIVE
			bring_back(f)
		"buyout":
			if not orders.has(number) or cash<orders[number].cost: return
			cash-=orders[number].cost
			free_worker(number)
		"buy":
			if not at_shop or not Catalog.ITEMS.has(key): return
			var price: int = Catalog.ITEMS[key][1]
			if cash<price or (key in Catalog.UNIQUE and bag.has(key)): return
			cash-=price
			bag[key]=bag.get(key,0)+1
			stock[id]=bag
			effect(id,"reach")
			if key in Catalog.TORCHES: effect(id,key)
		"use":
			if key=="atlas" or not Catalog.ITEMS.has(key) or bag.get(key,0)<=0: return
			if not use_item(p,key): return
			if key not in Catalog.UNIQUE:
				bag[key]-=1
				if bag[key]==0: bag.erase(key)
		_: return
	publish()

func target_for(p):
	var closest = null
	var distance := 4.
	for f in get_tree().get_nodes_in_group("player"):
		if p==f or f.is_dead or f.carried_by or orders.has(f.peer_id) or safety.has(f.peer_id): continue
		var d: float = p.global_position.distance_to(f.global_position)
		if d<distance:
			distance=d
			closest=f
	return closest

func available(p,key: String) -> bool:
	if key=="sled" and p.gear.has(key): return true
	if p.gear.has(key) or p.carried_by or p.is_dead or orders.has(p.peer_id): return false
	if key=="thaw": return p.is_frozen or p.frost>0.
	if p.is_frozen: return false
	if key=="heal": return p.health<p.max_health if p.is_local else p._net_hp<.999
	if key=="sled" or key.begins_with("arm_") or key.begins_with("leg_"):
		if p.held_limb or p.held_friend or p.held_parcel or p.ice_axes or p.gear.has("sled"): return false
		if key=="sled": return not p.is_swimming and not p.is_diving and p.arms_count()>0 and not p.sitting
	if Catalog.ITEMS[key][2]==3: return target_for(p)!=null
	return true

func use_item(p,key: String) -> bool:
	if not available(p,key): return false
	if Catalog.ITEMS[key][2]==3:
		p=target_for(p)
		safety[p.peer_id]=14.
	if key.begins_with("arm_") or key.begins_with("leg_"):
		p._limb_manager().spawn(p.peer_id,key,Vector3.ZERO,p.peer_id)
	else:
		effect(p.peer_id,key)
	return true

func effect(id: int,key: String,pos:=Vector3.ZERO):
	apply_effect(id,key,pos)
	if online(): apply_effect.rpc(id,key,pos)

@rpc("authority","call_remote","reliable")
func apply_effect(id: int,key: String,pos: Vector3):
	var p=Network.find_player(id)
	if not p: return
	if key in Catalog.TORCHES:
		p.torch_type=key
		p.torch_on=true
	elif key=="sled":
		p.set_sled(not p.gear.has("sled"))
	elif key=="store" or key=="revive":
		p.set_sled(false)
		p.gear.clear()
	elif Catalog.ITEMS.has(key) and Catalog.ITEMS[key][4]>0:
		p.gear[key]=float(Catalog.ITEMS[key][4])
		if key=="lamp": p.torch_on=true
	if key=="reach": p.suit.reach()
	if key=="slap":
		p.suit.jolt(.65)
		p.gear["stun"]=1.
		stations[clampi(int(pos.x),0,4)].slap(p.global_position)
	if not p.is_local: return
	match key:
		"revive":
			if pos!=Vector3.ZERO: p.set_checkpoint(pos)
			p.respawn()
			p._set_limbs_net(15)
		"release": p.teleport_to(pos)
		"store":
			p.teleport_to(pos)
			p.sitting=false
			p.visual.rotation.y=0.
		"heal":
			p.health=minf(p.max_health,p.health+45.)
			p.health_changed.emit(p.health,p.max_health)
		"thaw":
			if p.is_frozen: p._break_free()
			p.frost=0.
			p._update_ice_mask()
		"bounce": p.launch(12.,0.,0.,0.,true)
		"stun","slap":
			p._flop_t=p.FLOP_TIME
			p._shake=.38
			if key=="slap": p.velocity=Vector3(0,2,2)
		"penalty":
			for limb in ["arm_l","leg_r"]:
				if p.has_limb(limb) and (p.arms_count() if limb=="arm_l" else p.legs_count())>1:
					p.lose_limb(limb)
					break

func publish():
	dirty=false
	if online():
		snapshot.rpc(cash,checkpoint,stock,scrap,new_pickups,orders,pending,safety.keys())
		new_pickups.clear()

@rpc("authority","call_remote","reliable")
func snapshot(coins: int,point: int,bags: Dictionary,loads: Dictionary,found: PackedInt32Array,jobs: Dictionary,sales: Dictionary,safe: Array):
	cash=coins
	checkpoint=point
	stock=bags
	scrap=loads
	for i in found:
		taken[i]=true
		if i<metal.size(): metal[i].hide()
	orders=jobs
	pending=sales
	safety.clear()
	for id in safe: safety[id]=1.

# Only an actual put-down creates a sale. Allow the remote owner one
# round trip to leave the lifted pose before starting the five seconds.
func dropped(holder,f):
	if not multiplayer.is_server() or f.is_dead or holder.is_dead or safety.has(f.peer_id) or orders.has(f.peer_id): return
	for s in stations:
		var predicted: Vector3 = holder.global_position-holder.visual.global_basis.z*1.1
		if s.in_bay(predicted) or (f.is_local and s.in_bay(f.global_position)):
			pending[f.peer_id]={"at":s.index,"seller":holder.peer_id,"t":0.,"grace":.55}
			dirty=true
			return

func sale_tick(dt: float):
	for id in pending.keys():
		var sale= pending[id]
		var f=Network.find_player(id)
		var seller=Network.find_player(sale.seller)
		if not f or f.is_dead or f.carried_by or not seller or seller.is_dead or orders.has(sale.seller):
			pending.erase(id)
		elif not stations[sale.at].in_bay(f.global_position):
			sale.grace-=dt
			if sale.t>0. or sale.grace<=0.: pending.erase(id)
		else:
			sale.t+=dt
			if sale.t>=SALE_TIME:
				pending.erase(id)
				cash+=PAY
				var next:=mini(sale.at+1,stations.size()-1)
				orders[id]={"at":next,"cost":PRICE,"task":0,"progress":0.,"idle":0.,"strikes":0,"held":false}
				effect(id,"store",landing(next,id))
		dirty=true

func landing(n: int,id: int) -> Vector3:
	var ids := []
	for p in get_tree().get_nodes_in_group("player"): ids.append(p.peer_id)
	ids.sort()
	var slot:=maxi(0,ids.find(id))
	return stations[n].position+Vector3((slot%6-2.5)*1.24,.25,-1.35-(slot/6%3)*1.22)

func free_worker(id: int):
	var p=Network.find_player(id)
	if p:
		var site: int=orders[id].at
		for other in get_tree().get_nodes_in_group("player"):
			if other==p or p.global_position.distance_squared_to(other.global_position)>1.21: continue
			for i in 6:
				var clear:=true
				var spot: Vector3=stations[site].position+Vector3((i-2.5)*1.3,.15,-.35)
				for player in get_tree().get_nodes_in_group("player"):
					if player!=p and player.global_position.distance_squared_to(spot)<1.44: clear=false
				if clear:
					effect(id,"release",spot)
					break
			break
	orders.erase(id)
	safety[id]=30.
	dirty=true

func job_pos(order) -> Vector3:
	return stations[order.at].position+Station.SPOTS[order.task]

func work_tick(dt: float):
	for id in orders.keys():
		var p=Network.find_player(id)
		if not p:
			orders.erase(id)
			dirty=true
			continue
		var job=orders[id]
		var auto_bot: bool = p.is_bot and not p.controlled
		var close: bool = p.global_position.distance_to(job_pos(job))<=1.85
		var working: bool = close and job.held and not p.gear.has("stun")
		if working or (auto_bot and close):
			job.progress+=dt
			job.idle=0.
			if job.progress>=JOB_TIME:
				job.progress=0.
				job.cost-=30
				job.task=(job.task+1)%Station.JOBS.size()
				if job.cost<=0: free_worker(id)
		else:
			job.progress=0.
			job.idle+=dt
			if job.idle>=IDLE:
				job.strikes+=1
				job.idle=0.
				effect(id,"slap",Vector3(job.at,0,0))
				if job.strikes%2==0: effect(id,"penalty")
		dirty=true

func bring_back(p):
	var id: int = p.peer_id
	waiting[id]=4.
	safety[id]=10.
	effect(id,"revive",landing(checkpoint,id) if checkpoint>=0 else Vector3.ZERO)
	dirty=true

func team_tick(players: Array,dt: float):
	var lost=[]
	var alive=false
	for p in players:
		var id: int = p.peer_id
		if orders.has(id): continue
		if p.is_dead:
			if not waiting.has(id): lost.append(p)
			else: alive=true
			continue
		waiting.erase(id)
		if not p.is_bot or p.controlled: alive=true
		for i in range(stations.size()-1,checkpoint,-1):
			var a: Vector3 = p.global_position-stations[i].position
			if absf(a.y)<4.5 and Vector2(a.x,a.z).length()<(12. if i==4 else 20.):
				checkpoint=i
				dirty=true
				break
		if p.gear.has("magnet"):
			var i:=nearest(p.global_position,8.)
			if i>=0: command(p,"pick","",i)
	wipe=wipe+dt if not alive and not lost.is_empty() else 0.
	if wipe>=3.:
		for p in lost: bring_back(p)
		wipe=0.

# Dropped spares can wedge a worker halfway between tasks. Step over only
# those parts the bot actually encounters, restoring contact as it moves away.
func _worker_contact(p: CharacterBody3D, automated: bool) -> void:
	var parts: Array = p.get_meta("shift_parts", [])
	for i in range(parts.size() - 1, -1, -1):
		var part = parts[i]
		if not is_instance_valid(part):
			parts.remove_at(i)
		elif not automated or p.global_position.distance_squared_to(part.global_position) > 2.25:
			p.remove_collision_exception_with(part)
			parts.remove_at(i)
	if automated:
		for i in p.get_slide_collision_count():
			var body := p.get_slide_collision(i).get_collider() as RigidBody3D
			if body and body.is_in_group("limb_part") and not parts.has(body):
				p.add_collision_exception_with(body)
				parts.append(body)
	if parts.is_empty():
		if p.has_meta("shift_parts"): p.remove_meta("shift_parts")
	else:
		p.set_meta("shift_parts", parts)


func _physics_process(dt: float):
	if Network.is_online() and not Network.in_game: return
	var players=get_tree().get_nodes_in_group("player")
	var host:=multiplayer.is_server()
	if host:
		for timers in [safety,waiting]:
			for id in timers.keys():
				timers[id]-=dt
				if timers[id]<=0.:
					timers.erase(id)
					dirty=true
		sale_tick(dt)
		work_tick(dt)
	for p in players:
		var id: int = p.peer_id
		var working:=orders.has(id)
		if working!=p.on_shift:
			# Players cannot barricade a work order. Geometry still collides.
			for other in players:
				if other==p: continue
				if working:
					p.add_collision_exception_with(other)
					other.add_collision_exception_with(p)
				elif not orders.has(other.peer_id):
					p.remove_collision_exception_with(other)
					other.remove_collision_exception_with(p)
			p.on_shift=working
		p.sale_wait=p.is_bot and not p.controlled and pending.has(id)
		if p.is_bot and (p.on_shift or p.has_meta("shift_parts")):
			_worker_contact(p, p.is_local and p.on_shift and not p.controlled)
		if not p.on_shift or not p.is_local: continue
		var job=orders[id]
		var s=stations[job.at]
		var a: Vector3=p.global_position-s.position
		if absf(a.x)>4.65 or a.z>0.58 or a.z< -4.38 or absf(a.y)>3.6:
			p.global_position=s.position+Vector3(clampf(a.x,-4.6,4.6),.06,clampf(a.z,-4.32,.52))
			p.velocity=Vector3.ZERO
		if p.is_bot and not p.controlled:
			var dir: Vector3=job_pos(job)-p.global_position
			p.work_move=Vector2(dir.x,dir.z).limit_length(1.) if dir.length()>.64 else Vector2.ZERO
		else:
			var pressed: bool = p.controlled and not p.input_blocked and Input.is_action_pressed("interact")
			if pressed!=p.job_pressed:
				p.job_pressed=pressed
				send(p,"work","",int(pressed))
	tick+=dt
	if tick<.15: return
	if host:
		team_tick(players,tick)
		if dirty: publish()
	tick=0.
	displays()

func displays():
	var p=Network.local_player
	if not is_instance_valid(p): return
	radar.hide()
	if p.gear.has("scanner"):
		var i:=nearest(p.global_position,155.)
		if i>=0:
			radar.position=metal[i].position+Vector3.UP*1.1
			var d: float=p.global_position.distance_to(radar.position)
			radar.text="Металл   %d м"%roundi(d)
			radar.pixel_size=maxf(.003,d*.00042)
			radar.visibility_range_end=165.
			radar.show()
	for s in stations:
		var title: String="ПРИЁМ    5 с    +80"
		for sale in pending.values():
			if sale.at==s.index: title="ПРОДАЖА    %.1f с"%(SALE_TIME-sale.t)
		if s.bay.text!=title: s.bay.text=title
		var board: String="СЕВЕРНЫЙ СКЛАД" if checkpoint<s.index else "ТОЧКА СОХРАНЕНА"
		var tasks := {}
		for id in orders:
			var j=orders[id]
			if j.at!=s.index: continue
			tasks[j.task]=maxf(tasks.get(j.task,0.),j.progress)
			if id==p.peer_id:
				board="Выкуп %d     До удара %d с\nE   %s   %d%%"%[j.cost,ceili(IDLE-j.idle),Station.JOBS[j.task],int(j.progress*100./JOB_TIME)]

		if s.board.text!=board: s.board.text=board
		for k in s.work.size():
			var prop=s.work[k]
			prop.visible=tasks.has(k) and tasks[k]<=0.
