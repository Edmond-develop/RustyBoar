extends Node3D
const MODEL:=preload("res://assets/expedition/courier.glb")
var rig:Node3D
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
	rig.get_node("Vacuum").position=Vector3(3.91,0.,2.6)
	if interior: return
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
			jet.position=Vector3(3. if j%2 else -3.,-1.66,4. if j<7 else -5.8)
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
		jet.visible=strength>.01
		var r:=.68 if j>=5 else (.96 if j in [0,4] else 1.21)
		var length:=maxf(.02,(15. if j<5 else 7.)*strength*(1.+.069*sin(t*58.+j)))
		jet.scale=Vector3(r,length,r)
		if j<5: jet.position.z=(10.09 if j in [0,4] else 10.36)+length*.5
		else: jet.position.y=-1.66-length*.5

func hull_collision():
	var body:=StaticBody3D.new()
	body.add_to_group("safe_ground")
	add_child(body)
	for row in [[Vector3(0.,1.98,.93),Vector3(10.47,6.1,15.43)],[Vector3(-6.8,1.55,5.),Vector3(3.,3.,10.)],[Vector3(6.8,1.55,5.),Vector3(3.,3.,10.)]]:
		var col:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=row[1]
		col.position=row[0]
		col.shape=shape
		body.add_child(col)
