extends "res://scenes/flight/flight.gd"
## Repeatable player camera views of the service bay and its exterior.
var frames:=0

func _ready():
	super()
	preloading=true
	_regression()

func _physics_process(_dt:float):
	_actions()

func _coast(seconds:float,brake:=false):
	for n in roundi(seconds*60.):
		commands[uid]=[Vector2.ZERO,0.,0.,brake,false,0.,Time.get_ticks_msec()]
		simulate(1./60.)

func _regression():
	var m:Dictionary=members[uid]
	airlock(uid,EVA.LEAVE)
	assert(m.step==0)
	_pose(LOCK,0.,0.)
	pilot=42
	airlock(uid,EVA.LEAVE)
	assert(m.step==0)
	pilot=0
	# Four independent loadouts. Cycling the hatch never takes either item.
	for flags in 4:
		var suited:=bool(flags&1)
		var attached:=bool(flags&2)
		_pose(RACK,0.,0.)
		if suited: interact(uid)
		_pose(LOCK,0.,0.)
		if attached:
			interact(uid)
			_coast(1.1)
		airlock(uid,EVA.LEAVE)
		assert(m.step==3 and m.suit==suited and m.cable==attached)
		_coast(.2)
		assert((m.cold==0.)==suited)
		interact(uid)
		assert(m.step==0 and m.suit==suited and m.cable==attached)
		airlock(uid,EVA.STOW)
		assert(not m.cable and m.suit==suited)
		_pose(RACK,0.,0.)
		airlock(uid,EVA.STOW)
		assert(not m.suit)
		_coast(.3)
	_pose(LOCK,0.,0.)
	airlock(uid,EVA.LEAVE)
	m.vel=Vector3(1.,-1.,0.)
	_coast(65.)
	var before:Vector3=m.pos
	assert(EVA.lost(m) and not below(m) and before.y< -40.)
	airlock(uid,EVA.RESCUE)
	_coast(5.,true)
	assert(m.probe==Vector3.ZERO and m.pos.distance_to(before)>6. and m.step==3)
	# Second host-side crew record: distant commands fail, local dispatch succeeds.
	members[42]=m.duplicate(true)
	members[42].step=0
	members[42].pos=HELM
	members[42].vel=Vector3.ZERO
	airlock(42,EVA.RESCUE)
	assert(m.probe==Vector3.ZERO)
	members[42].pos=LOCK
	airlock(42,EVA.RESCUE)
	_coast(9.)
	assert(m.towed and m.step==3)
	_coast(16.)
	assert(m.step==0 and not m.towed and m.cold==0.)
	members.erase(42)
	_pose(LOCK,0.,0.)
	interact(uid)
	airlock(uid,EVA.LEAVE)
	m.pos=EXIT+Vector3.RIGHT*6.
	_coast(14.)
	assert(EVA.lost(m) and m.pos.distance_to(EXIT)>5.)
	_coast(2.,true)
	assert(m.pos.distance_to(EXIT)<.1)
	interact(uid)
	assert(m.cable)
	airlock(uid,EVA.STOW)
	_coast(3.)

func _pose(p:Vector3,angle:float,tilt:float):
	members[uid].pos=p
	_view_pos=p
	yaw=angle
	pitch=tilt
	_refresh=0.

func _process(dt:float):
	frames+=1
	match frames:
		1: _pose(Vector3(-.25,.04,3.54),-PI*.5,.015)
		46: _pose(Vector3(1.98,.04,4.35),-PI*.5,.12)
		91: airlock(uid,EVA.LEAVE)
		92: _pose(Vector3(10.,1.4,-3.3),PI*.5,0.)
		136: _pose(EXIT,PI*.5,-.05)
		181:
			_coast(14.)
			assert(EVA.lost(members[uid]))
			_pose(members[uid].pos,PI*.5,-.08)
		226:
			EVA.launch(members)
			_coast(.8)
			assert(members[uid].towed)
		271:
			_coast(3.)
			assert(members[uid].step==0)
	super(dt)
