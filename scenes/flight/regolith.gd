extends RefCounted
## Bake a small shared mesh library once per flight, not once per obstacle.
const Belt:=preload("res://scenes/flight/asteroids.gd")
const TINT:=[Color("bca898"),Color("a09a93"),Color("8c7770"),Color("9facc2"),Color("c3ad92"),Color("a59086")]
var noise:=FastNoiseLite.new()
var craters:Array[Vector4]=[]
var kind:int
var surface:SurfaceTool
var lookup:Dictionary

# Keep texture loading local to the visual library; collision math needs no imports.
var base:=StandardMaterial3D.new()

func _init():
	base.albedo_texture=load("res://assets/ropeway/rocks/textures/boulder_01_diff_1k.jpg")
	base.normal_enabled=true
	base.normal_texture=load("res://assets/ropeway/rocks/textures/boulder_01_nor_gl_1k.jpg")
	base.normal_scale=1.28
	base.roughness_texture=load("res://assets/ropeway/rocks/textures/boulder_01_arm_1k.jpg")
	base.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	base.uv1_triplanar=true
	base.uv1_scale=Vector3.ONE*2.7
	base.vertex_color_use_as_albedo=true

func material(i:int)->StandardMaterial3D:
	var mat:=base.duplicate() as StandardMaterial3D
	mat.albedo_color=TINT[i]
	mat.roughness=.79 if i==5 else 1.
	mat.metallic=.29 if i==5 else .03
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
		cut.set_color(Color.WHITE if scale>1. else Color(.63,.61,.58))
		cut.add_vertex(p)
	cut.index()
	cut.generate_normals()
	return cut.commit()

func bake(i:int,lod:int)->ArrayMesh:
	kind=i
	noise.seed=1681+i*31
	noise.frequency=2.7
	noise.fractal_octaves=5
	noise.fractal_gain=.54
	var rng:=RandomNumberGenerator.new()
	rng.seed=noise.seed
	craters.clear()
	for k in 13:
		var d:=(Vector3(rng.randf(),rng.randf(),rng.randf())-Vector3.ONE*.5).normalized()
		craters.append(Vector4(d.x,d.y,d.z,.38 if k<3 else rng.randf_range(.09,.25)))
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

func _vertex(d:Vector3):
	lookup[d]=lookup.size()
	var radius:=0.
	for ball:Vector4 in Belt.SHAPES[kind]:
		var center:=Vector3(ball.x,ball.y,ball.z)
		var h:=d.dot(center)
		var root:=h*h+ball.w*ball.w-center.length_squared()
		if root>0.: radius=maxf(radius,h+sqrt(root))
	var relief:=noise.get_noise_3dv(d*radius)
	var detail:=noise.get_noise_3dv(d*5.)
	var shade:=.88+relief*.22+detail*.18
	radius+=.14*relief+.045*detail
	for pit in craters:
		var dist2:=2.-2.*d.dot(Vector3(pit.x,pit.y,pit.z))
		if dist2>pit.w*pit.w*1.6: continue
		var u:=sqrt(maxf(dist2,0.))/pit.w
		var bowl:=1.-smoothstep(.2,.94,u)
		var rim:=1.-smoothstep(.0,.28,absf(u-.91))
		radius+=pit.w*(.14*rim-.39*bowl)
		shade+=.14*rim-.41*bowl
	shade=clampf(shade,.24,1.)
	surface.set_color(Color(shade,shade,shade))
	surface.add_vertex(d*radius)
