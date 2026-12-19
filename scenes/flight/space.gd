extends Node3D
const Craft:=preload("res://scenes/flight/courier.gd")
const WEATHER:=preload("res://assets/expedition/weather.png")
var env:=Environment.new()
var world:=MeshInstance3D.new()
var atmosphere:=MeshInstance3D.new()
var rocks:=[]
var belt:=Node3D.new()
var incoming:Craft
var _angle:=0.
var _time:=0.
var _origin:=Vector3.ZERO
var _begun:=false
var _dust:GPUParticles3D
var wake:=ShaderMaterial.new()
var shimmer:OmniLight3D

func setup(stones:Array,course:Array):
	var we:=WorldEnvironment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scenes/flight/nebula.gdshader")
	mat.set_shader_parameter("clouds",WEATHER)
	env.sky.sky_material=mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.54,.57,.67)
	env.ambient_light_energy=.32
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.81
	env.glow_enabled=true
	env.glow_intensity=.295
	env.ssao_enabled=true
	env.ssao_radius=.49
	env.ssao_intensity=3.1
	env.ssao_power=1.86
	env.ssao_light_affect=.76
	env.ssr_enabled=true
	env.ssr_max_steps=96
	env.ssr_depth_tolerance=.175
	we.environment=env
	add_child(we)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-32.,-127.,0.)
	key.light_color=Color(1.,.79,.58)
	key.light_energy=2.24
	key.light_specular=.43
	key.shadow_enabled=true
	key.directional_shadow_max_distance=58.
	add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-24.,52.,0.)
	rim.light_color=Color(.42,.64,1.)
	rim.light_energy=.26
	add_child(rim)
	var sphere:=SphereMesh.new()
	sphere.radius=528.
	sphere.height=1056.
	sphere.radial_segments=160
	sphere.rings=96
	var globe:=ShaderMaterial.new()
	globe.shader=preload("res://scenes/flight/borea.gdshader")
	globe.set_shader_parameter("weather",WEATHER)
	sphere.material=globe
	world.mesh=sphere
	world.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(world)
	var haze:=ShaderMaterial.new()
	haze.shader=preload("res://scenes/flight/limb.gdshader")
	atmosphere.mesh=sphere
	atmosphere.material_override=haze
	atmosphere.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	atmosphere.scale=Vector3.ONE*1.034
	world.add_child(atmosphere)
	var stone:=StandardMaterial3D.new()
	stone.albedo_texture=preload("res://assets/ropeway/rocks/textures/boulder_01_diff_1k.jpg")
	stone.normal_enabled=true
	stone.normal_texture=preload("res://assets/ropeway/rocks/textures/boulder_01_nor_gl_1k.jpg")
	stone.uv1_triplanar=true
	stone.uv1_scale=Vector3.ONE*1.13
	stone.albedo_color=Color(.77,.77,.8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=5912
	add_child(belt)
	for i in course.size()+205:
		var obj:=MeshInstance3D.new()
		obj.mesh=stones[i%4]
		obj.material_override=stone
		var r:float
		if i<course.size():
			var v:Vector4=course[i]
			obj.position=Vector3(v.x,v.y+1.92,-v.z-7.)
			r=v.w
		else:
			var a:=rng.randf_range(0.,TAU)
			var dist:=rng.randf_range(70.,280.)
			obj.position=Vector3(cos(a)*dist,sin(a)*dist*.79,rng.randf_range(-1634.,-38.))
			r=rng.randf_range(1.,minf(24.,dist*.118))
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.rotation=Vector3(rng.randf(),rng.randf(),rng.randf())*TAU
		obj.scale=Vector3.ONE*r
		belt.add_child(obj)
		if i<course.size(): rocks.append(obj)
	_dust=FX.particles(Color(.53,.87,1.),320,2.,.023,18.,29.,Vector3.ZERO,2.,false,true)
	FX.set_box(_dust,Vector3(32.,26.,11.))
	_dust.position=Vector3(0,0,-45.)
	_dust.process_material.direction=Vector3.BACK
	_dust.visibility_aabb=AABB(Vector3(-48,-38,-18),Vector3(96,76,96))
	add_child(_dust)
	_dust.emitting=false

func update_world(dist:float,offset:Vector2,velocity:Vector2,dt:float,cleared:float):
	if _begun: return
	_time+=dt
	_origin=Vector3(-offset.x,-offset.y,dist)
	belt.position=_origin
	_angle=lerpf(_angle,-velocity.x*.008,1.-exp(-dt*5.))
	for r in rocks:
		var dz:float=r.position.z+dist
		r.visible=dz<4. and -r.position.z-7.>cleared+.01
		if dz> -238. and r.visible:
			r.rotate_y(dt*.084)
			r.rotate_x(dt*.062)
	world.position=Vector3(132.-dist*.086,78.-dist*.054,-2168.+dist)+Vector3(-offset.x,-offset.y,0.)
	world.rotation.y=_time*.009
	world.rotation.z=-.22+_angle
	_dust.emitting=dist>0. and get_parent().pilot!=0

func entry(t:float,camera:Camera3D):
	if not _begun:
		_begun=true
		belt.hide()
		_dust.hide()
		env.glow_intensity=.39
		incoming=Craft.new()
		add_child(incoming)
		incoming.build(false)
		wake.shader=preload("res://scenes/flight/reentry.gdshader")
		wake.set_shader_parameter("field",WEATHER)
		for index in 5:
			var trail:=MeshInstance3D.new()
			var sheet:=QuadMesh.new()
			sheet.size=Vector2(7.5 if index<4 else 12.,29.)
			sheet.material=wake
			trail.mesh=sheet
			trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			incoming.add_child(trail)
			var sign_x:=1. if index%2 else -1.
			trail.position=Vector3(sign_x*(12.7 if index<2 else 7.1),1.2,15.)
			trail.rotation=Vector3(-PI*.5,.135*sign_x,.44*sign_x)
			if index==4:
				trail.rotation=Vector3(-PI*.5,0.,0.)
				trail.position=Vector3(0.,-.77,3.)
		shimmer=OmniLight3D.new()
		shimmer.position=Vector3(1.,2.,-10.4)
		shimmer.omni_range=19.
		shimmer.light_color=Color(1.,.21,.03)
		incoming.add_child(shimmer)
	var dive:=smoothstep(.2,8.75,t)
	var heat:=smoothstep(2.08,7.57,t)
	wake.set_shader_parameter("heat",heat*1.56)
	shimmer.light_energy=heat*(41.+sin(t*57.)*5.)
	var aim:=Vector3(0,1.3,1.4)
	world.position=Vector3(-110.*(1.-dive),-435.-128.*dive,-705.*(1.-dive))
	world.rotation.y=_time*.009+t*.029
	incoming.rotation=Vector3(-.25+.26*dive,.18*sin(t*.71),-.16+.31*sin(.82*t)+.012*heat*sin(t*33.))
	incoming.power(.81-.52*dive,.23*dive,heat,t)
	camera.fov=52.
	var a:=.67+1.52*dive
	camera.position=Vector3(sin(a)*29.,10.+8.*dive,cos(a)*29.)+Vector3(sin(t*51.),cos(t*36.),0.)*heat*.083
	camera.look_at(aim)
	env.fog_enabled=t>3.
	env.tonemap_exposure=.88-.19*heat
	env.fog_density=.006*heat*heat
	env.fog_light_color=Color(.29,.64,1.).lerp(Color(1.,.55,.29),heat)
	env.fog_sky_affect=heat*.73
	env.fog_light_energy=.41*heat

# Shards inherit the incoming velocity and a radial component from the strike.
func fragment(point:Vector3,energy:float):
	var rng:=RandomNumberGenerator.new()
	rng.seed=roundi(energy*10000.)
	var flash:=OmniLight3D.new()
	add_child(flash)
	flash.position=point
	flash.light_color=Color("#ffb057")
	flash.omni_range=15.
	flash.light_energy=24.*energy
	var tween:=flash.create_tween()
	tween.tween_property(flash,"light_energy",0.,.39)
	tween.tween_callback(flash.queue_free)
	for i in range(12+int(energy*16.)):
		var shard:=RigidBody3D.new()
		shard.gravity_scale=0.
		shard.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		shard.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		shard.collision_layer=128
		shard.collision_mask=128
		var radius:=rng.randf_range(.058,.49)*sqrt(energy)
		var skin:=MeshInstance3D.new()
		skin.mesh=rocks[i%4].mesh
		skin.material_override=rocks[0].material_override
		skin.scale=Vector3(radius,.69*radius,radius*1.14)
		shard.add_child(skin)
		var col:=CollisionShape3D.new()
		var sphere:=SphereShape3D.new()
		sphere.radius=radius*.79
		col.shape=sphere
		shard.add_child(col)
		shard.mass=maxf(.03,radius**3*40.)
		var normal:=Vector3(cos(i*2.4),sin(i*2.4),rng.randf_range(-.91,-.1)).normalized()
		shard.position=point+normal*rng.randf_range(.55,2.)+Vector3.FORWARD*1.5
		shard.linear_velocity=normal*(3.+sqrt(energy)*rng.randf_range(3.,11.))
		shard.angular_velocity=normal.cross(Vector3.BACK)*rng.randf_range(1.,6.)
		add_child(shard)
		get_tree().create_timer(5.).timeout.connect(shard.queue_free)
