extends Node3D
## Authoritative tool path, in the inspection hatch's local frame.
enum { DENT, SPLIT, PUNCTURE }
enum { EXTRACT, WELD, COVER, TORQUE, PROOF }
const DAMAGE:=["Вмятина", "Разрыв шва", "Сквозной пробой"]
const TASK:=["Извлечь осколок", "Заварить шов", "Развернуть латку", "Затянуть накрест", "Проверить давление"]
const WELD_START:=[0.,0.,.16]
const COVER_START:=[0.,.24,.40]
const TORQUE_START:=[.12,.36,.52]
const ORDER:=[1,4,0,5,2,3]
var grade:=-1
var skin:=MeshInstance3D.new()
var cover:=Node3D.new()
var bolts:Array[Node3D]=[]
var seam:ShaderMaterial
var glow:=0.
var last_front:=1.
var fragment:=MeshInstance3D.new()
var shard:Mesh
var plume:=FX.particles(Color(.59,.87,1.,.24),72,.72,.034,1.3,3.8,Vector3.ZERO,10.,false)
var marker:=MeshInstance3D.new()

static func origin(i:int)->Vector3:
	return Vector3(5.87,.14,-5.62+i*2.23)

static func task(g:int,p:float)->int:
	if p<WELD_START[g]: return EXTRACT
	if p<COVER_START[g]: return WELD
	if p<TORQUE_START[g]: return COVER
	return TORQUE if p<.90 else PROOF

static func turn(g:int,p:float)->float:
	return clampf(inverse_lerp(TORQUE_START[g],.9,p),0.,1.)*6.

static func bolt_pos(j:int)->Vector3:
	return Vector3(.162,-.29 if j<3 else .29,.61*(j%3-1))

static func target(g:int,p:float,loose:=-1)->Vector3:
	if loose>=0: return bolt_pos(loose)
	match task(g,p):
		EXTRACT: return Vector3(.226+p,.02,0.)
		WELD: return Vector3(.124,0.,.52-1.04*inverse_lerp(WELD_START[g],COVER_START[g],p))
		TORQUE:
			var k:=turn(g,p)
			return bolt_pos(ORDER[mini(int(k),5)])+Vector3.RIGHT*.075*(1.-fmod(k,1.))
	return Vector3(.135,0.,0.)

func _block(parent:Node3D,pos:Vector3,dims:Vector3,mat:Material)->MeshInstance3D:
	var obj:=MeshInstance3D.new()
	var cube:=BoxMesh.new()
	cube.size=dims
	obj.mesh=cube
	obj.position=pos
	obj.material_override=mat
	parent.add_child(obj)
	return obj

var hot:=StandardMaterial3D.new()
var cool:=StandardMaterial3D.new()
var chrome:=StandardMaterial3D.new()
var crack:=StandardMaterial3D.new()

func _ready():
	hot.albedo_color=Color("#ef4513")
	hot.emission_enabled=true
	hot.emission=Color(1.,.092,.014)
	cool.albedo_color=Color("#164266")
	cool.emission_enabled=true
	cool.emission=Color(.02,.66,.48)
	chrome.albedo_color=Color("#d0ecff")
	chrome.metallic=.63
	crack.albedo_color=Color("#14223a")
	visible=false
	add_child(skin)
	add_child(fragment)
	if shard:
		fragment.mesh=shard
		var basalt:=StandardMaterial3D.new()
		basalt.albedo_color=Color("393037")
		basalt.roughness=.94
		basalt.metallic_specular=.13
		fragment.material_override=basalt
		fragment.scale=Vector3(.34,.235,.29)/shard.get_aabb().size
	fragment.rotation=Vector3(.28,.49,-.47)
	preload("res://scenes/flight/impact_skin.gd").vapor(plume,.18)
	add_child(plume)
	add_child(cover)
	var steel:=StandardMaterial3D.new()
	steel.albedo_color=Color("6488aa")
	steel.metallic=.55
	_block(cover,Vector3(.064,0,0),Vector3(.074,.86,1.54),crack)
	_block(cover,Vector3(.102,0,0),Vector3(.019,.79,1.48),steel)
	for s in [-1,1]:
		_block(cover,Vector3(.115,.155*s,0),Vector3(.018,.021,1.46),chrome)
		_block(cover,Vector3(.116,0,.62*s),Vector3(.018,.24,.14),hot)
	for j in 7:
		_block(cover,Vector3(.115,0,(j-3)*.116),Vector3(.018,.14,.057),crack).rotation.x=.45
	add_child(marker)
	var ring:=TorusMesh.new()
	ring.inner_radius=.097
	ring.outer_radius=.109
	marker.mesh=ring
	marker.rotation.z=PI*.5
	var aim:=StandardMaterial3D.new()
	aim.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override=aim
	for j in ORDER:
		var head:=Node3D.new()
		cover.add_child(head)
		head.position=bolt_pos(j)
		bolts.append(head)
		var cap:=CylinderMesh.new()
		cap.top_radius=.072
		cap.bottom_radius=.084
		cap.height=.059
		cap.radial_segments=6
		var fastener:=MeshInstance3D.new()
		fastener.mesh=cap
		fastener.rotation.z=-PI*.5
		head.add_child(fastener)
		var bar:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=Vector3(.026,.11,.025)
		bar.mesh=box
		bar.material_override=chrome
		bar.position.x=.029
		head.add_child(bar)

func update_plate(index:int,g:int,p:float,aimed:bool,loose:=-1,reseat:=0.)->Vector3:
	visible=index>=0
	if not visible:
		plume.emitting=false
		return Vector3.ZERO
	if grade!=g or position!=origin(index):
		position=origin(index)
		grade=g
		if p<1.:
			skin.mesh=preload("res://scenes/flight/impact_skin.gd").make(g,index)
			seam=skin.mesh.surface_get_material(0)
			last_front=1.
			glow=0.
	var step:=task(g,p)
	var tip:=target(g,p,loose)
	fragment.visible=step==EXTRACT
	fragment.position=tip-Vector3.RIGHT*.119
	plume.position=Vector3(.1,signf(tip.y)*.425,tip.z) if loose>=0 else Vector3(.09,.04,-.09)
	plume.process_material.direction=Vector3(.72,signf(tip.y)*.69,.06) if loose>=0 else Vector3(.92,.31,-.23)
	plume.emitting=loose>=0 or (g!=DENT and (step==EXTRACT or (step==WELD and tip.z>-.12)))
	if seam and g!=DENT:
		var front:=tip.z if step==WELD else (1. if step==EXTRACT else -.55)
		glow=1. if front<last_front and step==WELD else move_toward(glow,0.,get_process_delta_time()*1.45)
		last_front=front
		seam.set_shader_parameter("front",front)
		seam.set_shader_parameter("glow",glow)
	cover.visible=step>=COVER
	cover.scale.y=maxf(.01,smoothstep(COVER_START[g],TORQUE_START[g],p)) if step==COVER else 1.
	skin.visible=step<=COVER
	var turns:=turn(g,p)
	for j in 6:
		var k:=clampf(turns-j,0.,1.)
		if ORDER[j]==loose: k=lerpf(.72,1.,reseat)
		bolts[j].rotation.x=TAU*2.*k
		bolts[j].position.x=.142+(1.-k)*.075
		bolts[j].get_child(0).material_override=cool if k>=1. else hot
	marker.visible=p<1.
	marker.position=tip+Vector3.RIGHT*.025
	marker.material_override.albedo_color=Color("46ffd2") if aimed else Color("ffd044")
	return position+tip
