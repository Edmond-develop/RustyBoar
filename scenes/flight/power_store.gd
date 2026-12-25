extends "res://scenes/flight/fixtures.gd"
## Battery rack, aft bulkhead and workshop bench. Local +X faces the aisle.
var cells:Array[Node3D]=[]
var carried:Dictionary={}
var count:Label3D
var last_stock:=[]
var last_held:={}
var ship

func _label(text:String,pos:Vector3,yaw:float,unit:float,tint:=Color("c3e8fa"))->Label3D:
	var label:=Label3D.new()
	label.text=text
	label.font_size=42
	label.outline_size=0
	label.modulate=tint
	label.position=pos
	label.rotation.y=yaw
	label.pixel_size=unit
	add_child(label)
	return label

func build(f):
	ship=f
	for i in 6:
		mats[i].metallic=.48
		mats[i].roughness=.38
		mats[i].albedo_color=Color(["30333c","101419","59616a","c4c6c7","df7626","95532a"][i])
	for i in range(6,10): mats[i].emission_energy_multiplier=.87
	_box(-3.65,1.56,2.74,.22,2.04,2.04,INK)
	for j in 3:
		_box(-3.41,1.56,1.76+j*.98,.296,2.02,.067,PLATE)
		_box(-3.25,1.56,1.76+j*.98,.029,1.87,.046,HULL)
	for side in [-1,1]:
		var z:float=2.74+side*.49
		for h in [.58,1.51,2.52]:
			_box(-3.403,h,z,.375,.084,.89,PLATE)
			_box(-3.208,h,z,.026,.057,.864,HULL)
			_box(-3.299,h-.059,z,.053,.019,.72,GOLD)
		for y in [1.32,1.735]:
			_box(-3.43,y,z,.287,.241,.88,HULL)
			_box(-3.267,y,z,.067,.149,.761,INK)
			for k in 9:
				_box(-3.228,y,z-.32+k*.08,.028,.068 if k%3 else .039,.033,MINT if k%4 else ICE)
		_box(-3.434,3.012,z,.193,.385,.954,HULL)
		_box(-3.327,3.012,z,.043,.309,.881,INK)
		for k in 3:
			_box(-3.296,3.015,z-.303+k*.121,.014,.196,.091,PLATE)
			for t in 4: _box(-3.282,2.955+t*.041,z-.303+k*.121,.021,.022,.059,ICE if t<3 else MINT)
	for i in 8:
		var z:=2.74+((i%4)-1.5)*.49
		var h:=2.148 if i<4 else .914
		_box(-3.492,h,z,.116,.485,.398,PLATE)
		_box(-3.416,h,z,.038,.397,.302,INK)
		for k in [-1,1]:
			_part(Vector3(-3.39,h+k*.094,z),Vector3(.059,.071,.059),COPPER,true,Vector3(0,0,PI*.5))
		var cell:=_pack()
		add_child(cell)
		cell.position=Vector3(-3.317,h,z)
		cells.append(cell)
	_box(-3.32,2.807,2.74,.19,.117,2.05,INK)
	_label("АВАРИЙНЫЙ ЗАПАС    /    ЭНЕРГОБЛОКИ",Vector3(-3.213,2.807,2.74),PI*.5,.00184)
	count=_label("08",Vector3(-3.286,3.01,2.128),PI*.5,.0039)
	_label("DC   48 V",Vector3(-3.286,3.01,3.11),PI*.5,.0019)
	_bulkhead()
	_batch()

func _pack()->Node3D:
	var pack:=Node3D.new()
	var parts:=[[0.,0.,.32,.42,.355,COPPER],[.091,0.,.169,.375,.393,STRIPE],
		[.174,0.,.044,.349,.279,PLATE],[.199,0.,.019,.289,.227,INK],
		[.212,0.,.012,.202,.101,HULL],[.223,.106,.017,.024,.046,ICE]]
	for row in parts:
		_part(Vector3(row[0],row[1],0.),Vector3(row[2],row[3],row[4]),row[5],false,Vector3.ZERO,pack)
	for s in [-1,1]:
		_part(Vector3(.147,s*.179,0.),Vector3(.097,.066,.31),PLATE,false,Vector3.ZERO,pack)
		_part(Vector3(.214,0.,s*.148),Vector3(.045,.327,.023),IVORY,false,Vector3.ZERO,pack)
		for t in [-1,1]:
			_part(Vector3(.154,t*.157,s*.157),Vector3(.099,.092,.057),STRIPE,false,Vector3(t*s*.78,0,0),pack)
	for i in 5:
		_part(Vector3(.223,-.071+i*.032,0.),Vector3(.014,.019,.067),MINT if i<4 else ICE,false,Vector3.ZERO,pack)
	return pack

