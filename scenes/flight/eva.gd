extends RefCounted
## Host simulation. step tracks the launch checklist, never equipment ownership.
const TETHER:=60.
const ANCHOR:=Vector3(5.68,1.886,-3.19)
const EXIT:=Vector3(6.86,2.,-2.26)
const LOCK:=Vector3(2.14,.04,-2.26)
const RECOVERY:=Vector3(3.78,.125,-2.26)
const WARM_TIME:=3.5
const RACK:=Vector3(3.1,0.,2.56)
const WINCH:=Vector3(4.31,1.886,-3.136)
const BOARD_RANGE:=1.62
const EXPOSURE:=10.
const DRIFT:=Vector3(.62,.035,-.09)
const INSIDE:=Vector3(3.78,.21,-2.26)
# Camera clearance around the pressure hull and both outboard nacelles.
const BOUNDS:=[AABB(Vector3(-3.55,-.56,10.48),Vector3(7.1,4.96,5.55)),AABB(Vector3(-4.77,-4.65,1.35),Vector3(9.54,4.,7.88)),
	AABB(Vector3(-6.34,-3.,-11.8),Vector3(12.68,9.8,22.3)),
	AABB(Vector3(5.,-.6,-.91),Vector3(3.72,4.24,11.8)),
	AABB(Vector3(-8.72,-.6,-.91),Vector3(3.72,4.24,11.8)),
	# Forward stabilisers and outboard wing tips of the SAR shell.
	AABB(Vector3(5.85,-.91,-6.32),Vector3(2.84,.62,1.77)),
	AABB(Vector3(-8.69,-.91,-6.32),Vector3(2.84,.62,1.77)),
	AABB(Vector3(8.67,-.38,6.43),Vector3(3.21,.86,2.81)),
	AABB(Vector3(-11.88,-.38,6.43),Vector3(3.21,.86,2.81))]
# The two support rails stay after launch. The cockpit and pods leave with the tug.
const RAILS:=[
	AABB(Vector3(6.32,3.04,-5.64),Vector3(1.82,.48,.34)),
	AABB(Vector3(6.32,3.04,-4.28),Vector3(1.82,.48,.34))]
const DOCKED_BOUNDS:=BOUNDS+RAILS+[
	AABB(Vector3(6.34,3.67,-6.49),Vector3(2.29,1.42,4.27)),
	AABB(Vector3(6.62,4.93,-5.93),Vector3(1.86,1.28,2.1)),
	AABB(Vector3(6.34,3.73,-5.83),Vector3(2.91,1.13,2.94)),
	AABB(Vector3(8.99,3.9,-4.67),Vector3(.58,.88,.93))]
const EMPTY_BOUNDS:=BOUNDS+RAILS
enum { LEAVE, STOW, RESCUE }

static func prepare(m:Dictionary):
	m.suit=false
	m.cable=false
	m.route=[]
	m.cold=0.
	m.frozen=false
	m.thaw=0.
	m.warming=false
	m.probe=Vector3.ZERO
	m.towed=false

static func at_rack(p:Vector3)->bool:
	return p.z<3.54 and p.distance_to(RACK)<1.76

static func at_lock(p:Vector3)->bool:
	return p.x>=1. and p.y>=0. and absf(p.z-LOCK.z)<1.08 and p.x<=4.3 and p.y<.5

static func station(m:Dictionary,stow:bool):
	if at_rack(m.pos):
		m.suit=not stow
		m.step=2 if m.cable else (1 if m.suit else 0)

static func expose(m:Dictionary,dt:float):
	if m.suit or m.frozen: return
	m.cold=minf(1.,m.cold+dt/EXPOSURE)
	if m.cold>=.999999:
		m.cold=1.
		m.frozen=true
		m.lost=not m.cable
		m.fix=false
		m.boost=0.
		m.reel=false
		if not m.cable and m.vel.length()<.24: m.vel=Vector3(.48,.08,-.13)

static func lost(m:Dictionary)->bool:
	return m.lost or (not m.suit and m.cold>=1.)

