extends SceneTree
## godot --headless --path . --script tools/maze/check.gd

class Dummy extends Node3D:
	var is_dead := false
	var is_bot := false
	var is_local := true
	var peer_id := 2
	var hits := 0

	func receive_hit(_dir, _power, _contact, _kind):
		hits += 1

	func get_noise():
		return 0.0


var failures := 0
var maze
var gate


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _initialize():
	run.call_deferred()


func connected() -> void:
	var start := Vector2i(maze._cols / 2, 0)
	var queue := [start]
	var distances := {start: 0}
	var exits := []
	while not queue.is_empty():
		var a: Vector2i = queue.pop_front()
		if a.y == maze._rows - 1 and not maze._h[a.y+1][a.x]:
			exits.append(distances[a])
		var blocked := [maze._h[a.y][a.x], maze._h[a.y+1][a.x], maze._v[a.y][a.x], maze._v[a.y][a.x+1]]
		for i in 4:
			var b: Vector2i = a + [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT][i]
			if blocked[i] or distances.has(b) or b.y < 0 or b.y >= maze._rows:
				continue
			distances[b] = distances[a] + 1
			queue.append(b)
	check(distances.size() == maze._rows * maze._cols and exits.size() == 3, "Disconnected maze")
	print("Cells ", distances.size(), ", exit distances ", exits, ", dead ends ", maze._dead_ends.size())


func clear_walkways() -> void:
	# Проверяем коридоры по фактическим коллизиям. В тупиках стоят ящики и обогреватели.
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.79
	q.shape = shape
	q.collision_mask = 1
	var space = maze.get_world_3d().direct_space_state
	var passes := 0
	for r in maze._rows:
		for c in maze._cols:
			if Vector2i(c,r) in maze._dead_ends:
				continue
			var p = maze._cell_center(c,r)
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x,1.05,p.y))
			for dir in [Vector2i.RIGHT, Vector2i.DOWN]:
				if Vector2i(c,r)+dir in maze._dead_ends:
					continue
				if (maze._v[r][c+1] if dir.x else maze._h[r+1][c]):
					continue
				q.motion = Vector3(dir.x,0,-dir.y)*maze.cell
				var fraction = space.cast_motion(q)[0]
				check(fraction > 0.999,"Blocked at %s, dir %s" % [p,dir])
				passes += 1
	print("Passages checked ", passes)


func check_scorch() -> void:
	var suit = load("res://scenes/player/exo_suit.gd").new()
	root.add_child(suit)
	for dose in [0.002, 0.38, 1.0]:
		suit.scorch = Vector4(0.0, 1.1, 0.0, dose)
		suit._update_scorch(1.0/60)
		check(suit._heat > 0.9, "Cold contact")
		for i in 125:
			suit._update_scorch(1.0/60)
		check(suit._heat == 0.0 and is_equal_approx(suit.scorch.w,dose), "Cooling changed scorch")
	suit.clear_marks()
	check(suit.scorch == Vector4.ZERO, "Respawn marks")


func run():
	maze = load("res://scenes/world/toros_field.gd").new()
	root.add_child(maze)
	gate = maze.get_node("IceGate")
	await physics_frame
	await physics_frame
	check_scorch()
	connected()
	clear_walkways()
	var first := Dummy.new()
	first.add_to_group("player")
	root.add_child(first)
	first.position = gate._guide.global_position
	gate.trace()
	check(not gate._seal_hit, "Unpowered mirror")
	gate._relay_active = true
	var solo = gate.trace()
	check(gate._relay_hit and gate._seal_hit, "Solo path")
	print("Solo ",solo)
	var blocker := StaticBody3D.new()
	gate.KIT.box(blocker,Vector3.ZERO,Vector3(4,4,1))
	blocker.position = Vector3(40,gate.beam_y,gate.position.z+15)
	root.add_child(blocker)
	await physics_frame
	gate.trace()
	check(not gate._relay_hit and not gate._seal_hit, "Ray passed through a solid wall")
	blocker.free()
	gate._relay_active = false
	var second := Dummy.new()
	second.peer_id = 3
	second.add_to_group("player")
	root.add_child(second)
	var at := Vector3(40,gate.beam_y,gate.position.z+8)
	var d := Vector3.FORWARD
	var b = gate.offset_for_turn(d.signed_angle_to(at.direction_to(gate.seal_center()),Vector3.UP))
	second.position = at + d*sqrt(gate.CATCH_R*gate.CATCH_R-b*b) + Vector3.RIGHT*b - Vector3.UP*gate.BODY_H
	var coop = gate.trace()
	print("Coop ",coop)
	check(gate.chain.size() == 2 and gate._seal_hit, "Coop path")
	gate._host_step(4.1)
	check(gate.is_open and gate.trace().size() == 1, "Gate did not open")
	for i in 2:
		var trap = maze.get_node("Pressure%d"%i)
		first.position = trap.global_position
		first.hits = 0
		trap._arm()
		for j in 108:
			trap._physics_process(1.0/60)
			if j == 29:
				check(first.hits == 0, "Early strike")
		check(first.hits == i+1, "Trap %d" % i)
	print("Maze checks failed: ",failures)
	quit(failures)
