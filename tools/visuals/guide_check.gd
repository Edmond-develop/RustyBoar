extends SceneTree
class Land extends Node3D:
	func height_at(_x,_z): return 0.0

func _initialize():
	run.call_deferred()

func run():
	var net = root.get_node("Network")
	var test = Node3D.new()
	root.add_child(test)
	current_scene = test
	var land = Land.new()
	land.add_to_group("terrain")
	test.add_child(land)
	var floor_body = StaticBody3D.new()
	var floor_col = CollisionShape3D.new()
	floor_col.shape = BoxShape3D.new()
	floor_col.shape.size=Vector3(32,1,32)
	floor_body.add_child(floor_col)
	floor_body.position=Vector3(10,-.5,2480)
	test.add_child(floor_body)
	var guides = load("res://scenes/world/trail_guides.gd").new()
	test.add_child(guides)
	var p = load("res://scenes/player/player.tscn").instantiate()
	p.name = "1"
	p.position = Vector3(10.8,.12,2483)
	test.add_child(p)
	net.local_player=p
	var cargo = load("res://scenes/props/parcel.tscn").instantiate()
	cargo.position = p.position+Vector3(0,.35,-.65)
	test.add_child(cargo)
	for i in 12: await physics_frame
	cargo.request_pickup(1)
	for i in 8: await physics_frame
	var failed = false
	for panel in guides.boards:
		for ink in panel.get_children():
			if ink is Label3D and ink.get_aabb().size.x > 3.04:
				failed=true
				print("Overflow ",ink.text)
	for action in ["before","read","closed","read","escape"]:
		if action != "before":
			for press in [true,false]:
				var key = InputEventKey.new()
				key.physical_keycode=KEY_ESCAPE if action=="escape" else KEY_E
				key.keycode=key.physical_keycode
				key.pressed=press
				Input.parse_input_event(key)
				for i in 4: await physics_frame
		print("Board ",action," open ",is_instance_valid(guides._sheet)," blocked ",p.input_blocked," cargo ",p.held_parcel==cargo," pos ",p.global_position," near ",guides.nearest(p)," climb ",p.snow.climb)
		if is_instance_valid(guides._sheet)!=(action=="read") or p.input_blocked!=(action=="read") or p.held_parcel!=cargo:
			failed=true
	quit(1 if failed else 0)
