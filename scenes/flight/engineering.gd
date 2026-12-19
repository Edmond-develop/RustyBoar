extends RefCounted
## Host-owned maintenance state. One operator per live adjustment, no private inventory.
enum { ONLINE, TRIPPED, DRAIN, EMPTY, FIT, TUNE, TEST, DIAGNOSE }
const NAMES := ["Электросеть", "Охлаждение", "Турбина"]
const FAULTS := ["Сгорела вставка", "Течь на фланце", "Сорвана муфта"]
const LOSS := ["Нет форсажа", "Тяга до 16 м/с", "Нет рывка"]
const ISOLATE := ["Разомкнуть ввод", "Закрыть подачу", "Остановить привод"]
const REPLACE := ["Заменить вставку", "Обжать уплотнение", "Заменить муфту"]
const SCALE := [400., 4., 360.]
const UNITS := [" В", " бар", "°"]
const LOW := [.72, .55, .4]
const HIGH := [.91, .75, .6]
const WORK := 3
const LATCH := 4
const X := [0., -4.35, 4.35, 12., -14., -10.]
const LEVEL := -80.
const BAYS := [Rect2(-7.52,-7.,1.04,5.25), Rect2(-7.52,1.75,1.04,5.25), Rect2(6.48,-7.,1.04,5.25), Rect2(6.48,1.75,1.04,5.25)]
var state := {"severe":[false,false,false], "probe":0, "blown":1, "air":[3,3], "teeth":0, "stage":[ONLINE,ONLINE,ONLINE], "value":[0.,0.,0.], "retry":[false,false,false], "kits":1, "clamps":0, "press":0.}
var operators := [0,0,0]
var grace := [0.,0.,0.]

static func below(p:Vector3)->bool:
	return p.y < LEVEL*.5

static func lift(p:Vector3)->bool:
	return absf(p.x)<1.64 and p.z>4.1

static func station(p:Vector3)->int:
	if not below(p) or p.z> -1.55: return -1
	for i in X.size():
		if absf(p.x-X[i])<1.92: return i
	return -1

static func walk(p:Vector3, delta:Vector3)->Vector3:
	# Leave reading distance at the consoles and clearance at the aft racks.
	var to := (p+delta).clamp(Vector3(-16.1,LEVEL,-3.04),Vector3(16.1,LEVEL,5.25))
	for wall in BAYS:
		if wall.has_point(Vector2(to.x,p.z)): to.x=p.x
		if wall.has_point(Vector2(to.x,to.z)): to.z=p.z
	return to

func down(i:int)->bool:
	return state.stage[i]!=ONLINE

func faults()->int:
	return 3-state.stage.count(ONLINE)

func summary()->String:
	if faults()>1: return "Пуск запрещён   /   Аварий: %d"%faults()
	for i in 3:
		if down(i): return NAMES[i]+"   /   "+LOSS[i]
	return "Все системы в норме"

func impact(sector:int,severe:=false,load_index:=0):
	if state.clamps!=3: state.kits=0
	state.clamps=0
	_trip(sector,severe,load_index)
	if severe: _trip((sector+1)%3,true,load_index)

func _trip(sector:int,severe:bool,load_index:int):
	# The protection relay diverts a repeat hit to the next active circuit.
	for n in 3:
		var i:=(sector+n)%3
		if down(i): continue
		state.severe[i]=severe
		match i:
			0:
				state.probe=0
				state.blown=1+load_index%3
			1: state.air=[3,3]
			2: state.teeth=2+load_index%6
		state.stage[i]=TRIPPED
		state.value[i]=1.
		state.retry[i]=false
		return

func _diagnose(i:int,alternate:bool):
	state.retry[i]=false
	match i:
		0:
			if alternate:
				state.probe=(state.probe+1)%4
				return
			state.retry[i]=state.probe!=state.blown
		1:
			# Bleed alternate sides to keep the pump primed.
			var side:=0 if alternate else 1
			if state.air[side]<state.air[1-side]:
				state.air=[3,3]
				state.retry[i]=true
				return
			state.air[side]=maxi(0,state.air[side]-1)
			if state.air[0]+state.air[1]>0: return
		2:
			if alternate:
				state.teeth=(state.teeth+1)%12
				return
			state.retry[i]=state.teeth!=0
	if not state.retry[i]: state.stage[i]=EMPTY

func use(id:int,p:Vector3,alternate:=false):
	var i:=station(p)
	if i<0: return
	if i<3 and state.stage[i]==DIAGNOSE:
		_diagnose(i,alternate)
		return
	if alternate: return
	if i>=LATCH:
		state.clamps |= 1<<(i-LATCH)
	elif i==WORK:
		if state.kits<3 and state.press<=0.: state.press=3.
	else:
		match state.stage[i]:
			TRIPPED: state.stage[i]=DRAIN
			EMPTY:
				if state.kits>0:
					state.kits-=1
					state.stage[i]=FIT
			TUNE:
				if i==2: _check(i)
				elif not operators[i]:
					operators[i]=id
					grace[i]=.25
					state.retry[i]=false

func _check(i:int):
	var v:float=state.value[i]
	if v>=LOW[i] and v<=HIGH[i]:
		state.stage[i]=TEST
		state.value[i]=0.
	else: _reset(i)
	operators[i]=0

func _reset(i:int):
	state.value[i]=0.
	state.retry[i]=true
	operators[i]=0

func tick(dt:float,members:Dictionary,commands:Dictionary):
	if state.press>0.:
		state.press=maxf(0.,state.press-dt)
		if state.press==0.: state.kits+=1
	for i in 3:
		var v:float=state.value[i]
		match state.stage[i]:
			DRAIN:
				state.value[i]=maxf(0.,v-dt/[2.,3.,4.][i])
				if state.value[i]==0.: state.stage[i]=DIAGNOSE if state.severe[i] else EMPTY
			FIT,TEST:
				state.value[i]=minf(1.,v+dt*.5)
				if state.value[i]==1.:
					state.stage[i]=TUNE if state.stage[i]==FIT else ONLINE
					state.value[i]=0.
			TUNE:
				if i==2:
					state.value[i]=fmod(v+dt*.26,1.)
					continue
				var id:int=operators[i]
				if not id: continue
				var cmd:Array=commands.get(id,[])
				if not members.has(id) or members[id].step==3 or station(members[id].pos)!=i or cmd.is_empty() or Time.get_ticks_msec()-int(cmd[6])>450:
					_reset(i)
				elif cmd[4]:
					state.value[i]=v+dt*(.31 if i==0 else .22)
					if state.value[i]>HIGH[i]: _reset(i)
				elif v>0.: _check(i)
				# An interaction RPC can arrive before its first held-input packet.
				else:
					grace[i]-=dt
					if grace[i]<=0.: _reset(i)
