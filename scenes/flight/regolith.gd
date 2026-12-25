extends RefCounted
## Bake a small shared mesh library once per flight, not once per obstacle.
const Belt:=preload("res://scenes/flight/asteroids.gd")
# Three rock specimens per collision hull. All LODs share a specimen seed.
const VARIANTS:=3
const TINT:=[Color("b9bac1"),Color("c4b8aa"),Color("968f8c"),Color("c6ccd7"),Color("c4b3a5"),Color("9d9a9c")]
const ROCK:=preload("res://scenes/flight/debris_lod.gdshader")
const CLIFF:=preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg")
const CLIFF_NORMAL:=preload("res://assets/ropeway/rocks/textures/rock_face_03_nor_gl_2k.jpg")
const RUBBLE:=preload("res://assets/ropeway/rocks/textures/boulder_01_diff_1k.jpg")
const RUBBLE_NORMAL:=preload("res://assets/ropeway/rocks/textures/boulder_01_nor_gl_1k.jpg")
var noise:=FastNoiseLite.new()
var joints:=FastNoiseLite.new()
var craters:Array[Vector4]=[]
var cuts:Array[Vector4]=[]
var kind:int
var stretch:Vector3
var strata:Vector3
var coarseness:float
var surface:SurfaceTool
var lookup:Dictionary

