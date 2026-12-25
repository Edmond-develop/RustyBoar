extends Node3D
## A split skin with a heat-affected zone and a persistent rippled weld.
var index:=-1
var split:=MeshInstance3D.new()
var leak:GPUParticles3D
var completed:={}
var heat:=ShaderMaterial.new()

static func mist(p:GPUParticles3D,width:float,tint:Color):
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scenes/flight/vapour.gdshader")
	mat.set_shader_parameter("clouds",preload("res://assets/expedition/weather.png"))
	mat.set_shader_parameter("tint",tint)
	var sheet:=QuadMesh.new()
	sheet.size=Vector2.ONE*width
	sheet.material=mat
	p.draw_pass_1=sheet
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready():
	heat.shader=preload("res://scenes/flight/fracture.gdshader")
	heat.set_shader_parameter("metal",preload("res://assets/expedition/alloy.png"))
	add_child(split)
	leak=FX.particles(Color.WHITE,93,.59,.041,1.3,4.,Vector3.ZERO,19.,false)
	leak.process_material.direction=Vector3.RIGHT
	mist(leak,.29,Color(.73,.88,1.,.24))
	add_child(leak)

static func path(i:int,t:float)->Vector3:
	var h:=.064*sin(t*8.+i)+.024*sin(t*19.+i*5.)+.008*sin(t*54.)+.078*(t-.5)
	return Vector3(5.96,.14+h,-5.62+i*2.23+(t-.5)*1.473)

static func target(i:int,t:float)->Vector3:
	return path(i,t)+Vector3.RIGHT*.042

func _skin(i:int,energy:float):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns:=[-1.,-.66,-.42,-.22,-.13,-.08,-.04,0.,.04,.08,.13,.22,.42,.66,1.]
	var rng:=RandomNumberGenerator.new()
	rng.seed=roundi(294.*energy)+i
	for j in 121:
		var t:=j/120.
		var a:=path(i,t)
		var taper:=pow(maxf(.0,sin(PI*t)),.54)
		var depth:=taper*(.028+.027*energy)*rng.randf_range(.7,1.16)
		for k in columns.size():
			var u:float=columns[k]
			var edge:=exp(-pow((absf(u)-.22)*6.,2.))
			var p:=a
			p.y+=u*(.22+rng.randf_range(-.016,.016))*taper
			p.x+=edge*depth-.014*exp(-absf(u)*14.)-.043*absf(u)
			st.set_uv(Vector2(t,u*.5+.5))
			st.add_vertex(p)
			if k>0 and j>0:
				var n:=columns.size()
				var b:=j*n+k
				for v in [b-n-1,b-1,b,b-n-1,b,b-n]: st.add_index(v)
	st.generate_normals()
	split.mesh=st.commit()
	split.material_override=heat

func update_plate(i:int,progress:float,working:bool,energy:float)->Vector3:
	var slot:int=get_parent().repair_slot(i)
	if slot!=index:
		if i<0 and index>=0 and progress>=1.:
			var bead:=split.duplicate() as MeshInstance3D
			bead.material_override=heat.duplicate()
			bead.material_override.set_shader_parameter("progress",1.4)
			bead.material_override.set_shader_parameter("arc",false)
			bead.transform=transform*split.transform
			completed[index]=bead
			get_parent().ship.add_child(bead)
		index=slot
		if i>=0:
			basis=Basis.from_scale(Vector3(get_parent().damage.side,1.,1.))
			if completed.has(slot):
				completed[slot].queue_free()
				completed.erase(slot)
			_skin(i,energy)
	visible=i>=0
	leak.emitting=visible and progress<.99
	if not visible: return Vector3.ZERO
	heat.set_shader_parameter("progress",progress)
	heat.set_shader_parameter("arc",working)
	leak.position=path(i,progress+.46*(1.-progress))
	leak.amount_ratio=clampf((1.-progress)*energy,.06,1.)
	return basis*target(i,progress)
