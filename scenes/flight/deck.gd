extends "res://scenes/flight/fixtures.gd"
## Moving hardware in the same ship coordinates as the imported pressure casing.
const E:=preload("res://scenes/flight/engineering.gd")
const SFX:=preload("res://scripts/sfx.gd")
const FACE:=Vector3(PI*.5,0,0)
var wings:=[]
var latch:MeshInstance3D
var rotor:Node3D
var ignition:MeshInstance3D
var index_light:MeshInstance3D
var breaker:Node3D
var switch_light:MeshInstance3D
var cartridges:=[]
var cores:=[]
var leds:=[]
var wheel:Node3D
var dial:Label3D
var band:Node3D
var needle:Node3D
var steam:GPUParticles3D
var arc:GPUParticles3D
var motor:AudioStreamPlayer3D
var bleed:AudioStreamPlayer3D
var meters:=[]
var previous:=[]
var last_temp:=44.
var was_open:=false
var clock:=0.
var flight
var phase_readout:Label3D
var coolant_readout:Label3D
var bay_readout:Label3D
var temp_pips:=[]
var identifiers:=[]

func _print_at(p:Vector3,text:String,px:float)->Label3D:
	var text_plate:=Label3D.new()
	text_plate.rotation.y=PI
	text_plate.font_size=48
	text_plate.outline_size=0
	text_plate.text=text
	text_plate.pixel_size=px
	text_plate.position=p
	text_plate.modulate=Color("a1ecff")
	add_child(text_plate)
	return text_plate

func _pivot(pos:Vector3)->Node3D:
	var pivot:=Node3D.new()
	add_child(pivot)
	pivot.position=pos
	return pivot

func _disc(node:Node3D,z:float,d:float,h:float,m:int)->MeshInstance3D:
	return _part(Vector3(0,0,z),Vector3(d,h,d),m,true,FACE,node)

func _key(node:Node3D,pos:Vector3,d:Vector3,m:int)->MeshInstance3D:
	return _part(pos,d,m,false,Vector3.ZERO,node)

func build(_flight):
	flight=_flight
	for i in 6:
		mats[i].albedo_color=Color(["30343a","0e1218","535a63","b4b1a7","d26926","984a1e"][i])
		mats[i].metallic=.62
		mats[i].roughness=.38
	for i in range(6,10): mats[i].emission_energy_multiplier=1.28
	_detail_room()
	for side in [-1,1]:
		var wing:=_pivot(Vector3(side*1.12,.93,E.GATE_Z))
		wings.append(wing)
		var x:float=-side*.556
		for h in [0.,-.48]:
			_key(wing,Vector3(x,h,0),Vector3(1.11,.115,.098),INK)
			_key(wing,Vector3(x,h+.013,-.012),Vector3(1.058,.061,.099),STRIPE)
			_part(Vector3(0,h,0),Vector3(.142,.217,.142),PLATE,true,Vector3.ZERO,wing)
			for k in 5:
				_part(Vector3(x+.135*(k-2),h+.013,-.063),Vector3(.068,.073,.01),INK,false,Vector3(0,0,side*.44),wing)
		_key(wing,Vector3(1.8*x,-.228,0),Vector3(.105,.542,.114),PLATE)
		_key(wing,Vector3(1.85*x,0,-.013),Vector3(.17,.198,.16),HULL)
		_key(wing,Vector3(1.85*x,.015,-.094),Vector3(.105,.094,.024),GOLD)
		if side==1:
			latch=_key(wing,Vector3(x,.07,0),Vector3(.38,.022,.082),ICE)
		_lamp(Vector3(side*2.7,E.LEVEL+2.21,6.53),IVORY,3.8).light_energy=.86
		_lamp(Vector3(side*2.45,E.LEVEL+1.,3.44),GOLD,3.1).light_energy=.95
	_lamp(Vector3(0,-.32,3.88),ICE,4.8).light_energy=1.48
	_lamp(Vector3(0,E.LEVEL+2.,6.15),IVORY,4.5).light_energy=1.31
	for i in 3:
		var pos:Vector3=[Vector3(-2.675,E.LEVEL+.551,7.44),Vector3(2.675,E.LEVEL+.531,7.39),Vector3(0,E.LEVEL+.183,7.54)][i]
		_box(pos.x,pos.y,pos.z,.552,.085,.064,INK)
		var bar:=[]
		for k in 8:
			bar.append(_key(self,pos+Vector3((k-3.5)*.064,0,-.038),Vector3(.048,.024,.016),MINT))
		meters.append(bar)
	_drive()
	_supply()
	_cooling()
	_batch()
	motor=SFX.loop(self,"whirr",-20.,9.)
	motor.position=rotor.position
	motor.play()
	bleed=SFX.loop(self,"hiss",-17.,6.)
	bleed.position=wheel.position

