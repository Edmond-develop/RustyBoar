extends Node3D
## Шаг 73: чтобы гора выглядела настоящей:
##   * скальные выступы на обрывах между витками и на главной вершине (крупные глыбы — ломают ровный конус);
##   * валуны у подножия скал на полке, осыпи у подошвы;
##   * море облаков на 330 м — видно сверху (с плато, из кабинки, с вершины);
##   * дальние хребты за краем мира: вокруг Пика зубчатые горы со снегом (и «земля» под ними — пустоты не видно).
## Всё одинаково у всех (фиксированное зерно), материал скал — тот же, что у рельефа (снег ложится сам).

const M := preload("res://scenes/world/mountain_layout.gd")
const WORLD_X := 266.0             ## за этим по x — уже не рельеф мира
const WORLD_N := -5456.0

var mtn: Node
var _rng := RandomNumberGenerator.new()
var _clouds: Array[StandardMaterial3D] = []
var _t := 0.0


func build() -> void:
	_rng.seed = 7373
	var b: Node3D = mtn.builder
	var meshes: Array = b.get("_rock_meshes")
	var crags: Array[Transform3D] = []
	var boulders: Array[Transform3D] = []
	var scree: Array[Transform3D] = []
	# --- выступы на обрывах предвершины: между полкой u и нижним витком ---
	var u := 1.0 / M.TURNS + 0.01
	while u < 0.99:
		var ul := u - 1.0 / M.TURNS
		var r_hi := M.radius(u) + M.half_out(u) + 1.0
		var r_lo := M.radius(ul) - M.half_in(ul) - 1.0
		if r_lo - r_hi > 6.0:
			for n in 2:
				var t := _rng.randf_range(0.28, 0.85)
				var a := M.angle(u) + _rng.randf_range(-0.02, 0.02)
				var r := lerpf(r_lo, r_hi, t)
				var x := M.CX + cos(a) * r
				var z := M.CZ + sin(a) * r
				var y: float = mtn._gy(x, z)
				var s := _rng.randf_range(3.0, 7.0)
				var out := Vector3(cos(a), 0, sin(a))
				crags.append(_xf(Vector3(x, y, z) + out * s * 0.25, Vector3(s, s * _rng.randf_range(0.7, 1.4), s * 0.8), atan2(out.x, out.z)))
		u += 7.0 / M.len_per_u(u)
	# подошва предвершины (снаружи нижнего витка) — выступы и осыпи
	u = 0.02
	while u < 1.0 / M.TURNS:
		var a2 := M.angle(u)
		var out2 := Vector3(cos(a2), 0, sin(a2))
		var r2 := M.radius(u) + M.half_out(u) + _rng.randf_range(3.0, 4.0 + M.height(u) * 0.3)
		var p2 := Vector3(M.CX, 0, M.CZ) + out2 * r2
		p2.y = mtn._gy(p2.x, p2.z)
		if M.height(u) > 12.0:
			var s2 := _rng.randf_range(2.0, 5.0)
			crags.append(_xf(p2, Vector3(s2, s2 * 0.8, s2), _rng.randf() * TAU))
		for n2 in 3:
			var q := Vector3(M.CX, 0, M.CZ) + out2 * (r2 + _rng.randf_range(2.0, 18.0)) + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
			q.y = mtn._gy(q.x, q.z)
			var s3 := _rng.randf_range(0.3, 1.1)
			scree.append(_xf(q + Vector3.DOWN * s3 * 0.3, Vector3(s3, s3 * 0.6, s3), _rng.randf() * TAU))
		u += 9.0 / M.len_per_u(u)
	# валуны у скалы на полке (между фонарями)
	u = 0.004 + 9.0 / M.len_per_u(0.0)
	while u < 0.98:
		if not mtn._near_step(u, 6.0) and not mtn._near_camp(u, 16.0) and M.chasm_d(u) > M.CHASM_W * 0.5 + 4.0 and not M.in_glacier(u, 6.0):
			var p3 := M.point(u) - M.outward(u) * (M.half_in(u) - 0.9)
			p3.y = M.height(u)
			var s4 := _rng.randf_range(0.7, 1.3)
			b.rock(p3 + Vector3.UP * s4 * 0.25, Vector3(s4, s4 * 0.8, s4), _rng.randf() * TAU, "rock")
		u += 18.0 / M.len_per_u(u)
	# --- главная вершина: выступы по всем склонам (кроме Плеча и стены) ---
	for n3 in 420:
		var a3 := _rng.randf() * TAU
		var r3 := _rng.randf_range(M.SUMMIT_R + 6.0, 230.0)
		var x3 := M.BX + cos(a3) * r3
		var z3 := M.BZ + sin(a3) * r3
		if absf(x3 - M.BX) < M.SH_X + 8.0 and z3 > M.BZ - 2.0 and z3 < M.SH_ZS + 30.0:
			continue
		if Vector2(x3 - M.CX, z3 - M.CZ).length() < M.R0 + 40.0:
			continue
		var y3: float = mtn._gy(x3, z3)
		if y3 < 15.0:
			continue
		# под тросом канатки — не ставим
		var dx := Vector2(x3, z3) - Vector2(M.RW_A.x, M.RW_A.z)
		var ab := Vector2(M.RW_B.x - M.RW_A.x, M.RW_B.z - M.RW_A.z)
		var tt := clampf(dx.dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (dx - ab * tt).length() < 14.0:
			continue
		var s5 := _rng.randf_range(4.0, 10.0) * (0.6 + 0.4 * smoothstep(M.PEAK, 100.0, y3))
		var out3 := Vector3(cos(a3), 0.0, sin(a3))
		crags.append(_xf(Vector3(x3, y3, z3) + out3 * s5 * 0.2, Vector3(s5, s5 * _rng.randf_range(0.8, 1.6), s5 * 0.8), atan2(out3.x, out3.z) + _rng.randf_range(-0.4, 0.4)))
	# шаг 79/86: в широкой пропасти и на леднике глыб на склоне нет
	for arr: Array[Transform3D] in [crags, scree, boulders]:
		for i in range(arr.size() - 1, -1, -1):
			var o := arr[i].origin
			# шаг 122: на ночной дороге и у стены глыб нет (они без коллизии — сквозь них проходили)
			if M.road_near(o.x, o.z, M.ROAD_HALF + 9.0).x != INF or (absf(o.x - M.BX) < M.FOOT_X + 10.0 and o.z < M.FOOT_ZS + 8.0 and o.z > M.BZ - 30.0):
				arr.remove_at(i)
				continue
			if not is_nan(M.sp_carve(o.x, o.z, 6.0)) or not is_nan(M.gl_carve(o.x, o.z)) or _in_gl(o):
				arr.remove_at(i)
	# шаг 74: кусками — что за камерой, не рисуется; дальние глыбы — простая модель
	var MTN := preload("res://scenes/world/mountain.gd")
	_outcrops(crags)
	MTN.multi_chunks(self, meshes[1], crags, 1400.0, 120.0, mtn.rock_mat(), false, 340.0)
	MTN.multi_chunks(self, meshes[3], scree, 160.0, 80.0, mtn.rock_mat())
	_clouds_sea()
	# шаг 147: облачный слой над тропой (скрывает канатку и её скалы, туман внутри)
	var pc := Node3D.new()
	pc.set_script(preload("res://scenes/world/peak_clouds.gd"))
	pc.name = "PeakClouds"
	add_child(pc)
	_backdrop()


func _xf(p: Vector3, s: Vector3, yaw: float) -> Transform3D:
	var bb := Basis(Vector3.UP, yaw)
	return Transform3D(Basis(bb.x * s.x, bb.y * s.y, bb.z * s.z), p)


func _multi(mesh: Mesh, xfs: Array[Transform3D], vis0: float, vis1: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mtn.rock_mat()
	mi.visibility_range_begin = vis0
	mi.visibility_range_end = vis1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Море облаков: два полупрозрачных слоя на 330 м, видны только сверху
func _clouds_sea() -> void:
	for li in 2:
		var nz := FastNoiseLite.new()
		nz.seed = 4100 + li
		nz.frequency = 0.012
		nz.fractal_octaves = 5
		var tex := NoiseTexture2D.new()
		tex.seamless = true
		tex.width = 512
		tex.height = 512
		tex.noise = nz
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.0))
		grad.set_color(1, Color(1, 1, 1, 1.0))
		grad.add_point(0.45, Color(1, 1, 1, 0.0))
		grad.add_point(0.7, Color(1, 1, 1, 0.85))
		tex.color_ramp = grad
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92) if li == 0 else Color(0.92, 0.95, 1.0, 0.7)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.uv1_scale = Vector3(6.0, 6.0, 1.0) if li == 0 else Vector3(3.5, 3.5, 1.0)
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 40.0
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		mat.distance_fade_min_distance = 30.0
		mat.distance_fade_max_distance = 140.0
		mat.disable_receive_shadows = true
		_clouds.append(mat)
		var pm := PlaneMesh.new()
		pm.size = Vector2(3400.0, 3400.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, 326.0 + li * 10.0, -4820.0)
		mi.name = "CloudSea%d" % li
		add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var cy := cam.global_position.y if cam else 0.0
	for i in _clouds.size():
		var m := _clouds[i]
		m.uv1_offset = Vector3(_t * (0.0016 + i * 0.0009), _t * 0.0007, 0.0)
		var a := smoothstep(342.0, 372.0, cy)
		m.albedo_color.a = a * (0.92 if i == 0 else 0.7)
	for c in get_children():
		if c is MeshInstance3D and String(c.name).begins_with("CloudSea"):
			(c as MeshInstance3D).visible = cy > 340.0