func _bulkhead():
	# Raised split door, equipment bench and a ship schematic on the aft wall.
	for s in [-1,1]:
		_box(s*1.60,4.533,3.023,.18,.242,6.11,HULL)
		_box(s*1.60,4.403,3.023,.081,.052,6.112,PLATE)
		_box(s*1.59,4.369,3.023,.017,.025,5.938,IVORY)
	for side in [-1,1]:
		_box(side*2.311,1.51,8.339,2.1,2.491,.153,HULL)
		_box(side*2.311,1.541,8.246,1.971,2.289,.071,INK)
		_box(side*2.311,.951,8.116,2.101,.106,.443,PLATE)
		_box(side*2.311,.871,8.071,2.012,.071,.348,HULL)
		_box(side*2.311,2.586,8.112,1.166,.053,.084,IVORY)
		for i in 3:
			_box(side*2.31+i*.572-.572,.59,8.138,.538,.42,.141,PLATE)
			_box(side*2.31+i*.572-.572,.68,8.052,.24,.055,.052,INK)
	for i in 9:
		var x:=1.52+.187*i
		_box(x,2.012,8.174,.042,.521,.058,PLATE)
		_box(x,1.831,8.145,.088,.225+(i%3)*.06,.062,STRIPE if i%3==0 else HULL)
		_box(x,2.276,8.138,.118,.074,.068,PLATE)
	for x in [1.839,2.735]:
		_box(x,1.312,8.105,.803,.486,.075,PLATE)
		_box(x,1.312,8.052,.749,.428,.035,INK)
		for i in 5:
			_box(x,1.189+i*.056,8.028,.31+.19*sin(i*8.),.016,.016,ICE if i%3 else MINT)
	_box(-2.31,1.792,8.155,1.878,1.173,.094,PLATE)
	_box(-2.31,1.792,8.095,1.797,1.101,.037,INK)
	var scan:=MeshInstance3D.new()
	scan.mesh=QuadMesh.new()
	scan.mesh.size=Vector2(1.47,.949)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://assets/expedition/courier_scan.svg")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	scan.material_override=mat
	scan.rotation.y=PI
	scan.position=Vector3(-2.31,1.79,8.056)
	add_child(scan)
	for z in [1.22,3.35,5.48]:
		_box(0.,4.561,z,3.54,.272,.211,HULL)
		_box(0.,4.416,z,3.49,.044,.126,PLATE)
		for side in [-1,1]:
			_box(side*1.416,4.408,z,.143,.051,.157,INK)
			_box(side*1.416,4.375,z,.071,.019,.033,IVORY)

func sync():
	var s:Dictionary=ship.systems.state
	if s.stock.count(0.)!=last_stock.count(0.) or last_held!=s.held:
		for i in 8: cells[i].visible=s.stock[i]==0.
		count.text="%02d"%s.stock.count(0.)
		last_stock=s.stock.duplicate()
	if last_held!=s.held:
		for id in carried.keys():
			if s.held.has(id): continue
			if is_instance_valid(carried[id]): carried[id].queue_free()
			carried.erase(id)
		for id in s.held:
			if carried.has(id) or not ship.actors.has(id): continue
			var pack:=_pack()
			if id==ship.uid:
				ship.cam.add_child(pack)
				pack.position=Vector3(.365,-.268,-.493)
				pack.rotation=Vector3(-.2,-1.23,.16)
				pack.scale=Vector3.ONE*.475
			else:
				ship.actors[id].visual.add_child(pack)
				pack.position=Vector3(.39,.857,-.25)
			carried[id]=pack
		if last_held.has(ship.uid)!=s.held.has(ship.uid):
			preload("res://scripts/sfx.gd").play(self,ship.cam.position,"latch",-5.)
		last_held=s.held.duplicate()
	if carried.has(ship.uid):
		var m:Dictionary=ship.members[ship.uid]
		carried[ship.uid].visible=m.step!=3 and ship.pilot!=ship.uid and not ship.terminal
