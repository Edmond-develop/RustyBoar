extends Node3D
## Static ironwork, wind-driven convection and coals. Thawing is independent
## of camera culling. Only an indoor hearth uses the existing stone collider.
const KIT := preload("res://scenes/world/winter_kit.gd")
@export var heat_radius := 6.0
var follow_snow := false
var hearth := false
var _flame: MeshInstance3D
var _light: OmniLight3D
var _sparks: GPUParticles3D
var _time := 0.
var _drift := Vector3.ZERO
var _mat: ShaderMaterial
var _far_tick := 0.
var _embers: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("heat_source")
	var terrain := get_tree().get_first_node_in_group("terrain")
	if follow_snow and terrain:
		var p := global_position
		var dx:float=terrain.height_at(p.x+.5,p.z)-terrain.height_at(p.x-.5,p.z)
		var dz:float=terrain.height_at(p.x,p.z+.5)-terrain.height_at(p.x,p.z-.5)
		var slope := Vector3(-dx,0,-dz).limit_length(.48)
		basis=Basis(Quaternion(Vector3.UP,(Vector3.UP+slope).normalized()))
	if not hearth:
		KIT.put(self,"Brazier",Vector3.ZERO)
		# Tapered hull and two grab rails, no collision above the basket.
		var body:=StaticBody3D.new()
		var hull:=ConvexPolygonShape3D.new()
		var points:=PackedVector3Array()
		for ring in [Vector2(.366,0.),Vector2(.318,.32),Vector2(.477,.833)]:
			for i in 12:
				points.append(Vector3(cos(i*TAU/12.)*ring.x,ring.y,sin(i*TAU/12.)*ring.x))
		hull.points=points
		var col:=CollisionShape3D.new()
		col.shape=hull
		body.add_child(col)
		for side in [-1,1]:
			var rail:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(.158,.085,.31)
			rail.shape=shape
			rail.position=Vector3(side*.50,.74,0.)
			body.add_child(rail)
		add_child(body)
	var bed:=Vector3(0,-.268,.065) if hearth else Vector3.UP*.452
	KIT.put(self,"Embers",bed,Basis.from_scale(Vector3(1.48,1.,1.)) if hearth else Basis.IDENTITY)
	_time=fposmod(global_position.x*.87+global_position.z*.19,37.)
	_mat=ShaderMaterial.new()
	_mat.shader=preload("res://shaders/ember.gdshader")
	_mat.set_shader_parameter("eddy",preload("res://assets/expedition/weather.png"))
	_mat.set_shader_parameter("phase",_time)
	_flame=MeshInstance3D.new()
	var ribbon:=QuadMesh.new()
	ribbon.size=Vector2(1.35 if hearth else 1.03,1.18)
	_flame.mesh=ribbon
	_flame.material_override=_mat
	_flame.position=bed+Vector3.UP*.674
	_flame.extra_cull_margin=1.
	_flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light=OmniLight3D.new()
	_light.position=bed+Vector3.UP*.58+Vector3.BACK*(.61 if hearth else 0.)
	_light.light_color=Color(1.,.51,.19)
	_light.omni_range=heat_radius+1.6
	_light.shadow_enabled=false
	add_child(_light)
	_sparks=FX.particles(Color(1.,.46,.065),19,1.18,.013,.7,1.84,Vector3(0,.63,0),17,false,true)
	_sparks.position=bed+Vector3.UP*.27
	_sparks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hearth: _sparks.lifetime=.55
	add_child(_sparks)

func _process(delta:float):
	_far_tick-=delta
	if _far_tick>0.: return
	var camera:=get_viewport().get_camera_3d()
	var d:=global_position.distance_squared_to(camera.global_position) if camera else INF
	# Only light nearby sound sources. Fade at the edge of hearing and use
	# different starting points so neighbouring baskets never play in unison.
	if d<225. and not is_instance_valid(_embers) and DisplayServer.get_name()!="headless":
		_embers=preload("res://scripts/sfx.gd").loop(self,"embers",-13.,15.)
		_embers.position=_light.position
		_embers.max_db=-12.
		_embers.unit_size=2.
		_embers.play(fposmod(_time,_embers.stream.get_length()))
	elif d>289. and is_instance_valid(_embers):
		_embers.stop()
		_embers.queue_free()
		_embers=null
	_light.visible=d<2304.
	_sparks.emitting=d<1584.
	_flame.visible=d<12544.
	if d>=2304.:
		_far_tick=.33
		return
	_time+=delta
	var p=Network.local_player
	var pressure:=Vector3.ZERO
	if not hearth:
		pressure=Vector3(.14+.24*sin(_time*1.73),0.,.14*cos(_time*2.34))
		if is_instance_valid(p):
			pressure+=p._last_wind*.069
			var sep: Vector3=global_position-p.global_position
			pressure+=p.velocity.limit_length(9.)*.085*(1.-smoothstep(.65,2.1,sep.length()))
	pressure.y=0.
	_drift=_drift.lerp(pressure.limit_length(1.),1.-exp(-delta*5.2))
	_mat.set_shader_parameter("wind",_drift)
	(_sparks.process_material as ParticleProcessMaterial).gravity=Vector3.UP*.67+_drift*2.18
	_light.light_energy=2.58+.22*sin(_time*11.)+.14*cos(_time*17.3)-.47*_drift.length()