static func material(specimen:int,far_mesh:=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=ROCK
	var k:=specimen%Belt.SHAPES.size()
	mat.set_shader_parameter("tint",TINT[k])
	mat.set_shader_parameter("far_mesh",far_mesh)
	mat.set_shader_parameter("stone",CLIFF)
	mat.set_shader_parameter("stone_normal",CLIFF_NORMAL)
	mat.set_shader_parameter("rubble",RUBBLE)
	mat.set_shader_parameter("rubble_normal",RUBBLE_NORMAL)
	mat.set_shader_parameter("mineral",.31 if k==5 else (.14 if k==3 else .025))
	mat.set_shader_parameter("seed_shift",Vector3(.357,.831,.273)*specimen)
	return mat

# Fresh fracture faces: retain the weathered outer shell, cut by two planes.
func splinter(i:int)->ArrayMesh:
	var shell:=bake(i,4)
	var arrays:=shell.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var plane:=Vector3(.32,.54,-.74).normalized()
	var cut:=SurfaceTool.new()
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		var p:=verts[index]
		# Clip along the radius to keep every triangle facing outwards.
		var scale:=maxf(p.dot(plane)/.26,(-p.x-.35*p.y)/.43)
		if scale>1.:
			p/=scale
			p*=1.+noise.get_noise_3dv(p*3.)*.075
		cut.set_color(Color(.92,.9,.18) if scale>1. else Color(.64,.3,.67))
		cut.add_vertex(p)
	cut.index()
	cut.generate_normals()
	return cut.commit()

func bake(i:int,lod:int)->ArrayMesh:
	kind=i%Belt.SHAPES.size()
	noise.seed=1681+i*31
	noise.frequency=1.68
	noise.fractal_octaves=4
	noise.fractal_gain=.48
	joints.seed=7949+i*137
	joints.noise_type=FastNoiseLite.TYPE_CELLULAR
	joints.cellular_return_type=FastNoiseLite.RETURN_DISTANCE2_SUB
	joints.cellular_distance_function=FastNoiseLite.DISTANCE_EUCLIDEAN
	joints.frequency=3.4
	joints.fractal_type=FastNoiseLite.FRACTAL_NONE
	var rng:=RandomNumberGenerator.new()
	rng.seed=noise.seed
	coarseness=rng.randf_range(.83,1.18)
	stretch=Vector3(rng.randf_range(.96,1.09),rng.randf_range(.91,1.06),rng.randf_range(.89,1.08))
	strata=Vector3(rng.randf_range(-.65,.65),1.,rng.randf_range(-.7,.7)).normalized()
	cuts.clear()
	for k in 8:
		var n:=_direction(rng)
		cuts.append(Vector4(n.x,n.y,n.z,rng.randf_range(.8,.96)))
	craters.clear()
	var scars:=2 if i%3==0 else 1
	for k in (19 if i%2==0 else 11):
		var d:=_direction(rng)
		var size:=rng.randf_range(.29,.46) if k<scars else rng.randf_range(.057,.215)
		craters.append(Vector4(d.x,d.y,d.z,size))
	surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	lookup={}
	for j in 4:
		var a:Vector3=[Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD][j]
		var b:Vector3=[Vector3.BACK,Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT][j]
		_face(Vector3.UP,a,b,lod)
		_face(Vector3.DOWN,b,a,lod)
	surface.generate_normals()
	return surface.commit()

func _face(a:Vector3,b:Vector3,c:Vector3,level:int):
	if level==0:
		for d:Vector3 in [a,b,c]:
			if not lookup.has(d): _vertex(d)
			surface.add_index(lookup[d])
		return
	var ab:=(a+b).normalized()
	var bc:=(b+c).normalized()
	var ca:=(c+a).normalized()
	_face(a,ab,ca,level-1)
	_face(ab,b,bc,level-1)
	_face(ca,bc,c,level-1)
	_face(ab,bc,ca,level-1)

func _direction(rng:RandomNumberGenerator)->Vector3:
	var z:=rng.randf_range(-1.,1.)
	var a:=rng.randf_range(0.,TAU)
	var r:=sqrt(1.-z*z)
	return Vector3(r*cos(a),r*sin(a),z)

func _vertex(d:Vector3):
	lookup[d]=lookup.size()
	var radius:=0.
	for ball:Vector4 in Belt.SHAPES[kind]:
		var center:=Vector3(ball.x,ball.y,ball.z)
		var h:=d.dot(center)
		var root:=h*h+ball.w*ball.w-center.length_squared()
		if root>0.: radius=maxf(radius,h+sqrt(root))
	# Broad joint planes break the round lobes into slabs. Smaller fractures
	# follow the same warped coordinate field on every subdivision level.
	var p:=d*radius
	var relief:=noise.get_noise_3dv(p)
	var detail:=noise.get_noise_3dv(p*4.2)
	var chips:=noise.get_noise_3dv(p*10.4)
	var bed:=p.dot(strata)+.067*relief+.016*detail
	var fault:=1.-smoothstep(.0,.115,absf(sin(bed*12.+.8)))
	var gap:=joints.get_noise_3dv(p+strata*(relief*.061+detail*.018))+1.
	var crack:=1.-smoothstep(0.,.098,gap)
	var plane:=1.
	for cut in cuts:
		var facing:=d.dot(Vector3(cut.x,cut.y,cut.z))
		if facing>cut.w: plane=minf(plane,cut.w/facing)
	var relief_scale:=coarseness*(.198*relief+.086*detail+.029*chips)
	var broken:=.057*crack+.024*fault
	var shape:=minf(plane+.029*relief,1.+relief_scale*.41)
	var scale:=shape+relief_scale*.64-broken
	var shade:=.83+.24*relief+.25*detail+.12*chips-.36*crack-.16*fault
	var fresh:=smoothstep(.0,.13,1.-plane)*.21+.32*detail+.22*chips
	var dust:=.52-.38*relief-.56*detail+.17*crack
	for pit in craters:
		var dist2:=2.-2.*d.dot(Vector3(pit.x,pit.y,pit.z))
		if dist2>pit.w*pit.w*2.: continue
		var u:=sqrt(maxf(dist2,0.))/pit.w+.128*detail+.06*chips
		var bowl:=1.-smoothstep(.32,.93,u)
		var rim:=1.-smoothstep(.0,.24,absf(u-.93))
		scale+=pit.w*(.14*rim-.41*bowl)
		shade+=.19*rim-.37*bowl
		fresh+=rim*.54
		dust+=bowl*.65
	# Pack local cavity, exposed rock and accumulated fines for the shader.
	surface.set_color(Color(clampf(shade,.21,1.),clampf(.42+fresh,0.,1.),clampf(dust,0.,1.)))
	surface.add_vertex(p*stretch*clampf(scale,.71,1.14))
