extends Node3D
# Local orbital coordinates use +Z forward. Clear the atmosphere even
# at closest approach, inside the innermost asteroid shell.
const DEPARTURE:=Vector3(-811.,220.,-180.)
const WEATHER:=preload("res://assets/expedition/weather.png")
var sector:=preload("res://scenes/flight/sector.gd").new()
var env:=Environment.new()
var key:=DirectionalLight3D.new()
var world:=MeshInstance3D.new()
var atmosphere:=MeshInstance3D.new()
const Belt:=preload("res://scenes/flight/asteroids.gd")
const Regolith:=preload("res://scenes/flight/regolith.gd")
var field:Belt
var local_rocks:Dictionary={}
var distant:Array[MultiMesh]=[]
var batches:=PackedInt32Array()
var slots:=PackedInt32Array()
var specimens:=PackedInt32Array()
var medium:Array[Mesh]=[]
var near_origin:=Vector3.INF
var buffet:=0.
var ion:=MeshInstance3D.new()
var air:=ShaderMaterial.new()
var heat_light:=OmniLight3D.new()
var wind:AudioStreamPlayer3D
var rim:=DirectionalLight3D.new()
var chips:Array[MeshInstance3D]=[]
var scatter:Array[Mesh]=[]
var detailed:Array[Mesh]=[]
var fragments:Array[Mesh]=[]
var _chip_cursor:=0
var belt:=Node3D.new()
const HELM_EYE:=Vector3(0.,1.89,-3.07)
var _dust:GPUParticles3D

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
	haze.render_priority=-10
	atmosphere.mesh=sphere
	atmosphere.material_override=haze
	atmosphere.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	atmosphere.scale=Vector3.ONE*1.034
	world.add_child(atmosphere)
	var factory:=Regolith.new()
	add_child(belt)
	var coarse_models:Array[Mesh]=[]
	for k in Belt.SHAPES.size()*Regolith.VARIANTS:
		var rock_material:=Regolith.material(k)
		if k<Belt.SHAPES.size():
			var fragment:=factory.splinter(k)
			fragment.surface_set_material(0,rock_material)
			fragments.append(fragment)
		for level in [3,4,5]:
			var model:=factory.bake(k,level)
			model.surface_set_material(0,rock_material)
			match level:
				3: scatter.append(model)
				4: medium.append(model)
				5: detailed.append(model)
		var coarse:=factory.bake(k,2)
		coarse.surface_set_material(0,Regolith.material(k,true))
		coarse_models.append(coarse)
	_build_distant(coarse_models)
	var shell:=SphereMesh.new()
	shell.radius=14.
	shell.height=28.
	air.shader=preload("res://scenes/flight/airflow.gdshader")
	air.set_shader_parameter("mist",sector.mist)
	air.set_shader_parameter("grain",WEATHER)
	air.render_priority=-6
	ion.mesh=shell
	ion.material_override=air
	ion.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ion)
	ion.hide()
	heat_light.position=Vector3(0.,2.85,-5.7)
	heat_light.light_color=Color(1.,.26,.055)
	heat_light.omni_range=7.6
	heat_light.light_energy=0.
	add_child(heat_light)
	wind=preload("res://scripts/sfx.gd").loop(self,"hiss",-30.,22.)
	wind.position=HELM_EYE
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
		chip.position=Basis.FLIP_Z*source
		chip.set_meta("velocity",Basis.FLIP_Z*vel)
		chip.set_meta("radius",r)
		chip.set_meta("life",rng.randf_range(.9,2.4))
		chip.scale=Vector3.ONE*r
		chip.show()

func _build_distant(models:Array[Mesh]):
	# Limit each draw batch to one spatial cell. Godot can discard whole
	# cells behind the camera or beyond the shader fade before vertex work.
	const WIDTH:=768.
	var cells:Dictionary={}
	for body in field.bodies:
		var k:int=body.kind+Belt.SHAPES.size()*posmod(hash(body.origin),Regolith.VARIANTS)
		specimens.append(k)
		var cell:=Vector3i((body.origin/WIDTH).floor())
		if not cells.has(cell): cells[cell]={}
		if not cells[cell].has(k):
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=models[k]
			var batch:=MultiMeshInstance3D.new()
			batch.multimesh=mm
			batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batch.visibility_range_end=830.+WIDTH*.88+28.
			belt.add_child(batch)
			cells[cell][k]=distant.size()
			distant.append(mm)
		batches.append(cells[cell][k])
	var counts:=PackedInt32Array()
	counts.resize(distant.size())
	for b in batches:
		slots.append(counts[b])
		counts[b]+=1
	for b in distant.size(): distant[b].instance_count=counts[b]
	for i in field.bodies.size(): _far_rock(i,true)

