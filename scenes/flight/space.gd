extends Node3D
const Craft:=preload("res://scenes/flight/courier.gd")
const WEATHER:=preload("res://assets/expedition/weather.png")
var sector:=preload("res://scenes/flight/sector.gd").new()
var env:=Environment.new()
var key:=DirectionalLight3D.new()
var world:=MeshInstance3D.new()
var atmosphere:=MeshInstance3D.new()
const Belt:=preload("res://scenes/flight/asteroids.gd")
const Regolith:=preload("res://scenes/flight/regolith.gd")
var field:Belt
var rocks:Array[MeshInstance3D]=[]
var chips:Array[MeshInstance3D]=[]
var scatter:Array[Mesh]=[]
var detailed:Array[Mesh]=[]
var fragments:Array[Mesh]=[]
var _chip_cursor:=0
var belt:=Node3D.new()
var incoming:Craft
# Fixed sight line from the helm; only approach changes the apparent radius.
const HELM_EYE:=Vector3(0.,1.89,-3.07)
const PLANET_BEARING:=Vector3(.061,.035,-1.)
var _begun:=false
var _dust:GPUParticles3D
var wake:=ShaderMaterial.new()
var shimmer:OmniLight3D

func setup(asteroids:Belt):
	field=asteroids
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
	add_child(sector)
	sector.position=HELM_EYE
	sector.build()
	key.rotation_degrees=Vector3(-32.,-127.,0.)
	key.light_color=Color(1.,.79,.58)
	key.light_energy=2.24
	key.shadow_enabled=true
	key.directional_shadow_max_distance=58.
	add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-24.,52.,0.)
	rim.light_color=Color(.42,.64,1.)
	rim.light_energy=.94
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
	world.rotation.z=-.22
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
	var factory:=Regolith.new()
	var rng:=RandomNumberGenerator.new()
	rng.seed=5912
	add_child(belt)
	for k in Belt.SHAPES.size():
		var rock_material:=factory.material(k)
		var fragment:=factory.splinter(k)
		fragment.surface_set_material(0,rock_material)
		fragments.append(fragment)
		for level in [3,5]:
			var model:=factory.bake(k,level)
			model.surface_set_material(0,rock_material)
			if level==3: scatter.append(model)
			else: detailed.append(model)
	for body in field.bodies:
		var obj:=MeshInstance3D.new()
		obj.mesh=detailed[body.kind]
		belt.add_child(obj)
		rocks.append(obj)
	for i in 205:
		var obj:=MeshInstance3D.new()
		obj.mesh=scatter[i%scatter.size()]
		var a:=rng.randf_range(0.,TAU)
		var dist:=rng.randf_range(70.,280.)
		obj.position=Vector3(cos(a)*dist,sin(a)*dist*.79,rng.randf_range(-1634.,-38.))
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.rotation=Vector3(rng.randf(),rng.randf(),rng.randf())*TAU
		obj.scale=Vector3.ONE*rng.randf_range(1.,minf(24.,dist*.118))
		belt.add_child(obj)
	_dust=FX.particles(Color(.53,.87,1.),320,2.,.023,18.,29.,Vector3.ZERO,2.,false,true)
	FX.set_box(_dust,Vector3(32.,26.,11.))
	_dust.position=Vector3(0,0,-45.)
	_dust.process_material.direction=Vector3.BACK
	_dust.visibility_aabb=AABB(Vector3(-48,-38,-18),Vector3(96,76,96))
	add_child(_dust)
	_dust.emitting=false

