extends RefCounted
## Host simulation. step tracks the launch checklist, never equipment ownership.
const TETHER:=12.
const ANCHOR:=Vector3(5.68,2.38,-1.25)
const EXIT:=Vector3(6.86,2.,-2.26)
const LOCK:=Vector3(3.12,0.,4.51)
const RACK:=Vector3(3.1,0.,2.56)
const WINCH:=Vector3(3.29,1.05,4.51)
const BOARD_RANGE:=1.62
const EXPOSURE:=12.
const PROPELLANT:=30.
# Camera clearance around the pressure hull and both outboard nacelles.
const BOUNDS:=[AABB(Vector3(-6.34,-3.,-11.8),Vector3(12.68,9.8,22.3)),
	AABB(Vector3(5.,-.6,-.91),Vector3(3.72,4.24,11.8)),
	AABB(Vector3(-8.72,-.6,-.91),Vector3(3.72,4.24,11.8))]
enum { LEAVE, STOW, RESCUE }

static func prepare(m:Dictionary):
	m.quick=false
	m.suit=false
	m.cable=false
	m.gas=PROPELLANT
	m.cold=0.
	m.probe=Vector3.ZERO
	m.towed=false

static func at_rack(p:Vector3)->bool:
	return p.z<3.54 and p.distance_to(RACK)<1.76

static func at_lock(p:Vector3)->bool:
	return p.x>=1.64 and p.z>=3.54 and p.distance_to(LOCK)<1.56

static func board(m:Dictionary):
	m.lost=false
	m.quick=false
	m.step=0
	m.pos=Vector3(1.76,.04,4.03)
	m.vel=Vector3.ZERO
	m.fix=false
	m.probe=Vector3.ZERO
	m.towed=false

static func leave(m:Dictionary):
	m.quick=true
	m.step=3
	m.pos=EXIT
	m.vel=Vector3.ZERO if m.cable else Vector3(.66,.09,-.18)

static func station(m:Dictionary,stow:bool,can_leave:bool):
	if at_rack(m.pos):
		if not m.suit and not stow: m.gas=PROPELLANT
		m.suit=not stow
		m.step=0 if stow else 1
	elif at_lock(m.pos):
		if stow:
			m.cable=false
			if m.step==2: m.step=1
		elif m.step==2 and can_leave:
			leave(m)
		else:
			m.cable=true
			if m.step==1: m.step=2

static func lost(m:Dictionary)->bool:
	return m.lost or (not m.suit and m.cold>=1.) or (m.suit and not m.cable and m.gas<=0.)

static func target(team:Dictionary)->Dictionary:
	var pick:Dictionary={}
	for m in team.values():
		if m.step!=3: continue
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
	if m.pos.distance_to(EXIT)<.12: board(m)

static func advance(m:Dictionary,desired:Vector3,brake:bool,dt:float):
	if not m.suit: m.cold=minf(1.,m.cold+dt/EXPOSURE)
	if m.probe!=Vector3.ZERO:
		_capture(m,dt)
		if m.towed or m.step!=3: return
	var p:Vector3=m.pos
	var v:Vector3=m.vel
	var power:float=1. if m.suit else .46*(1.-m.cold)
	if m.cable and brake:
		# Manual reel still works when the courier's actuators freeze.
		v=(p.move_toward(EXIT,dt*4.6)-p)/dt
	elif not lost(m):
		if m.cable:
			v=v.move_toward(desired*3.2*power,dt*6.4*power)
		elif brake or not desired.is_zero_approx():
			var next:=v.move_toward(Vector3.ZERO if brake else desired*4.8*power,dt*6.4*power)
			if m.suit: m.gas=maxf(0.,m.gas-next.distance_to(v))
			v=next
	# Free flight conserves momentum, including beyond the cable radius.
	if not m.cable and lost(m) and v.length()<.24: v=Vector3(.32,.08,-.13)
	# Resolve only the incoming component. A free courier can approach from any side.
	for axis in 3:
		var prev:=p[axis]
		p[axis]+=v[axis]*dt
		for box:AABB in BOUNDS:
			if not box.has_point(p): continue
			if prev<=box.position[axis] and v[axis]>0.:
				p[axis]=box.position[axis]-.001
			elif prev>=box.end[axis] and v[axis]<0.:
				p[axis]=box.end[axis]+.001
			else: continue
			v[axis]*=-.34
	if m.cable:
		p=p.clamp(Vector3(6.34,-2.85,-7.),Vector3(15.,7.,-.91))
		var arm:=p-ANCHOR
		var stretch:=arm.length()-(TETHER-.74)
		if stretch>0.:
			var n:=arm.normalized()
			v-=n*(stretch*21.+maxf(0.,v.dot(n))*4.3)*dt
		if arm.length()>TETHER:
			var normal:=arm.normalized()
			p=ANCHOR+normal*TETHER
			v-=normal*maxf(0.,normal.dot(v))
	m.pos=p
	m.vel=v
