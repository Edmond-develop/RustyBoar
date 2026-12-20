extends "res://scenes/flight/fixtures.gd"
## Twin bays, breech ring and retrieval unit. Local X is depth into the equipment wall.
const EVA:=preload("res://scenes/flight/eva.gd")
const AXLE:=Vector3(0.,0.,PI*.5)
var plug:=Node3D.new()
var beacon:=Node3D.new()
var drone:=Node3D.new()
var collar:=Node3D.new()
var harness:=Node3D.new()
var latches:Array[Node3D]=[]

func build():
	for node in [plug,beacon,drone,collar]: add_child(node)
	cyl.radial_segments=48
	_box(3.66,2.77,3.55,.33,1.28,3.93,INK)
	_box(3.71,3.45,3.55,.36,.09,3.87,PLATE)
	for z in [1.61,3.54,5.49]:
		_box(3.83,1.07,z,.53,2.14,.18,HULL)
		_box(3.54,1.08,z,.07,1.56,.092,IVORY)
		for y in [.27,1.88]:
			_box(3.53,y,z,.17,.34,.23,PLATE)
			_part(Vector3(3.43,y,z),Vector3(.095,.06,.095),INK,true,AXLE)
		for j in 3: _box(3.49,.9+j*.13,z,.042,.054,.106,ICE)
	for z in [2.56,4.52]:
		_box(4.31,1.2,z,.085,2.12,1.68,INK)
		for j in 14: _box(4.23,.38+j*.132,z,.08,.056,1.53,HULL)
		_box(3.39,.17,z,.32,.28,1.74,HULL)
		_box(3.21,.17,z,.05,.083,1.62,INK)
		for j in 8:
			_box(3.17,.17,z-.68+j*.194,.032,.048,.118,ICE if z<3. else GOLD)
			_box(2.07+j*.145,.047,z,.113,.029,1.31,HULL)
		for side in [-1,1]:
			_box(2.61,.058,z+side*.71,1.21,.03,.046,ICE if z<3. else GOLD)
			_part(Vector3(2.56,.07,z+side*.138),Vector3(.082,.022,.46),IVORY,false,Vector3(0.,side*.87,0.))
			_box(3.61,1.95,z+side*.68,.21,.4,.32,PLATE)
			var arm:=Node3D.new()
			add_child(arm)
			latches.append(arm)
			arm.position=Vector3(3.53,1.89,z+side*.73)
			arm.rotation.x=-side*.91
			_part(Vector3(0.,0.,-side*.185),Vector3(.16,.145,.42),STRIPE,false,Vector3.ZERO,arm)
			_part(Vector3(0.,0.,-side*.41),Vector3(.19,.168,.088),INK,false,Vector3.ZERO,arm)
			_part(Vector3(-.09,0.,-side*.214),Vector3(.026,.054,.15),IVORY,false,Vector3.ZERO,arm)
			_part(arm.position+Vector3.LEFT*.097,Vector3(.185,.044,.185),INK,true,AXLE)
			_part(arm.position+Vector3.LEFT*.123,Vector3(.094,.036,.094),IVORY,true,AXLE)
		_box(3.65,2.16,z,.34,.08,1.66,HULL)
		_box(3.58,2.106,z,.21,.025,.99,ICE)
	# Cable cassette with a removable keyed coupler.
	var hub:=EVA.WINCH
	for j in 5:
		var d:float=[1.49,1.36,1.28,1.17,.98][j]
		_part(hub+Vector3.RIGHT*(.43-j*.075),Vector3(d,.11,d),[HULL,IVORY,INK,STRIPE,INK][j],true,AXLE)
	for j in 28:
		var a:=TAU*j/28.
		var r:=Vector3(0.,cos(a),sin(a))
		_part(hub+r*.54+Vector3.RIGHT*.056,Vector3(.074,.086,.073),GOLD if j%7==0 else HULL,false,Vector3(a,0.,0.))
		if j%2==0: _part(hub+r*.7+Vector3.RIGHT*.26,Vector3(.062,.075,.062),INK,true,AXLE)
	for j in 5:
		var d:=.93-.096*j
		_part(hub+Vector3.RIGHT*(.105-j*.023),Vector3(d,.04,d),COPPER if j%2 else STRIPE,true,AXLE)
	_part(hub,Vector3(.42,.12,.42),INK,true,AXLE)
	plug.position=hub
	_part(Vector3(-.09,0,0),Vector3(.39,.17,.39),IVORY,true,AXLE,plug)
	_part(Vector3(-.19,0,0),Vector3(.23,.05,.23),ICE,true,AXLE,plug)
	_part(Vector3(-.24,0,0),Vector3(.1,.092,.52),PLATE,false,Vector3(.66,0,0),plug)
	var fill:=_lamp(Vector3(2.88,2.06,2.5),ICE,2.4)
	fill.light_energy=.68
	_equipment()
	_outer()
	_batch()