## Дальние хребты вокруг Пика (за краем мира), снизу — «земля», чтобы не было пустоты
func _backdrop() -> void:
	var nz := FastNoiseLite.new()
	nz.seed = 909
	nz.frequency = 0.0022
	nz.fractal_octaves = 5
	nz.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var nz2 := FastNoiseLite.new()
	nz2.seed = 919
	nz2.frequency = 0.0008
	var cell := 40.0
	var x0 := -1800.0
	var z0 := -3150.0
	var nxn := int(3600.0 / cell) + 1
	var nzn := int(3600.0 / cell) + 1
	var verts := PackedVector3Array()
	verts.resize(nxn * nzn)
	var inside := PackedByteArray()
	inside.resize(nxn * nzn)
	for j in nzn:
		for i in nxn:
			var x := x0 + i * cell
			var z := z0 - j * cell
			var wx := 462.0
			if z > -3390.0:
				wx = 408.0
			elif z > -4260.0:
				wx = lerpf(524.0, 462.0, smoothstep(-4160.0, -4260.0, z)) if z < -4160.0 else lerpf(408.0, 524.0, smoothstep(-3390.0, -3490.0, z))
			var dw := maxf(absf(x) - wx, WORLD_N - z)        # насколько за краем мира
			var h := -32.0
			if dw > -cell * 0.5:
				# Вытянутые хребты, боковые отроги и седловины за границей карты.
				var fold := nz2.get_noise_2d(x, z)
				var spine := nz.get_noise_2d(x + z * 0.38 + fold * 185.0, z * 0.68)
				var ridge := pow(clampf(spine * 0.5 + 0.5, 0.0, 1.0), 1.75)
				var mass := 0.58 + 0.42 * fold
				var dist := Vector2(x - M.BX, z - M.BZ).length()
				var far := 1.0 - smoothstep(1300.0, 2300.0, dist)
				var skirt := smoothstep(-cell * 0.5, 160.0, dw)
				h = lerpf(-32.0, (240.0 + ridge * 680.0 * mass) * far, skirt)
			verts[j * nxn + i] = Vector3(x, h, z)
			inside[j * nxn + i] = 1 if dw < -cell else 0
	var idx := PackedInt32Array()
	for j in nzn - 1:
		for i in nxn - 1:
			var a := j * nxn + i
			var bb := a + 1
			var c := a + nxn
			var d := c + 1
			if inside[a] and inside[bb] and inside[c] and inside[d]:
				continue
			# Ведём диагональ вдоль гребня, чтобы не срезать его поперёк.
			if absf(verts[a].y - verts[d].y) < absf(verts[bb].y - verts[c].y):
				idx.append_array(PackedInt32Array([a, c, d, a, d, bb]))
			else:
				idx.append_array(PackedInt32Array([a, c, bb, bb, c, d]))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var pa := verts[idx[t]]
		var pb := verts[idx[t + 1]]
		var pc := verts[idx[t + 2]]
		var fn := (pc - pa).cross(pb - pa)
		for k in 3:
			normals[idx[t + k]] += fn
	for i2 in normals.size():
		normals[i2] = normals[i2].normalized() if normals[i2].length() > 0.0 else Vector3.UP
		if normals[i2].y < 0.0:
			normals[i2] = -normals[i2]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mtn.rock_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Backdrop"
	add_child(mi)


