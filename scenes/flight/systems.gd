extends "res://scenes/flight/engineering.gd"
## Server owns the two maintenance circuits. Mesh motion is interpolated locally.
const POINTS:=[Vector3(-3.48,.04,2.74),Vector3(-3.48,.04,6.28)]
const LABELS:=["01   ПИТАНИЕ","02   ОХЛАЖДЕНИЕ"]
const SFX:=preload("res://scripts/sfx.gd")
var levels:=[1.,1.]
var doors:=[false,false]
var lids:=[]
var mechanisms:=[]
var bulbs:=[]
var strobes:=[]
var pulse:=0.
var previous:=[false,false]
var reel:Node3D
var clip:Node3D
var sticks:Array[Node3D]=[]
var shutter:Node3D
var door_phase:=0.
var plume:GPUParticles3D
var burst:GPUParticles3D
var cable_turn:=0.

func setup(ship:Node3D):
	var rig:Node3D=ship.rig
	for i in 2:
		var at:Vector3=POINTS[i]
		var lid:Node3D=rig.get_node(["Lid","Pump"][i])
		lid.position=Vector3(-3.596,1.56,at.z)
		lids.append(lid)
		ship._stencil(lid,LABELS[i],Vector3(.442,-.96,0.),PI*.5,.00245)
		var device:Node3D=rig.get_node(["Breaker","Valve"][i])
		device.position=Vector3(-3.826,1.54,at.z)
		mechanisms.append(device)
		var lamp:=MeshInstance3D.new()
		var lens:=BoxMesh.new()
		lens.size=Vector3(.082,.074,1.763)
		lens.material=_led()
		lamp.mesh=lens
		lamp.position=Vector3(-3.41,2.777,at.z)
		add_child(lamp)
		var bar:=MeshInstance3D.new()
		var mount:=BoxMesh.new()
		mount.size=Vector3(.171,.165,2.218)
		var graphite:=StandardMaterial3D.new()
		graphite.albedo_color=Color("#14222f")
		graphite.metallic=.55
		mount.material=graphite
		bar.mesh=mount
		bar.position=lamp.position-Vector3.RIGHT*.11
		add_child(bar)
		bulbs.append(lamp)
	reel=rig.get_node("Reel")
	clip=rig.get_node("Clip")
	reel.position=Vector3(3.788,1.16,4.68)
	clip.position=Vector3(3.39,1.16,4.68)
	for key in ["StickL","StickR"]: sticks.append(rig.get_node(key))
	shutter=rig.get_node("Shutter")
	for at in [Vector3(-2.,3.4,3.8),Vector3(.36,3.4,-3.23),Vector3(3.58,2.43,4.54),Vector3(5.96,3.57,-1.23),Vector3(5.93,3.63,-5.7)]:
		var beacon:=OmniLight3D.new()
		beacon.position=at
		beacon.light_color=Color("#ff2410")
		beacon.omni_range=6.9
		add_child(beacon)
		var lamp:=MeshInstance3D.new()
		var lens:=CylinderMesh.new()
		lens.height=.135
		lens.top_radius=.076
		lens.bottom_radius=.11
		lens.material=_led()
		lamp.mesh=lens
		beacon.add_child(lamp)
		strobes.append(beacon)
	plume=FX.particles(Color("#ff9837"),52,.66,.014,1.,4.6,Vector3.ZERO,58.,false,true)
	burst=FX.particles(Color("#ffb04a"),165,.97,.021,3.,10.,Vector3.ZERO,79.,true,true)
	for fx in [plume,burst]:
		var debris:=BoxMesh.new()
		debris.size=Vector3(.009,.009,.088)
		debris.material=fx.draw_pass_1.material
		fx.draw_pass_1=debris
		fx.process_material.direction=Vector3.RIGHT
		fx.visibility_aabb=AABB(-Vector3.ONE*11.,Vector3.ONE*22.)
		add_child(fx)

