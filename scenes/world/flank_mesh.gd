extends RefCounted
## Tile columns double in pitch away from the detailed track. All latitudes
## share the same column boundaries. A split triangle stitches a coarse row
## to BOTH segments of its finer neighbour, for rendering and for physics.
const World := preload("res://scenes/world/frontier.gd")
# [outer x, spacing, tile width, tile length]
const RINGS := [
	[522.,3.,252.,240.], [810.,6.,288.,300.], [1356.,12.,276.,384.],
	[1548.,12.,192.,384.], [2970.,24.,480.,480.], [7902.,24.,552.,552.]
]
var terrain
var regions := 0

# Match the exact diagonal and split edge used in _tile. Placement code can
# query the surface before the physics server has received the new shapes.
static func surface(land, x: float, z: float, cache: Dictionary) -> float:
	var ax := absf(x)
	var side := signf(x)
	var left: float = land.size_x*.5
	var old: float = land.cell
	var south: float = World.Z[0]
	var north: float = World.Z[-1]
	var pitch := old
	var right := left
	if ax<left:
		left=-left
		ax=x
		side=1.
	else:
		for i in World.OLD_HALF.size():
			if z>=World.Z[i+1]:
				south=World.Z[i]
				north=World.Z[i+1]
				break
		for ring in RINGS:
			right=ring[0]
			pitch=ring[1]
			if ax<=right: break
			left=right
			old=pitch
	var a:=left+floorf((ax-left)/pitch)*pitch
	var b:=south-floorf((south-z)/pitch)*pitch
	var c:=minf(right,a+pitch)
	var d:=maxf(north,b-pitch)
	var u:=(ax-a)/maxf(.001,c-a)
	var v:=(b-z)/maxf(.001,b-d)
	if u+v>1.:
		var h:=_sample(land,side*c,d,cache)
		return h*(u+v-1.) + _sample(land,side*a,d,cache)*(1.-u) + _sample(land,side*c,b,cache)*(1.-v)
	var top:=b
	var edge_z:=b-(b-z)/maxf(.00001,1.-u)
	if a==left and old<b-d:
		if edge_z>b-old: d=b-old
		else: b-=old
	var t:=(b-edge_z)/maxf(.001,b-d)
	var edge:=lerpf(_sample(land,side*a,b,cache),_sample(land,side*a,d,cache),t)
	return lerpf(edge,_sample(land,side*c,top,cache),u)

static func _sample(land,x:float,z:float,cache:Dictionary) -> float:
	var key:=Vector2(x,z)
	if not cache.has(key): cache[key]=land.height_at(x,z)
	return cache[key]

func build(land, first := 0, end := World.OLD_HALF.size()):
	terrain=land
	regions = first * 1000
	for band in range(first,end):
		var extent: float = World.OLD_HALF[band]*World.FACTOR
		var left: float = land.size_x*.5
		var prev: float = land.cell
		for ring in RINGS:
			var pitch: float = ring[1]
			while left < minf(extent,ring[0]):
				var right := minf(left+ring[2],minf(extent,ring[0]))
				var south: float = World.Z[band]
				while south>World.Z[band+1]:
					if land._stop: return
					var north:=maxf(south-ring[3], World.Z[band+1])
					for side in [-1.,1.]:
						_tile(side,left,right,south,north,pitch,prev)
					south=north
				prev=pitch
				left=right
			if left>=extent: break
	if end == World.OLD_HALF.size(): _barriers()

# Sample both sides of each patch seam, including the half-step stitches.
func _edge_normal(p:Vector3)->Vector3:
	var s:float=terrain.cell
	var dx:float=terrain.height_at(p.x-s,p.z)-terrain.height_at(p.x+s,p.z)
	var dz:float=terrain.height_at(p.x,p.z-s)-terrain.height_at(p.x,p.z+s)
	return Vector3(dx,2.*s,dz).normalized()

func _tile(side:float, x0:float, x1:float, z0:float, z1:float, step:float, previous:float):
	var w:=ceili((x1-x0)/step)+1
	var h:=ceili((z0-z1)/step)+1
	var mid:=Vector3(side*(x0+x1)*.5,0,(z0+z1)*.5)
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var index:=PackedInt32Array()
	points.resize(w*h)
	normals.resize(w*h)
	index.resize((w-1)*(h-1)*6)
	for j in h:
		var z:=maxf(z0-step*j,z1)
		for i in w:
			var x:=side*minf(x0+step*i,x1)
			points[j*w+i]=Vector3(x-mid.x,terrain.height_at(x,z),z-mid.z)
	var k:=0
	for j in h:
		for i in w:
			var a:=j*w+i
			var across:=points[a+int(i<w-1)]-points[a-int(i>0)]
			var along:=points[a+w*int(j<h-1)]-points[a-w*int(j>0)]
			normals[a]=(across.cross(along)*side).normalized()
			if z0>1740. and (i==0 or j==0 or i==w-1 or j==h-1):
				normals[a]=_edge_normal(points[a]+mid)
			if j==h-1 or i==w-1: continue
			var c:=a+w
			var b:=a+1
			var d:=c+1
			if i==0 and previous<step and z0-j*step-previous>z1:
				var z:=z0-j*step-previous
				var m:=points.size()
				points.append(Vector3(side*x0-mid.x,terrain.height_at(side*x0,z),z-mid.z))
				normals.append(_edge_normal(points[m]+mid) if z0>1740. else normals[a])
				index.append(a)
				index.append(m if side>0. else b)
				index.append(b if side>0. else m)
				a=m
			index[k]=a
			index[k+1]=c if side>0. else b
			index[k+2]=b if side>0. else c
			index[k+3]=b
			index[k+4]=c if side>0. else d
			index[k+5]=d if side>0. else c
			k+=6
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,terrain._mat_for_z(mid.z))
	var body:=StaticBody3D.new()
	body.name="Frontier%d"%regions
	body.add_to_group("safe_ground")
	body.position=mid
	var collider:=CollisionShape3D.new()
	collider.shape=mesh.create_trimesh_shape()
	body.add_child(collider)
	var patch:=MeshInstance3D.new()
	patch.mesh=mesh
	patch.visibility_range_end=1750.+mesh.get_aabb().size.length()*.5
	if z0<1940. or x0>270.: patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(patch)
	terrain.add_child(body)
	regions+=1

# Only the outer crest is closed. No barriers between old and new land.
func _barriers():
	var rim:=StaticBody3D.new()
	rim.name="OuterRim"
	terrain.add_child(rim)
	var previous:=0.
	for i in World.OLD_HALF.size():
		var width:float=World.OLD_HALF[i]*World.FACTOR
		var z0:float=World.Z[i]
		var z1:float=World.Z[i+1]
		for side in [-1.,1.]:
			_wall(rim,Vector3(width*side,350.,(z0+z1)*.5),2.,z0-z1+2.)
			_wall(rim,Vector3((previous+width)*.5*side,350.,z0),absf(width-previous)+2.,2.)
		previous=width
	_wall(rim,Vector3(0,350.,World.Z[-1]),previous*2.+2.,2.)

func _wall(rim: StaticBody3D, at: Vector3, w:float, length:float):
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(w,1600.,length)
	col.shape=shape
	col.position=at
	rim.add_child(col)
