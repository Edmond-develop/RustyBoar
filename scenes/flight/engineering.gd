extends Node3D
## Metres in the ship frame. The master advances the gate and all service operations.
const LEVEL:=-3.76
const TOP:=2.08
const FOOT:=5.41
const THRESHOLD:=1.68
const GATE_Z:=1.98
const FLOOR:=.04
const NAMES:=["Электросеть","Охлаждение","Двигатель"]
enum { BUS, COOLANT, DRIVE }
enum { ONLINE, TRIPPED, ISOLATED, EMPTY, FITTED, ALIGN, TEST }
enum { BREAKER, FUSE_A, FUSE_B, FUSE_C, WHEEL, ROTOR, START }
const POINT:=[
	Vector3(-2.675,LEVEL+.832,7.32),
	Vector3(-2.22,LEVEL+1.51,7.42),Vector3(-2.675,LEVEL+1.51,7.42),Vector3(-3.13,LEVEL+1.51,7.42),
	Vector3(2.675,LEVEL+1.14,7.13),Vector3(0.,LEVEL+1.357,7.78),Vector3(0.,LEVEL+.52,7.53)]
const RADIUS:=[.224,.204,.204,.204,.44,.74,.177]
var state:={"stage":[ONLINE,ONLINE,ONLINE],"fuse":0,"temp":44.,"goal":44.,"rpm":1.,"angle":0.,
	"phase_goal":50,"remaining":0.,"blast":0.,"penalty":0.,"held":{},"stock":[0.,0.,0.,0.,0.,0.,0.,0.],
	"open":false,"gate":0.,"test":[0.,0.,0.],"load":0.}

static func below(p:Vector3)->bool:
	return p.y<0. or (p.y<FLOOR and absf(p.x)<1.07 and TOP<p.z and p.z<FOOT)

static func on_steps(p:Vector3)->bool:
	return p.y>LEVEL+.001 and (below(p) or (absf(p.x)<1.07 and p.z>THRESHOLD and p.z<=TOP))

static func at_gate(p:Vector3)->bool:
	return absf(p.x)<1.36 and p.z>=.52 and p.z<=TOP and not below(p)

func toggle_gate(team:Dictionary):
	if state.open:
		for m in team.values():
			if m.step!=3 and (below(m.pos) or on_steps(m.pos)): return
	state.open=not state.open

# A continuous slope follows the step nosings. Enter only at the two landings.
func walk(p:Vector3,delta:Vector3,clipped:bool)->Vector3:
	var q:=p+delta
	if p.y<=LEVEL+.001:
		q=q.clamp(Vector3(-3.28,LEVEL,3.55),Vector3(3.28,LEVEL,6.56))
		if q.z<FOOT and absf(q.x)<1.46:
			if p.z>=FOOT-.001 and absf(q.x)<.97:
				return slope(q)
			if absf(p.x)>=1.459: q.x=signf(p.x)*1.46
			else: q.z=FOOT
		return q
	if below(p) or (p.z<=TOP and absf(p.x)<1.03 and q.z>THRESHOLD and absf(q.x)<1.04 and state.gate>=.98 and not clipped):
		q.x=clampf(q.x,-.954,.954)
		return slope(q)
	# Upper guard rails, rear coaming and the existing cabinets.
	q=q.clamp(Vector3(-3.64,FLOOR,-3.49),Vector3(3.74,FLOOR,preload("res://scenes/flight/stern.gd").FRONT))
	for box in [Rect2(-3.2,7.43,2.04,1.11),Rect2(1.16,7.43,2.04,1.11),Rect2(-1.43,THRESHOLD,2.86,5.84-THRESHOLD),Rect2(-4.2,-2.05,1.36,3.48),
			Rect2(3.09,-.55,1.5,7.8),Rect2(2.31,-4.,2.8,3.43),Rect2(-4.2,1.31,1.23,6.41)]:
		if not box.has_point(Vector2(q.x,q.z)): continue
		if p.x<=box.position.x or p.x>=box.end.x: q.x=p.x
		else: q.z=p.z
	return q

static func slope(p:Vector3)->Vector3:
	p.y=lerpf(FLOOR,LEVEL,clampf((p.z-TOP)/(FOOT-TOP),0.,1.))
	return p

func down(i:int)->bool:
	return state.stage[i]!=ONLINE

func faults()->int:
	return 3-state.stage.count(ONLINE)

func summary()->String:
	if faults()>1: return "Машинный отсек   /   %d"%faults()
	for i in 3:
		if down(i): return NAMES[i]
	return "Норма"

func impact(sector:int,severe:=false,load_index:=0,critical:=false):
	if state.blast>0.: return
	if faults()==0: state.remaining=150. if critical else (120. if severe else 90.)
	for j in (3 if critical else (2 if severe else 1)):
		for n in 3:
			var i:=(sector+n)%3
			if down(i): continue
			state.stage[i]=TRIPPED
			state.test[i]=0.
			match i:
				BUS: state.fuse=load_index%3
				COOLANT:
					state.goal=36.+float(load_index%4)*4.
					state.temp=94.
				DRIVE:
					state.rpm=.64
					state.phase_goal=20+5*(load_index%13)
			break

func heat(dt:float,boost:bool):
	if down(COOLANT): return
	state.load=clampf(state.load+dt*(.085 if boost else -.105),0.,1.)
	state.temp=state.goal+state.load*46.
	if state.load>=1.: impact(COOLANT,false,2)