func _detail_room():
	# Thermal jackets, clamps, conduit elbows and the two overhead beams.
	for s in [-1,1]:
		var x:float=1.649*s
		_part(Vector3(x,E.LEVEL+1.405,7.55),Vector3(.158,2.154,.158),PLATE,true)
		for y in [.34,.52,.76,1.32,1.55,1.96,2.271]:
			_part(Vector3(x,E.LEVEL+y,7.55),Vector3(.24,.067,.24),INK,true)
			_part(Vector3(x,E.LEVEL+y+.045,7.55),Vector3(.213,.025,.213),IVORY,true)
		for j in 4:
			_part(Vector3(s*(.19+j*.308),E.LEVEL+2.852,6.924),Vector3(.18 if j==1 else .126,2.78,.18 if j==1 else .126),HULL if j%2 else INK,true,FACE)
		for j in 3:
			var z:=5.812+j*.91
			_box(s*2.53,E.LEVEL+2.586,z,1.148,.09,.158,HULL)
			_box(s*2.53,E.LEVEL+2.537,z,.947,.024,.062,GOLD)
		for x2 in [1.907,3.43]:
			for h in [.49,.73,1.91,2.22]:
				_part(Vector3(s*x2,E.LEVEL+h,7.529),Vector3(.05,.037,.05),PLATE,true,FACE)
	_box(0.,E.LEVEL+2.651,6.062,6.8,.173,.196,HULL)
	_box(0.,E.LEVEL+2.55,6.061,6.854,.05,.235,PLATE)
	_box(0.,E.LEVEL+2.526,6.051,6.84,.022,.18,INK)

func _drive():
	rotor=_pivot(E.POINT[E.ROTOR]+Vector3.BACK*.18)
	_disc(rotor,.16,1.84,.11,INK)
	for i in 32:
		var a:=TAU*i/32.
		var r:=Basis(Vector3.BACK,a)
		_part(r*Vector3(.622,.062,.007),Vector3(.552,.135,.033),PLATE if i%2 else IVORY,false,Vector3(.79,0,a+.26),rotor)
		_part(r*Vector3(.601,.019,-.044),Vector3(.56,.013,.024),HULL,false,Vector3(0,0,a+.26),rotor)
		if i%2==0:
			_part(r*Vector3(.37,0,-.228),Vector3(.042,.035,.042),IVORY,true,FACE,rotor)
	for layer in [[-.067,.869,.105,HULL],[-.137,.804,.108,PLATE],[-.191,.654,.038,INK],[-.215,.559,.034,COPPER],[-.239,.491,.026,GOLD],[-.266,.446,.085,INK],[-.312,.254,.024,PLATE]]:
		_disc(rotor,layer[0],layer[1],layer[2],layer[3])
	var dial_hub:=_pivot(Vector3(0,E.LEVEL+1.357,7.64))
	for layer in [[.0,.355,.072,PLATE],[-.042,.305,.028,ICE],[-.066,.283,.025,INK]]:
		_disc(dial_hub,layer[0],layer[1],layer[2],layer[3])
	phase_readout=_print_at(Vector3(0,E.LEVEL+1.35,7.55),"",.00147)
	for i in 40:
		var a:=TAU*i/40.
		var pos:Vector3=E.POINT[E.ROTOR]+Vector3(0,.99,-.015).rotated(Vector3.BACK,a)
		_part(pos,Vector3(.016,.052 if i%5==0 else .024,.027),IVORY if i%5==0 else PLATE,false,Vector3(0,0,a))
	_key(rotor,Vector3(0,.691,-.15),Vector3(.089,.391,.046),INK)
	_key(rotor,Vector3(0,.698,-.185),Vector3(.046,.357,.026),GOLD)
	for side in [-1,1]:
		_box(side*.086,E.LEVEL+2.381,7.648,.036,.201,.044,MINT)
	index_light=_key(self,E.POINT[E.ROTOR]+Vector3(0,1.033,-.131),Vector3(.091,.136,.047),MINT)
	var start:=_pivot(E.POINT[E.START])
	_disc(start,.11,.44,.227,INK)
	_disc(start,-.012,.351,.061,PLATE)
	ignition=_disc(start,-.048,.275,.032,MINT)
	_disc(start,-.067,.199,.026,INK)
	_key(start,Vector3(0,.061,-.085),Vector3(.032,.118,.015),IVORY)