static func target(team:Dictionary)->Dictionary:
	var pick:Dictionary={}
	for m in team.values():
		if m.step!=3 or (m.frozen and m.cable): continue
		if m.probe!=Vector3.ZERO: return m
		if pick.is_empty() or (lost(m) and not lost(pick)) or (lost(m)==lost(pick) and m.pos.distance_to(EXIT)>pick.pos.distance_to(EXIT)): pick=m
	return pick

static func launch(team:Dictionary):
	var m:=target(team)
	if not m.is_empty() and m.probe==Vector3.ZERO: m.probe=EXIT

static func _capture(m:Dictionary,dt:float):
	# Only another crew member at the ship can dispatch a retrieval unit.
	if not m.towed:
		m.probe=m.probe.move_toward(m.pos,dt*16.)
		if m.probe.distance_to(m.pos)>.45: return
		m.towed=true
	m.pos=m.pos.move_toward(EXIT,dt*9.)
	m.probe=m.pos
	m.vel=m.pos.direction_to(EXIT)*9.
	if m.pos.distance_to(EXIT)<.12: m.vel=Vector3.ZERO

# Keep only the bends where the straight line to the exit would cut the hull.
static func _clear(a:Vector3,b:Vector3,docked:bool)->bool:
	for box:AABB in (DOCKED_BOUNDS if docked else EMPTY_BOUNDS):
		if box.intersects_segment(a,b)!=null: return false
	return true

static func reel_point(m:Dictionary)->Vector3:
	while not m.route.is_empty() and m.pos.distance_to(m.route.back())<.015:
		m.route.pop_back()
	return EXIT if m.route.is_empty() else m.route.back()

static func _paid_out(route:Array)->float:
	var length:=ANCHOR.distance_to(EXIT)
	var last:=EXIT
	for corner:Vector3 in route:
		length+=last.distance_to(corner)
		last=corner
	return length

static func length_used(m:Dictionary)->float:
	var last:Vector3=EXIT if m.route.is_empty() else m.route.back()
	return _paid_out(m.route)+last.distance_to(m.pos)

static func _bend(m:Dictionary,p:Vector3,docked:bool)->Vector3:
	var route:Array=m.route
	if not route.is_empty() and _clear(EXIT,p,docked):
		route.clear()
		return EXIT
	while not route.is_empty():
		var previous:Vector3=EXIT if route.size()==1 else route[-2]
		if not _clear(previous,p,docked): break
		route.pop_back()
	var last:Vector3=EXIT if route.is_empty() else route.back()
	if not _clear(last,p,docked) and not last.is_equal_approx(m.pos):
		route.append(m.pos)
		last=m.pos
	return last

static func advance(m:Dictionary,desired:Vector3,brake:bool,dt:float,docked:=false):
	if m.probe!=Vector3.ZERO:
		_capture(m,dt)
		if m.towed or m.step!=3: return
	var p:Vector3=m.pos
	var v:Vector3=m.vel
	var power:float=1. if m.suit else .46*(1.-m.cold)
	if m.cable and brake and not m.frozen:
		v=(p.move_toward(reel_point(m),dt*6.5)-p)/dt
	elif m.cable and not lost(m):
		v=v.move_toward(desired*5.2*power,dt*6.4*power)
	elif not m.cable and v.is_zero_approx():
		v=DRIFT
	# Resolve only the incoming component. A free courier can approach from any side.
	for axis in 3:
		var prev:=p[axis]
		p[axis]+=v[axis]*dt
		for box:AABB in (DOCKED_BOUNDS if docked else EMPTY_BOUNDS):
			if not box.has_point(p): continue
			if prev<=box.position[axis] and v[axis]>0.:
				p[axis]=box.position[axis]-.001
			elif prev>=box.end[axis] and v[axis]<0.:
				p[axis]=box.end[axis]+.001
			else: continue
			v[axis]*=-.34
	if m.cable:
		var anchor:=_bend(m,p,docked)
		var remaining:=maxf(0.,TETHER-_paid_out(m.route))
		var arm:=p-anchor
		var stretch:=arm.length()-(remaining-.74)
		if stretch>0.:
			var n:=arm.normalized()
			v-=n*(stretch*21.+maxf(0.,v.dot(n))*4.3)*dt
		if arm.length()>remaining:
			var normal:=arm.normalized()
			p=anchor+normal*remaining
			v-=normal*maxf(0.,normal.dot(v))
	m.pos=p
	m.vel=v
