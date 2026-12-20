extends "res://scenes/flight/flight.gd"
## Offline visual regression: run this scene alone. One viewpoint per 45 frames.
var shot:=0
var frames:=0

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	interact(uid)
	_pose(Vector3(0,.04,4.52),PI)

func _pose(pos:Vector3,angle:=0.):
	members[uid].pos=pos
	members[uid].vel=Vector3.ZERO
	_view_pos=pos
	yaw=angle
	_refresh=0.

func _wait(seconds:float,hold:=false,axis:=Vector2.ZERO):
	for n in roundi(seconds*60.):
		commands[uid]=[axis,0.,0.,false,hold,0.,Time.get_ticks_msec()]
		simulate(1./60.)

func _at(i:int):
	_pose(Vector3(systems.X[i],systems.LEVEL,-2.14))

func _process(dt:float):
	super(dt)
	frames+=1
	if frames%45!=0 or shot>=7: return
	shot+=1
	match shot:
		1:
			interact(uid)
			assert(systems.below(members[uid].pos))
		2:
			# The rear bulkhead blocks sideways travel. Walk through both hatches instead.
			_wait(2.4,false,Vector2.LEFT)
			assert(members[uid].pos.x> -6.5)
			_wait(1.38,false,Vector2.UP)
			_wait(5.,false,Vector2.RIGHT)
			_wait(1.,false,Vector2.UP)
			assert(systems.station(members[uid].pos)==systems.WORK)
			_wait(.81,false,Vector2.DOWN)
			_wait(7.,false,Vector2.LEFT)
			_wait(1.,false,Vector2.UP)
			assert(systems.station(members[uid].pos)==4)
			interact(uid)
			_at(5)
			interact(uid)
			assert(systems.state.clamps==3)
			_pose(Vector3(-12,systems.LEVEL,1.35))
		3:
			_at(3)
			interact(uid)
			_wait(1.5)
			_pose(Vector3(12,systems.LEVEL,.8))
		4:
			_wait(2.)
			assert(systems.state.kits==2)
			_pose(Vector3(0,systems.LEVEL,5.))
			interact(uid)
			assert(not systems.below(members[uid].pos))
			_pose(HELM)
			interact(uid)
			_wait(6.)
			assert(breach==0 and systems.down(0) and systems.state.kits==2)
			_pose(Vector3(0,.04,5.))
			interact(uid)
		5:
			_at(0)
			interact(uid)
			_wait(2.2)
			interact(uid)
			_wait(2.2)
			assert(systems.state.stage[0]==systems.TUNE)
			interact(uid)
			_wait(.5,true)
			_wait(.1)
			assert(systems.state.retry[0])
			interact(uid)
			_wait(2.55,true)
		6:
			_wait(2.2)
			assert(not systems.down(0) and breach==0)
			systems.impact(1)
			systems.impact(2)
			assert(systems.faults()==2 and systems.state.kits==0)
			for i in [1,2]:
				_at(i)
				interact(uid)
				_at(3)
				interact(uid)
				_wait(4.2)
				_at(i)
				interact(uid)
				_wait(2.1)
			_at(1)
			interact(uid)
			_wait(3.,true)
			_wait(2.1)
			assert(not systems.down(1))
			_at(2)
			for n in 80:
				if absf(systems.state.value[2]-.5)<.02: break
				_wait(.05)
		7:
			interact(uid)
			_wait(2.2)
			assert(not systems.faults())
			_pose(Vector3(0,systems.LEVEL,3.),PI)
