extends Node
## Only the eight most recently disturbed patches keep spring state.
## Branch displacement is in world metres. Static trunks stay solid.
const MAX_CONTACTS := 8
const SHADER := preload("res://shaders/alpine_tree.gdshader")
var materials: Array[ShaderMaterial] = []
var points := PackedVector4Array()
var displacements := PackedVector4Array()
var springs := {}
var cells := {}
var _time := 0.
var _wind := Vector2(1.,.2)

func _init():
	points.resize(MAX_CONTACTS)
	displacements.resize(MAX_CONTACTS)
	for i in 3:
		var mat:=ShaderMaterial.new()
		mat.shader=SHADER
		mat.set_shader_parameter("tier",i)
		mat.set_shader_parameter("sprig",preload("res://assets/expedition/sprig.png"))
		mat.set_shader_parameter("grain",preload("res://assets/ropeway/rocks/textures/rock_face_03_diff_2k.jpg"))
		materials.append(mat)

func register_tree(p:Vector3, width:float, height:float):
	var key:=Vector2i(floori(p.x/10.),floori(p.z/10.))
	if not cells.has(key): cells[key]=[]
	cells[key].append([p,width,height])

func brush(p:Vector3, velocity:Vector3):
	var key:=Vector2i(floori(p.x/10.),floori(p.z/10.))
	for x in range(key.x-1,key.x+2):
		for z in range(key.y-1,key.y+2):
			var cell:=Vector2i(x,z)
			if not cells.has(cell): continue
			for info in cells[cell]:
				var base:Vector3=info[0]
				var h:float=(p.y-base.y)/info[2]
				if p.y<base.y or h>1.: continue
				var radius:float=info[1]*(1.-.65*h)+.6
				var dir:=Vector3(p.x-base.x,0,p.z-base.z)
				if dir.length_squared()>radius*radius: continue
				if not springs.has(base):
					if springs.size()>=MAX_CONTACTS: continue
					springs[base]={"at":p,"v":Vector3.ZERO,"offset":Vector3.ZERO,"target":Vector3.ZERO}
				var s=springs[base]
				s.at=p
				var force:=velocity.limit_length(12.)*.053-dir.normalized()*.32
				s.target=(force+Vector3.DOWN*.21).limit_length(.86)

func _physics_process(dt:float):
	_time+=dt
	var player=Network.local_player
	var pressure:=Vector2(1.2+.67*sin(_time*.61),.3+.59*sin(_time*.37))
	if is_instance_valid(player):
		var wind:Vector3=player._last_wind
		pressure+=Vector2(wind.x,wind.z).limit_length(18.)*.135
	_wind=_wind.lerp(pressure,1.-exp(-dt*2.7))
	for s in springs.values(): s.target=Vector3.ZERO
	for actor in get_tree().get_nodes_in_group("player"):
		if actor is CharacterBody3D and actor.can_process():
			brush(actor.global_position+Vector3.UP*1.24,actor.velocity)
	step(dt)
	for mat in materials: mat.set_shader_parameter("breeze",_wind)

func step(dt:float):
	var count:=0
	var ticks:=maxi(1,ceili(minf(.1,dt)*90.))
	var delta:=minf(.1,dt)/ticks
	for key in springs.keys():
		var s=springs[key]
		for substep in ticks:
			s.v+=((s.target-s.offset)*122.-s.v*8.6)*delta
			s.offset+=s.v*delta
		if s.target==Vector3.ZERO and s.offset.length_squared()+s.v.length_squared()<.00003:
			springs.erase(key)
			continue
		points[count]=Vector4(s.at.x,s.at.y,s.at.z,2.45)
		displacements[count]=Vector4(s.offset.x,s.offset.y,s.offset.z,0.)
		count+=1
	for tier in 2:
		var mat:=materials[tier]
		mat.set_shader_parameter("contact_count",count)
		if count>0:
			mat.set_shader_parameter("contact",points)
			mat.set_shader_parameter("impulse",displacements)
