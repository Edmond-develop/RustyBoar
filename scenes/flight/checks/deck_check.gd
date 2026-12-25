extends "res://scenes/flight/flight.gd"
## Walk the companionway and operate the same targets used by the network host.
func _exercise(seconds:float,axis:=Vector2.ZERO,button:=0):
	for i in roundi(seconds*60.):
		commands[uid]=[axis,yaw,pitch,false,button==1,0.,Time.get_ticks_msec(),button==2]
		simulate(1./60.)

func _look(j:int):
	var target:Vector3=systems.POINT[j]-members[uid].pos-Vector3.UP*1.66
	yaw=atan2(-target.x,-target.z)
	pitch=asin(target.normalized().y)
	assert(systems.aim(members[uid].pos,target.normalized())==j)

func _click(j:int):
	_look(j)
	_service_press(uid,yaw,pitch)

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	var m:Dictionary=members[uid]
	var s:Dictionary=systems.state
	m.pos=systems.POINTS[0]+Vector3.RIGHT*.91
	interact(uid)
	assert(s.held.has(uid) and s.stock.count(0.)==7)
	interact(uid)
	assert(not s.held.has(uid) and s.stock.count(0.)==8)
	interact(uid)
	m.pos=Vector3(0,.04,1.21)
	yaw=0.
	_exercise(.5,Vector2.DOWN)
	assert(m.pos.z<1.7 and not below(m))
	interact(uid)
	_exercise(1.)
	assert(s.gate==1. and not below(m))
	_exercise(1.05,Vector2.DOWN)
	_exercise(.3)
	var mid:Vector3=m.pos
	assert(mid.y<-.9 and mid.y> -2.6)
	systems.toggle_gate({1:m,2:{"step":0,"pos":Vector3(0,.04,1.)}})
	_exercise(.4)
	assert(s.open and mid==m.pos)
	_exercise(1.17,Vector2.DOWN)
	_exercise(.2)
	assert(is_equal_approx(m.pos.y,systems.LEVEL) and m.pos.z>5.5)
	systems.toggle_gate({1:m})
	assert(s.open)
	var foot:Vector3=m.pos
	systems.impact(0,true,1)
	systems.impact(2)
	assert(systems.faults()==3)
	systems.press(m.pos,(systems.POINT[0]-m.pos-Vector3.UP*1.66).normalized())
	assert(s.stage[0]==systems.TRIPPED)
	_exercise(1.36,Vector2.LEFT)
	_exercise(.2)
	_click(2)
	assert(s.stage[0]==systems.TRIPPED)
	_click(0)
	_click(1)
	assert(s.stage[0]==systems.ISOLATED and s.penalty>0.)
	_click(2)
	assert(s.stage[0]==systems.EMPTY)
	systems.press(m.pos,(systems.POINT[2]-m.pos-Vector3.UP*1.66).normalized(),1234)
	assert(s.stage[0]==systems.EMPTY)
	_click(2)
	_click(0)
	_exercise(1.)
	assert(not systems.down(0) and s.held.is_empty() and s.stock[0]>0.)
	yaw=0.
	_exercise(2.72,Vector2.RIGHT)
	_exercise(.2)
	_look(4)
	_exercise(3.75,Vector2.ZERO,1)
	_exercise(.1)
	assert(s.temp<s.goal-3. and s.stage[1]==systems.TRIPPED)
	_exercise((s.goal-s.temp)/17.,Vector2.ZERO,2)
	_exercise(1.9)
	assert(not systems.down(1))
	yaw=0.
	_exercise(1.36,Vector2.LEFT)
	_exercise(.2)
	assert(m.pos.distance_to(foot)<.1)
	_look(5)
	_exercise(1.4,Vector2.ZERO,1)
	assert(s.rpm==0. and s.stage[2]==systems.ALIGN)
	if systems.aligned(): _exercise(.5,Vector2.ZERO,2)
	_click(6)
	assert(s.stage[2]==systems.ALIGN)
	_look(5)
	var delta:float=wrapf(s.phase_goal*TAU/100.-s.angle,-PI,PI)
	_exercise(absf(delta)/.93,Vector2.ZERO,1 if delta>0. else 2)
	_click(6)
	_exercise(2.3)
	assert(systems.faults()==0 and s.rpm==1. and s.remaining==0. and s.blast==0.)
	yaw=0.
	_exercise(2.45,Vector2.UP)
	_exercise(.2)
	assert(not below(m) and systems.at_gate(m.pos))
	interact(uid)
	_exercise(.9)
	assert(s.gate==0.)
	systems.heat(12.,true)
	assert(systems.down(1))
	var temp:float=s.temp
	m.pos=Vector3(2.675,systems.LEVEL,5.87)
	_look(4)
	commands[uid]=[Vector2.ZERO,yaw,pitch,false,true,0.,Time.get_ticks_msec()-500,false]
	systems.tick(.5,members,commands)
	assert(s.temp==temp)
	s.remaining=.06
	_exercise(.1)
	assert(s.blast>0. and s.remaining==0.)
	print("PASS rack, stairs, isolation, module ownership, cooling, rotor phase, climb, stale command, meltdown")
	get_tree().quit()
