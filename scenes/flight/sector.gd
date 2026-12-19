extends Node3D
const Nav:=preload("res://scenes/flight/navigation.gd")
const WEATHER:=preload("res://assets/expedition/weather.png")
var mist:=ImageTexture3D.new()
var objects:Array[Node3D]=[]

func _noise_volume():
	# Lossless 16 x 8 atlas of periodic Fourier noise, power ~ (6+k²)^-2.16.
	# Upload once; hardware trilinear filtering works across all slice edges.
	var atlas:=preload("res://scenes/flight/cirrus.png").get_image()
	if atlas.is_compressed(): atlas.decompress()
	atlas.convert(Image.FORMAT_R8)
	var slices:Array[Image]=[]
	for i in 128:
		slices.append(atlas.get_region(Rect2i((i%16)*128,(i>>4)*128,128,128)))
	mist.create(Image.FORMAT_R8,128,128,128,false,slices)

func _shell(parent:Node3D,shader:Shader,radius:float,priority:=0)->ShaderMaterial:
	var skin:=ShaderMaterial.new()
	skin.shader=shader
	skin.render_priority=priority
	skin.set_shader_parameter("mist",mist)
	skin.set_shader_parameter("grain",WEATHER)
	var mesh:=SphereMesh.new()
	mesh.radius=1.
	mesh.height=2.
	mesh.radial_segments=144 if priority==0 else 48
	mesh.rings=80 if priority==0 else 26
	mesh.material=skin
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.scale=Vector3.ONE*radius
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return skin

func build():
	_noise_volume()
	for i in Nav.CENTERS.size():
		var pivot:=Node3D.new()
		add_child(pivot)
		objects.append(pivot)
		pivot.scale=Vector3.ONE*Nav.RADII[i]
		pivot.position=Nav.CENTERS[i]
	var star:=objects[0]
	_shell(star,preload("res://scenes/flight/photosphere.gdshader"),1.)
	_shell(star,preload("res://scenes/flight/corona.gdshader"),3.8,2)
	var planet:=objects[1]
	planet.rotation=Vector3(-.34,.0,-.31)
	var sun:Vector3=planet.basis.orthonormalized().inverse()*(star.position-planet.position).normalized()
	var surface:=_shell(planet,preload("res://scenes/flight/giant.gdshader"),1.)
	surface.set_shader_parameter("sun",sun)
	var ring:=MeshInstance3D.new()
	var disc:=PlaneMesh.new()
	disc.size=Vector2.ONE*4.6
	var ice:=ShaderMaterial.new()
	ice.shader=preload("res://scenes/flight/ice.gdshader")
	ice.set_shader_parameter("grain",WEATHER)
	ice.set_shader_parameter("sun",sun)
	ice.render_priority=1
	disc.material=ice
	ring.mesh=disc
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(ring)
	var pulsar:=objects[5]
	pulsar.basis=Basis.looking_at(Nav.CENTERS[5].normalized())*Basis(Vector3.BACK,.41)*Basis(Vector3.RIGHT,.32)
	pulsar.scale=Vector3.ONE*Nav.RADII[5]
	_shell(pulsar,preload("res://scenes/flight/pulsar.gdshader"),2.7,1)
	for i in range(2,5):
		objects[i].basis=Basis.looking_at(Nav.CENTERS[i].normalized()).scaled(Vector3.ONE*Nav.RADII[i])
		var cloud:=_shell(objects[i],preload("res://scenes/flight/emission.gdshader"),1.,-2)
		cloud.set_shader_parameter("kind",i-2)
		cloud.set_shader_parameter("cool",[Vector3(.034,.32,.6),Vector3(.49,.045,.032),Vector3(.105,.068,.51)][i-2])
		cloud.set_shader_parameter("hot",[Vector3(.48,1.,.89),Vector3(1.,.63,.18),Vector3(.96,.32,.58)][i-2])

# Align the target with the glass above the helm, not the instrument panel.
const ELEVATION:=.157
func place(s:Dictionary,away:bool):
	basis=Basis(Vector3.RIGHT,ELEVATION if away else 0.)*Basis(s.att).transposed()
	for i in objects.size(): objects[i].position=Nav.CENTERS[i]-s.pos