func _supply():
	breaker=_pivot(E.POINT[0]+Vector3.BACK*.105)
	for side in [-1,1]:
		_key(breaker,Vector3(.208*side,0,-.088),Vector3(.055,.058,.191),IVORY)
	_key(breaker,Vector3(0,0,-.179),Vector3(.517,.097,.083),STRIPE)
	switch_light=_key(breaker,Vector3(0,0,-.227),Vector3(.327,.024,.016),MINT)
	for i in 3:
		var fuse:=_pivot(E.POINT[i+1])
		cartridges.append(fuse)
		for y in [-.222,.222]:
			_part(Vector3(0,y,0),Vector3(.237,.098,.237),STRIPE,true,Vector3.ZERO,fuse)
			_part(Vector3(0,y*.769,0),Vector3(.232,.037,.232),HULL,true,Vector3.ZERO,fuse)
		cores.append(_part(Vector3.ZERO,Vector3(.17,.34,.17),PLATE,true,Vector3.ZERO,fuse))
		for s in [-1,1]:
			_key(fuse,Vector3(s*.056,0,-.056),Vector3(.012,.328,.014),IVORY)
		for k in range(-4,5):
			_part(Vector3(0,k*.034,0),Vector3(.18,.01,.18),HULL,true,Vector3.ZERO,fuse)
		for side in [-1,1]:
			_key(fuse,Vector3(side*.082,0,-.061),Vector3(.037,.331,.089),COPPER)
			_key(fuse,Vector3(0,side*.226,-.093),Vector3(.192,.091,.073),STRIPE)
			_key(fuse,Vector3(0,side*.226,-.135),Vector3(.117,.028,.014),PLATE)
		_box(fuse.position.x,E.LEVEL+2.031,7.421,.416,.197,.165,HULL)
		_box(fuse.position.x,E.LEVEL+2.031,7.324,.373,.153,.043,INK)
		identifiers.append(_print_at(Vector3(fuse.position.x,E.LEVEL+2.043,7.291),"0%d"%(i+1),.00218))
		leds.append(_key(self,fuse.position+Vector3(0,.456,-.13),Vector3(.228,.018,.021),MINT))
	bay_readout=_print_at(Vector3(-2.675,E.LEVEL+.659,7.32),"",.00153)
	arc=FX.particles(Color(1.,.51,.1),26,.38,.012,.7,2.1,Vector3.DOWN*5.,58.,true,true)
	arc.process_material.direction=Vector3.FORWARD
	add_child(arc)