func _led()->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.emission_enabled=true
	return mat

func _color(mat:StandardMaterial3D,c:Color,power:float):
	mat.emission=c
	mat.albedo_color=c
	mat.emission_energy_multiplier=power

func healthy()->bool:
	return minf(levels[0],levels[1])>=1.

func damage(energy:float,sector:int):
	if energy>.54: levels=[0.,0.]
	else: levels[sector%2]=0.
	doors=[false,false]

func near(pos:Vector3)->int:
	if pos.x> -2.43: return -1
	for i in 2:
		if pos.distance_to(POINTS[i])<1.53: return i
	return -1

func operate(index:int,dt:float,aim:Vector3,feet:Vector3):
	if index<0 or not doors[index] or levels[index]>=1.: return
	var target:=Vector3(-3.47,1.54,POINTS[index].z)
	if aim.dot((target-feet-Vector3.UP*1.66).normalized())>.66:
		levels[index]=minf(1.,levels[index]+dt/(1.3 if index==0 else 2.8))

func update(f,dt:float):
	var now:=Time.get_ticks_msec()*.001
	var alarm:bool=f.breach>=0 or not healthy()
	if alarm and pulse<=0.:
		SFX.play(self,Vector3(0.,2.,.4),"fail",-9.,.77,14.)
		pulse=4.
	pulse=maxf(0.,pulse-dt)
	var flash:=pow(maxf(0.,sin(now*6.2)),3.)
	for lamp in strobes:
		lamp.light_energy=(.41+4.4*flash) if alarm else 0.
		_color(lamp.get_child(0).mesh.material,Color("#ff2815") if alarm else Color("#452b28"),.4+flash*6. if alarm else 0.)
	for i in 2:
		var broken:bool=levels[i]<1.
		_color(bulbs[i].mesh.material,Color("#ff4827") if broken else Color("#9acfff"),1.+flash*2. if broken else .85)
		if previous[i]!=doors[i]:
			previous[i]=doors[i]
			SFX.play(self,POINTS[i],"slide",-4.)
		lids[i].position.y=move_toward(lids[i].position.y,3.54 if doors[i] else 1.56,dt*3.1)
	mechanisms[0].rotation.z=lerpf(-1.04,1.05,levels[0])
	mechanisms[1].rotation.x=TAU*1.62*levels[1]
	var open_rack:=false
	var length:=0.
	var pull:=0.
	for m in f.members.values():
		if m.step!=3 and m.pos.distance_to(f.RACK)<2.33: open_rack=true
		if m.step==3 and m.cable and not m.lost and m!=f.members.get(f.rescuer): length+=m.pos.distance_to(f.ANCHOR)
		pull=maxf(pull,maxf(m.cut/f.CUT_TIME,m.clip))
	door_phase=move_toward(door_phase,1. if open_rack else 0.,dt*1.59)
	shutter.rotation.y=2.61*smoothstep(.0,1.,door_phase)
	cable_turn=lerpf(cable_turn,length/.53,1.-exp(-dt*8.))
	reel.rotation.x=cable_turn+pull*TAU
	clip.rotation.x=1.36*pull
	clip.position=Vector3(3.39-.22*pull,1.16,4.68)
	for person in f.members.values():
		if person.clip>0.:
			var latch:=smoothstep(.13,.74,person.clip)*(1.-smoothstep(.77,1.,person.clip))
			clip.position=clip.position.lerp(person.pos+Vector3.UP*1.07,latch)
			break
	for i in 2:
		var tilt:=Vector3(-f.drift.y*.011,0.,-f.drift.x*.011)
		tilt.y=tilt.z*.32*(1. if i else -1.)
		sticks[i].rotation=sticks[i].rotation.lerp(tilt,1.-exp(-dt*15.))
	plume.emitting=f.breach>=0 and f.repair<.7*f.REPAIR_TIME and fmod(now,1.47)<.27
	if f.breach>=0: plume.position=f.target_point()
