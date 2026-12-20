extends "res://scenes/flight/flight.gd"
## Offline regression scene: helm, EVA overview, close inspection, work and seal.
var frames:=0

func _pose(p:Vector3,angle:float,tilt:float):
	members[uid].pos=p
	_view_pos=p
	yaw=angle
	pitch=tilt
	_refresh=0.

func _drive(seconds:float,working:=false,boost:=false):
	for n in roundi(60.*seconds):
		commands[uid]=[Vector2.ZERO,yaw,pitch,false,working,float(boost),Time.get_ticks_msec()]
		simulate(1./60.)

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	interact(uid)
	_pose(HELM,0.,0.)
	interact(uid)
	_drive(4.,false,true)
	assert(breach==0 and pilot==0)

func _process(dt:float):
	super(dt)
	frames+=1
	match frames:
		2: _pose(HELM,0.,-.23)
		45:
			_pose(RACK,0.,0.)
			interact(uid)
			_pose(LOCK,0.,0.)
			interact(uid)
			_drive(1.1)
			airlock(uid,EVA.LEAVE)
			assert(members[uid].step==3)
		47: _pose(Vector3(9.7,.96,-3.15),PI*.5,-.05)
		90: _pose(Vector3(7.65,.45,-5.62),PI*.5,-.06)
		135: _drive(5.5,true)
		158:
			_drive(10.1,true)
			assert(damage.loose in [0,2,3,5] and breach==0 and damage.sealed==0)
			assert(damage.reseat>0. and damage.reseat<1.)
			var held:float=damage.reseat
			_drive(.5)
			assert(damage.reseat==held)
		171:
			_drive(1.35,true)
			assert(damage.loose<0 and breach==0 and not damage.warped)
		180:
			_drive(20.,true)
			assert(breach<0 and damage.sealed==1 and systems.faults()==2)
		225:
			_pose(EXIT,0.,0.)
			interact(uid)
			_pose(Vector3(0.,.04,5.),0.,0.)
			interact(uid)
		270:
			for i in [0,1]:
				_pose(Vector3(systems.X[i],systems.LEVEL,-2.14),0.,0.)
				interact(uid)
			_drive(3.2)
			assert(systems.state.stage[0]==systems.DIAGNOSE)
			_pose(Vector3(0.,systems.LEVEL,-2.14),0.,0.)
		315:
			interact(uid)
			assert(systems.state.retry[0])
			for i in systems.state.blown: systems.use(uid,members[uid].pos,true)
			interact(uid)
			assert(systems.state.stage[0]==systems.EMPTY)
			_pose(Vector3(systems.X[1],systems.LEVEL,-2.14),0.,0.)
			interact(uid)
			interact(uid)
			assert(systems.state.retry[1])
		360:
			for i in 3:
				systems.use(uid,members[uid].pos,true)
				interact(uid)
			assert(systems.state.stage[1]==systems.EMPTY)
			systems.impact(2,true,5)
			_pose(Vector3(systems.X[2],systems.LEVEL,-2.14),0.,0.)
			interact(uid)
			_drive(4.2)
			interact(uid)
			assert(systems.state.retry[2])
		405:
			for i in range(12-systems.state.teeth): systems.use(uid,members[uid].pos,true)
			interact(uid)
			assert(systems.state.stage[2]==systems.EMPTY)
			_check_precision()

func _check_precision():
	breach=1
	repair=REPAIR_TIME*.16
	var m:Dictionary=members[uid]
	m.step=3
	_pose(patch(1)+Vector3.RIGHT*1.72,PI*.5,0.)
	var start:=repair
	commands[uid]=[Vector2.ZERO,0.,0.,false,false,0.,Time.get_ticks_msec(),true]
	simulate(1./60.)
	assert(repair==start)
	for n in 60:
		var to:=Hatch.origin(1)+Hatch.target(damage.grade,repair/REPAIR_TIME)-Vector3(m.pos)-Vector3.UP*.14
		var angles:=Basis.looking_at(to).get_euler()
		commands[uid]=[Vector2.ZERO,angles.y,angles.x,false,false,0.,Time.get_ticks_msec(),true]
		simulate(1./60.)
	assert(m.trip and repair>start+1.6)
	_drive(1.6)
	assert(not m.trip and m.heat==0.)
