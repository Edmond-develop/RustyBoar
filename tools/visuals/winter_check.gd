extends SceneTree
var failures:=0
func _initialize():
	run.call_deferred()

func verify(test: bool, label: String):
	if not test:
		failures+=1
		print("FAIL ",label)

func run():
	for path in ["camp_cabin","mountain_ropeway","peak_hut","peak_lodge","alpine_lift","snow_hill","snow_waste","heat_source"]:
		verify(load("res://scenes/world/"+path+".gd").can_instantiate(),path)
	var kit = load("res://scenes/world/winter_kit.gd")
	for name in ["ControlRoom","Mill","Brazier","Embers","Stove","Met","Dispatch","Refuge","Homestead","Lodge"]:
		var mesh = kit.mesh(name)
		verify(mesh!=null and mesh.get_surface_count()==1,name)
		print(name," ",mesh.get_aabb())
	for species in ["spruce","fir","cedar","scots","snag","young"]:
		var last=100000
		for tier in 3:
			var tree=kit.mesh(species+str(tier))
			var arrays=tree.surface_get_arrays(0)
			var n=arrays[Mesh.ARRAY_INDEX].size()/3
			verify(n<last and n>0 and arrays[Mesh.ARRAY_TEX_UV]!=null and arrays[Mesh.ARRAY_COLOR]!=null,species+str(tier))
			last=n
			if species=="spruce": print("Spruce ",tier," triangles ",n)
	var canopy=load("res://scenes/world/canopy.gd").new()
	root.add_child(canopy)
	canopy.register_tree(Vector3.ZERO,2.,5.)
	canopy.brush(Vector3(1.,1.,0),Vector3.FORWARD*4.)
	canopy.step(.05)
	verify(canopy.springs[Vector3.ZERO].offset.length()>.02,"contact")
	canopy.springs[Vector3.ZERO].target=Vector3.ZERO
	for i in 200: canopy.step(1./60.)
	verify(canopy.springs.is_empty(),"return to rest")
	canopy.free()
	var scene:=Node3D.new()
	root.add_child(scene)
	current_scene=scene
	var heat=load("res://scenes/world/heat_source.gd").new()
	scene.add_child(heat)
	var player=load("res://scenes/player/player.tscn").instantiate()
	player.name="1"
	player.position=Vector3(1.7,0,0)
	scene.add_child(player)
	player._set_limbs_net(14)
	player._update_heat(1.)
	verify(player._heat>1. and player.limb_mask==14,"warm without growing a limb")
	player.position.x=9.
	player._update_heat(1.)
	verify(player._heat==1. and player.limb_mask==14,"leave heat radius")
	await physics_frame
	await physics_frame
	var query:=PhysicsRayQueryParameters3D.create(Vector3(0,2,0),Vector3(0,-1,0))
	var hit:=scene.get_world_3d().direct_space_state.intersect_ray(query)
	verify(not hit.is_empty() and absf(hit.position.y-.83)<.05,"basket collision")
	for size in [Vector2(4,3.2),Vector2(6,4.5),Vector2(9,6.5)]:
		await check_house(scene,size)
	print("Winter failures ",failures)
	quit(failures)


func check_house(scene:Node3D, size:Vector2):
	# Build the actual cabin on a minimal terrain adapter and probe it in world space.
	var terrain=load("res://scenes/world/snow_waste.gd").new()
	terrain._shelter_body=StaticBody3D.new()
	scene.add_child(terrain._shelter_body)
	var house=load("res://scenes/world/camp_cabin.gd").new()
	house.process_mode=Node.PROCESS_MODE_DISABLED
	scene.add_child(house)
	house.waste=terrain
	house.HALF_W=size.x
	house.HALF_D=size.y
	house.r=Vector3.RIGHT.rotated(Vector3.UP,.76)
	house.u=Vector3.BACK.rotated(Vector3.UP,.76)
	house.floor_c=Vector3(40,terrain.ground(40.,0.)+.4,0)
	house._materials()
	house._cabin(house.floor_c.y-.4)
	await physics_frame
	await physics_frame
	var space:=scene.get_world_3d().direct_space_state
	for x in [0.,.86,1.3,-1.3]:
		var probe:=PhysicsRayQueryParameters3D.create(house.L(x,1.6,size.y+1.),house.L(x,1.6,size.y-1.))
		verify(space.intersect_ray(probe).is_empty()==(absf(x)<.95),"door "+str(size.x)+" m "+str(x))
	for side in [-1.,1.]:
		var x:float=size.x*.5*side
		var ray:=PhysicsRayQueryParameters3D.create(house.L(x,11.,0.),house.L(x,3.1,0.))
		var hit:=space.intersect_ray(ray)
		verify(not hit.is_empty() and hit.normal.dot(house.r)*side>.31,"roof "+str(size.x))
	terrain._shelter_body.free()
	house.free()
	terrain.free()
