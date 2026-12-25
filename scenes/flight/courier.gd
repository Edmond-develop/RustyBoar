extends Node3D
const MODEL:=preload("res://assets/expedition/courier.glb")
var rig:Node3D
var shell:=preload("res://scenes/flight/exterior.gd").new()
var jets:Array[MeshInstance3D]=[]
var flames:ShaderMaterial
var glow:OmniLight3D
var stones:Array[Mesh]=[]

func build(interior:bool):
	rig=MODEL.instantiate()
	add_child(rig)
	for i in 4:
		var rock=rig.get_node("Stone"+str(i))
		stones.append(rock.mesh)
		rock.hide()
	for obsolete in ["Hull","Plating","Cargo"]:
		rig.get_node(obsolete).hide()
	add_child(shell)
	shell.assemble()
	# Raise the suspended ceiling into the roof cavity, with its skylight.
	rig.get_node("Vault").position.y+=.62
	_materials()
	_glazing()
	for key in ["Arm","Leg","Driver","Socket"]: rig.get_node(key).hide()
	for s in [-1,1]:
		rig.get_node("StickL" if s<0 else "StickR").position=Vector3(1.161*s,.932,-4.207)
	rig.get_node("Shutter").position=Vector3(3.91,0.,2.6)
	var rack:=rig.get_node("Vacuum") as MeshInstance3D
	rack.position=Vector3(3.91,.32,2.6)
	rack.rotation.y=PI*.5
	limbs(rack)
	_stencil(rig,"02     ШЛЮЗ",Vector3(3.64,2.31,-.764),0.,.004)
	_stencil(rig.get_node("Inner"),"02    /    ВЫХОД",Vector3(2.51,.79,-2.26),-PI*.5,.0044)
	_stencil(rig,"04   /   SOS",Vector3(3.654,2.077,4.68),-PI*.5,.003)
	_stencil(rig,"RB  07",Vector3(-3.819,.565,-.24),PI*.5,.006)
	var mouse:=rig.get_node("Mouse") as Node3D
	mouse.position=Vector3(-3.47,.901,-1.195)
	mouse.rotation.y=PI*.5
	mouse.scale.z=1.48
	rig.get_node("Tug").position=preload("res://scenes/flight/rescue.gd").DOCK
	if interior:
		shell.running_lights()
		return
	preload("res://scenes/flight/rescue.gd").new().assemble(rig)
	for key in ["Pump","Lid","Valve","Breaker","Reel","Clip"]: rig.get_node(key).hide()
	flames=ShaderMaterial.new()
	flames.shader=preload("res://scenes/flight/plasma.gdshader")
	flames.set_shader_parameter("noise_tex",preload("res://assets/expedition/weather.png"))
	var cone:=CylinderMesh.new()
	cone.top_radius=1.
	cone.bottom_radius=.08
	cone.height=1.
	cone.material=flames
	for j in 9:
		var jet:=MeshInstance3D.new()
		jet.mesh=cone
		jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if j<5:
			jet.rotation.x=-PI*.5
			jet.position=Vector3([-6.79,-3.6,0.,3.6,6.79][j],1.86,10.36)
		else:
			jet.position=Vector3(3. if j%2 else -3.,-4.28 if j<7 else -1.66,4. if j<7 else -5.8)
		add_child(jet)
		jets.append(jet)
	glow=OmniLight3D.new()
	glow.position=Vector3(0,0,9)
	glow.omni_range=19.
	glow.light_color=Color(.19,.62,1.)
	add_child(glow)
	power(0.,0.,0.,0.)

func power(main:float,down:float,heat:float,t:float):
	flames.set_shader_parameter("burn",heat)
	glow.light_color=Color(.16,.59,1.).lerp(Color(1.,.27,.05),heat)
	glow.light_energy=17.*main+down*9.
	glow.position=Vector3(0.,-1.3,9.*main)
	for j in jets.size():
		var jet:=jets[j]
		var strength:=main if j<5 else down
		jet.visible=strength>.01 and j!=2
		var r:=.68 if j>=5 else (.96 if j in [0,4] else 1.21)
		var length:=maxf(.02,(15. if j<5 else 7.)*strength*(1.+.069*sin(t*58.+j)))
		jet.scale=Vector3(r,length,r)
		if j<5: jet.position.z=(10.09 if j in [0,4] else 10.36)+length*.5
		else: jet.position.y=(-4.28 if j<7 else -1.66)-length*.5

