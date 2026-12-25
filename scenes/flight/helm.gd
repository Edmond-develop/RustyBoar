extends Node3D
## Physical yoke on the bridge. All crew see the same steering and switch state.
const SFX:=preload("res://scripts/sfx.gd")
const SWITCH:=Vector3(.785,1.015,-3.84)
const HUB:=Vector3(0.,.966,-3.55)
const BLACK:=Color("111923")
const RUBBER:=Color("19212a")
const FRAME:=Color("38475a")
const STEEL:=Color("909faf")
const WHITE:=Color("d4d7d2")
const GOLD:=Color("ff8125")
const ICE:=Color("51dfff")
const FACE:=Vector3(PI*.5,0.,0.)
var wheel:=Node3D.new()
var key:=Node3D.new()
var hands:=Node3D.new()
var arms:Array[Node3D]=[]
var indicator:=Label3D.new()
var lamps:Array[MeshInstance3D]=[]
var power:=0.
var previous:=true
var streaks:=MeshInstance3D.new()
var stream:=ShaderMaterial.new()
var spool:AudioStreamPlayer3D
var hiss:AudioStreamPlayer3D
var materials:={}
var turn:=Vector2.ZERO
var travelled:=0.

func _mat(c:Color)->StandardMaterial3D:
	if materials.has(c): return materials[c]
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=c
	mat.roughness=.74 if c==RUBBER else .38
	mat.metallic=.07 if c==RUBBER else .49
	if c==ICE or c==GOLD:
		mat.emission_enabled=true
		mat.emission=c
		mat.emission_energy_multiplier=2.15
	materials[c]=mat
	return mat

func _part(root:Node3D,mesh:Mesh,p:Vector3,c:Color,r:=Vector3.ZERO)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	root.add_child(node)
	node.position=p
	node.rotation=r
	node.mesh=mesh
	node.material_override=_mat(c)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _disc(root:Node3D,p:Vector3,radius:float,h:float,c:Color,r:=FACE)->MeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.radial_segments=32 if radius>.05 else 16
	mesh.rings=1
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=h
	return _part(root,mesh,p,c,r)

func _pad(root:Node3D,p:Vector3,size:Vector3,c:Color,r:=Vector3.ZERO)->MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radial_segments=16
	mesh.rings=8
	var node:=_part(root,mesh,p,c,r)
	node.scale=size
	return node

# Bevelled instrument housings and spokes. Face lies in the XY plane.
func _plate(root:Node3D,p:Vector3,size:Vector3,c:Color,r:=Vector3.ZERO)->MeshInstance3D:
	var cross:=PackedVector2Array()
	var a:=size.x*.5
	var b:=size.y*.5
	var d:=minf(a,b)*.43
	cross.append_array([Vector2(-a+d,b),Vector2(a-d,b),Vector2(a,b-d),Vector2(a,-b+d),
		Vector2(a-d,-b),Vector2(-a+d,-b),Vector2(-a,-b+d),Vector2(-a,b-d)])
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[]
	var depth:=size.z*.5
	var bevel:=minf(.006,minf(d*.4,depth*.45))
	for j in 3:
		var ring:=PackedVector3Array()
		for q in cross:
			var k:Vector2=q if j<2 else q-q.sign()*bevel
			ring.append(Vector3(k.x,k.y,[-depth,depth-bevel,depth][j]))
		rings.append(ring)
	for i in 8:
		var nxt:=(i+1)%8
		for j in 2:
			for v in [rings[j][i],rings[j][nxt],rings[j+1][nxt],rings[j][i],rings[j+1][nxt],rings[j+1][i]]:
				st.add_vertex(v)
		for v in [rings[2][i],rings[2][nxt],Vector3.BACK*depth,rings[0][nxt],rings[0][i],Vector3.FORWARD*depth]:
			st.add_vertex(v)
	st.generate_normals()
	return _part(root,st.commit(),p,c,r)

