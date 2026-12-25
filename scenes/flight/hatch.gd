extends Node3D
## The host and the welder use the same path in the service bay's local frame.
enum { DENT, SPLIT, PUNCTURE, RUPTURE }
enum { EXTRACT, WELD, COVER, PULL, PROOF, BRACE }
const DAMAGE:=["Вмятина","Разрыв шва","Пробой","Разрушение секции"]
const TASK:=["Извлечь осколок","Сварка","Установить латку","Вытянуть металл","Опрессовка","Свести кромки"]
const WELD_START:=[.90,0.,.26,.36]
const CORNERS:=[Vector2(-.65,-.39),Vector2(.65,-.39),Vector2(.76,-.28),Vector2(.76,.28),
	Vector2(.65,.39),Vector2(-.65,.39),Vector2(-.76,.28),Vector2(-.76,-.28)]
const ImpactSkin:=preload("res://scenes/flight/impact_skin.gd")
var grade:=-1
var skin:=MeshInstance3D.new()
var cover:=Node3D.new()
var bead:=ShaderMaterial.new()
var fragment:=MeshInstance3D.new()
var shard:Mesh
var plume:=FX.particles(Color(.59,.87,1.,.24),72,.72,.034,1.3,3.8,Vector3.ZERO,10.,false)
var marker:=MeshInstance3D.new()
var previous:=0.
var glow:=0.

static func severity(load_speed:float)->int:
	if load_speed<15.: return DENT
	if load_speed<35.: return SPLIT
	return PUNCTURE if load_speed<44. else RUPTURE

static func origin(i:int)->Vector3:
	return Vector3(5.87,.14,-5.62+i*2.23)

static func task(g:int,p:float)->int:
	if g==SPLIT: return WELD
	if p>=.9: return PROOF
	if g==DENT: return PULL
	if p<.105: return EXTRACT
	if g==RUPTURE and p<.225: return BRACE
	return COVER if p<WELD_START[g] else WELD

static func rim(t:float)->Vector3:
	# Uniform distance per second, including the short chamfers.
	var left:=clampf(t,0.,1.)*(2.*(1.3+.56)+4.*sqrt(2.)*.11)
	for j in 8:
		var a:Vector2=CORNERS[j]
		var b:Vector2=CORNERS[(j+1)%8]
		var length:=a.distance_to(b)
		if left<=length or j==7:
			var p:=a.lerp(b,clampf(left/length,0.,1.))
			return Vector3(.105,p.y,p.x)
		left-=length
	return Vector3.ZERO

static func target(g:int,p:float,loose:=-1)->Vector3:
	if loose>=0: return rim(loose/6.)
	match task(g,p):
		EXTRACT: return Vector3(.187+smoothstep(0.,.105,p)*.33,.02,0.)
		BRACE: return Vector3(.123,.22 if p<.165 else -.22,0.)
		PULL: return Vector3(.11,.055*sin(p*9.),lerpf(-.48,.48,p/.9))
		COVER: return Vector3(.16,.0,0.)
		WELD: return rim(inverse_lerp(WELD_START[g],.9,p))
	return Vector3(.126,0.,0.)

