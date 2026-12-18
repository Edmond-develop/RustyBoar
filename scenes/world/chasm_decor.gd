extends Node3D
## Шаг 143: красота пропасти под подъёмником.
##  * Река по дну (русло — terrain._hill_height), по краям — ледяные закраины, в воде — льдины.
##  * Замёрзшие водопады по обеим стенам: ледяная «занавесь» с сосульками-колоннами, внизу — наледь.
##  * Сосульки под краем уступа у нижней станции.
##  * Валуны на дне и у подножия стен (Poly Haven, со снегом сверху).
## Скалы стен — в шейдере рельефа (granite_rect: слои, пятна, потёки льда, снег на полках).
## Ничего тут не мешает игре (без столкновений): дно пропасти — смерть.

const L := preload("res://scenes/world/snow_hill_layout.gd")
const BOULDER_SHADER := preload("res://shaders/snow_boulder.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const ICEFALL_SHADER := preload("res://shaders/icefall.gdshader")
const BIG := ["res://assets/lake_boulders/boulder_01_lo.res", "res://assets/lake_boulders/rock_cracked_lo.res"]

var _ter: Node
var _rng := RandomNumberGenerator.new()
var _ice: StandardMaterial3D
var _icefall_mat: ShaderMaterial


func _ready() -> void:
	_ter = get_tree().get_first_node_in_group("terrain")
	_rng.seed = 143143
	_ice = StandardMaterial3D.new()
	_ice.vertex_color_use_as_albedo = true
	_ice.albedo_color = Color(0.82, 0.92, 1.0)
	_ice.roughness = 0.12
	_ice.metallic_specular = 0.9
	_ice.rim_enabled = true
	_ice.rim = 0.35
	_ice.rim_tint = 0.6
	_ice.cull_mode = BaseMaterial3D.CULL_DISABLED
	_icefall_mat = ShaderMaterial.new()
	_icefall_mat.shader = ICEFALL_SHADER
	_icefall_mat.set_shader_parameter("ice_tex", load("res://assets/peak/tex/ice_color.jpg"))
	_icefall_mat.set_shader_parameter("ice_nrm", load("res://assets/peak/tex/ice_normal.png"))
	_icefall_mat.set_shader_parameter("ice_rough", load("res://assets/peak/tex/ice_rough.jpg"))
	_waterfalls()
	_boulders()
	_cliff_crags()
	_chasm_mist()


## Пелена тумана в нижней части пропасти (y = -22..-34 м): скрывает дно сверху, но рассеивается при падении внутрь (1 draw call)
func _chasm_mist() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
varying vec3 wpos;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float fall_clear = smoothstep(-30.0, -10.0, CAMERA_POSITION_WORLD.y);
	if (fall_clear < 0.004) { discard; }
	vec2 q = wpos.xz * 0.018 + vec2(TIME * 0.012, -TIME * 0.008);
	float n = vn(q) * 0.65 + vn(q * 2.3 + 5.1) * 0.35;
	float edge_x = 1.0 - smoothstep(540.0, 760.0, abs(wpos.x));
	float edge_z = smoothstep(-2.0, 24.0, wpos.z) * (1.0 - smoothstep(136.0, 154.0, wpos.z));
	float dens = COLOR.a * edge_x * edge_z * (0.62 + 0.38 * n) * fall_clear;
	ALBEDO = mix(vec3(0.70, 0.77, 0.86), vec3(0.82, 0.88, 0.95), n);
	ALPHA = clamp(dens, 0.0, 0.96);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in [[-22.0, 0.72], [-34.0, 0.94]]:
		var y := float(layer[0])
		var a := float(layer[1])
		var x0 := -760.0; var x1 := 760.0; var z0 := -4.0; var z1 := 154.0
		var v := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
		for vi in [v[0], v[1], v[2], v[0], v[2], v[3]]:
			st.set_color(Color(1.0, 1.0, 1.0, a))
			st.add_vertex(vi)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 780.0
	mi.name = "ChasmMist"
	add_child(mi)


func _h(x: float, z: float) -> float:
	return _ter.height_at(x, z) if _ter else 0.0


## Река: лента воды по руслу, ледяные закраины по краям, льдины
func _river() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = WATER_SHADER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := -400.0
	var prev := []
	while x <= 400.0:
		var zc := L.river_z(x)
		var hw := L.river_hw(x) + 3.5
		var cur := [Vector3(x, L.RIVER_Y, zc - hw), Vector3(x, L.RIVER_Y, zc + hw)]
		if not prev.is_empty():
			for v in [prev[0], cur[0], cur[1], prev[0], cur[1], prev[1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
			# закраины: полосы льда у берегов (неровная ширина)
			for sd in [-1.0, 1.0]:
				var w0 := 1.2 + 1.0 * absf(sin(x * 0.13 + sd))
				var w1 := 1.2 + 1.0 * absf(sin((x - 4.0) * 0.13 + sd))
				var hw0 := L.river_hw(x - 4.0) + 0.5
				var hw1 := L.river_hw(x) + 0.5
				var zp := L.river_z(x - 4.0)
				var a0 := Vector3(x - 4.0, L.RIVER_Y + 0.06, zp + sd * hw0)
				var a1 := Vector3(x - 4.0, L.RIVER_Y + 0.06, zp + sd * (hw0 - w1))
				var b0 := Vector3(x, L.RIVER_Y + 0.06, zc + sd * hw1)
				var b1 := Vector3(x, L.RIVER_Y + 0.06, zc + sd * (hw1 - w0))
				var c := Color(0.86, 0.94, 1.0)
				for v2 in [a0, b0, b1, a0, b1, a1]:
					edge.set_color(c)
					edge.set_normal(Vector3.UP)
					edge.add_vertex(v2)
		prev = cur
		x += 4.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = wm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 185.0
	mi.name = "ChasmRiver"
	add_child(mi)
	edge.set_material(_ice)
	var em := MeshInstance3D.new()
	em.mesh = edge.commit()
	em.material_override = _ice
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.visibility_range_end = 185.0
	add_child(em)
	# льдины в воде и у берегов — единый MultiMesh (1 draw call вместо 26)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.mesh = bm
	fmm.instance_count = 26
	for i in 26:
		var bx := _rng.randf_range(-260.0, 260.0)
		var bz := L.river_z(bx) + _rng.randf_range(-1.0, 1.0) * L.river_hw(bx)
		var bs := Vector3(_rng.randf_range(1.2, 3.5), _rng.randf_range(0.3, 0.7), _rng.randf_range(1.0, 2.8))
		var bb := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2))
		fmm.set_instance_transform(i, Transform3D(bb.scaled(bs), Vector3(bx, L.RIVER_Y + 0.05, bz)))
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fmm
	fmi.material_override = _ice
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fmi.visibility_range_end = 180.0
	add_child(fmi)


## Где по z стена пропасти на высоте y (south — южная стена у уступа, иначе — стена горы)
func _wall_z(x: float, y: float, south: bool) -> float:
	var za: float
	var zb: float
	if south:
		za = L.CHASM_S + 32.0     # наверху (высоко)
		zb = L.CHASM_S - 36.0     # внизу
	else:
		za = L.Z_TOP - 36.0
		zb = L.CHASM_N + 36.0
	for i in 22:
		var zm := (za + zb) * 0.5
		if _h(x, zm) > y:
			za = zm
		else:
			zb = zm
	return (za + zb) * 0.5


## Ледниковые кристаллы и ледовые каскады в ущелье у реки и под карнизом (1 MultiMesh — без гладких белых лент)
func _waterfalls() -> void:
	var x_scene := load("res://assets/peak/kit/rock_crystalsLargeA.glb") as PackedScene
	var x_mesh: Mesh = null
	if x_scene:
		var inst := x_scene.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			x_mesh = (mis[0] as MeshInstance3D).mesh
		inst.free()
	if x_mesh == null:
		return
	var mats_rng := RandomNumberGenerator.new()
	mats_rng.seed = 202609
	var xforms: Array[Transform3D] = []
	# Крупные ледяные кристаллы у основания дальних скал расширенной долины (без сосулек на карнизе)
	var clusters := [
		[-440.0, false, 12], [-255.0, false, 14], [-155.0, false, 14], [-62.0, false, 12],
		[118.0, false, 14], [310.0, false, 14], [470.0, false, 12], [-215.0, false, 12],
	]
	for cl in clusters:
		var cx := float(cl[0])
		var south := bool(cl[1])
		var cnt := int(cl[2])
		var out := -1.0 if south else 1.0
		for k in cnt:
			var frac := float(k) / float(maxi(cnt - 1, 1))
			var y := lerpf(L.CHASM_Y + 0.4, -36.0 if not south else -18.0, frac * 0.85) + mats_rng.randf_range(-2.5, 2.5)
			var x := cx + mats_rng.randf_range(-10.0, 10.0) * (1.2 - frac * 0.5)
			var z := _wall_z(x, y, south)
			var sc := mats_rng.randf_range(2.4, 5.8) * (1.15 - frac * 0.45)
			var pitch := (-1.15 if south else 1.15) + mats_rng.randf_range(-0.35, 0.35)
			var b := Basis(Vector3.UP, mats_rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, mats_rng.randf_range(-0.4, 0.4))
			b = b.scaled(Vector3(sc, sc * mats_rng.randf_range(1.2, 2.2), sc))
			xforms.append(Transform3D(b, Vector3(x, y, z - out * sc * 0.18)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = x_mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _icefall_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 240.0
	mi.name = "IceFalls"
	add_child(mi)


## Сосульки под краем уступа у нижней станции
func _icicles() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.09
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	var xs := []
	var x := -70.0
	while x <= 70.0:
		xs.append(x + _rng.randf_range(-0.4, 0.4))
		x += _rng.randf_range(0.5, 1.4)
	mm.instance_count = xs.size()
	for i in xs.size():
		var xi: float = xs[i]
		var lip_y := L.LEDGE_Y - 0.6
		var z := _wall_z(xi, lip_y, true) - 0.15
		var ln := _rng.randf_range(0.4, 2.8)
		var b := Basis.from_scale(Vector3(1.0 + ln * 0.2, ln, 1.0 + ln * 0.2))
		mm.set_instance_transform(i, Transform3D(b, Vector3(xi, lip_y - ln * 0.5, z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _icefall_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 130.0
	add_child(mi)


## Скульптурные гранитные скальные контрфорсы (nature_rock_big с текстурой coastal_cliff_01), утопленные в стену
func _cliff_crags() -> void:
	var rock_paths := [
		"res://assets/models/ice_rocks/nature_rock_big_1.glb",
		"res://assets/models/ice_rocks/nature_rock_big_2.glb",
	]
	var meshes: Array[Mesh] = []
	var centers: Array[Vector3] = []
	var mats: Array[Material] = []
	var diff_t := load("res://assets/ropeway/rocks/textures/coastal_cliff_01_diff_1k.jpg") as Texture2D
	var nrm_t := load("res://assets/ropeway/rocks/textures/coastal_cliff_01_nor_gl_1k.jpg") as Texture2D
	var arm_t := load("res://assets/ropeway/rocks/textures/coastal_cliff_01_arm_1k.jpg") as Texture2D
	for idx in rock_paths.size():
		var sc := load(rock_paths[idx]) as PackedScene
		if sc == null:
			return
		var inst := sc.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			inst.free()
			return
		var m := (mis[0] as MeshInstance3D).mesh
		inst.free()
		if m == null:
			return
		var sm := ShaderMaterial.new()
		sm.shader = BOULDER_SHADER
		sm.set_shader_parameter("albedo_tex", diff_t)
		sm.set_shader_parameter("normal_tex", nrm_t)
		sm.set_shader_parameter("rough_tex", arm_t)
		sm.set_shader_parameter("rough_channel", 1)
		sm.set_shader_parameter("tint", Color(0.56, 0.61, 0.69))
		sm.set_shader_parameter("snow_amount", 0.0)
		sm.set_shader_parameter("uv_scale", 0.9)
		meshes.append(m)
		centers.append(m.get_aabb().get_center())
		mats.append(sm)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4172
	var xf: Array[Array] = [[], []]

	# Северная стена подъёмника — угловатые скальные выступы (центр меша утоплен в породу по нормали -nw)
	for i in 240:
		var z := rng.randf_range(L.Z_TOP + 5.0, L.CHASM_N - 4.0)
		var x := rng.randf_range(-520.0, 520.0)
		if L.ascent_info(x, z).y < 18.0:
			continue
		if absf(x - (L.LIFT_X + 1.5)) < 16.0:
			x = (L.LIFT_X + 1.5) + (17.5 + rng.randf_range(0.0, 26.0)) * (-1.0 if i % 2 == 0 else 1.0)
		var y := _h(x, z)
		if y > L.TOP_Y - 14.0 or y < L.CHASM_Y + 4.0:
			continue
		var hx := _h(x + 1.5, z) - _h(x - 1.5, z)
		var hz := _h(x, z + 1.5) - _h(x, z - 1.5)
		var nw := Vector3(-hx, 3.0, -hz).normalized()
		var kind := i % 2
		var s := rng.randf_range(1.9, 4.2)
		var sx := s * rng.randf_range(1.0, 1.65)
		var sy := s * rng.randf_range(1.15, 2.0)
		var sz := s * rng.randf_range(0.85, 1.3)
		var b := Basis(Vector3.UP, rng.randf_range(-0.9, 0.9)) \
			* Basis(Vector3.RIGHT, atan2(nw.z, maxf(nw.y, 0.15)) * 0.55 + rng.randf_range(-0.25, 0.25)) \
			* Basis(Vector3.FORWARD, rng.randf_range(-0.35, 0.35))
		b = b.scaled(Vector3(sx, sy, sz))
		var p := Vector3(x, y, z) - b * centers[kind] - nw * (s * 1.15)
		xf[kind].append(Transform3D(b, p))

	# Скальные бастионы по сторонам от троса канатки
	for j in 36:
		var z2 := lerpf(L.CHASM_N - 6.0, L.Z_TOP + 7.0, float(j) / 35.0) + rng.randf_range(-1.8, 1.8)
		var side := -1.0 if j % 2 == 0 else 1.0
		var x2 := L.LIFT_X + 1.5 + side * rng.randf_range(17.5, 36.0)
		var y2 := _h(x2, z2)
		if y2 > L.TOP_Y - 12.0:
			continue
		var hx2 := _h(x2 + 1.5, z2) - _h(x2 - 1.5, z2)
		var hz2 := _h(x2, z2 + 1.5) - _h(x2, z2 - 1.5)
		var nw2 := Vector3(-hx2, 3.0, -hz2).normalized()
		var kind2 := j % 2
		var s2 := rng.randf_range(2.2, 3.8)
		var b2 := Basis(Vector3.UP, rng.randf_range(-0.8, 0.8)) * Basis(Vector3.RIGHT, 0.4 + rng.randf_range(-0.2, 0.2))
		b2 = b2.scaled(Vector3(s2 * 1.2, s2 * 1.75, s2 * 1.0))
		xf[kind2].append(Transform3D(b2, Vector3(x2, y2, z2) - b2 * centers[kind2] - nw2 * (s2 * 1.1)))

	for k in 2:
		if xf[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = xf[k].size()
		for idx in xf[k].size():
			mm.set_instance_transform(idx, xf[k][idx])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 360.0
		add_child(mi)


## Валуны на дне и у стен
func _boulders() -> void:
	var meshes: Array[Mesh] = []
	var mats: Array[Material] = []
	for path in BIG:
		var m: Mesh = load(path)
		meshes.append(m)
		var src := m.surface_get_material(0) as StandardMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = BOULDER_SHADER
		if src:
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("rough_tex", src.roughness_texture)
			sm.set_shader_parameter("rough_channel", 1 if src.ao_enabled else 0)
		sm.set_shader_parameter("tint", Color(0.48, 0.52, 0.58))
		sm.set_shader_parameter("snow_amount", 0.0)
		mats.append(sm)
	var b_xfs: Array[Array] = [[], []]
	var placed := 0
	var tries := 0
	while placed < 56 and tries < 480:
		tries += 1
		var x := _rng.randf_range(-580.0, 580.0)
		var z := _rng.randf_range(L.CHASM_N + 4.0, L.CHASM_S - 10.0)
		if L.ascent_info(x, z).y < 22.0 or (absf(x) < 28.0 and z > 78.0 and z < 130.0):
			continue
		var k := _rng.randi() % 2
		var m2: Mesh = meshes[k]
		var aabb := m2.get_aabb()
		var r := _rng.randf_range(2.5, 9.0) if _rng.randf() < 0.8 else _rng.randf_range(10.0, 16.0)
		var sc := r * 2.0 / maxf(aabb.size.x, aabb.size.z)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3(sc, sc * _rng.randf_range(0.6, 1.1), sc))
		var y := _h(x, z)
		var p := Vector3(x, y, z) - b * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z) + Vector3.DOWN * r * 0.25
		b_xfs[k].append(Transform3D(b, p))
		placed += 1
	for k in 2:
		if b_xfs[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = b_xfs[k].size()
		for idx in b_xfs[k].size():
			mm.set_instance_transform(idx, b_xfs[k][idx])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 180.0
		mi.lod_bias = 0.6
		add_child(mi)