func _cooling():
	wheel=_pivot(E.POINT[E.WHEEL])
	_disc(wheel,.115,.174,.26,PLATE)
	_disc(wheel,-.041,.131,.071,IVORY)
	_disc(wheel,-.092,.089,.039,INK)
	for i in 6:
		var a:=TAU*i/6.
		_part(Vector3(.207,0,0).rotated(Vector3.BACK,a),Vector3(.31,.045,.053),PLATE,false,Vector3(0,0,a),wheel)
	var rim:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=.31
	torus.outer_radius=.39
	rim.mesh=torus
	rim.rotation=FACE
	rim.material_override=mats[STRIPE]
	wheel.add_child(rim)
	_part(Vector3(0,.351,-.071),Vector3(.085,.183,.085),INK,true,FACE,wheel)
	_part(Vector3(0,.351,-.159),Vector3(.087,.027,.087),ICE,true,FACE,wheel)
	_box(2.675,E.LEVEL+1.956,7.427,1.095,.579,.085,PLATE)
	_box(2.675,E.LEVEL+1.956,7.365,1.044,.542,.061,INK)
	_print_at(Vector3(2.844,E.LEVEL+2.192,7.314),"ОХЛАЖДЕНИЕ",.00089)
	_print_at(Vector3(2.345,E.LEVEL+2.174,7.314),"P   /   T",.00094)
	for j in 2:
		var u:=2.294+.117*j
		for i in 11:
			temp_pips.append(_key(self,Vector3(u,E.LEVEL+1.824+.027*i,7.321),Vector3(.063,.021,.022),MINT))
	coolant_readout=_print_at(Vector3(2.79,E.LEVEL+1.749,7.308),"",.00108)
	var centre:=Vector3(2.845,E.LEVEL+1.825,7.318)
	for i in 21:
		var a:=(i-10)*.123
		_part(centre+Vector3(0,.279,0).rotated(Vector3.BACK,a),Vector3(.013,.054 if i%5==0 else .024,.01),ICE if i<16 else RED,false,Vector3(0,0,a))
	band=_pivot(centre)
	_key(band,Vector3(0,.279,-.012),Vector3(.061,.046,.017),MINT)
	needle=_pivot(centre)
	_key(needle,Vector3(0,.259,-.032),Vector3(.012,.132,.011),GOLD)
	dial=Label3D.new()
	dial.rotation.y=PI
	dial.font_size=82
	dial.pixel_size=.00168
	dial.outline_size=0
	dial.position=centre+Vector3(0,.092,-.041)
	add_child(dial)
	steam=FX.particles(Color(.53,.87,1.,.29),82,.82,.078,.55,1.38,Vector3.UP*.43,19.,false)
	# Soft translucent vapour at the relief valve.
	var fog:=GradientTexture2D.new()
	fog.fill=GradientTexture2D.FILL_RADIAL
	fog.fill_from=Vector2(.5,.5)
	fog.fill_to=Vector2(1.,.5)
	fog.gradient=Gradient.new()
	fog.gradient.colors=PackedColorArray([Color(.74,.91,1.,.29),Color(.81,.93,1.,0.)])
	var vapour:=StandardMaterial3D.new()
	vapour.albedo_texture=fog
	vapour.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	vapour.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	vapour.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	var quad:=QuadMesh.new()
	quad.size=Vector2(.35,.35)
	quad.material=vapour
	steam.draw_pass_1=quad
	steam.process_material.scale_curve.curve.clear_points()
	steam.process_material.scale_curve.curve.add_point(Vector2(0.,.21))
	steam.process_material.scale_curve.curve.add_point(Vector2(.72,1.52))
	steam.process_material.scale_curve.curve.add_point(Vector2(1.,0.))
	steam.position=wheel.position+Vector3(.575,.33,.198)
	steam.process_material.direction=Vector3(.32,.82,-.5)
	add_child(steam)

