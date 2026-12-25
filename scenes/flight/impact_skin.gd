extends RefCounted
static func vapor(particles:GPUParticles3D,diameter:float):
	var fade:=GradientTexture2D.new()
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([Color(.72,.89,1.,.34),Color(.48,.81,1.,0.)])
	fade.fill=GradientTexture2D.FILL_RADIAL
	fade.fill_from=Vector2(.5,.5)
	fade.fill_to=Vector2(1.,.5)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=fade
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale=true
	var puff:=QuadMesh.new()
	puff.size=Vector2.ONE*diameter
	puff.material=mat
	particles.draw_pass_1=puff

## Irregular rings: recessed void, torn lip, bare metal and scorched paint.
static func make(grade:int,sector:int)->ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=401+grade*35+sector
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[0.,.25,.33,.41,.54,.73,1.]
	var depth:=[.001,.007,.084,.057,.024,.014,.005]
	var colors:=["01030b","0a0811","a9441b","c7b5a2","331e1e","19121a","46363b"]
	if grade==0: colors=["23354a","354968","475672","acbed1","525565","677585","8199ac"]
	var verts:=PackedVector3Array()
	var tint:=PackedColorArray()
	for j in 64:
		var theta:=TAU*j/64.
		var fold:=rng.randf_range(.74,1.15)+.15*sin(3.*theta+.7)
		var spike:=grade>0 and j in [2,17,29,39,53]
		var edge:=rng.randf_range(.78,1.065)
		for k in rings.size():
			var r:float=rings[k]*lerpf(fold,edge,smoothstep(.42,1.,rings[k]))
			if spike and k in [1,2,3,4]: r=edge*(.47+k*.055)
			var y:float=sin(theta)*r*[.34,.14,.44,.495][grade]
			var z:=cos(theta)*r*.78
			var x:float=depth[k]*(fold if k in [2,3] else 1.)
			if grade>=2 and k in [2,3]: x*=rng.randf_range(.34,1.43)
			verts.append(Vector3(x,y+z*.09*(sector-1),z))
			tint.append(Color(colors[k]).darkened(rng.randf_range(0.,.33)))
	for j in 64:
		for k in range(1,7):
			var a:=j*7+k
			var b:=((j+1)%64)*7+k
			for idx in [a-1,a,b,a-1,b,b-1]:
				st.set_uv(Vector2(rings[idx%7],0.))
				st.set_uv2(Vector2(verts[idx].z,verts[idx].y))
				st.set_color(tint[idx])
				st.add_vertex(verts[idx])
	st.generate_normals()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scenes/flight/scorch.gdshader")
	mat.set_shader_parameter("grain",preload("res://assets/expedition/weather.png"))
	mat.set_shader_parameter("torn",grade>0)
	st.set_material(mat)
	return st.commit()
