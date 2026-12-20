extends "res://scenes/flight/flight.gd"
## Repeatable helm view before, during and after a cruise-speed impact.
var frames:=0

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	interact(uid)
	members[uid].pos=HELM
	interact(uid)
	for n in 275: _step_helm()
	assert(pilot==uid and breach<0)

func _step_helm():
	commands[uid]=[Vector2.ZERO,0.,0.,false,false,0.,Time.get_ticks_msec()]
	simulate(1./60.)

func _process(dt:float):
	frames+=1
	if frames>30: _step_helm()
	super(dt)
	if frames==105: assert(breach==0 and pilot==0)