static func aim(p:Vector3,view:Vector3,lift:=0.)->int:
	if p.y>LEVEL+.01 or p.z<5.12: return -1
	var eye:=p+Vector3.UP*(1.66+lift)
	var best:=-1
	var error:=1.
	for j in POINT.size():
		var ray:Vector3=POINT[j]-eye
		if ray.length()>2.57 or view.dot(ray)<=0.: continue
		var d:=view.cross(ray).length()/float(RADIUS[j])
		if d<error:
			best=j
			error=d
	return best

func phase()->float:
	return fposmod(state.angle,TAU)*100./TAU

func aligned()->bool:
	return absf(phase()-state.phase_goal)<=2.5

func timecode()->String:
	var seconds:=ceili(state.remaining)
	return "%02d:%02d"%[floori(seconds/60.),seconds%60]

# Upper rack. Each slot is either charged, held by one player, or recharging.
func exchange(id:int,pos:Vector3):
	if pos.y<FLOOR-.001 or pos.distance_to(Vector3(-3.48,FLOOR,2.74))>=1.53: return
	if state.held.has(id):
		state.stock[state.held[id]]=0.
		state.held.erase(id)
		return
	var slot:int=state.stock.find(0.)
	if slot>=0:
		state.held[id]=slot
		state.stock[slot]=-1.

func misfire():
	if state.penalty>0.: return
	state.penalty=1.6
	state.remaining=maxf(0.,state.remaining-5.)


func ready(j:int,solo:=true)->bool:
	var stage:Array=state.stage
	match j:
		BREAKER: return stage[BUS] in [TRIPPED,FITTED]
		FUSE_A,FUSE_B,FUSE_C: return (stage[BUS]==ISOLATED and (not solo or j==FUSE_A+state.fuse)) or (stage[BUS]==EMPTY and j==FUSE_A+state.fuse)
		WHEEL: return stage[COOLANT]==TRIPPED
		ROTOR: return stage[DRIVE] in [TRIPPED,ALIGN]
		START: return stage[DRIVE]==ALIGN and (not solo or aligned())
	return false

# Discrete actions arrive reliably. Continuous controls use the latest held input.
func press(p:Vector3,view:Vector3,id:=0,lift:=0.):
	var j:=aim(p,view,lift)
	if state.blast>0. or not ready(j,false): return
	match j:
		BREAKER:
			state.stage[BUS]=ISOLATED if state.stage[BUS]==TRIPPED else TEST
		FUSE_A,FUSE_B,FUSE_C:
			if j!=FUSE_A+state.fuse:
				misfire()
			elif state.stage[BUS]==ISOLATED:
				state.stage[BUS]=EMPTY
			elif state.held.has(id):
				state.stock[state.held[id]]=45.
				state.held.erase(id)
				state.stage[BUS]=FITTED
		START:
			if aligned(): state.stage[DRIVE]=TEST
			else: misfire()

func tick(dt:float,members:Dictionary,commands:Dictionary):
	if state.blast>0.:
		state.blast+=dt
		return
	state.penalty=maxf(0.,state.penalty-dt)
	for i in state.stock.size():
		if state.stock[i]>0.: state.stock[i]=maxf(0.,state.stock[i]-dt)
	for id in state.held.keys():
		if not members.has(id):
			state.stock[state.held[id]]=0.
			state.held.erase(id)
	state.gate=move_toward(state.gate,1. if state.open else 0.,dt*1.32)
	var dial:=0
	var rotor:=0
	for id in members:
		var cmd:Array=commands.get(id,[])
		var m:Dictionary=members[id]
		if m.step==3 or not below(m.pos) or cmd.size()<8 or Time.get_ticks_msec()-int(cmd[6])>450: continue
		var direction:int=int(cmd[4])-int(cmd[7])
		if direction==0: continue
		var view:=Basis(Vector3.UP,cmd[1])*Basis(Vector3.RIGHT,cmd[2])*Vector3.FORWARD
		var j:=aim(m.pos,view,m.get("lift",0.))
		if not ready(j): continue
		if j==WHEEL and dial==0: dial=direction
		if j==ROTOR and rotor==0: rotor=direction
	if state.stage[COOLANT]==TRIPPED:
		if dial!=0:
			state.temp=clampf(state.temp-dt*dial*17.,10.,100.)
			state.test[COOLANT]=0.
		elif absf(state.temp-state.goal)<=2.5:
			state.stage[COOLANT]=TEST
		else:
			state.temp=move_toward(state.temp,94.,dt*.6) if state.temp>state.goal else state.temp
	if state.stage[DRIVE]==TRIPPED:
		state.rpm=move_toward(state.rpm,0. if rotor>0 else .64,dt*.47)
		if state.rpm<=0.: state.stage[DRIVE]=ALIGN
	elif state.stage[DRIVE]==ALIGN:
		state.angle=fposmod(state.angle+rotor*dt*.93,TAU)
	elif state.stage[DRIVE]==TEST:
		state.rpm=move_toward(state.rpm,1.,dt*.52)
	else: state.rpm=1.
	if state.rpm>0.: state.angle=fposmod(state.angle+state.rpm*dt*9.,TAU)
	for i in 3:
		if state.stage[i]!=TEST: continue
		state.test[i]=minf(1.,state.test[i]+dt/[.84,1.6,2.1][i])
		if state.test[i]>=1.:
			state.stage[i]=ONLINE
			if i==COOLANT: state.load=0.
	if faults()==0:
		state.remaining=0.
	elif state.remaining<=dt:
		state.remaining=0.
		state.blast=.001
	else:
		state.remaining-=dt
