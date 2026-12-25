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
	_check_gravity()
	_check_free_flight()
	while distance<100. and pilot: _fly(1./60.,Vector2.ZERO,false,0.)
	assert(pilot==uid and forecast(2.).index==0)

func _check_gravity():
	var mate:Dictionary=members[uid].duplicate(true)
	members[42]=mate
	mate.pos=RACK
	toggle_gravity(42)
	assert(gravity)
	mate.pos=HELM+Vector3.RIGHT
	toggle_gravity(42)
	assert(not gravity)
	for i in 96: simulate(1./60.)
	assert(mate.lift>.5 and members[uid].lift>.23 and pilot==uid)
	toggle_gravity(uid)
	for i in 42: simulate(1./60.)
	assert(gravity and mate.lift==0. and members[uid].lift==0.)
	members.erase(42)
	distance=0.
	speed=0.
	field.clock=0.
	print("PASS cabin and pilot gravity")

func _check_free_flight():
	var mouse:=InputEventMouseMotion.new()
	mouse.screen_relative=Vector2(450.,300.)
	_mouse_motion(mouse)
	_fly(.4,Vector2.ZERO,true)
	assert(attitude==Basis.IDENTITY)
	for action in ["move_forward","move_back","move_left","move_right"]:
		Input.action_press(action)
		var axis:=_steering()
		Input.action_release(action)
		var expected:Vector3={"move_forward":Vector3.UP,"move_back":Vector3.DOWN,"move_left":Vector3.LEFT,"move_right":Vector3.RIGHT}[action]
		_fly(.1,axis,true)
		var initial:=rates.length()
		_fly(.55,axis,true)
		assert(rates.length()>initial and attitude.z.dot(expected)>.46)
		assert(flight_position().is_zero_approx())
		var heading:=attitude.z
		_fly(1.6,Vector2.ZERO,true)
		assert(rates.is_zero_approx() and heading.dot(expected)<attitude.z.dot(expected))
		attitude=Basis.IDENTITY
	_fly(1.2,Vector2.RIGHT,true)
	_fly(1.6,Vector2.ZERO,true)
	assert(attitude.z.dot(Vector3.RIGHT)>.999)
	_fly(2.,Vector2.ZERO,false)
	assert(offset.x>35. and absf(distance)<.15)
	_fly(.6,Vector2.ZERO,true)
	_fly(1.38,Vector2.UP,true)
	_fly(1.6,Vector2.ZERO,true)
	_fly(2.,Vector2.ZERO,false)
	assert(offset.y>35. and attitude.z.y>.999)
	_fly(4.1,Vector2.ZERO,true,0.,1.)
	assert(attitude.z.y>.999 and is_equal_approx(attitude.determinant(),1.))
	_fly(1.6,Vector2.ZERO,true)
	attitude=Basis(Vector3.UP,PI)
	_fly(1.,Vector2.ZERO,false)
	assert(distance< -10.)
	print("PASS mouse ignored, WASD steering, angular inertia and roll")
	# Approach on the far side. Crossing the old Z threshold must not land.
	offset=Vector2.ZERO
	distance=PLANET.z+LAND_RADIUS+AIR_DEPTH
	speed=28.
	drift=Vector2.ZERO
	_fly(7.,Vector2.ZERO,false)
	assert(entrance<0. and pilot==uid and air_depth()>.54 and speed<28.)
	_fly(.43,Vector2.RIGHT,false)
	assert(offset.x<0. and attitude.z.x<-.2)
	_fly(.43,Vector2.LEFT,false)
	_fly(6.,Vector2.ZERO,false)
	assert(entrance==0. and pilot==0)
	entrance=-1.
	offset=Vector2.ZERO
	distance=0.
	field.clock=0.
	attitude=Basis.IDENTITY
	members[uid].pos=HELM
	interact(uid)
	for outward:Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var strikes:=0
		for h in range(880,1500,40):
			var pos:=PLANET+outward*h
			var frame:=Basis.looking_at(outward,Vector3.LEFT if absf(outward.y)>.9 else Vector3.UP)
			if field.sweep(pos,-outward*40.,1.,0.,-1,frame).index>=0: strikes+=1
		print("Belt contacts ",outward," ",strikes)
		assert(strikes>0)
	print("PASS free flight, far side entry, atmosphere steering, all six bearings")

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
	# The current outboard wing tips extend to nearly 12 m on each side.
	assert(belt.sweep(Vector3(16,0,0),incoming,1.).index==0)
	assert(belt.sweep(Vector3(18,0,0),incoming,1.).index<0)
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
	if frames==170:
		assert(pilot==uid and breach<0 and distance>165.)
	if frames==180: _graze_setup()
	if warning_at>0. and _glide>0.:
		assert(absf(field.bodies[0].epoch-warning_at)<1./60.)
		warning_at=0.
	if frames==225:
		assert(warning_at==0.)
		assert(pilot==uid and breach<0 and speed>24.)
		assert(not field.bodies[0].broken and field.bodies[0].velocity.x<-.1)
		print("PASS radar and dash")
	super(dt)

# Coast out of a left strafe with the port wing tip just clipping the tip of a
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
	rock.origin=Vector3(14.-11.98-rock.radius+.08,-1.72-.09*rock.radius,distance+6.)
	var warning:=forecast(1.)
	assert(warning.index==0)
	warning_at=field.clock+warning.time
