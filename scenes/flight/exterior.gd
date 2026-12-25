extends Node3D
## Separate load-bearing frame and replaceable skin. The rescue boat uses its own mesh.
const SHELL:=preload("res://assets/expedition/sar_shell.glb")
const ALLOY:=preload("res://assets/expedition/alloy.png")
var model:Node3D
var paint:=ShaderMaterial.new()
var structure:ShaderMaterial
var glass:=ShaderMaterial.new()
var engines:Array[MeshInstance3D]=[]

func assemble():
	model=SHELL.instantiate()
	add_child(model)
	paint.shader=preload("res://scenes/flight/sar_metal.gdshader")
	paint.set_shader_parameter("alloy",ALLOY)
	paint.set_shader_parameter("ash",preload("res://assets/expedition/weather.png"))
	structure=paint.duplicate()
	structure.set_shader_parameter("frame",true)
	glass.shader=preload("res://scenes/flight/sar_glass.gdshader")
	glass.set_shader_parameter("alloy",ALLOY)
	model.get_node("Frame").material_override=structure
	model.get_node("Shell").material_override=paint
	model.get_node("Canopy").material_override=glass
	model.get_node("Canopy").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent()._stencil(model,"RB   07",Vector3(-4.768,5.641,-3.32),-PI*.5,.006)

func running_lights():
	var jet:=CylinderMesh.new()
	jet.top_radius=.79
	jet.bottom_radius=.064
	jet.height=1.
	var plasma:=ShaderMaterial.new()
	plasma.shader=preload("res://scenes/flight/sar_exhaust.gdshader")
	plasma.set_shader_parameter("noise_tex",preload("res://assets/expedition/weather.png"))
	jet.material=plasma
	for s in [-1,1]:
		for y in [1.64,5.368]:
			var exhaust:=MeshInstance3D.new()
			exhaust.mesh=jet
			exhaust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			exhaust.rotation.x=-PI*.5
			exhaust.position=Vector3(s*(6.79 if y<2. else 4.43),y,0.)
			add_child(exhaust)
			engines.append(exhaust)

func flight_state(throttle:float):
	for jet in engines:
		var low:=jet.position.y<2.
		var r:=.98 if low else .51
		var strength:=clampf(absf(throttle)/52.,0.,1.)
		var length:=(2.76+6.*strength)*r*(1.+.045*sin(Time.get_ticks_msec()*.038))
		jet.scale=Vector3(r,length,r)
		jet.position.z=(10.12 if low else 9.365)+length*.5

var event_id:=-1
var wreck:Node3D
var plumes:Array[GPUParticles3D]=[]
var arcs:Array[GPUParticles3D]=[]
var debris:Array[Dictionary]=[]
var conduits:Array[Dictionary]=[]
var flashes:Array[OmniLight3D]=[]
var age:=0.
const Mist:=preload("res://scenes/flight/repair.gd")

func _jet(at:Vector3,out:Vector3,scale:float):
	var jet:=FX.particles(Color.WHITE,42,1.04,.04,1.6*scale,3.8*scale,Vector3.ZERO,13.,false)
	jet.process_material.direction=out
	Mist.mist(jet,.8*scale,Color(.81,.85,.91,.53))
	jet.position=at
	jet.visibility_aabb=AABB(Vector3(-7,-7,-7),Vector3.ONE*14.)
	wreck.add_child(jet)
	plumes.append(jet)
	var arc:=FX.particles(Color(1.,.51,.12),62,.56,.025,1.6,6.,Vector3.ZERO,46.,false,true)
	arc.position=at
	arc.process_material.direction=out
	arc.process_material.scale_min=.54
	arc.process_material.scale_max=1.42
	arc.visibility_aabb=jet.visibility_aabb
	wreck.add_child(arc)
	arcs.append(arc)
	var flash:=OmniLight3D.new()
	flash.light_color=Color("ff782e")
	flash.position=at+out*.24
	flash.omni_range=2.9*scale
	wreck.add_child(flash)
	flashes.append(flash)

func _cable(at:Vector3,end:Vector3,bow:Vector3):
	var links:Array[MeshInstance3D]=[]
	for i in 12:
		var obj:=MeshInstance3D.new()
		var hose:=CylinderMesh.new()
		hose.height=1.
		hose.top_radius=.058 if i<11 else .078
		hose.bottom_radius=hose.top_radius
		hose.radial_segments=9
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color("21202a") if i<11 else Color("c98046")
		m.metallic=.59
		hose.material=m
		obj.mesh=hose
		wreck.add_child(obj)
		links.append(obj)
	conduits.append({"root":at,"end":end,"bow":bow,"links":links})

func _scatter(rng:RandomNumberGenerator,at:Vector3,direction:Vector3,count:int,force:float):
	for i in count:
		var obj:=MeshInstance3D.new()
		var panel:=PrismMesh.new()
		var w:=rng.randf_range(.075,.51)*force
		panel.size=Vector3(w,w*rng.randf_range(.33,1.57),rng.randf_range(.012,.065))
		panel.left_to_right=rng.randf()
		# Torn sheet and heavy ribs tumble more slowly than the small chips.
		var sheet:=force>=.64 and i%5==3
		var fragment:PrimitiveMesh=panel
		if sheet:
			var plate:=BoxMesh.new()
			plate.size=Vector3(w+.32,.1+w*1.72,.064)
			fragment=plate
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(["535461","aaa9a1","303444","bd6528","32343b"][i%5])
		mat.metallic=.6
		mat.roughness=.54
		fragment.material=mat
		obj.mesh=fragment
		wreck.add_child(obj)
		var scatter:=Vector3(rng.randfn(),rng.randfn(),rng.randfn())
		var v:=(direction+scatter*.76).normalized()
		var spin:=Vector3(rng.randf_range(-4.,4.),rng.randf_range(-5.,5.),rng.randf_range(-6.,6.))
		debris.append({"node":obj,"origin":at+scatter*.43,"v":v*rng.randf_range(.91,4.7)*force*(.76 if sheet else 1.),"spin":spin*(.38 if sheet else 1.)})

