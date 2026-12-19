extends Node3D
## The lower pressure deck uses its own interior space, clear of the EVA volume.
const Systems:=preload("res://scenes/flight/engineering.gd")
const Screen:=preload("res://scenes/flight/display.gd")
const HULL:=0
const INK:=1
const PLATE:=2
const IVORY:=3
const STRIPE:=4
const COPPER:=5
const ICE:=6
const GOLD:=7
const MINT:=8
const RED:=9
const PALETTE:=["223751","091829","436281","b7d6e2","ef7822","a24a24","81dfff","ff972b","45ffd2","ff391d"]
var mats:Array[StandardMaterial3D]=[]
var groups:={}
var lights:=[]
var alarms:=[]
var belts:=[]
var cores:=[]
var valves:=[]
var _last_state:Dictionary={}
var _last_breach:=-2
var _last_suit:=-1
var sparks:=FX.particles(Color(1.,.51,.19),32,.52,.014,1.,3.,Vector3.DOWN*7.,58.,false,true)
var mist:=FX.particles(Color(.53,.87,1.,.27),65,1.1,.066,1.6,3.,Vector3.UP*.56,18.,false)
var rotor:=Node3D.new()
var press:=Node3D.new()
var panels:=[]
var bridge_panel
var cube:=BoxMesh.new()
var cyl:=CylinderMesh.new()

func build(f):
	position.y=Systems.LEVEL
	cube.size=Vector3.ONE
	cyl.radial_segments=24
	cyl.height=1.
	for i in PALETTE.size():
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(PALETTE[i])
		mat.metallic=.32
		mat.roughness=.39
		if i>=ICE:
			mat.emission_enabled=true
			mat.emission=mat.albedo_color
			mat.emission_energy_multiplier=2.2
		mats.append(mat)
	_lift(f,true)
	_lift(f,false)
	_structure()
	_equipment()
	for i in Systems.X.size():
		var x:float=Systems.X[i]
		var w:=3.28 if i!=Systems.WORK else 4.1
		_box(x,.58,-5.27,w-.3,1.14,1.18,PLATE)
		_box(x,1.65,-4.88,w+.26,1.96,.38,INK)
		_box(x,.79,-4.6,w+.24,.14,.4,HULL)
		for s in [-1,1]:
			_box(x+s*(w*.5+.09),1.69,-4.64,.092,1.9,.12,STRIPE)
			_box(x+s*(w*.5+.09),1.9,-4.56,.04,.65,.056,ICE)
		for j in 13:
			_box(x+(j-6)*.21,.887,-4.51,.16,.054,.15,[INK,STRIPE,ICE,HULL,INK][j%5])
		panels.append(Screen.mount(f,"unit"+str(i),Vector3(x,1.72,-4.66),w,1.66,0.,self))
		if i<3:
			alarms.append(_lamp(Vector3(x,3.2,-4.35),ICE,4.6))
	for side in [-1,1]:
		var lab:bool=side>0
		for face in [-1,1]:
			var x:float=side*7.+face*.31
			var dest:="МАСТЕРСКАЯ" if lab else "ГРУЗОВОЙ"
			_sign(dest if face!=side else "МАШИННЫЙ ЗАЛ",Vector3(x,3.82,0),face*PI*.5,lab or face==side)
		var cx:float=side*12.
		_sign("03   /   ПРЕСС" if lab else "01   /   ГРУЗ",Vector3(cx,4.46,-4.8),0.,lab)
		_lamp(Vector3(cx,3.8,0.),ICE if lab else GOLD,9.)
		_lamp(Vector3(cx,3.3,4.7),ICE,5.4)
		_lamp(Vector3(side*3.4,4.,1.4),ICE,8.)
		_sign("ГРУЗОВОЙ   ‹" if side<0 else "›   МАСТЕРСКАЯ",Vector3(side*4.32,4.46,-4.65),0.,lab)
	_batch()

func _part(p:Vector3,d:Vector3,m:int,round_shape:=false,rot:=Vector3.ZERO,parent:Node3D=null):
	var tr:=Transform3D(Basis.from_euler(rot).scaled_local(d),p)
	if parent:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=cyl if round_shape else cube
		mesh.material_override=mats[m]
		mesh.transform=tr
		parent.add_child(mesh)
		return mesh
	var key:=m+(100 if round_shape else 0)
	if not groups.has(key): groups[key]=[]
	groups[key].append(tr)

func _box(x:float,y:float,z:float,w:float,h:float,d:float,m:int):
	_part(Vector3(x,y,z),Vector3(w,h,d),m)