func hull_collision():
	var body:=StaticBody3D.new()
	body.add_to_group("safe_ground")
	add_child(body)
	for row in [[Vector3(0.,-2.46,5.24),Vector3(8.67,3.15,7.14)],[Vector3(-6.8,1.55,5.),Vector3(3.,3.,10.)],[Vector3(6.8,1.55,5.),Vector3(3.,3.,10.)]]:
		var col:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=row[1]
		col.position=row[0]
		col.shape=shape
		body.add_child(col)
	# Support a crew member walking onto the new bow and the swept wings.
	for s in [-1,1]:
		for points in [[Vector2(0,-6.27),Vector2(s*5.3,-6.27),Vector2(s*4.78,-9.865),Vector2(s*2.77,-11.81),Vector2(0,-11.81)],
				[Vector2(s*4.81,.56),Vector2(s*11.85,7.02),Vector2(s*11.72,9.15),Vector2(s*4.81,8.56)],
				[Vector2(s*5.16,-6.79),Vector2(s*8.56,-5.62),Vector2(s*8.69,-4.59),Vector2(s*5.16,-4.32)]]:
			var vertices:=PackedVector3Array()
			var levels:=[-.9,.13] if points.size()==5 else ([-.16,.27] if points[0].y>0 else [-.73,-.48])
			for p in points:
				for y in levels: vertices.append(Vector3(p.x,y,p.y))
			var col:=CollisionShape3D.new()
			var shape:=ConvexPolygonShape3D.new()
			shape.points=vertices
			col.shape=shape
			body.add_child(col)

func _glazing():
	var glass:=ShaderMaterial.new()
	glass.shader=preload("res://scenes/flight/glazing.gdshader")
	glass.set_shader_parameter("wear",preload("res://assets/expedition/alloy.png"))
	_pane(Vector3(0.,2.23,-6.32),PI,Vector2(9.84,3.54),glass)
	for side in [-1,1]:
		for z in [-4.89,-2.27,.35]:
			if side==1 and z==-2.27: continue
			_pane(Vector3(side*4.97,2.2,z),side*PI*.5,Vector2(2.62,2.79),glass)

	_pane(Vector3(0.,4.732,3.027),0.,Vector2(3.361,6.17),glass)
	rig.get_child(-1).rotation.x=-PI*.5

func _pane(at:Vector3,yaw:float,dimensions:Vector2,glass:Material):
	var frame:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=dimensions
	quad.material=glass
	frame.mesh=quad
	frame.position=at
	frame.rotation.y=yaw
	frame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(frame)

func _stencil(parent:Node3D,caption:String,at:Vector3,angle:float,unit:float):
	var mark:=Label3D.new()
	mark.text=caption
	mark.font_size=42
	mark.pixel_size=unit
	mark.modulate=Color("#b2cbda")
	mark.outline_size=0
	mark.position=at
	mark.rotation.y=angle
	mark.shaded=true
	parent.add_child(mark)

func _materials():
	var finishes:={}
	for part in rig.get_children():
		if part.name in ["Hull","Plating","Cargo"]: continue
		if not part is MeshInstance3D or part.name.begins_with("Stone"): continue
		for i in part.mesh.get_surface_count():
			var base=part.mesh.surface_get_material(i)
			if not base is StandardMaterial3D or base.emission_enabled or base.roughness<.16: continue
			var key:=[base,part.name=="Cabin"]
			if not finishes.has(key):
				var mat:=ShaderMaterial.new()
				mat.shader=preload("res://scenes/flight/finish.gdshader")
				mat.set_shader_parameter("alloy",preload("res://assets/expedition/alloy.png"))
				mat.set_shader_parameter("paint",base.albedo_color)
				mat.set_shader_parameter("metal",base.metallic*.84)
				mat.set_shader_parameter("finish",base.roughness)
				mat.set_shader_parameter("bulkhead",part.name=="Cabin")
				mat.set_shader_parameter("deck",part.name=="Tread" and base.roughness<.22)
				finishes[key]=mat
			part.set_surface_override_material(i,finishes[key])

func limbs(body:Node3D):
	for part in ["Arm","Leg"]:
		for side in [-1,1]:
			var joint=rig.get_node(part).duplicate()
			joint.name=part+str(side)
			body.add_child(joint)
			joint.show()
			joint.position=Vector3(side*.374,1.34,0.) if part=="Arm" else Vector3(side*.156,.743,0.)
			if part=="Arm": joint.rotation.z=side*.16