func _begin(index:int,d:Dictionary):
	if wreck: wreck.queue_free()
	wreck=Node3D.new()
	add_child(wreck)
	plumes.clear()
	arcs.clear()
	flashes.clear()
	conduits.clear()
	debris.clear()
	event_id=d.serial
	age=0.
	var s:float=d.side
	var g:int=d.grade
	var z:float=-5.62+index*2.23
	var nose:=Vector3(2.42*s,-.28,-11.35)
	var intake:=Vector3(7.92*s,1.83,5.6 if index==2 else 1.52)
	var wing:=Vector3(s*10.1,.18,5.67)
	var hatch:=Vector3(5.89*s,.14,z)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1777+event_id*31+g
	for mat in [paint,structure,glass]:
		mat.set_shader_parameter("severity",float(g+1))
		mat.set_shader_parameter("side",s)
	for mat in [paint,structure]:
		mat.set_shader_parameter("bay_z",z)
		mat.set_shader_parameter("strike",d.strike)
	_scatter(rng,d.strike,d.out,5+4*g,.35+.21*g)
	if g>0:
		_jet(hatch,Vector3(.68*s,-.72,.1),.68)
		_jet(nose,Vector3(.41*s,.9,-.08),.86)
		_scatter(rng,nose,Vector3(.46*s,-.2,-.84),7*g,.3+g*.18)
	if g>=2:
		_jet(intake,Vector3(.75*s,-.61,-.22),1.)
		_cable(intake,Vector3(1.41*s,-2.36,-.79),Vector3(1.24*s,.07,.55))
		_scatter(rng,intake,Vector3(s,0.,.24),6*g,.68)
	if g==3:
		_jet(Vector3(3.96*s,.093,-8.33),Vector3(.83*s,.47,-.28),1.43)
		_jet(wing,Vector3(.66*s,-.6,.38),.88)
		_scatter(rng,wing,Vector3(s,-.25,0.),13,1.1)
		_scatter(rng,Vector3(6.78*s,6.1,8.52),Vector3(.27*s,.72,.21),9,1.)
		_cable(wing,Vector3(-1.6*s,-.74,1.),Vector3(1.53*s,-1.23,.56))
		_cable(intake,Vector3(-.26*s,-2.71,-.25),Vector3(1.75*s,-.89,-1.))
		_cable(nose,Vector3(.78*s,-1.96,.14),Vector3(.96*s,.65,.16))

func update_damage(index:int,d:Dictionary,p:float,dt:float):
	if index<0:
		if event_id<0: return
		event_id=-1
		wreck.queue_free()
		wreck=null
		for mat in [paint,structure,glass]:
			mat.set_shader_parameter("severity",0.)
		return
	if event_id!=d.serial: _begin(index,d)
	age+=dt
	var leak:=1.-smoothstep(.19,.87,p)
	var heat:=leak*(.32+.68*exp(-age*.088))
	for jet in engines:
		if jet.position.y<2. and jet.position.x*d.side>0. and d.grade>=2:
			jet.scale.y*=1.-leak*(.88+.09*cos(age*19.))
			jet.position.z=10.12+jet.scale.y*.5
	for mat in [paint,structure,glass]: mat.set_shader_parameter("progress",p)
	for mat in [paint,structure]: mat.set_shader_parameter("heat",heat)
	for i in plumes.size():
		var jet:=plumes[i]
		jet.emitting=leak>.03 and (i!=0 or p<.3)
		jet.amount_ratio=clampf(leak*(.52+.48*exp(-age*.16)),.01,1.)
		var arc:=age<.54 or sin(age*5.9+i*3.1)+sin(age*12.7+i*.36)>.69
		arcs[i].emitting=arc and leak>.1 and (i!=0 or p<.3)
		flashes[i].light_energy=(0. if i==0 and p>.3 else heat)*((2.6 if arc else .37)+.33*sin(age*34.+i))
	if age<8.:
		for piece in debris:
			piece.node.position=piece.origin+piece.v*age
			piece.node.rotation=piece.spin*age
	elif not debris.is_empty():
		for piece in debris: piece.node.queue_free()
		debris.clear()
	for cable in conduits:
		var a:Vector3=cable.root
		var pull:=1.-smoothstep(.09,.47,p)
		var sway:=Vector3(.26*sin(age*2.5),.22*sin(age*1.6),.33*cos(age*1.7))
		for j in 12:
			var u:float=(j+1)/12.
			var b:Vector3=cable.root+(cable.end*u+cable.bow*sin(u*PI)+sway*u*u)*pull
			var link:MeshInstance3D=cable.links[j]
			link.visible=pull>.02
			if link.visible:
				var up:=(b-a).normalized()
				var right:=up.cross(Vector3.BACK if absf(up.z)<.94 else Vector3.RIGHT).normalized()
				link.transform=Transform3D(Basis(right,(b-a)*1.12,right.cross(up)),(a+b)*.5)
			a=b