# Render-only ejecta in belt space; the largest pieces inherit the parent's momentum.
func eject(i:int,point:Vector3,normal:Vector3,load_speed:float):
	var body:=field.bodies[i]
	var rng:=RandomNumberGenerator.new()
	rng.seed=139+i
	for k in (38 if body.broken else clampi(roundi(load_speed*.6),4,20)):
		if chips.size()<56:
			var piece:=MeshInstance3D.new()
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			belt.add_child(piece)
			chips.append(piece)
		var chip:=chips[_chip_cursor]
		_chip_cursor=(_chip_cursor+1)%56
		var dir:=(Vector3(rng.randf(),rng.randf(),rng.randf())-Vector3.ONE*.5).normalized()
		var arm:=dir*body.radius*rng.randf_range(.24,.76) if body.broken else point-body.origin
		var source:=body.origin+arm
		var vel:=body.velocity+body.spin.cross(arm)
		var r:=rng.randf_range(.035,.2)
		if body.broken:
			# Core fragments retain momentum; small spalls disperse much faster.
			var size:=rng.randf_range(.22,.39) if k<5 else rng.randf_range(.018,.14)
			r=body.radius*size
			vel+=dir*rng.randf_range(4.,8.+load_speed*.5)/(1.+size*4.)
		else:
			vel+=dir.slide(normal)*rng.randf_range(4.,12.)+normal*1.5
		chip.mesh=fragments[body.kind]
		chip.basis=Basis(dir,rng.randf()*TAU)
		chip.set_meta("spin",dir*rng.randf_range(2.,7.)/maxf(r,.6))
		chip.position=Basis.FLIP_Z*source+Vector3.UP*1.92
		chip.set_meta("velocity",Basis.FLIP_Z*vel)
		chip.set_meta("radius",r)
		chip.set_meta("life",rng.randf_range(.9,2.4))
		chip.scale=Vector3.ONE*r
		chip.show()

func update_world(dist:float,offset:Vector2,speed:float,dt:float):
	if _begun: return
	belt.position=Vector3(-offset.x,-offset.y,dist)
	for i in rocks.size():
		var r:=rocks[i]
		var body:=field.bodies[i]
		var p:=body.center(field.clock)
		r.visible=not body.broken and p.z>dist-55.
		if not r.visible: continue
		# Switch at small apparent sizes with hysteresis when reversing.
		var depth:=p.z-dist
		if depth>body.radius*42. and r.mesh!=scatter[body.kind]: r.mesh=scatter[body.kind]
		elif depth<body.radius*36. and r.mesh!=detailed[body.kind]: r.mesh=detailed[body.kind]
		r.position=Basis.FLIP_Z*p+Vector3.UP*1.92
		r.basis=(Basis.FLIP_Z*body.rotation_at(field.clock)*Basis.FLIP_Z).scaled(Vector3.ONE*body.radius)
	for chip in chips:
		if not chip.visible: continue
		var life:float=chip.get_meta("life")-dt
		chip.visible=life>0.
		if not chip.visible: continue
		chip.set_meta("life",life)
		chip.position+=Vector3(chip.get_meta("velocity"))*dt
		var local:=chip.position+belt.position-Vector3.UP*1.92
		if absf(local.x)<5.4 and absf(local.y)<3.2 and local.z> -6.7 and local.z<9.:
			chip.hide()
			continue
		var spin:Vector3=chip.get_meta("spin")
		chip.rotate(spin.normalized(),dt*spin.length())
		chip.scale=Vector3.ONE*float(chip.get_meta("radius"))*smoothstep(0.,.42,life)
	world.position=HELM_EYE+PLANET_BEARING*(2165.-dist)
	_dust.emitting=speed>1.
	_dust.speed_scale=clampf(absf(speed)/24.,.25,2.5)

func survey(nav,lower:bool):
	var away:bool=nav.away()
	belt.visible=not away and not lower
	world.visible=not away
	sector.visible=not lower
	sector.place(nav.state,away)
	env.sky_rotation=sector.rotation
	if away:
		_dust.emitting=false
		var sun:Vector3=sector.basis*sector.objects[0].position.normalized()
		key.basis=Basis.looking_at(-sun,Vector3.RIGHT if absf(sun.y)>.98 else Vector3.UP)
		var heat:=1.-smoothstep(170.,850.,sector.objects[0].position.length())
		key.light_energy=2.24+1.6*heat
		key.light_color=Color(1.,.79,.58).lerp(Color(1.,.48,.21),heat)
		var bounce:=Color(.49,.61,.88)
		for i in range(2,6):
			var tint:Color=[Color(.26,.88,1.),Color(1.,.53,.28),Color(.82,.43,1.),Color(.32,.54,1.)][i-2]
			var dist:float=sector.objects[i].position.length()/sector.Nav.RADII[i]
			bounce=bounce.lerp(tint,1.-smoothstep(.72,2.2,dist))
		env.ambient_light_color=bounce
	else:
		key.rotation_degrees=Vector3(-32.,-127.,0.)
		key.light_energy=2.24
		key.light_color=Color(1.,.79,.58)
		env.ambient_light_color=Color(.54,.57,.67)

func entry(t:float,camera:Camera3D):
	if not _begun:
		sector.hide()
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
	world.rotation.y=t*.029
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
