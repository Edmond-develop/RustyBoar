extends SceneTree
# Deterministic footing and real player movement with the regular physics loop.
const W := preload("res://scenes/world/avalanche_layout.gd")
var Snow
class Plain extends StaticBody3D:
	var terrain_material
	func height_at(_x:float,_z:float)->float: return 0.

var errors:=0
var scene:=Node3D.new()
var layer
var pos:=Vector3.ZERO
var player

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	if not ok:
		push_error(label)
		errors+=1

func fill(h:float):
	var ix:=roundi(layer._ix(pos.x))
	var iz:=roundi(layer._iz(pos.z))
	for z in range(iz-12,iz+13):
		for x in range(ix-12,ix+13):
			var k=z*Snow.NX+x
			layer.base[k]=h
			layer.depth[k]=h
			layer.tdep[k]=layer._clock
			layer._mark(x,z,2)
	layer.any_snow=true
	layer._pristine=false

func walk(label:String)->float:
	pos.y=layer.floor_at(pos.x,pos.z)+.12
	player.teleport_to(pos)
	for i in 40: await physics_frame
	Input.action_press("move_forward")
	for i in 38: await physics_frame
	var v:Vector3=player.velocity
	var speed:=Vector2(v.x,v.z).length()
	print(label," speed=",snappedf(speed,.01)," powder=",snappedf(player.snow.powder,.01),
		" marks=",layer._prints.marks.size()," at=",player.global_position)
	Input.action_release("move_forward")
	for i in 18: await physics_frame
	return speed

func run():
	root.add_child(scene)
	current_scene=scene
	pos=Vector3(0.,0.,W.z_of(125.))
	var ground:=Plain.new()
	ground.add_to_group("terrain")
	var cs:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(66.,.4,66.)
	cs.shape=shape
	cs.position=pos-Vector3.UP*.2
	ground.add_child(cs)
	scene.add_child(ground)
	Snow=load("res://scenes/world/snow_layer.gd")
	layer=Snow.new()
	scene.add_child(layer)
	fill(.50)
	layer._base0=layer.base.duplicate()
	var normal=layer.footing(pos.x,pos.z)
	fill(1.6)
	var fresh=layer.footing(pos.x,pos.z)
	layer._clock+=Snow.SETTLE*4.
	var settled=layer.footing(pos.x,pos.z)
	check(fresh.x>settled.x and settled.x>normal.x and normal.x>0.,"Snow depth and age")
	check(layer.footing(pos.x+80.,pos.z)==Vector3.ZERO,"Outside snow")
	for i in 4: layer.press(pos.x,pos.z,1.24)
	var packed=layer.footing(pos.x,pos.z)
	check(packed.x<settled.x and packed.y<settled.y and packed.z>.5,"Compacted track")
	layer._prints.add(Vector2(pos.x,pos.z),Vector2.UP,layer._clock)
	check(layer._prints.marks[0].z==0.,"Boot points along the track")
	layer._clock+=1.
	layer.pile(pos.x,pos.z,3.,Vector3.FORWARD)
	layer._prints.cover(layer)
	check(layer._prints.marks.is_empty(),"New snow covers prints")
	layer.clear()
	check(layer.footing(pos.x,pos.z).is_equal_approx(normal),"Restore base snow")
	player=load("res://scenes/player/player.tscn").instantiate()
	player.name="1"
	player.position=pos+Vector3.UP*.3
	scene.add_child(player)
	# Exercise the track texture inside its range but outside the footstep sound radius.
	var cam:=Camera3D.new()
	cam.position=pos+Vector3.UP*18.
	scene.add_child(cam)
	cam.make_current()
	for i in 12: await physics_frame
	var old_speed:=await walk("old")
	fill(1.6)
	for i in 20: await physics_frame
	var deep_speed:=await walk("fresh")
	var repeat_speed:=await walk("second")
	check(deep_speed>.5 and deep_speed<old_speed*.83 and old_speed<player.walk_speed,"Movement on fresh snow")
	check(repeat_speed>deep_speed,"Following another track")
	check(layer._prints.texture!=null and layer._prints.marks.size()>1,"Foot plant events")
	check(player.snow.trudging_factor(false,false,0.)>player.snow.trudging_factor(false,true,.25),"Slope and load")
	layer.clear()
	check(layer._prints.marks.is_empty(),"Clear tracks")
	for node in scene.find_children("*","AudioStreamPlayer3D",true,false): node.stop()
	for i in 12: await process_frame
	print("AVALANCHE_CHECK errors=",errors)
	quit(1 if errors else 0)
