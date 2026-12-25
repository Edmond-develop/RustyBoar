extends RefCounted
## Flight coordinates: +Z along the route, metres and seconds. Each rock's
## surface and contact shape are built from the same set of overlapping lobes.
const SHAPES:=[
	[Vector4(0,0,0,.91),Vector4(.38,.09,0,.62),Vector4(-.44,-.16,0,.61)],
	[Vector4(-.44,0,0,.63),Vector4(.01,.06,0,.65),Vector4(.56,-.1,0,.56)],
	[Vector4(-.36,0,0,.74),Vector4(.56,.04,0,.54),Vector4(.18,-.21,0,.41)],
	[Vector4(0,.27,0,.72),Vector4(-.45,-.28,0,.57),Vector4(.44,-.22,0,.6)],
	[Vector4(0,0,0,.75),Vector4(.56,0,0,.42),Vector4(-.62,.02,0,.46),Vector4(-.25,.51,0,.41)],
	[Vector4(-.33,.06,0,.8),Vector4(.34,-.1,0,.66),Vector4(.78,-.2,0,.32)]
]
# Scaled mass relative to the courier, restitution and fracture speed.
# Rounded rubble piles shed their binding at cruise speed, unlike the
# denser angular and metallic bodies that usually survive a direct hit.
const DENSITY:=[.74,.8,.53,1.3,.62,1.65]
const BOUNCE:=[.15,.17,.1,.32,.13,.4]
const FRACTURE:=[23.,37.,22.,58.,26.,68.]
# Nose, shoulders, pressure hull and both outboard engine pods.
const HULL:=[
	# Sloping prow, wing roots, tips and tail fins in flight coordinates.
	Vector4(0,-2.16,10.19,1.58),Vector4(-2.87,-2.16,9.52,1.57),Vector4(2.87,-2.16,9.52,1.57),
	Vector4(0,2.93,7.77,2.11),Vector4(-3.23,2.51,6.65,1.67),Vector4(3.23,2.51,6.65,1.67),
	Vector4(-7.31,-2.44,5.49,1.18),Vector4(7.31,-2.44,5.49,1.18),
	Vector4(-9.04,-1.72,-5.88,1.54),Vector4(9.04,-1.72,-5.88,1.54),
	Vector4(-10.85,-1.72,-7.77,1.13),Vector4(10.85,-1.72,-7.77,1.13),
	Vector4(-6.79,3.41,-8.12,1.46),Vector4(6.79,3.41,-8.12,1.46),
	Vector4(0,0,3.6,3.25),Vector4(-2.25,0,3.5,3.),Vector4(2.25,0,3.5,3.),
	Vector4(0,0,0,3.1),Vector4(-2.25,0,0,3.),Vector4(2.25,0,0,3.),
	Vector4(0,0,-3.,3.1),Vector4(-2.25,0,-3.,3.),Vector4(2.25,0,-3.,3.),
	Vector4(0,0,-5.7,3.1),Vector4(-2.25,0,-5.7,3.),Vector4(2.25,0,-5.7,3.),
	# Ventral engine room below the aft deck.
	Vector4(-2.,-2.,-3.72,2.13),Vector4(2.,-2.,-3.72,2.13),
	Vector4(-2.,-2.,-6.73,2.13),Vector4(2.,-2.,-6.73,2.13),
	Vector4(0.,-2.,-5.31,2.13),
	Vector4(-6.7,-.37,-1.6,1.65),Vector4(6.7,-.37,-1.6,1.65),
	Vector4(-6.7,-.37,-5.,1.65),Vector4(6.7,-.37,-5.,1.65),
	Vector4(-6.7,-.37,-8.4,1.65),Vector4(6.7,-.37,-8.4,1.65)]

class Rock:
	var kind:int
	var radius:float
	var mass:float
	var origin:Vector3
	var attitude:Basis
	var spin:Vector3
	var velocity:=Vector3.ZERO
	var epoch:=0.
	var broken:=false

	func center(t:float)->Vector3:
		return origin+velocity*(t-epoch)

	func rotation_at(t:float)->Basis:
		if spin.is_zero_approx(): return attitude
		return Basis(spin.normalized(),spin.length()*(t-epoch))*attitude

	func reset_motion(t:float,v:Vector3,w:Vector3,split:bool):
		origin=center(t)
		attitude=rotation_at(t).orthonormalized()
		epoch=t
		velocity=v
		spin=w
		broken=split

class Hit:
	var index:=-1
	var time:=INF
	var normal:Vector3
	var point:Vector3
	var depth:float
	var closing:float
	var load_speed:float
	var outgoing:Vector3

var bodies:Array[Rock]=[]
var clock:=0.
# Static debris is indexed once. Impacted rocks have free trajectories.
const CELL:=128.
var grid:Dictionary={}
var moving:Dictionary={}

static func surround(course:Array[Vector4],centre:Vector3):
	# Equal area sampling, independently rotated at each altitude. No polar holes.
	var rng:=RandomNumberGenerator.new()
	rng.seed=4517
	for layer in 9:
		var radius:=891.+layer*89.+maxi(0,layer-6)*94.
		var spacing:=55. if layer<7 else 122.
		var count:=roundi(4.*PI*radius*radius/(spacing*spacing))
		var frame:=Basis.from_euler(Vector3(rng.randf(),rng.randf(),rng.randf())*TAU)
		for j in count:
			var y:=1.-(2.*j+1.)/count
			var r:=sqrt(1.-y*y)
			var a:=j*2.39996323
			var point:=centre+frame*Vector3(r*cos(a),y,r*sin(a))*rng.randf_range(radius-25.,radius+25.)
			# The original departure clusters already occupy this small patch.
			if point.z<1230. and Vector2(point.x,point.y).length()<49.: continue
			course.append(Vector4(point.x,point.y,point.z,rng.randf_range(7.,14.)))