func _plate():
	var plate:=MeshInstance3D.new()
	var strip:=MeshInstance3D.new()
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("657083")
	metal.metallic=.6
	metal.roughness=.43
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a:Vector2=CORNERS[i]
		var b:Vector2=CORNERS[(i+1)%8]
		var u:=Vector3(.099,a.y,a.x)
		var v:=Vector3(.099,b.y,b.x)
		var h:=Vector3(.017,a.y*1.04,a.x*1.04)
		var k:=Vector3(.017,b.y*1.04,b.x*1.04)
		for point in [Vector3(.099,0.,0.),u,v,u,h,k,u,k,v]:
			st.add_vertex(point)
	st.generate_normals()
	plate.mesh=st.commit()
	metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	plate.material_override=metal
	cover.add_child(plate)
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 193:
		var t:=j/192.
		var a:=rim(t)
		for i in 5:
			var u:float=(i-2)*.5
			st.set_uv(Vector2(t,u*.5+.5))
			st.add_vertex(a+Vector3(.028*(1.-u*u)*(.9+.1*sin(t*610.)),a.y*u*.116,a.z*u*.065))
			if i>0 and j>0:
				var k:=j*5+i
				for idx in [k-6,k-1,k,k-6,k,k-5]: st.add_index(idx)
	st.generate_normals()
	strip.mesh=st.commit()
	bead.shader=preload("res://scenes/flight/bead.gdshader")
	strip.material_override=bead
	cover.add_child(strip)
	# Stamped ridges on the reinforcement, kept clear of the weld.
	for s in [-1,1]:
		var bar:=MeshInstance3D.new()
		var rib:=CapsuleMesh.new()
		rib.radius=.033
		rib.height=1.09
		bar.mesh=rib
		bar.material_override=metal
		bar.position=Vector3(.096,s*.181,0.)
		bar.rotation.x=PI*.5
		cover.add_child(bar)

func _ready():
	visible=false
	add_child(skin)
	add_child(fragment)
	if shard:
		fragment.mesh=shard
		var basalt:=StandardMaterial3D.new()
		basalt.albedo_color=Color("393037")
		basalt.roughness=.94
		fragment.material_override=basalt
		fragment.scale=Vector3(.39,.268,.34)/shard.get_aabb().size
	ImpactSkin.vapor(plume,.137)
	add_child(plume)
	add_child(cover)
	_plate()
	add_child(marker)
	var ring:=TorusMesh.new()
	ring.inner_radius=.064
	ring.outer_radius=.072
	marker.mesh=ring
	marker.rotation.z=PI*.5
	var aim:=StandardMaterial3D.new()
	aim.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override=aim

func update_plate(index:int,g:int,p:float,aimed:bool,loose:=-1,reseat:=0.,side:=1.)->Vector3:
	visible=index>=0
	if not visible:
		plume.emitting=false
		grade=-1
		return Vector3.ZERO
	var mirror:=Vector3(side,1.,1.)
	var anchor:=origin(index)*mirror
	if grade!=g or position!=anchor:
		position=anchor
		basis=Basis.from_scale(mirror)
		grade=g
		if p<1.: skin.mesh=ImpactSkin.make(g,index)
		previous=p
		glow=0.
	var step:=task(g,p)
	var tip:=target(g,p,loose)
	fragment.visible=step==EXTRACT
	fragment.position=tip-Vector3.RIGHT*.099
	fragment.rotation=Vector3(.28+p*4.,.49,-.47+p*3.1)
	plume.position=tip if loose>=0 else Vector3(.116,.04,-.09)
	plume.process_material.direction=Vector3(.81,tip.y,.1)
	plume.emitting=loose>=0 or step==EXTRACT or step==BRACE
	cover.visible=g>=PUNCTURE and step in [COVER,WELD,PROOF]
	var close:=smoothstep(WELD_START[g]-.134,WELD_START[g],p)
	cover.scale=Vector3(1.,maxf(.012,close),maxf(.012,close))
	cover.position.x=(1.-close)*.073
	skin.visible=p<.9 and not (close>=1. and g>=PUNCTURE)
	if g==DENT: skin.scale=Vector3(1.,1.-p,1.-p)
	else: skin.scale=Vector3.ONE
	if cover.visible:
		glow=1. if p>previous and step==WELD else move_toward(glow,0.,get_process_delta_time()*1.38)
		bead.set_shader_parameter("front",clampf(inverse_lerp(WELD_START[g],.9,p),0.,1.))
		bead.set_shader_parameter("glow",glow)
		bead.set_shader_parameter("leak",loose/6. if loose>=0 else -2.)
		bead.set_shader_parameter("reseat",reseat)
	previous=p
	marker.visible=p<1.
	marker.position=tip+Vector3.RIGHT*.05
	marker.material_override.albedo_color=Color("46ffd2") if aimed else Color("ffd044")
	return position+tip*mirror
