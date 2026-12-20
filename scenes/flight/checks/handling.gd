extends "res://scenes/flight/flight.gd"
## Offline helm checks. Exercise real controls, then show neutral evasive burn.
var frames:=0

func _ready():
	super()
	preloading=true
	set_physics_process(false)
	_check_contacts()
	interact(uid)
	members[uid].pos=HELM
	interact(uid)
	for action in ["move_forward","move_back","move_left","move_right"]:
		var start:=offset
		Input.action_press(action)
		var axis:=_steering()
		Input.action_release(action)
		for k in 18: _fly(1./60.,axis,false,0.)
		var expected:Vector2={"move_forward":Vector2.DOWN,"move_back":Vector2.UP,"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT}[action]
		assert((offset-start).dot(expected)>4.)
		for k in 20: _fly(1./60.,Vector2.ZERO,false,0.)
		assert(drift.length()<.001)
	assert(offset.length()<.01)
	_fly(.4,Vector2.ZERO,true,0.)
	assert(speed==0.)
	_fly(.5,Vector2.ZERO,false,-1.)
	assert(speed==-14.)
	while distance<100. and pilot: _fly(1./60.,Vector2.ZERO,false,0.)
	assert(pilot==uid and forecast(2.).index==0)

func _check_contacts():
	var belt:=Belt.new()
	belt.setup([Vector4(0,0,20,5)])
	var rock:=belt.bodies[0]
	rock.attitude=Basis.IDENTITY
	rock.spin=Vector3.ZERO
	var incoming:=Vector3(0,0,52)
	# Both endpoints are clear. A sweep must still catch the nose.
	var hit:=belt.sweep(Vector3.ZERO,incoming,1.)
	assert(hit.index==0 and hit.time>0. and hit.time<.25)
	assert(belt.sweep(Vector3.ZERO,-incoming,1.).index<0)
	assert(belt.sweep(Vector3(16,0,0),incoming,1.).index<0)
	var side:=Vector3(7,0,0)
	var slow:=incoming*.26
	hit=belt.sweep(side,slow,1.)
	assert(hit.index==0)
	belt.resolve(hit,side,slow)
	assert(not rock.broken and rock.spin.length()>.001)
	assert((hit.outgoing+rock.velocity*rock.mass).distance_to(slow)<.001)
	var energy:=hit.outgoing.length_squared()+rock.mass*(rock.velocity.length_squared()+.4*rock.radius*rock.radius*rock.spin.length_squared())
	assert(energy<=slow.length_squared()+.001)
	assert(Belt.contact_time(Vector3(0,0,1),Vector3.RIGHT,1.)==INF)

func _process(dt:float):
	frames+=1
	if frames==15: _dash(uid,Vector2.ZERO)
	if frames>=15: simulate(1./60.)
	if frames==35:
		assert(absf(offset.length()-DASH_RANGE)<.02 and drift.length()<.01)
		assert(dash_cooldown>0. and forecast(1.2).index<0)
	if frames==170: assert(pilot==uid and breach<0 and distance>165.)
	if frames==180: _graze_setup()
	if warning_at>0. and _glide>0.:
		assert(absf(field.bodies[0].epoch-warning_at)<1./60.)
		warning_at=0.
	if frames==225:
		assert(warning_at==0.)
		assert(pilot==uid and breach<0 and speed>24.)
		assert(not field.bodies[0].broken and field.bodies[0].velocity.x<-.1)
	super(dt)

# Coast out of a left strafe with the port pod just clipping the tip of a
# rubble pile. Compare the radar warning to actual time of contact.
var warning_at:=0.

func _graze_setup():
	var rock:=field.bodies[0]
	rock.attitude=Basis.IDENTITY
	rock.spin=Vector3.ZERO
	rock.velocity=Vector3.ZERO
	# Eight steps to rest, seven of them with nonzero lateral travel.
	drift=Vector2.LEFT*(STABILIZE*8./60.)
	offset=Vector2(14.+STABILIZE*28./3600.,0.)
	rock.origin=Vector3(14.-8.35-rock.radius+.16,-.37-.09*rock.radius,distance+9.)
	var warning:=forecast(1.)
	assert(warning.index==0)
	warning_at=field.clock+warning.time
