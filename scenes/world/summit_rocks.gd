extends RefCounted
## Статические выходы породы. Генерируются при сборке, без тел и покадровой обработки.
const M := preload("res://scenes/world/mountain_layout.gd")
var rng := RandomNumberGenerator.new()
var rock := SurfaceTool.new()
var snow := SurfaceTool.new()


func _begin() -> void:
	for st in [rock, snow]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)


func _finish(parent: Node3D, stone: Material, powder: Material, distance: float) -> void:
	for st in [rock, snow]:
		st.generate_normals()
		st.index()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = stone if st == rock else powder
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = distance
		parent.add_child(mi)


func _crag(base: Vector3, size: Vector3, angle: float, lean: float) -> void:
	var shape: Array[Vector3] = []
	for i in 8:
		var a := PI * 0.125 + TAU * i / 8.0 + rng.randf_range(-0.15, 0.15)
		var radius := rng.randf_range(0.82, 1.04)
		shape.append(Vector3(cos(a) * radius, rng.randf_range(-0.09, 0.045), sin(a) * radius))
	var prev: Array[Vector3] = []
	var hat := minf(0.24, size.y * 0.16)
	for j in 5:
		var row: Array[Vector3] = []
		var rise: float = [-0.39, 0.61, 1.0, 1.0, 1.0][j]
		var width: float = [1.0, 0.86, 0.61, 0.64, 0.38][j]
		for v in shape:
			var q := v * size
			var w := width + (rng.randf_range(-0.12, 0.12) if j == 1 else 0.0)
			q.x = q.x * w + lean * rise
			q.z *= w
			q.y += size.y * rise + hat * maxf(j - 2, 0)
			row.append(base + q.rotated(Vector3.UP, angle))
		var st := rock if j < 3 else snow
		if j > 0:
			for i in 8:
				for v in [prev[i-1],prev[i],row[i],prev[i-1],row[i],row[i-1]]:
					st.add_vertex(v)
		prev = row
	for i in 8:
		var a := shape[i-1] * size
		var b := shape[i] * size
		a.y -= size.y * 0.39
		b.y -= size.y * 0.39
		a.x -= lean * 0.39
		b.x -= lean * 0.39
		for v in [b,a,Vector3.DOWN * size.y * 0.49]:
			rock.add_vertex(base + v.rotated(Vector3.UP, angle))
	var center := base + Vector3(lean, size.y + hat * 2.25, 0).rotated(Vector3.UP, angle)
	for i in 8:
		for v in [prev[i-1],prev[i],center]:
			snow.add_vertex(v)


func wall(parent: Node3D, stone: Material, powder: Material) -> void:
	rng.seed = 7134
	_begin()
	for k in M.PITCHES.size():
		var z := M.face_z(k)
		for side in [-1.0, 1.0]:
			# Западный жёлоб свободен по всей высоте подъёма корзины.
			for i in 9:
				var narrow: bool = side < 0
				var x := 5.94 if narrow else rng.randf_range(6.75, 8.8)
				var y := M.pitch_base(k) + i * 2.75
				var rx := 0.59 if narrow else minf(x - 5.46, 2.5)
				var depth := rng.randf_range(1.0, 2.6)
				var rise := minf(rng.randf_range(3.0, 8.5), M.PEAK - y)
				_crag(Vector3(M.BX + x * side, y, z - 0.9), Vector3(rx, rise, depth), 0.0, 0.0 if narrow else 0.28)
			for i in 6:
				var x := rng.randf_range(15.8, 18.0) if side < 0 else rng.randf_range(11.0, 13.5)
				var y := M.pitch_base(k) + i * 4.0
				var height := minf(rng.randf_range(6.0, 14.0), M.PEAK - y)
				_crag(Vector3(x * side, y, z + rng.randf_range(-1, 3)), Vector3(2.0, height, 3.6), 0.0, 0.42 * side)
	_finish(parent, stone, powder, 250.0)


func trail(parent: Node3D, mtn: Node3D) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg")
	stone.albedo_color = Color(0.65, 0.73, 0.83)
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.36
	var powder := StandardMaterial3D.new()
	powder.albedo_texture = preload("res://assets/glacier/snow013_color.jpg")
	powder.uv1_triplanar = true
	powder.roughness = 0.91
	rng.seed = 32512
	var length := M.road_len()
	for group in 3:
		_begin()
		for i in 11:
			var s := length * (group * 11.0 + i + 0.6) / 33.0
			var dir := M.road_dir(s)
			var lateral := Vector3(-dir.z, 0.0, dir.x)
			var sign_x := -1.0 if rng.randf() < 0.5 else 1.0
			var b := M.road_at(s) + lateral * sign_x * (M.ROAD_HALF + 0.33)
			var size := rng.randf_range(0.38, 1.15)
			for j in 5:
				var pt := b + dir * (j - 2) * size * 0.82 + lateral * rng.randf_range(-0.32, 0.32)
				if M.road_near(pt.x, pt.z).x < M.ROAD_HALF - 0.33:
					continue
				pt.y = mtn._gy(pt.x, pt.z) - 0.05
				var h := size * rng.randf_range(0.48, 1.18)
				_crag(pt, Vector3(size * 0.7, h, size), atan2(-dir.x, -dir.z), 0.22 * sign_x)
		_finish(parent, stone, powder, 125.0)

