extends Node3D
## Final descent runs over the real terrain. The lander stays at the meadow after touchdown.
const Craft:=preload("res://scenes/flight/courier.gd")
var craft:=Craft.new()
var target:Vector3
var camera:=Camera3D.new()
var mask:=ColorRect.new()
var t:=0.
var pilot
var was_blocked:=false
var layers:=[]
var dust:GPUParticles3D
var landed:=false
var pad_height:=0.
var started:=false

func _ready():
	pilot=Network.local_player
	was_blocked=pilot.input_blocked
	pilot.input_blocked=true
	pilot.get_node("FPView").process_mode=Node.PROCESS_MODE_DISABLED
	for c in get_parent().find_children("*","CanvasLayer",true,false):
		if c.visible:
			c.hide()
			layers.append(c)
	var terrain:=get_tree().get_first_node_in_group("terrain")
	target=get_parent().spawn_point+Vector3(10.,0.,12.6)
	var heights:=[]
	pad_height=-INF
	for x in [-4.86,4.86]:
		for z in [-5.8,4.]:
			var h:float=terrain.height_at(target.x+x,target.z+z)
			heights.append([x,z,h])
			pad_height=maxf(pad_height,h)
	target.y=pad_height+2.22
	for pt in heights:
		var ext:=MeshInstance3D.new()
		var cylinder:=CylinderMesh.new()
		cylinder.top_radius=.51
		cylinder.bottom_radius=.88
		cylinder.height=pad_height-pt[2]+.43
		var steel:=StandardMaterial3D.new()
		steel.albedo_color=Color("#16283f")
		steel.metallic=.6
		cylinder.material=steel
		ext.mesh=cylinder
		ext.position=Vector3(target.x+pt[0],pad_height-cylinder.height*.5+.1,target.z+pt[1])
		add_child(ext)
	add_child(craft)
	craft.build(false)
	craft.position=target+Vector3(13.,83.,66.)
	add_child(camera)
	camera.fov=52.
	camera.far=3500.
	camera.make_current()
	var overlay:=CanvasLayer.new()
	overlay.layer=51
	add_child(overlay)
	overlay.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mask.color=Color(.006,.027,.093,1.)
	dust=FX.particles(Color(.78,.68,.45,.37),220,1.36,.15,1.7,5.1,Vector3.UP*.45,85.,false)
	FX.set_box(dust,Vector3(5.3,.24,4.7))
	dust.position=target-Vector3.UP*1.67
	dust.visibility_aabb=AABB(Vector3(-16,-4,-16),Vector3(32,14,32))
	add_child(dust)
	dust.emitting=false

func _process(dt:float):
	if not Network.in_game: return
	if not started:
		started=true
		t=0.
		return
	t+=minf(dt,.06)
	var u:=clampf(t/7.56,0.,1.)
	var lift:=pow(1.-u,2.4)*82.+1.72*(1.-smoothstep(.72,1.,u))
	var sink:=maxf(0.,t-7.56)
	craft.position=target+Vector3(13.*pow(1.-u,3.),lift,66.*pow(1.-u,3.8))
	craft.rotation=Vector3(-.25*(1.-u),.23*(1.-u),.18*sin(u*7.)*(1.-u))
	var orbit:=smoothstep(0.,8.5,t)
	camera.position=craft.position+Vector3(24.-34.*orbit,8.+7.*(1.-orbit),-22.-9.*sin(orbit*PI))
	camera.look_at(craft.position+Vector3.UP*1.2)
	craft.power(.61*(1.-smoothstep(.14,.67,u)),(.69+.26*sin(PI*u))*(1.-smoothstep(0.,.61,sink)),.13*(1.-u),t)
	dust.emitting=lift<6. and sink<.24
	mask.color=Color(.006,.027,.093,1.-smoothstep(.13,1.51,t))
	if t>=7.56 and not landed:
		landed=true
		craft.hull_collision()
	if t>=9.3:
		set_process(false)
		camera.queue_free()
		mask.get_parent().queue_free()
		dust.queue_free()
		for c in layers:
			if is_instance_valid(c): c.show()
		pilot.get_node("FPView").process_mode=Node.PROCESS_MODE_INHERIT
		pilot.input_blocked=was_blocked
		pilot.camera.make_current()
		Network.arriving=false