func update_deck(e,dt:float,active:bool,refresh:bool):
	visible=active
	if not active:
		motor.volume_db=-80.
		bleed.stop()
		return
	var s:Dictionary=e.state
	var stage:Array=s.stage
	clock+=dt
	var opening:=smoothstep(0.,1.,s.gate)
	wings[0].rotation.y=-opening*PI*.5
	wings[1].rotation.y=opening*PI*.5
	if s.open!=was_open:
		was_open=s.open
		SFX.play(self,wings[0].position,"slide",-4.,.86)
	breaker.rotation.x=move_toward(breaker.rotation.x,-.74 if stage[0] in [E.ISOLATED,E.EMPTY,E.FITTED] else .74,dt*6.)
	wheel.rotation.z=s.temp*.11
	var solo:bool=flight.members.size()==1
	band.visible=solo and e.down(1)
	band.rotation.z=(s.goal-50.)*.0246
	needle.rotation.z=(s.temp-50.)*.0246
	# Interpolate snapshots at the local render rate while the impeller coasts.
	var predicted:float=rotor.rotation.z+dt*9.*s.rpm
	rotor.rotation.z=lerp_angle(predicted,s.angle,1.-exp(-dt*(46. if stage[2]==E.ALIGN else 11.)))
	motor.pitch_scale=.41+.55*s.rpm
	motor.volume_db=-40.+20.*s.rpm
	for i in 3:
		var fuse:Node3D=cartridges[i]
		var empty:bool=i==s.fuse and stage[0]==E.EMPTY
		fuse.position.z=move_toward(fuse.position.z,7.15 if empty else 7.42,dt*1.41)
		fuse.visible=fuse.position.z>7.151
	if not refresh and previous==stage: return
	var flash:=sin(clock*6.)>-.33
	for i in 3:
		for k in 8:
			var colour:=MINT
			if stage[i]==E.TEST: colour=ICE if k<8.*s.test[i] else HULL
			elif e.down(i): colour=RED if flash else COPPER
			meters[i][k].material_override=mats[colour]
	if stage[1]==E.TRIPPED and absf(s.temp-last_temp)>.42:
		SFX.play(self,wheel.position,"ratchet",-16.,1.24)
	last_temp=s.temp
	latch.material_override=mats[RED if e.faults() and flash else ICE]
	switch_light.material_override=mats[GOLD if e.ready(0) else (INK if e.down(0) else MINT)]
	for i in 3:
		var burnt:bool=(solo and i==s.fuse and stage[0] in [E.TRIPPED,E.ISOLATED]) or (not solo and stage[0] in [E.TRIPPED,E.ISOLATED]) or (i==s.fuse and stage[0]==E.EMPTY)
		identifiers[i].modulate=Color("ffb050") if burnt else Color("adf5ff")
		cores[i].material_override=mats[INK if burnt else (ICE if stage[0] in [E.ONLINE,E.TEST] else PLATE)]
		leds[i].material_override=mats[(RED if flash else COPPER) if burnt else MINT]
	arc.position=E.POINT[1+s.fuse if solo else E.BREAKER]+Vector3.FORWARD*.11
	if stage[0]==E.TRIPPED and flash and not arc.emitting:
		arc.restart()
		SFX.play(self,arc.position,"spark",-16.)
	var hot:bool=stage[1]==E.TRIPPED and s.temp>68.
	steam.emitting=hot
	if hot and not bleed.playing: bleed.play()
	elif not hot: bleed.stop()
	dial.text="%02d %%"%roundi(s.temp)
	dial.modulate=mats[RED if hot else ICE].albedo_color
	for j in 22: temp_pips[j].material_override=mats[(MINT if j<11 else GOLD) if (j%11)<(11.-s.temp*.081 if j<11 else s.temp*.11) else HULL]
	coolant_readout.text=("ЦЕЛЬ   %d%%"%s.goal if solo and stage[1]==E.TRIPPED else ("ПРОВЕРКА" if stage[1]==E.TEST else "КОНТУР     02"))
	bay_readout.text=["СЕТЬ В НОРМЕ","ОТКЛЮЧИТЬ","СНЯТЬ БЛОК","ВСТАВИТЬ" if s.held.has(flight.uid) else "НУЖЕН БЛОК","ВКЛЮЧИТЬ","","ПРОВЕРКА"][stage[0]]
	phase_readout.text="%02d%%"%roundi(e.phase() if stage[2]==E.ALIGN else s.rpm*100.)
	phase_readout.modulate=Color("ffb34e") if e.down(2) else Color("a1faff")
	index_light.material_override=mats[MINT if not e.down(2) or e.ready(E.START,solo) else RED]
	ignition.material_override=mats[ICE if stage[2]==E.TEST else (GOLD if e.ready(E.START,solo) else (RED if e.down(2) else MINT))]
	if not previous.is_empty():
		for i in 3:
			if stage[i]==previous[i]: continue
			var sound:String="ding" if stage[i]==E.ONLINE else ("clank" if stage[i]==E.TRIPPED else "latch")
			SFX.play(self,E.POINT[[0,4,5][i]],sound,-6.)
	previous=stage.duplicate()
