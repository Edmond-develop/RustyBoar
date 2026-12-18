extends MeshInstance3D
## Created only on loaded snow bridges. All pieces share one draw call.
## Grid coordinates follow the exact triangles used to construct the lid.
const STRESS:=preload("res://shaders/bridge_stress.gdshader")
const BREAK:=preload("res://shaders/bridge_shards.gdshader")
var grid:Array
var rows:int
var cols:int
var rng:=RandomNumberGenerator.new()
var origin:Vector3
var material:ShaderMaterial
var elapsed:=0.
var delay:=.25
var broken:=false

func _ready():
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=65.
	material=ShaderMaterial.new()
	material_override=material

func _sample(q:Vector2)->Vector3:
	var x:=clampf(q.x,0.,cols)
	var y:=clampf(q.y,0.,rows)
	var i:=mini(int(x),cols-1)
	var j:=mini(int(y),rows-1)
	x-=i
	y-=j
	var a:Vector3=grid[j][i]
	var b:Vector3=grid[j+1][i+1]
	if x>y:
		return a*(1.-x)+(grid[j][i+1] as Vector3)*(x-y)+b*y
	return a*(1.-y)+(grid[j+1][i] as Vector3)*(y-x)+b*x

func setup(pc:Dictionary,index:int,contact:Vector3,duration:float):
	grid=pc.rows
	rows=grid.size()-1
	cols=grid[0].size()-1
	var center:=_sample(Vector2(cols,rows)*.5)
	global_position=center
	delay=duration
	origin=contact if contact.is_finite() else center
	rng.seed=83191+index*337
	var start:=Vector2(cols,rows)*.5
	var best:=INF
	for j in range(1,rows*3):
		for i in range(1,cols*4):
			var q:=Vector2(i*.25,j/3.)
			var dist:=_sample(q).distance_squared_to(origin)
			if dist<best:
				best=dist
				start=q
	origin=_sample(start)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var dir:=Vector2.from_angle(i*TAU/9.+rng.randf_range(-.24,.24))
		_twig(st,start,dir,16,0.,.022)
	mesh=st.commit()
	material.shader=STRESS
	material.set_shader_parameter("progress",.025)

func _twig(st:SurfaceTool,q:Vector2,dir:Vector2,count:int,birth:float,width:float):
	var scale_uv:=Vector2(cols/3.,rows/3.)
	for i in count:
		var end:=q+dir.rotated(rng.randf_range(-.46,.46))*scale_uv*rng.randf_range(.105,.207)
		end=end.clamp(Vector2.ZERO,Vector2(cols,rows))
		var a:=_sample(q)-position+Vector3.UP*.012
		var b:=_sample(end)-position+Vector3.UP*.012
		var side:=(b-a).cross(Vector3.UP).normalized()*width*(1.-.83*i/count)
		if a.distance_squared_to(b)<.00001: break
		for k in [0,1,2,2,1,3]:
			var sign_k:float=-1. if k%2==0 else 1.
			st.set_uv(Vector2(sign_k,birth+(i+(1. if k>=2 else 0.))*.045))
			st.add_vertex((a if k<2 else b)+side*sign_k)
		if count>8 and i in [2,6]:
			_twig(st,end,dir.rotated(rng.randf_range(.48,1.18)*(-1 if i==2 else 1)),5,(i+1)*.045,width*.51)
		q=end
		if q.x<=0. or q.y<=0. or q.x>=cols or q.y>=rows: break

func split():
	elapsed=0.
	broken=true
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	st.set_smooth_group(-1)
	# Split along the original diagonal. Local pivots prevent a distant
	# world origin from swinging a whole plate through nearby players.
	for j in rows:
		for i in cols:
			var a:Vector3=grid[j][i]-position
			var b:Vector3=grid[j][i+1]-position
			var c:Vector3=grid[j+1][i+1]-position
			var d:Vector3=grid[j+1][i]-position
			_shard(st,a,b,c)
			_shard(st,a,c,d)
	st.generate_normals()
	mesh=st.commit()
	custom_aabb=mesh.get_aabb().grow(3.).expand(Vector3.DOWN*24.)
	material.shader=BREAK
	material.set_shader_parameter("impact",origin-position)

func _shard(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3):
	var pivot:=(a+b+c)/3.-Vector3.UP*.12
	var pts:=[a,b,c]
	for v:Vector3 in [a,b,c]:
		pts.append(v.lerp(pivot,rng.randf_range(.07,.38))-Vector3.UP*rng.randf_range(.16,.39))
	var seed_k:=rng.randf()
	st.set_custom(0,Color(pivot.x,pivot.y,pivot.z,seed_k))
	for k in [0,1,2, 5,4,3, 0,3,4, 4,1,0, 1,4,5, 5,2,1, 2,5,3, 3,0,2]:
		st.set_color(Color(.92,.97,1.) if k<3 else Color(.13,.41,.62))
		st.add_vertex(pts[k])

func _process(delta:float):
	elapsed+=delta
	if broken:
		material.set_shader_parameter("age",elapsed)
		if elapsed>1.65: queue_free()
	else:
		material.set_shader_parameter("progress",elapsed/maxf(.08,delay))
		if elapsed>3.5: queue_free()
