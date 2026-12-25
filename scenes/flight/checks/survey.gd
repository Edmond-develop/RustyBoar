extends "res://scenes/flight/flight.gd"
## Repeatable survey from a parked helm. Use the normal chart and camera actions.
func _ready():
	super()
	preloading=true
	interact(uid)
	members[uid].pos=HELM
	interact(uid)
	distance=43.
	navigate(42,Nav.MENU)
	assert(not nav.active())
	navigate(uid,Nav.MENU)
	navigate(uid,0)
	_fly(.1,Vector2.ZERO,true,0.)
	assert(nav.state.u==0.)
	for i in Nav.NAMES.size():
		if i!=0:
			navigate(uid,Nav.MENU)
			navigate(uid,i)
		for k in 800: _fly(1./60.,Vector2.ZERO,false,0.)
		assert(nav.state.u==1. and nav.state.focus==i)
		var start:Vector3=nav.state.pos
		_fly(PI/1.31,Vector2.RIGHT,true)
		for k in 100: _fly(1./60.,Vector2.ZERO,true)
		var heading:Vector3=-Basis(nav.state.att).z
		assert(heading.dot(Nav.CENTERS[i].normalized())<-.999)
		_fly(1.,Vector2.ZERO,false,1.)
		assert((Vector3(nav.state.pos)-start).dot(heading)>80.)
	navigate(uid,Nav.RETURN)
	for k in 450:
		if nav.away(): _fly(1./60.,Vector2.ZERO,false,0.)
	assert(not nav.away() and nav.state.pos.is_zero_approx() and distance==43.)
	navigate(uid,Nav.MENU)
	print("PASS sector steering")

func _physics_process(_dt:float):
	_actions()
	if nav.away(): _fly(.32,_steering(),Input.is_action_pressed("sprint"),Input.get_axis("quiet","jump"))
