extends Node3D
## One cached mesh per Blender assembly, simple collision independent of trim.
const LIBRARY := preload("res://assets/depot/outpost.glb")
const NAMES := ["ШЛЮЗ", "ПУСТОШЬ", "ЛАВИНА", "ПОДНОЖИЕ", "МОСТ"]
const JOBS := ["Подмести пол", "Собрать мусор", "Уложить ящик", "Зарядить блок"]
const TOOLS := ["Broom","Litter","Kit","Cell"]
const SPOTS := [Vector3(-3.2,0,-2.8),Vector3(3.2,0,-1.15),Vector3(-2.7,0,-.8),Vector3(3,0,-3.6)]
static var meshes := {}
var index: int
var bay: Label3D
var board: Label3D
var clerk: Node3D
var work := []
var slam := 0.0
var palm: Node3D
var piston: MeshInstance3D
var contact := Vector3.ZERO

static func put(parent: Node3D, key: String, pos: Vector3, dist := 72.0) -> MeshInstance3D:
	if meshes.is_empty():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/equipment.gdshader")
		mat.set_shader_parameter("patina",preload("res://assets/expedition/alloy.png"))
		var gallery := LIBRARY.instantiate()
		for item in gallery.find_children("*","MeshInstance3D",true,false):
			item.mesh.surface_set_material(0,mat)
			meshes[String(item.name)] = item.mesh
		gallery.free()
	var part := MeshInstance3D.new()
	part.mesh = meshes[key]
	part.name = key
	part.position = pos
	part.visibility_range_end = dist
	parent.add_child(part)
	return part

func box(pos: Vector3, size: Vector3, visible_part := false, angle := 0.0):
	var body := StaticBody3D.new()
	body.add_to_group("safe_ground")
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.add_child(col)
	body.position = pos
	body.rotation.x = angle
	if visible_part:
		var render := MeshInstance3D.new()
		render.mesh = BoxMesh.new()
		render.mesh.size = size
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("184258")
		m.metallic = .55
		render.material_override = m
		render.visibility_range_end = 210.
		body.add_child(render)
	add_child(body)

static func sign_at(parent: Node3D, title: String, pos: Vector3, scale_px: float) -> Label3D:
	var l := Label3D.new()
	l.text = title
	l.position = pos
	l.pixel_size = scale_px / 64.
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color("fff0c1")
	l.visibility_range_end = 64
	l.double_sided = false
	parent.add_child(l)
	return l

func build(n: int):
	index = n
	put(self,"Hall",Vector3.ZERO,225.)
	put(self,"Bay",Vector3.ZERO,225.)
	clerk = put(self,"Clerk",Vector3(0,0,-6.42))
	box(Vector3(0,-.30,-3.7),Vector3(12.48,.61,9.4))
	box(Vector3(0,4.59,-3.33),Vector3(12.89,.69,10.43))
	box(Vector3(0,2.2,-8),Vector3(12,4.4,.36))
	box(Vector3(0,.57,-5.27),Vector3(7.43,1.15,1.19))
	box(Vector3(0,1.3,-6.42),Vector3(1.34,2.6,1.06))
	for side in [-1,1]:
		box(Vector3(side*5.93,2.2,-4),Vector3(.51,4.4,8.35))
		box(Vector3(side*4.64,1.95,-7.34),Vector3(1.88,3.92,1.02))
		box(Vector3(side*5.28,.36,-2.25),Vector3(.93,.73,2.81))
	box(Vector3(8.37,-.28,-2.16),Vector3(4.5,.63,6.32))
	for x in [6.42,10.33]:
		box(Vector3(x,2.18,-2.3),Vector3(.26,4.36,5.48))
	box(Vector3(8.37,2,-5),Vector3(4.17,4,.28))
	box(Vector3(8.37,4.29,-2.34),Vector3(4.55,.29,5.85))
	var ramp:=put(self,"Ramp",Vector3(2.07,-.336,2.29),170.)
	ramp.rotation.x=.172
	box(ramp.position,Vector3(16.53,.25,2.74),false,.172)
	palm=put(self,"Palm",Vector3.ZERO)
	palm.hide()
	piston=MeshInstance3D.new()
	piston.mesh=BoxMesh.new()
	var chrome:=StandardMaterial3D.new()
	chrome.albedo_color=Color("f6ae45")
	chrome.metallic=.6
	piston.material_override=chrome
	add_child(piston)
	piston.hide()
	if n == 4:
		for edge in [-6.,10.12]:
			put(self,"Rail",Vector3(edge,0,0))
			box(Vector3(edge,.34,2.),Vector3(.14,1.44,3.19))
		for x in [-5.7,0,5.8,10]:
			for z in [-.5,-4.78] if x>6 else [-.5,-7.7]:
				box(Vector3(x,-32,z),Vector3(.57,64,.57),true)
	sign_at(self,"%02d   %s"%[n+1,NAMES[n]],Vector3(0,5.02,2.077),.73)
	board = sign_at(self,"СЕВЕРНЫЙ СКЛАД",Vector3(0,3.39,-7.648),.389)
	for k in 3:
		sign_at(self,["Металл   +15","J   Магазин","Выкуп   J"][k],Vector3((k-1)*2.49,.485,-4.688),.287)
	bay = sign_at(self,"ПРИЁМ    5 с    +80",Vector3(8.37,3.756,.434),.385)
	sign_at(self,"Положи напарника\nна платформу   E",Vector3(8.37,2.1,-4.82),.305)
	var light := OmniLight3D.new()
	light.position = Vector3(0,3.6,-3.64)
	light.light_color = Color("ffdca9")
	light.light_energy = 3.2
	light.omni_range = 9.
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32
	light.distance_fade_length = 12
	add_child(light)
	for k in 4:
		var task := put(self,TOOLS[k],SPOTS[k]+Vector3.UP*.03)
		task.hide()
		work.append(task)
	put(self,"Cell",Vector3(-2.92,1.16,-5.18))
	put(self,"Kit",Vector3(-2.18,1.16,-5.18))

func in_bay(p: Vector3) -> bool:
	var a := p-global_position
	return absf(a.x-8.37)<1.86 and a.z>=-4.9 and a.z<.24 and a.y>=-.2 and a.y<1.6

func slap(where: Vector3):
	contact=to_local(where)+Vector3.UP*1.6
	slam=1.
	palm.show()
	piston.show()

func _process(delta):
	if slam > 0.:
		slam = maxf(0.,slam-delta*2.7)
		var reach:=sin(PI*slam)
		clerk.rotation.x=.37*reach
		var base:=Vector3(.62,1.38,-5.34)
		palm.position=base.lerp(contact,reach)
		palm.rotation=Vector3(-.25,1.9*reach,-.72*reach)
		piston.position=(base+palm.position)*.5
		piston.scale=Vector3(.12,.12,maxf(.01,palm.position.distance_to(base)))
		if slam>0.:
			piston.look_at(to_global(contact))
		else:
			palm.hide()
			piston.hide()