func _batch():
	for k in groups:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=cyl if k>=100 else cube
		mm.instance_count=groups[k].size()
		for i in mm.instance_count: mm.set_instance_transform(i,groups[k][i])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=mats[k%100]
		add_child(inst)
	groups.clear()

func _lamp(p:Vector3,m:int,r:float)->OmniLight3D:
	var bulb:=OmniLight3D.new()
	bulb.omni_range=r
	bulb.light_energy=3.2
	bulb.light_color=mats[m].albedo_color
	bulb.position=p
	add_child(bulb)
	lights.append(bulb)
	return bulb

func _sign(text:String,p:Vector3,angle:float,cool:bool):
	var panel:=Node3D.new()
	add_child(panel)
	panel.position=p
	panel.rotation.y=angle
	_part(Vector3.ZERO,Vector3(3.82,.64,.14),INK,false,Vector3.ZERO,panel)
	_part(Vector3(0,-.32,0),Vector3(3.74,.043,.15),MINT if cool else GOLD,false,Vector3.ZERO,panel)
	var label:=Label3D.new()
	label.position.z=.08
	label.text=text
	label.font_size=80
	label.pixel_size=.0041
	label.outline_size=0
	label.modulate=Color("abffff") if cool else Color("ffd690")
	panel.add_child(label)

func _lift(f,upper:bool):
	var cabin:=Node3D.new()
	var owner_node:Node3D=f.ship if upper else self
	owner_node.add_child(cabin)
	cabin.position.z=7.21 if upper else 6.85
	for s in [-1,1]:
		_part(Vector3(1.69*s,1.92,-.13),Vector3(.28,3.84,.32),STRIPE,false,Vector3.ZERO,cabin)
		_part(Vector3(1.69*s,1.92,-.31),Vector3(.09,3.3,.05),GOLD,false,Vector3.ZERO,cabin)
		_part(Vector3(1.48*s,.075,-1.34),Vector3(.072,.028,2.52),GOLD,false,Vector3.ZERO,cabin)
	_part(Vector3(0,.044,-1.34),Vector3(3.08,.044,2.62),INK,false,Vector3.ZERO,cabin)
	_part(Vector3(0,.083,-2.62),Vector3(3.,.03,.06),GOLD,false,Vector3.ZERO,cabin)
	_part(Vector3(0,1.92,0),Vector3(3.16,3.84,.25),HULL,false,Vector3.ZERO,cabin)
	_part(Vector3(0,3.63,-.17),Vector3(3.2,.11,.08),ICE,false,Vector3.ZERO,cabin)
	var panel=Screen.mount(f,"down" if upper else "up",Vector3(0,1.82,-.15),3.,1.87,PI,cabin)
	if upper: bridge_panel=panel
	else: panels.append(panel)