func build():
	add_child(wheel)
	wheel.position=HUB
	_disc(self,HUB+Vector3.FORWARD*.145,.085,.29,BLACK)
	for j in 5: _disc(self,HUB+Vector3.FORWARD*(.062+j*.029),.093,.014,FRAME)
	wheel.add_child(hands)
	for s in [-1,1]:
		_grip(s)
		_glove(s)
	for part in [[.157,.101,.032,FRAME],[.142,.022,.091,BLACK],[.112,.022,.105,GOLD],[.104,.026,.109,FRAME],[.091,.018,.126,BLACK],[.069,.01,.139,ICE],[.064,.014,.141,BLACK]]:
		_disc(wheel,Vector3.BACK*part[2],part[0],part[1],part[3])
	for i in 8:
		var a:=TAU*i/8.
		_disc(wheel,Vector3(.128*cos(a),.128*sin(a),.104),.006,.005,STEEL)
	for s in [-1,1]:
		_plate(wheel,Vector3(.017*s,.002,.151),Vector3(.009,.072,.005),ICE,Vector3(0,0,.49*s))
	_plate(wheel,Vector3(0.,-.015,.151),Vector3(.032,.009,.005),WHITE)
	_plate(wheel,Vector3(0.,.144,.028),Vector3(.16,.05,.077),BLACK)
	for i in 7:
		lamps.append(_plate(wheel,Vector3((i-3)*.019,.145,.07),Vector3(.016,.017,.007),ICE))
	_switch()
	_build_trails()
	spool=SFX.loop(self,"whirr",-35.,12.)
	hiss=SFX.loop(self,"hiss",-35.,12.)
	spool.position=HUB
	hiss.position=HUB

func _grip(s:int):
	var rot:=Vector3(0.,0.,s*.13)
	_plate(wheel,Vector3(.241*s,.009,.0),Vector3(.439,.141,.112),BLACK,rot)
	_plate(wheel,Vector3(.252*s,.017,.057),Vector3(.229,.103,.015),FRAME,rot)
	_plate(wheel,Vector3(.25*s,-.022,.067),Vector3(.173,.009,.007),ICE,rot)
	for i in 3:
		_disc(wheel,Vector3(s*(.19+i*.045),.039+i*.005,.074),.018,.014,BLACK)
		_disc(wheel,Vector3(s*(.19+i*.045),.039+i*.005,.084),.011,.008,GOLD if i==2 else ICE)
	_plate(wheel,Vector3(.227*s,-.119,-.012),Vector3(.365,.061,.071),STEEL,Vector3(0,0,-.17*s))
	_plate(wheel,Vector3(.395*s,.02,0),Vector3(.105,.415,.104),RUBBER,Vector3(0.,0.,-.09*s))
	for j in [-1,1]:
		_plate(wheel,Vector3((.395+.015*j)*s,.024+j*.153,0),Vector3(.136,.117,.127),FRAME)
		_plate(wheel,Vector3((.395+.015*j)*s,.024+j*.153,.067),Vector3(.112,.09,.015),BLACK)
		_plate(wheel,Vector3((.395+.015*j)*s,.024+j*.183,.078),Vector3(.07,.011,.008),GOLD)
	_disc(wheel,Vector3(.405*s,.158,.08),.026,.018,STEEL)
	_disc(wheel,Vector3(.405*s,.158,.093),.02,.016,GOLD)

func _glove(s:int):
	var palm:=Node3D.new()
	hands.add_child(palm)
	palm.position=Vector3(s*.414,.008,.072)
	palm.rotation.z=-s*.12
	_pad(palm,Vector3.ZERO,Vector3(.171,.206,.118),RUBBER)
	_plate(palm,Vector3(.012*s,0.,.04),Vector3(.115,.111,.044),STEEL)
	_plate(palm,Vector3(.012*s,0.,.062),Vector3(.089,.078,.016),FRAME)
	_plate(palm,Vector3(.012*s,.015,.072),Vector3(.061,.007,.004),GOLD)
	for i in 4:
		var y:=.061-i*.039
		_pad(palm,Vector3(.066*s,y,-.041),Vector3(.073,.045,.14),RUBBER)
		_pad(palm,Vector3(.068*s,y,.021),Vector3(.061,.036,.062),WHITE)
		_pad(palm,Vector3(.023*s,y,-.099),Vector3(.108,.04,.055),RUBBER)
	_pad(palm,Vector3(-.057*s,.057,.018),Vector3(.082,.146,.084),RUBBER,Vector3(0.,0.,s*.64))
	_pad(palm,Vector3(-.083*s,.098,.021),Vector3(.054,.065,.079),FRAME)
	var sleeve:=Node3D.new()
	add_child(sleeve)
	arms.append(sleeve)
	_disc(sleeve,Vector3(0,0,.54),.075,.919,RUBBER)
	_disc(sleeve,Vector3(0,0,.64),.106,.71,FRAME)
	for row in [[.111,.08,.048,BLACK],[.167,.088,.058,WHITE],[.209,.094,.018,GOLD],[.249,.097,.045,BLACK],[.306,.101,.049,FRAME],[.37,.11,.053,WHITE]]:
		_disc(sleeve,Vector3.BACK*row[0],row[1],row[2],row[3])