func _equipment():
	add_child(harness)
	harness.position=Vector3(3.91,0.,2.6)
	# Pressure seal, radio cups and removable hardpoints on the stored suit.
	_part(Vector3(0.,1.596,0.),Vector3(.696,.072,.696),INK,true,Vector3.ZERO,harness)
	_part(Vector3(0.,1.565,0.),Vector3(.708,.035,.708),STRIPE,true,Vector3.ZERO,harness)
	_part(Vector3(-.198,.968,0.),Vector3(.223,.088,.787),HULL,false,Vector3.ZERO,harness)
	_part(Vector3(-.321,.968,0.),Vector3(.056,.123,.192),STRIPE,false,Vector3.ZERO,harness)
	for s in [-1,1]:
		_part(Vector3(0.,1.831,s*.341),Vector3(.208,.091,.208),HULL,true,Vector3(PI*.5,0.,0.),harness)
		_part(Vector3(-.096,1.831,s*.344),Vector3(.039,.084,.058),GOLD,false,Vector3.ZERO,harness)
		_part(Vector3(-.248,1.26,s*.298),Vector3(.061,.55,.079),HULL,false,Vector3.ZERO,harness)
		_part(Vector3(-.286,1.41,s*.298),Vector3(.046,.089,.092),STRIPE,false,Vector3.ZERO,harness)
		_part(Vector3(0.,.634,s*.256),Vector3(.396,.063,.389),PLATE,true,Vector3.ZERO,harness)
		_part(Vector3(-.07,.403,s*.256),Vector3(.527,.107,.391),HULL,false,Vector3.ZERO,harness)
		_part(Vector3(-.31,.458,s*.256),Vector3(.071,.061,.302),STRIPE,false,Vector3.ZERO,harness)
		# Socket and guides remain behind after undocking.
		_box(4.12,1.25,2.56+s*.29,.24,1.5,.087,PLATE)
		_box(3.99,1.25,2.56+s*.29,.042,1.18,.032,ICE)
		_box(3.84,.311,2.6+s*.256,.7,.082,.424,INK)
		for k in 4: _box(3.47,.313,2.6+s*.256-.148+k*.098,.043,.044,.055,STRIPE)

# On a moving courier, mount the life-support module on the existing exoskeleton.
func life_support(parent:Node3D)->Node3D:
	var pack:=Node3D.new()
	parent.add_child(pack)
	pack.position=Vector3(0.,1.24,.46)
	_part(Vector3.ZERO,Vector3(.58,.68,.38),IVORY,false,Vector3.ZERO,pack)
	_part(Vector3(0.,0.,.19),Vector3(.43,.5,.062),INK,false,Vector3.ZERO,pack)
	for s in [-1,1]:
		_part(Vector3(.102*s,.03,.225),Vector3(.08,.31,.025),ICE,false,Vector3.ZERO,pack)
		_part(Vector3(.326*s,0.,0.),Vector3(.215,.59,.215),STRIPE,true,Vector3.ZERO,pack)
		for k in [-1,1]: _part(Vector3(.326*s,.246*k,0.),Vector3(.229,.072,.229),PLATE,true,Vector3.ZERO,pack)
	return pack