func nearby(p:Vector3,r:float)->Array[int]:
	var low:=Vector3i(((p-Vector3.ONE*r)/CELL).floor())
	var high:=Vector3i(((p+Vector3.ONE*r)/CELL).floor())
	var ids:Array[int]=[]
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			for z in range(low.z,high.z+1):
				var key:=Vector3i(x,y,z)
				if grid.has(key): ids.append_array(grid[key])
	for i in moving:
		if not ids.has(i): ids.append(i)
	return ids


func setup(course:Array):
	clock=0.
	bodies.clear()
	grid.clear()
	moving.clear()
	var rng:=RandomNumberGenerator.new()
	rng.seed=7391
	for i in course.size():
		var s:Vector4=course[i]
		var body:=Rock.new()
		# Stagger the pattern between clusters, including their central obstacles.
		body.kind=posmod(i+floori(s.z/151.),SHAPES.size())
		body.radius=s.w
		body.mass=DENSITY[body.kind]*pow(s.w/3.2,3.)
		body.origin=Vector3(s.x,s.y,s.z)
		body.attitude=Basis.from_euler(Vector3(rng.randf(),rng.randf(),rng.randf())*TAU)
		body.spin=(Vector3(rng.randf(),rng.randf(),rng.randf())-Vector3.ONE*.5).normalized()*rng.randf_range(.32,1.35)/s.w
		bodies.append(body)
		var cell:=Vector3i((body.origin/CELL).floor())
		if not grid.has(cell): grid[cell]=[]
		grid[cell].append(i)

# First entering root, in seconds. Tangent and separating pairs never stick.
static func contact_time(p:Vector3,v:Vector3,r:float)->float:
	var b:=p.dot(v)
	if b>=0.: return INF
	var c:=p.length_squared()-r*r
	if c<=0.: return 0.
	var disc:=b*b-v.length_squared()*c
	if disc<=0.: return INF
	return c/(sqrt(disc)-b)

# Sweep each hull station against moving lobes. During a physics substep the
# chord between the two rotating endpoints approximates their short arc.
func sweep(start:Vector3,v:Vector3,dt:float,delay:=0.,only:=-1,attitude:=Basis.IDENTITY)->Hit:
	var hit:=Hit.new()
	var t:=clock+delay
	var ids:=nearby(start,36.+v.length()*dt)
	if only>=0: ids.assign([only])
	for i in ids:
		var rock:=bodies[i]
		if rock.broken: continue
		var rel:=start-rock.center(t)
		var rv:=v-rock.velocity
		var reach:=14.8+rock.radius*1.2
		if absf(rel.z)>reach+absf(rv.z)*dt: continue
		var closest:=clampf(-rel.dot(rv)/maxf(rv.length_squared(),.000001),0.,dt)
		if (rel+rv*closest).length_squared()>reach*reach: continue
		var a:=rock.rotation_at(t)
		var b:=rock.rotation_at(t+dt)
		for ball:Vector4 in SHAPES[rock.kind]:
			var local:=Vector3(ball.x,ball.y,ball.z)*rock.radius
			var arm:=a*local
			var velocity:=rv-(b*local-arm)/dt
			for section:Vector4 in HULL:
				var mount:=attitude*Vector3(section.x,section.y,section.z)
				var p:=rel+mount-arm
				var r:=section.w+ball.w*rock.radius
				var u:=contact_time(p,velocity,r)
				if u>dt or u>=hit.time: continue
				hit.index=i
				hit.time=u
				hit.normal=(p+velocity*u).normalized()
				hit.point=mount-hit.normal*section.w
				hit.depth=maxf(0.,r-p.length())
	return hit

# Unit ship mass, attitude held by thrusters. Rock receives equal/opposite
# impulse and torque. Coulomb friction cannot reverse tangential motion.
func resolve(hit:Hit,start:Vector3,v:Vector3):
	moving[hit.index]=true
	var rock:=bodies[hit.index]
	var t:=clock+hit.time
	var arm:=start+v*hit.time+hit.point-rock.center(t)
	var relative:=v-rock.velocity-rock.spin.cross(arm)
	var n:=hit.normal
	var inv_mass:=1.+1./rock.mass
	var inv_inertia:=2.5/(rock.mass*rock.radius*rock.radius)
	hit.closing=maxf(0.,-relative.dot(n))
	var effective:=1./(inv_mass+arm.cross(n).length_squared()*inv_inertia)
	hit.load_speed=hit.closing*sqrt(effective)
	var split:bool=hit.load_speed>=FRACTURE[rock.kind]
	var rebound:float=hit.closing*(1.04 if split else 1.+BOUNCE[rock.kind])
	var normal_impulse:=rebound*effective
	var impulse:=n*normal_impulse
	# The normal impulse alone spins an off-centre body. Solve friction in
	# the resulting slip direction, compensating its normal component too.
	var slip:=(relative+arm.cross(impulse).cross(arm)*inv_inertia).slide(n)
	if slip.length_squared()>.0001:
		var tangent:=slip.normalized()
		var lever:=arm.cross(tangent)
		var coupling:=lever.dot(arm.cross(n))*inv_inertia*effective
		var friction:=slip.length()/(inv_mass+lever.length_squared()*inv_inertia-coupling*coupling/effective)
		friction=minf(friction,.24*normal_impulse/(1.-.24*coupling))
		impulse+=(n*coupling-tangent)*friction
	hit.outgoing=v+impulse
	rock.reset_motion(t,rock.velocity-impulse/rock.mass,rock.spin-arm.cross(impulse)*inv_inertia,split)