func _switch():
	var mount:=Node3D.new()
	add_child(mount)
	mount.position=SWITCH
	mount.rotation.x=-.58
	_plate(mount,Vector3.ZERO,Vector3(.272,.182,.093),FRAME)
	_plate(mount,Vector3.BACK*.05,Vector3(.25,.156,.019),BLACK)
	mount.add_child(key)
	_disc(key,Vector3(-.059,0.,.061),.056,.033,STEEL)
	_disc(key,Vector3(-.059,0.,.079),.047,.015,ICE)
	_disc(key,Vector3(-.059,0.,.09),.041,.014,BLACK)
	var shortcut:=Label3D.new()
	key.add_child(shortcut)
	shortcut.text="H"
	shortcut.font_size=56
	shortcut.pixel_size=.00092
	shortcut.position=Vector3(-.059,0.,.098)
	mount.add_child(indicator)
	indicator.position=Vector3(.051,0.,.065)
	indicator.font_size=43
	indicator.pixel_size=.00084
	indicator.outline_size=2

func _build_trails():
	# One draw call for a depth-tested stream of luminous dust beyond the glass.
	var points:=SurfaceTool.new()
	points.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random:=RandomNumberGenerator.new()
	random.seed=458
	for i in 520:
		var r:=random.randf_range(4.,38.)
		var a:=random.randf_range(0.,TAU)
		var center:=Vector3(cos(a)*r,sin(a)*r,-random.randf())
		for uv in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
			points.set_uv(uv)
			points.add_vertex(center)
	streaks.mesh=points.commit()
	stream.shader=preload("res://scenes/flight/drive_trails.gdshader")
	streaks.material_override=stream
	streaks.custom_aabb=AABB(Vector3(-48.,-48.,-102.),Vector3(96.,96.,102.))
	streaks.position=Vector3(0.,1.9,-3.)
	streaks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streaks)

func sync(f,dt:float):
	var now:bool=f.gravity
	if now!=previous:
		previous=now
		SFX.play(self,SWITCH,"latch",-2.,1.16 if now else .67)
		key.position.z=-.021
	key.position.z=move_toward(key.position.z,0.,dt*.103)
	indicator.text="GRAV\n1 G" if now else "GRAV\n0 G"
	indicator.modulate=ICE if now else GOLD
	var active:bool=f.pilot!=0 and f.breach<0 and not f.systems.faults()
	var command:Vector2=f._helm_axis if active else Vector2.ZERO
	turn=turn.lerp(command,1.-exp(-dt*9.))
	wheel.basis=(Basis(Vector3.RIGHT,-.59-turn.y*.216)*Basis(Vector3.BACK,-turn.x*.48-f.roll_input*.14)).scaled(Vector3.ONE*.88)
	wheel.position=HUB+Vector3.BACK*(-turn.y*.082)
	wheel.visible=not (f.pilot==f.uid and f.systems.faults())
	hands.visible=f.pilot!=0 and wheel.visible
	for i in 2:
		var sleeve:=arms[i]
		sleeve.visible=hands.visible
		if not sleeve.visible: continue
		var side:=i*2-1
		var wrist:Vector3=wheel.transform*hands.get_child(i).position
		var elbow:=Vector3(.425*side,.595+f.members[f.pilot].lift*.6,-2.945)
		sleeve.position=wrist
		sleeve.basis=Basis.looking_at(wrist-elbow).scaled_local(Vector3(1.,1.,wrist.distance_to(elbow)))
	var boost:bool=active and f.drive==f.Drive.BOOST
	var target:float=smoothstep(27.,51.,f.speed) if active else 0.
	if boost: target=maxf(target,.49)
	if f._dash_left>0.: target=1.
	power=lerpf(power,target,1.-exp(-dt*(9. if target>power else 5.)))
	streaks.visible=power>.025 and f.entrance<0. and not f.nav.away()
	if streaks.visible:
		travelled=fmod(travelled+dt*(.29+power*.79),1.)
		stream.set_shader_parameter("phase",travelled)
		stream.set_shader_parameter("force",power)
		streaks.basis=Basis.looking_at(Vector3(f.drift.x,f.drift.y,-maxf(24.,f.speed)))
	for i in lamps.size():
		lamps[i].material_override=_mat((GOLD if i>4 else ICE) if i<=power*6.4 else RUBBER)
	if power>.025 and f.entrance<0.:
		if not spool.playing:
			spool.play()
			hiss.play()
		spool.pitch_scale=.57+.43*power
		spool.volume_db=linear_to_db(.58*power)
		hiss.pitch_scale=.54+.35*power
		hiss.volume_db=linear_to_db(.29*power)
	elif spool.playing:
		spool.stop()
		hiss.stop()