func _equipment():
	add_child(sparks)
	sparks.position=Vector3(1.48,3.8,-4.76)
	sparks.process_material.direction=Vector3(.32,.08,.82)
	preload("res://scenes/flight/impact_skin.gd").vapor(mist,.46)
	add_child(mist)
	mist.position=Vector3(-3.53,3.53,-4.78)
	mist.process_material.direction=Vector3(.56,.48,.67)
	# Reactor vessel and segmented bus bars.
	_part(Vector3(0,2.52,-6.11),Vector3(2.62,5.08,2.62),HULL,true)
	for j in 9:
		var y:=2.68+j*.25
		_part(Vector3(0,y,-5.95),Vector3(2.76,.18,2.76),INK if j%2 else IVORY,true)
		cores.append(_part(Vector3(0,y+.112,-5.95),Vector3(2.7,.063,2.7),MINT,true,Vector3.ZERO,self))
	for s in [-1,1]:
		for k in 3:
			_part(Vector3(s*(1.55+k*.24),2.6,-5.5),Vector3(.18,5.,.18),COPPER if k!=1 else STRIPE,true)
		for y in [1.,3.,4.]: _box(s*1.77,y,-5.5,.84,.105,.32,HULL)
		# Accumulators and isolation valves.
		var x:float=-4.35+s*.81
		_part(Vector3(x,2.5,-5.81),Vector3(1.43,3.8,1.43),IVORY,true)
		for y in [1.,2.,2.8,3.84,4.27]:
			_part(Vector3(x,y,-5.81),Vector3(1.51,.21,1.51),HULL,true)
		_part(Vector3(x,3.44,-5.),Vector3(.85,.24,.85),STRIPE,true,Vector3(PI/2,0,0))
		_part(Vector3(x,3.44,-4.85),Vector3(.68,.16,.68),INK,true,Vector3(PI/2,0,0))
		var valve:=Node3D.new()
		add_child(valve)
		valve.position=Vector3(x,3.44,-4.75)
		valves.append(valve)
		for angle in [0.,PI/3,2.*PI/3]:
			_part(Vector3.ZERO,Vector3(.78,.069,.077),STRIPE,false,Vector3(0,0,angle),valve)
		_part(Vector3(.31,0,.064),Vector3(.13,.12,.13),GOLD,true,Vector3(PI/2,0,0),valve)
		_part(Vector3(x,4.68,-5.81),Vector3(.44,.9,.44),PLATE,true)
	# Turbine with phase marks.
	add_child(rotor)
	rotor.position=Vector3(4.35,3.18,-5.12)
	for j in 4:
		var d:=3.24-j*.22
		_part(Vector3(4.35,3.18,-5.98+j*.17),Vector3(d,.41,d),[HULL,STRIPE,IVORY,INK][j],true,Vector3(PI/2,0,0))
	for j in 14:
		var a:=TAU*j/14.
		_part(Vector3(.76*cos(a),.76*sin(a),0),Vector3(.96,.18,.1),GOLD if j==0 else PLATE,false,Vector3(.22,0,a+.36),rotor)
	_part(Vector3(4.35,3.18,-5.),Vector3(.7,.32,.7),STRIPE,true,Vector3(PI/2,0,0))
	# Freight cradle, straps are visible when tensioned.
	_box(-12.,1.89,-5.9,8.48,3.71,1.86,COPPER)
	for j in 21:
		_box(-16.+j*.4,2.,-4.94,.26,3.51,.12,STRIPE)
	for y in [.27,2.85,3.68]: _box(-12.,y,-4.86,8.63,.18,.17,HULL)
	for s in [-1,1]:
		var x:float=-12.+s*2.
		belts.append(_part(Vector3(x,3.24,-4.72),Vector3(.26,1.32,.14),GOLD,false,Vector3.ZERO,self))
		_box(x,3.75,-4.68,.78,.28,.22,INK)
		_box(x,3.75,-4.56,.52,.09,.04,IVORY)
		# Storage cases and maintenance racks along the aft wall.
		for j in 5:
			var cx:float=s*(8.66+j*1.65)
			for k in 3:
				var cy:float=.62+k*1.23
				_box(cx,cy,6.42,1.57,1.14,.86,IVORY if s>0 else STRIPE)
				_box(cx,cy,5.94,1.33,.84,.13,HULL)
				_box(cx,cy,5.84,.52,.085,.12,IVORY)
				_box(cx+.49,cy+.25,5.86,.11,.11,.05,MINT)
		_box(12.+s*1.62,2.58,-5.66,.47,5.,.86,HULL)
		_box(12.+s*1.62,3.36,-5.18,.12,1.58,.14,GOLD)
		for j in 6:
			_box(12.+s*3.13,.37+j*.69,-5.73,2.,.61,1.46,IVORY)
			_box(12.+s*3.13,.39+j*.69,-4.91,1.66,.33,.23,HULL)
	_box(12.,2.77,-5.5,2.81,.18,1.,PLATE)
	add_child(press)
	press.position=Vector3(12.,0,-5.45)
	_part(Vector3(0,4.61,0),Vector3(.72,1.64,.72),IVORY,true,Vector3.ZERO,press)
	_part(Vector3(0,3.79,0),Vector3(2.43,.27,1.1),STRIPE,false,Vector3.ZERO,press)