func _far_rock(i:int,show_rock:bool):
	var r:=field.bodies[i]
	var size:=r.radius if show_rock and not r.broken else 0.
	var rot:=Basis.FLIP_Z*r.rotation_at(field.clock)*Basis.FLIP_Z
	distant[batches[i]].set_instance_transform(slots[i],Transform3D(rot.scaled(Vector3.ONE*size),Basis.FLIP_Z*r.center(field.clock)))

# Only nearby rocks need animated high-detail meshes and shadows. Both LODs
# use the same body ID and location as the collision field.
func _update_rocks(pos:Vector3):
	if pos.distance_squared_to(near_origin)>24.*24.:
		near_origin=pos
		for i in field.nearby(pos,295.):
			var r:=field.bodies[i]
			if local_rocks.has(i) or r.broken or r.center(field.clock).distance_squared_to(pos)>295.*295.: continue
			var rock:=MeshInstance3D.new()
			belt.add_child(rock)
			local_rocks[i]=rock
			_far_rock(i,false)
	for i in local_rocks.keys():
		var rock:MeshInstance3D=local_rocks[i]
		var r:=field.bodies[i]
		var p:=r.center(field.clock)
		var d:=pos.distance_to(p)
		if r.broken or (d>335. and not field.moving.has(i)):
			rock.queue_free()
			local_rocks.erase(i)
			_far_rock(i,true)
			continue
		var k:=specimens[i]
		var mesh:Mesh=scatter[k]
		if d<r.radius*11.: mesh=detailed[k]
		elif d<r.radius*24.: mesh=medium[k]
		if rock.mesh!=mesh: rock.mesh=mesh
		rock.position=Basis.FLIP_Z*p
		rock.basis=(Basis.FLIP_Z*r.rotation_at(field.clock)*Basis.FLIP_Z).scaled(Vector3.ONE*r.radius)

func update_world(f,dt:float):
	var pos:Vector3=f.flight_position()
	var frame:Basis=Basis.FLIP_Z*f.attitude.transposed()*Basis.FLIP_Z
	var pivot:=Vector3.UP*1.92
	belt.transform=Transform3D(frame,pivot-frame*(Basis.FLIP_Z*pos))
	_update_rocks(pos)
	for chip in chips:
		if not chip.visible: continue
		var life:float=chip.get_meta("life")-dt
		chip.visible=life>0.
		if not chip.visible: continue
		chip.set_meta("life",life)
		chip.position+=Vector3(chip.get_meta("velocity"))*dt
		var local:=belt.transform*chip.position-pivot
		if absf(local.x)<5.4 and absf(local.y)<3.2 and local.z> -6.7 and local.z<9.:
			chip.hide()
			continue
		var spin:Vector3=chip.get_meta("spin")
		chip.rotate(spin.normalized(),dt*spin.length())
		chip.scale=Vector3.ONE*float(chip.get_meta("radius"))*smoothstep(0.,.42,life)
	world.position=pivot+frame*(Basis.FLIP_Z*(f.PLANET-pos))
	world.basis=frame*Basis(Vector3.BACK,-.22)
	var velocity:=Vector3(f.drift.x,f.drift.y,-f.speed)
	var speed:=velocity.length()
	_dust.emitting=speed>1. and not f.nav.away()
	_dust.speed_scale=clampf(speed/24.,.25,2.5)
	if _dust.emitting:
		_dust.position=velocity.normalized()*45.
		_dust.process_material.direction=-velocity.normalized()
	if not f.nav.away():
		sector.basis=frame
		env.sky_rotation=frame.get_euler()
		key.basis=frame*Basis.from_euler(Vector3(-32.,-127.,0.)*PI/180.)
		rim.basis=frame*Basis.from_euler(Vector3(-24.,52.,0.)*PI/180.)
	var depth:float=f.air_depth() if not f.nav.away() and f.entrance<0. else 0.
	ion.visible=depth>0.
	buffet=0.
	heat_light.light_energy=0.
	if not ion.visible:
		if wind.playing: wind.stop()
		return
	var pressure:=smoothstep(0.,.54,depth)*pow(speed/23.,2.)
	buffet=clampf(pressure,0.,1.5)
	var heat:=minf(1.18,buffet*1.21)*(1.-smoothstep(.48,.79,depth))
	air.set_shader_parameter("origin",pos-f.PLANET)
	air.set_shader_parameter("to_planet",f.attitude*Basis.FLIP_Z)
	air.set_shader_parameter("flow",velocity.normalized() if speed>.05 else Vector3.FORWARD)
	air.set_shader_parameter("immersion",depth)
	air.set_shader_parameter("heat",heat)
	heat_light.light_energy=heat*(7.8+1.32*sin(field.clock*46.))
	if not wind.playing: wind.play()
	wind.volume_db=linear_to_db(maxf(.0001,buffet*.52))
	wind.pitch_scale=.41+buffet*.21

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