func _outer():
	var center:=Vector3(5.58,EVA.EXIT.y,EVA.EXIT.z)
	collar.position=center
	# Pressure bulkhead tied into the overhead rail and lower sill.
	_box(5.43,2.77,-1.22,.14,2.2,2.5,HULL)
	for s in [-1,1]:
		var z:float=center.z+s*1.14
		_box(5.35,2.77,z,.42,2.32,.22,INK)
		_box(5.58,2.77,z,.082,1.63,.19,PLATE)
		for y in [1.87,3.67]:
			_part(Vector3(5.5,y,center.z+s*.92),Vector3(.28,.61,.173),IVORY,false,Vector3(s*signf(y-2.77)*.79,0.,0.))
			for k in 3: _box(5.66,y-.073+.073*k,z,.05,.031,.12,ICE)
			_part(Vector3(5.662,y,center.z+s*.922),Vector3(.098,.062,.098),INK,true,AXLE)
	# Inner face visible through the bridge window.
	_part(center-Vector3.RIGHT*.17,Vector3(1.96,.29,1.96),HULL,true,AXLE)
	_part(center-Vector3.RIGHT*.33,Vector3(1.74,.07,1.74),PLATE,true,AXLE)
	_part(center-Vector3.RIGHT*.38,Vector3(1.52,.07,1.52),INK,true,AXLE)
	for j in 12:
		var angle:=TAU*j/12.
		var radial:=Vector3(0.,cos(angle),sin(angle))
		_part(center-Vector3.RIGHT*.43+radial*.62,Vector3(.06,.069,.235),ICE if j%3 else STRIPE,false,Vector3(angle,0.,0.))
	for j in 3: _part(center-Vector3.RIGHT*.48,Vector3(.11,.094,.92),PLATE,false,Vector3(j*PI/3.,0.,0.))
	_part(center-Vector3.RIGHT*.56,Vector3(.32,.08,.32),STRIPE,true,AXLE)
	for j in 5:
		var d:float=[2.09,1.95,1.81,1.64,1.52][j]
		_part(center+Vector3.RIGHT*(j*.041),Vector3(d,.085,d),[INK,IVORY,STRIPE,PLATE,INK][j],true,AXLE)
	for i in 32:
		var a:=TAU*i/32.
		var r:=Vector3(0.,cos(a),sin(a))
		_part(center+r*.92+Vector3.RIGHT*.132,Vector3(.069,.092,.069),HULL,true,AXLE)
		if i%4!=0: _part(Vector3(.24,0.,0.)+r*.705,Vector3(.038,.054,.116),MINT,false,Vector3(a,0.,0.),collar)
		if i%8==0: _part(center+r*.83+Vector3.RIGHT*.18,Vector3(.21,.32,.16),HULL,false,Vector3(a,0.,0.))
	for s in [-1,1]:
		_box(5.84,2.77,-1.22+s*1.17,.09,.91,.085,STRIPE)
		for y in [2.32,3.22]: _box(5.65,y,-1.22+s*1.17,.44,.09,.15,PLATE)
	_part(EVA.ANCHOR,Vector3(.19,.28,.19),GOLD,true,AXLE)
	build_drone()

func build_drone():
	if not drone.get_parent():
		for node in [plug,collar,harness]: add_child(node)
		add_child(drone)
		add_child(beacon)
	# Open cradle; leave the transported player's view clear.
	for s in [-1,1]:
		_part(Vector3(.04,-.29,s*.56),Vector3(.89,.22,.21),STRIPE,false,Vector3.ZERO,drone)
		_part(Vector3(.06,-.29,s*.56),Vector3(.63,.24,.23),IVORY,false,Vector3.ZERO,drone)
		_part(Vector3(.04,-.15,s*.56),Vector3(.5,.05,.12),ICE,false,Vector3.ZERO,drone)
	_part(Vector3(.02,-.38,0.),Vector3(.36,.14,1.13),HULL,false,Vector3.ZERO,drone)
	for i in 6:
		var a:=TAU*i/6.
		_part(Vector3(0.,.26*cos(a),.26*sin(a)),Vector3(.095,.085,.19),GOLD,false,Vector3(a,0.,0.),beacon)

func sync(m:Dictionary,team:Dictionary,dt:float):
	harness.visible=not m.suit
	plug.visible=not m.cable
	for i in latches.size():
		var open:bool=m.suit if i<2 else m.cable
		var side:=1. if i%2==0 else -1.
		latches[i].rotation.x=move_toward(latches[i].rotation.x,side*(1.55 if open else .91),dt*2.6)
	collar.rotation.x+=dt*.32
	update_drone(team,dt)

func update_drone(team:Dictionary,dt:float):
	var target:=EVA.target(team)
	drone.visible=not target.is_empty() and target.probe!=Vector3.ZERO
	beacon.visible=drone.visible and not target.towed
	if drone.visible:
		drone.position=target.probe
		beacon.position=target.probe
		beacon.rotation.x+=dt*2.
