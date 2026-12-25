extends "res://scenes/flight/flight.gd"
## Host regression: the airlock and all four combinations of suit and tether.
const FRIEND:=42

func _run(seconds:float,winch:=false,warm:=false):
	for n in roundi(seconds*60.):
		commands[uid]=[Vector2.ZERO,0.,0.,false,false,0.,Time.get_ticks_msec(),false,false,false]
		commands[FRIEND]=[Vector2.ZERO,-PI*.5,-.29,false,warm,0.,Time.get_ticks_msec(),false,winch,false]
		simulate(1./60.)

func _walk(direction:Vector2):
	for tick in 60:
		commands[uid]=[direction,0.,0.,false,false,0.,Time.get_ticks_msec(),false,false,false]
		simulate(1./60.)
	_run(.5)

func _enter():
	interact(uid)
	assert(not occupant and chamber.open)
	_run(.45)
	_walk(Vector2.RIGHT)
	assert(members[uid].pos.x>3.1 and chamber.lift==0. and not occupant)

func _around_ship(m:Dictionary):
	m.pos=EXIT
	m.vel=Vector3.ZERO
	for direction in [Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
		for tick in (200 if direction==Vector3.LEFT else (230 if direction==Vector3.BACK else 170)):
			EVA.advance(m,direction,false,1./60.,true)
	assert(m.pos.x< -6.34 and m.pos.z> -6. and not m.route.is_empty())
	for tick in 600:
		EVA.advance(m,Vector3.ZERO,true,1./60.,true)
		for box:AABB in EVA.DOCKED_BOUNDS: assert(not box.has_point(m.pos))
	assert(m.pos.distance_to(EXIT)<.02 and m.route.is_empty())
	for tick in 800: EVA.advance(m,Vector3.RIGHT,false,1./60.,true)
	assert(m.pos.x>60. and EVA.length_used(m)<=TETHER+.001)
	print("TETHER_OK")

func _leave_chamber(m:Dictionary,suited:bool):
	assert(not occupant and chamber.owner==uid and not chamber.open and chamber.lift==0.)
	assert(m.pos.is_equal_approx(EVA.INSIDE) and not m.frozen and not m.cable)
	assert(m.step==(1 if suited else 0) and m.suit==suited)
	_walk(Vector2.LEFT)
	assert(is_equal_approx(m.pos.x,3.06) and chamber.lift==0.)
	interact(uid)
	assert(chamber.open and chamber.back)
	_run(.5)
	assert(is_equal_approx(m.pos.x,3.06) and chamber.lift==1.)
	_walk(Vector2.LEFT)
	assert(m.pos.x<2.31 and not chamber.owner and m.suit==suited)
	if suited:
		m.pos=RACK
		interact(uid)
		assert(not m.suit and m.step==0)

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	var m:Dictionary=members[uid]
	var helper:Dictionary=m.duplicate(true)
	members[FRIEND]=helper
	helper.pos=HELM
	m.pos=LOCK
	_walk(Vector2.RIGHT)
	assert(m.pos.x<=2.31)
	_enter()
	m.yaw=PI*.5
	interact(uid)
	_run(.45)
	_walk(Vector2.LEFT)
	assert(not chamber.owner and m.pos.x<2.31)
	print("WALK_OK")
	for flags in 4:
		var suited:=bool(flags&1)
		var secured:=bool(flags&2)
		m.pos=RACK
		if suited: interact(uid)
		m.pos=LOCK
		if secured:
			airlock(uid,EVA.STOW)
			_run(1.12)
		_enter()
		interact(uid)
		assert(occupant==uid)
		_run(5.7)
		assert(m.step==3 and m.suit==suited and m.cable==secured)
		assert((m.cold==0.)==suited)
		if secured:
			if flags==3: _around_ship(m)
			m.pos=EXIT
			m.vel=Vector3.ZERO
			interact(uid)
		else:
			var start:Vector3=m.pos
			for i in 90:
				commands[uid]=[Vector2.ONE,1.,1.,true,true,1.,Time.get_ticks_msec(),true,true,true]
				simulate(1./60.)
			assert(m.lost and not m.reel and m.vel.is_equal_approx(EVA.DRIFT))
			assert(m.pos.distance_to(start+1.5*EVA.DRIFT)<.001)
			helper.pos=LOCK
			airlock(FRIEND,EVA.RESCUE)
		_run(5.7)
		_leave_chamber(m,suited)
		print("EXIT_OK ",flags)
	helper.pos=LOCK
	for secured in [true,false]:
		m.pos=LOCK
		if secured:
			airlock(uid,EVA.STOW)
			_run(1.12)
		airlock(uid,EVA.LEAVE)
		_run(3.35)
		assert(not m.frozen and m.cold==0.)
		_run(9.99)
		assert(not m.frozen)
		_run(.02)
		assert(m.frozen and m.cold==1. and m.lost!=secured)
		var before:Vector3=m.pos
		for i in 120:
			commands[uid]=[Vector2.ONE,1.,1.,true,true,1.,Time.get_ticks_msec(),true,true,true]
			simulate(1./60.)
		interact(uid)
		assert(not occupant and not m.reel and not m.fix and m.frozen)
		if secured:
			assert(m.pos.distance_to(EXIT)>2. and m.pos.distance_to(ANCHOR)<=TETHER+.001)
			_run(3.,true)
		else:
			assert(m.pos.distance_to(before)>1. and m.vel.is_equal_approx(EVA.DRIFT))
			airlock(FRIEND,EVA.RESCUE)
		_run(16.)
		assert(patient()==uid and m.frozen and not m.cable and not m.lost)
		interact(uid)
		interact(FRIEND)
		assert(m.frozen)
		_run(2.,false,true)
		assert(m.thaw>.5 and m.thaw<1.)
		_run(2.,false,true)
		assert(m.frozen and m.thaw==1.)
		interact(FRIEND)
		assert(not m.frozen and m.cold==0. and not patient())
		print("THAW_OK tether=",secured)
	m.pos=RACK
	interact(uid)
	m.pos=LOCK
	_enter()
	interact(uid)
	_run(17.)
	assert(m.step==3 and not m.cable and m.suit and m.cold==0. and not m.frozen)
	members.erase(FRIEND)
	var solo_start:Vector3=m.pos
	_run(70.)
	assert(m.lost and m.step==3 and m.pos.x>solo_start.x+40.)
	print("DRIFT_OK")
	print("AIRLOCK_OK")
	get_tree().quit()
