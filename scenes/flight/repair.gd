extends Node3D
## Six mechanical fasteners on the damaged inspection hatch.
var bolts:Array[Node3D]=[]
var scars:Array[MeshInstance3D]=[]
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
	crack.albedo_color=Color("#180e13")
	for j in 6:
		var head:=Node3D.new()
		add_child(head)
		head.position=Vector3(0.,-.31 if j<3 else .31,.58*((j%3)-1.))
		bolts.append(head)
		var cap:=CylinderMesh.new()
		cap.top_radius=.088
		cap.bottom_radius=.102
		cap.height=.114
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
		bar.position.x=.056
		head.add_child(bar)
		var seam:=MeshInstance3D.new()
		add_child(seam)
		seam.mesh=BoxMesh.new()
		seam.material_override=crack
		seam.position=Vector3(.012,.065*sin(1.7*j),-.59+.24*j)
		seam.rotation.x=.48 if j%2 else -.48
		seam.scale=Vector3(.033,.077,.337)
		scars.append(seam)

func update_plate(index:int,progress:float,working:bool)->Vector3:
	visible=index>=0
	if not visible: return Vector3.ZERO
	position=Vector3(5.91,.14,-5.62+index*2.23)
	for j in 6:
		var k:=smoothstep(0.,1.,progress*6.-j)
		bolts[j].rotation.x=TAU*2.*k
		bolts[j].position.x=.072+(1.-k)*.129
		bolts[j].get_child(0).material_override=cool if k>.99 else hot
		scars[j].visible=k<.9
	hot.emission_energy_multiplier=1.2 if working else .72+.57*sin(Time.get_ticks_msec()*.008)
	return bolts[clampi(int(progress*6),0,5)].global_position+Vector3.RIGHT*.073