func update_deck(e,dt:float,lower:bool,refresh:bool):
	var s:Dictionary=e.state
	if refresh:
		var f=bridge_panel.flight
		var suit:int=f.members[f.uid].step
		var changed:bool=visible!=lower or _last_breach!=f.breach or _last_suit!=suit or _last_state.is_empty() or _last_state.stage!=s.stage or _last_state.kits!=s.kits or _last_state.clamps!=s.clamps
		if lower:
			if changed:
				for panel in panels: panel.refresh()
			else:
				for i in 3:
					if _last_state.value[i]!=s.value[i] or _last_state.retry[i]!=s.retry[i] or (s.stage[i]==Systems.DIAGNOSE and _last_state!=s): panels[i+1].refresh()
				if _last_state.press!=s.press: panels[Systems.WORK+1].refresh()
		elif changed: bridge_panel.refresh()
		_last_state=s.duplicate(true)
		_last_breach=f.breach
		_last_suit=suit
	visible=lower
	var t:=Time.get_ticks_msec()*.001
	sparks.emitting=lower and s.stage[0]==Systems.TRIPPED and sin(t*6.)>-.18
	mist.emitting=lower and s.stage[1] in [Systems.TRIPPED,Systems.DRAIN]
	if not lower: return
	var closed:=0.
	match s.stage[1]:
		Systems.DRAIN: closed=1.-s.value[1]
		Systems.EMPTY,Systems.FIT: closed=1.
		Systems.TUNE: closed=1.-s.value[1]
	for j in 2:
		var ratio:float=s.air[j]/3. if s.stage[1]==Systems.DIAGNOSE else closed
		valves[j].rotation.z=-ratio*TAU*1.25
	press.position.y=-.73*sin(PI*s.press/3.)
	rotor.position.x=4.35+(.076*sin(t*33.) if s.stage[2]==Systems.TRIPPED else 0.)
	if s.stage[2]==Systems.DIAGNOSE: rotor.rotation.z=TAU*s.teeth/12.
	elif s.stage[2]==Systems.TUNE: rotor.rotation.z=TAU*s.value[2]
	elif not e.down(2) or s.stage[2]==Systems.DRAIN: rotor.rotate_z(dt*3.2*(s.value[2] if e.down(2) else 1.))
	for i in 2: belts[i].visible=bool(s.clamps & (1<<i))
	for core in cores: core.material_override=mats[RED if e.down(0) else MINT]
	for i in 3:
		alarms[i].light_color=mats[RED if e.down(i) else ICE].albedo_color
		alarms[i].light_energy=5.+sin(Time.get_ticks_msec()*.008)*2. if e.down(i) else 2.
	for bulb in lights:
		if bulb not in alarms: bulb.light_energy=1.1 if e.down(0) else 3.2

func _structure():
	_box(0,-.2,0,34.4,.34,14.4,INK)
	_box(0,5.4,0,34.4,.4,14.4,HULL)
	for i in 24:
		var x:float=(i-11.5)*1.41
		for j in 10:
			var z:float=(j-4.5)*1.4
			var path:=j in [4,5] or i in [11,12]
			_box(x,-.018,z,1.386,.052,1.376,PLATE if path else HULL)
			for s in [-1,1]:
				_box(x+s*.56,.012,z,.065,.012,.4,INK)
				_box(x+s*.56,.013,z+.43,.058,.013,.052,IVORY)
			_box(x,5.16,z,1.38,.1,1.35,PLATE if path else INK)
		for s in [-1,1]:
			_box(x,2.57,s*7.11,1.42,5.36,.24,HULL)
			_box(x,2.63,s*6.96,1.35,4.44,.14,PLATE)
			_box(x,.024,s*1.41,1.32,.02,.067,GOLD if x<0 else MINT)
			if i%3==0: _box(x,2.61,s*6.85,.2,5.14,.28,INK)
			if i%3==1: _box(x,5.04,s*2.9,1.29,.083,.32,ICE)
	for s in [-1,1]:
		_box(s*17.1,2.6,0,.24,5.36,14.2,PLATE)
		_box(s*7.,4.29,0,.54,1.92,14.,HULL)
		for j in 10:
			var z:float=(j-4.5)*1.4
			_box(s*1.4,.025,z,.065,.022,1.34,STRIPE)
			_box(s*16.93,2.4,z,.15,4.1,1.31,HULL)
			_box(s*16.84,2.6,z,.055,.11,1.25,ICE)
		for t in [-1,1]:
			_box(s*7.,1.67,t*4.64,.37,3.36,4.78,PLATE)
			_box(s*7.,1.71,t*2.34,.66,3.42,.3,INK)
			_box(s*7.,1.68,t*2.17,.69,3.28,.065,MINT if s>0 else GOLD)
			_part(Vector3(s*7.,2.96,t*1.98),Vector3(.7,.19,1.1),IVORY,false,Vector3(t*PI/4,0,0))
			if s==1:
				for j in 3:
					_part(Vector3(0,4.78,t*(.92+j*.31)),Vector3(.22,34.,.22),[STRIPE,HULL,IVORY][j],true,Vector3(0,0,PI/2))
			for face in [-1,1]:
				var x:float=s*7.+face*.21
				_box(x,.33,t*4.74,.11,.66,4.41,INK)
				_box(x+face*.06,.51,t*4.74,.05,.06,4.28,GOLD if s<0 else MINT)
				for j in 3:
					var z:float=t*(3.28+j*1.36)
					_box(x,2.,z,.1,2.44,1.29,HULL)
					_box(x+face*.06,2.85,z,.06,.36,1.24,IVORY)
					for k in 6: _box(x+face*.06,1.13+k*.18,z,.048,.095,.95,INK)
			for x in [3.,9.,15.]:
				_box(s*x,4.64,t*1.22,.13,.14,1.,INK)
				_box(s*x,4.82,t*3.76,.32,.5,6.45,HULL)
				_box(s*x,4.53,t*3.76,.13,.086,3.8,ICE)
