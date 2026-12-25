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
		if working and breach>=0:
			var to:=target_point()-Vector3(members[uid].pos)-Vector3.UP*.14
			var angles:=Basis.looking_at(to).get_euler()
			yaw=angles.y
			pitch=angles.x
		commands[uid]=[Vector2.ZERO,yaw,pitch,false,false,float(boost),Time.get_ticks_msec(),working]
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
			airlock(uid,EVA.STOW)
			_drive(1.1)
			airlock(uid,EVA.LEAVE)
			_drive(5.7)
			assert(members[uid].step==3)
		47: _pose(Vector3(9.7,.96,-3.15),PI*.5,-.05)
		90: _pose(Vector3(7.65,.45,-5.62),PI*.5,-.06)
		135:
			var before:=repair
			commands[uid]=[Vector2.ZERO,0.,0.,false,true,0.,Time.get_ticks_msec(),true]
			simulate(1./60.)
			assert(repair==before)
			_drive(4.,true)
			assert(repair>before and repair<REPAIR_TIME)
		158:
			var held:=repair
			_drive(.5)
			assert(held==repair)
		180:
			_drive(22.,true)
			assert(breach<0 and damage.sealed==1 and systems.faults()==2)
		225:
			_check_precision()
			print("IMPACT_OK")
			get_tree().quit()

func _check_precision():
	var m:Dictionary=members[uid]
	for pass_index in 8:
		var g:=pass_index%4
		var side:=1. if pass_index<4 else -1.
		for i in 3:
			# Each hull test starts with fresh engineering circuits and its own alarm timer.
			systems.state.stage.fill(systems.ONLINE)
			var hit:=Belt.Hit.new()
			hit.index=0
			hit.point=Vector3(side,-.3,[5.,0.,-5.][i])
			hit.normal=Vector3.LEFT*side
			hit.load_speed=[11.,24.,38.,49.][g]
			hit.closing=hit.load_speed+1.
			_damage_ship(hit)
			assert(breach==i and damage.grade==g)
			m.vel=Vector3.ZERO
			assert(signf(target_point().x)==side)
			_pose(patch(i)+Vector3.RIGHT*1.72*side,PI*.5*side,0.)
			var last:=target_point()
			for tick in 600:
				var previous:=repair
				_drive(1./60.,true)
				assert(repair>previous)
				if breach<0: break
				var next:=target_point()
				assert(next.z>last.z and next.distance_to(last)<.03)
				last=next
			assert(breach==-1 and repair==REPAIR_TIME)
			assert(damage.sealed & (1<<repair_slot(i)))
			print("REPAIR_OK ",side," ",g," ",i)