## Шаг 86: точка над ледником (с запасом)
func _in_gl(o: Vector3) -> bool:
	var q := M.gl_local(o.x, o.z)
	return not is_nan(q.x) and q.x > -6.0 and q.x < M.GL_LEN + 6.0 and q.y > -M.GL_IN - 6.0 and q.y < M.GL_OUT + 6.0


# Обломки слоистой породы врезаны в склон. Середина дороги и рабочие
# участки с тросами остаются свободны. Мелкие фрагменты видны лишь вблизи.
func _outcrops(crags:Array[Transform3D]):
	const MTN:=preload("res://scenes/world/mountain.gd")
	var kit:=preload("res://assets/expedition/alpine.glb").instantiate()
	var forms:={}
	for node in kit.find_children("*","MeshInstance3D",true,false):
		forms[node.name]=node.mesh
	kit.free()
	var rng:=RandomNumberGenerator.new()
	rng.seed=18021
	var ribs:Array[Transform3D]=[]
	var chips:Array[Transform3D]=[]
	for i in crags.size():
		var tr:=crags[i]
		var size:=tr.basis.get_scale()
		# Вытянутые сдвоенные выходы вместо отдельных округлых валунов.
		tr.basis=tr.basis*Basis.from_scale(Vector3(1.,1.24,.94))
		crags[i]=tr
		if i%3==0:
			var at:=tr.origin+tr.basis*Vector3(.58,-.34,-.16)
			ribs.append(_xf(at,size*Vector3(.62,.95,.76),atan2(tr.basis.z.x,tr.basis.z.z)+.18))
	# Скальные рёбра над тропой, за пределами зон прыжка, трещин и подсадки.
	var u:=.017
	while u<.98:
		var len_u:=M.len_per_u(u)
		if not M.in_glacier(u,18.) and M.spire_d(u)>14. and M.chasm_d(u)>18. and not mtn._near_step(u,10.) and not mtn._near_camp(u,18.):
			var out:=M.outward(u)
			var at:=M.point(u)-out*(M.half_in(u)+rng.randf_range(3.,6.))
			var ground:float=mtn._gy(at.x,at.z)
			if ground>at.y+2.:
				var tall:=minf((ground-at.y)*.87,rng.randf_range(5.,15.))
				at.y=ground
				ribs.append(_xf(at,Vector3(rng.randf_range(3.1,7.8),tall,3.8),atan2(out.x,out.z)))
		u+=rng.randf_range(6.,14.)/len_u
	# Контрфорсы по краям ущелья, вне трассы ледорубов и грузовой люльки.
	for section in 2:
		var length:=M.SP_LEN if section==0 else M.GL_LEN
		var u0:=M.SP_U0 if section==0 else M.GL_U0
		var dist:=7.
		while dist<length-7.:
			var up:=u0+dist/M.len_per_u(u0)
			var radial:=M.outward(up)
			var wall:=M.sp_edges(dist) if section==0 else Vector2(-M.GL_IN,M.GL_OUT)
			for flank:float in [-1.,1.]:
				if section==1 and flank>0.: continue
				var side:=radial*flank
				var inset:=rng.randf_range(3.,5.)
				var foot:=M.point(up)+radial*(wall.x if flank<0. else wall.y)
				var shelf:=foot+side*inset
				shelf.y=mtn._gy(shelf.x,shelf.z)
				var height:=rng.randf_range(6.,15.)
				var depth:=inset+.32 if section==0 else inset-.15
				var angle:=atan2(-side.x,-side.z)+rng.randf_range(-.19,.19)
				ribs.append(_xf(shelf,Vector3(rng.randf_range(3.,6.),height,depth),angle))
			dist+=rng.randf_range(5.5,10.)
	# Наклонные отроги у высокого борта спирали. Отступ по вертикали
	# от верхней и нижней дороги исключает пересечения с игроком.
	for j in 128:
		var up:=.415+j*.0044
		var low:=up-.4
		var wall_radius:=M.radius(up)+M.half_out(up)
		var base_radius:=M.radius(low)-M.half_in(low)
		var radius:=lerpf(wall_radius,base_radius,rng.randf_range(.27,.65))
		var radial:=M.outward(up)
		var at:=Vector3(M.CX,0.,M.CZ)+radial*radius
		at.y=mtn._gy(at.x,at.z)
		var clearance:=minf(M.height(up)-at.y,at.y-M.height(low))
		if clearance<19. or not is_nan(M.sp_carve(at.x,at.z,7.)) or _in_gl(at): continue
		var height:=minf(clearance*.83,rng.randf_range(19.,48.))
		var basis:=Basis(Vector3.UP,atan2(radial.x,radial.z))*Basis(Vector3.RIGHT,-.21)
		var wide:=rng.randf_range(6.,14.)
		ribs.append(Transform3D(basis.scaled_local(Vector3(wide,height,wide*.74)),at))
	var relief:Array[Transform3D]=[]
	# Скальные гребни между витками. Их высота ограничена свободным
	# перепадом между двумя дорогами, подошвы наклонены к центру массива.
	for j in 169:
		var low:=.004+.588*(j+rng.randf())/169.
		var up:=low+.4
		if M.spire_d(low)<14. or M.spire_d(up)<14. or M.chasm_d(up)<14.: continue
		var bottom:=M.height(low)
		var top:=M.height(up)
		var out:=M.outward(low)
		var inside:=M.radius(up)+M.half_out(up)
		var outside:=M.radius(low)-M.half_in(low)
		if M.in_glacier(low,9.): outside=M.radius(low)-M.GL_IN
		if M.in_glacier(up,9.): inside=M.radius(up)+M.GL_OUT
		var gap:=outside-inside
		if gap<11.: continue
		var range_y:=top-bottom
		var width:=minf(gap*.42,rng.randf_range(7.,16.))
		var tall:=range_y*rng.randf_range(.235,.33)
		# У разных склонов середина перепада лежит на разном радиусе.
		var y:=bottom+range_y*rng.randf_range(.44,.55)
		var at:=_anchor(out,inside,outside,y)
		if not at.is_finite(): continue
		var yaw:=atan2(out.x,out.z)
		var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-minf(.24,gap*.29/tall))
		var xsize:=rng.randf_range(6.,14.)
		relief.append(Transform3D(basis.scaled_local(Vector3(xsize,tall,width)),at))
	# Разорванная линия скал у внешнего края ледника, ниже зоны прохода.
	for j in 42:
		var dist:=M.GL_LEN*(.03+.94*(j+rng.randf())/42.)
		var u1:=M.GL_U0+dist/M.len_per_u(M.GL_U0)
		var out:=M.outward(u1)
		var at:=M.point(u1)+out*(M.GL_OUT+rng.randf_range(4.,8.))
		var hi:=M.gl_h(dist,M.GL_OUT)
		var low:=M.height(u1-.4)
		var free:=hi-low
		if free<16.: continue
		at=_anchor(out,M.radius(u1)+M.GL_OUT,M.radius(u1-.4)-M.half_in(u1-.4),low+.52*free)
		if not at.is_finite(): continue
		var basis:=Basis(Vector3.UP,atan2(out.x,out.z))*Basis(Vector3.RIGHT,-.33)
		relief.append(Transform3D(basis.scaled_local(Vector3(7.,free*.37,5.2)),at))
	MTN.multi_chunks(self,forms[&"Buttress"],relief,830.,90.,mtn.rock_mat())
	var s:=11.
	while s<M.road_len()-14.:
		var path:=M.road_at(s)
		var side:=M.road_dir(s).cross(Vector3.UP).normalized()*(1. if rng.randf()<.5 else -1.)
		var at:=path+side*(M.ROAD_HALF+rng.randf_range(1.7,3.1))
		at.y=mtn._gy(at.x,at.z)
		var yaw:=atan2(side.x,side.z)
		ribs.append(_xf(at,Vector3(2.3,rng.randf_range(.8,2.7),1.6),yaw))
		for j in 9:
			var v:=path+side*rng.randf_range(M.ROAD_HALF-.53,M.ROAD_HALF+1.6)+M.road_dir(s)*rng.randf_range(-1.6,1.6)
			v.y=mtn._gy(v.x,v.z)
			var h:=rng.randf_range(.07,.33)
			chips.append(_xf(v,Vector3(h*1.55,h*.62,h),yaw+rng.randf_range(-.5,.5)))
		s+=rng.randf_range(3.,7.)
	MTN.multi_chunks(self,forms[&"Buttress"],crags,340.,120.,mtn.rock_mat())
	MTN.multi_chunks(self,forms[&"Spur"],ribs,560.,130.,mtn.rock_mat())
	MTN.multi_chunks(self,forms[&"Shale"],chips,86.,55.,mtn.rock_mat())


func _anchor(out:Vector3,inner:float,outer:float,y:float)->Vector3:
	var at:=Vector3(M.CX,y,M.CZ)
	var a:=at+out*inner
	var b:=at+out*outer
	if mtn._gy(a.x,a.z)<y or mtn._gy(b.x,b.z)>y: return Vector3.INF
	for step in 7:
		var mid:=a.lerp(b,.5)
		if mtn._gy(mid.x,mid.z)>y: a=mid
		else: b=mid
	return a-out*.7
