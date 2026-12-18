extends MultiMeshInstance3D
## One draw call for all the shells. Each streak follows an arc with drag and gravity.
const STREAKS := 104
const SHELLS := [
	[4.18,-10.,12.,-4.,0], [4.57,6.,13.,-11.,1], [5.14,-4.,18.,-10.,2],
	[6.22,-11.,13.,-2.,1], [6.45,7.,12.,-10.,2], [6.81,-7.,20.,-8.,0],
	[7.68,6.,20.,-12.,0], [7.95,-10.,24.,-5.,2], [8.52,-2.,31.,-10.,1],
	[8.89,8.,37.,-7.,2], [9.18,-10.,43.,-4.,0], [9.44,6.,51.,-11.,1]
]
const COLORS := [Color(1.,.34,.045),Color(.14,.83,1.),Color(1.,.81,.27)]
var speeds := PackedVector3Array()

func setup():
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = STREAKS * SHELLS.size()
	batch.visible_instance_count = 0
	multimesh = batch
	custom_aabb = AABB(Vector3(-25,-8,-24),Vector3(50,76,45))
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	mat.albedo_color = Color(4.,4.,4.)
	material_override = mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 734
	for j in STREAKS:
		var y := 2.*(j+.5)/STREAKS-1.
		var r := sqrt(1.-y*y)
		speeds.append(Vector3(cos(j*2.39996)*r,y,sin(j*2.39996)*r)*rng.randf_range(6.,11.))

func sample_at(t:float):
	var count := 0
	for shell in SHELLS:
		var age := t-float(shell[0])
		if age < -.48 or age > 1.64: continue
		var point := Vector3(shell[1],shell[2],shell[3])
		var color:Color = COLORS[shell[4]]
		if age < 0.:
			point.y += age*19.
			multimesh.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(.059,.98,.059)),point))
			multimesh.set_instance_color(count,color)
			count += 1
			continue
		var drag := exp(-age*1.52)
		for j in STREAKS:
			var speed := speeds[j]
			var v := speed*drag + Vector3.DOWN*age*3.4
			var tip := point + speed*((1.-drag)/1.52) + Vector3.DOWN*age*age*1.7
			var width := .057*(1.-smoothstep(.6,1.66,age))+.006
			var axis := Basis.looking_at(v,Vector3.UP) * Basis.from_scale(Vector3(width,width,.05+.103*v.length()))
			multimesh.set_instance_transform(count,Transform3D(axis,tip))
			color.a = (1.-smoothstep(.3,1.6,age))*(.84+.16*sin(j*3.1+age*38.))
			multimesh.set_instance_color(count,color)
			count += 1
	multimesh.visible_instance_count = count
