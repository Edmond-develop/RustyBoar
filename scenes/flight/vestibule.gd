extends "res://scenes/flight/fixtures.gd"
## Inner seal at X 2.68, outer hatch at X 4.98. The port looks along +X.
const EVA:=preload("res://scenes/flight/eva.gd")
const SFX:=preload("res://scripts/sfx.gd")
const PORT:=Vector3(4.64,1.94,-2.131)
var heater:OmniLight3D
var heat_sound:AudioStreamPlayer3D
var previous:=0
var fragments:GPUParticles3D
var door:=0.
var previous_frost:=false

func _rail(a:Vector3,b:Vector3,r:float,m:int):
	var up:=(b-a).normalized()
	var axis:=Vector3.RIGHT if absf(up.x)<.96 else Vector3.BACK
	var z:=axis.cross(up).normalized()
	_part((a+b)*.5,Vector3(r*2.,a.distance_to(b)+.006,r*2.),m,true,Basis(up.cross(z),up,z).get_euler())

func _frame(x:float,w:float,h:float,cut:float,depth:float,thick:float,m:int):
	var ring:=[Vector2(-w+cut,h),Vector2(w-cut,h),Vector2(w,h-cut),Vector2(w,-h+cut),
		Vector2(w-cut,-h),Vector2(-w+cut,-h),Vector2(-w,-h+cut),Vector2(-w,h-cut)]
	for i in 8:
		var u:Vector2=ring[i]
		var v:Vector2=ring[(i+1)%8]
		var mid:Vector2=(u+v)*.5
		_part(Vector3(x,PORT.y+mid.y,PORT.z+mid.x),Vector3(depth,thick,u.distance_to(v)+thick*.412),m,false,Vector3(-u.direction_to(v).angle(),0,0))

func build(ship):
	ship.rig.get_node("Chamber").hide()
	cyl.radial_segments=32
	for i in 6:
		mats[i].albedo_color=Color(["34343e","0d111a","676978","c9c7d1","ea711b","8e451d"][i])
		mats[i].metallic=.56
		mats[i].roughness=.34
	mats[ICE].emission=Color("dfebff")
	mats[GOLD].emission=Color("ff680e")
	for s in [-1,1]:
		var z:float=-2.26+1.236*s
		_box(3.76,1.68,z,2.4,3.43,.123,INK)
		for j in 3:
			var x:=2.953+j*.793
			_box(x,1.71,z-.068*s,.781,2.865,.072,IVORY)
			_box(x,1.323,z-.108*s,.78,.067,.012,STRIPE)
			for dx in [-.342,.342]:
				for y in [.49,1.218,2.448,2.982]:
					_rail(Vector3(x+dx,y,z-.106*s),Vector3(x+dx,y,z-.126*s),.014,HULL)
		for y in [.34,3.018]:
			var a:float=1. if y<1. else -1.
			_part(Vector3(3.705,y,z-.195*s),Vector3(2.225,.337,.137),HULL,false,Vector3(-s*a*.785,0,0))
			for j in 2:
				_part(Vector3(3.218+j*.989,y-.071*a,z-.27*s),Vector3(.754,.056,.091),ICE,false,Vector3(-s*a*.785,0,0))
		for y in [.94,2.425]:
			_rail(Vector3(4.063,y,z-.11*s),Vector3(4.063,y,z-.278*s),.055,INK)
			_rail(Vector3(4.063,y,z-.278*s),Vector3(4.063,y+(.077 if y<1. else -.077),z-.344*s),.054,PLATE)
			_box(4.063,y,z-.127*s,.196,.181,.067,HULL)
		_rail(Vector3(4.063,1.012,z-.344*s),Vector3(4.063,2.356,z-.344*s),.046,STRIPE)
		_box(2.77,1.711,z-.163*s,.165,2.791,.153,HULL)
		_box(2.684,1.678,z-.162*s,.018,1.922,.037,GOLD)
		_box(3.736,.185,-2.26+.798*s,2.15,.048,.102,STRIPE)
		for i in 16:
			_part(Vector3(2.807+i*.124,.215,-2.26+.798*s),Vector3(.062,.014,.108),INK,false,Vector3(0,s*.473,0))
		_box(3.651,3.213,-2.26+.61*s,2.123,.203,.722,HULL)
		_box(3.71,3.104,-2.26+.607*s,1.998,.042,.043,STRIPE)
	_box(3.756,3.36,-2.26,2.425,.308,2.531,INK)
	_box(3.716,.095,-2.26,2.32,.154,2.42,HULL)
	for x in [3.193,4.163]:
		_box(x,.188,-2.26,.941,.033,1.398,INK)
		for i in 30:
			_box(x-.435+.03*i,.206,-2.26,.009,.012,1.373,PLATE)
		for i in 25:
			_box(x,.21,-2.921+i*.055, .917,.012,.014,HULL)
		_box(x,3.181,-2.26,.438,.098,.85,PLATE)
		_box(x,3.123,-2.26,.286,.034,.721,INK)
		_box(x,3.098,-2.26,.203,.032,.577,GOLD if x>4. else ICE)
	# Recessed pressure sill and a continuous octagonal seal.
	_box(4.853,.447,-2.26,.294,.909,2.37,PLATE)
	_box(4.68,.514,-2.26,.112,.607,2.284,HULL)
	for j in 4:
		_box(4.466+j*.071,.268+j*.15,-2.26,.228,.151,1.473,PLATE)
		_box(4.352+j*.071,.321+j*.15,-2.26,.025,.023,1.32,STRIPE)
	_box(4.79,1.972,-3.202,.258,2.815,.528,IVORY)
	_box(4.79,1.972,-1.185,.258,2.815,.319,HULL)
	_box(4.793,3.176,-2.26,.294,.461,2.437,HULL)
	_frame(4.918,.844,1.056,.193,.4,.142,INK)
	_frame(4.697,.824,1.035,.199,.082,.041,PLATE)
	_frame(4.652,.862,1.077,.211,.098,.048,STRIPE)
	_frame(4.631,.915,1.13,.236,.153,.083,HULL)
	_frame(4.527,.962,1.178,.269,.085,.029,PLATE)
	for s in [-1,1]:
		for t in [-1,1]:
			_part(PORT+Vector3(-.052,t*.948,s*.737),Vector3(.041,.032,.222),GOLD if t<0 else ICE,false,Vector3(s*t*.785,0,0))
			_box(4.746,1.95+t*.567,PORT.z+s*.772,.184,.198,.064,INK)
			_rail(Vector3(4.652,1.874+t*.567,PORT.z+s*.755),Vector3(4.652,2.028+t*.567,PORT.z+s*.755),.026,PLATE)
		_box(4.493,1.946+s*1.153,PORT.z,.09,.092,.599,INK)
		_box(4.441,1.946+s*1.153,PORT.z,.025,.041,.495,GOLD)
	_box(4.513,1.906,-1.137,.089,1.027,.12,INK)
	_box(4.461,1.906,-1.137,.022,.941,.037,ICE)
	_winch()
	_box(3.761,1.946,-3.349,.492,.819,.118,HULL)
	_box(3.761,1.946,-3.275,.462,.775,.056,INK)
	_lamp(Vector3(3.152,2.376,-2.281),IVORY,2.83).light_energy=.4
	_lamp(Vector3(4.06,2.788,-2.338),GOLD,1.72).light_energy=.74
	_lamp(Vector3(3.77,.571,-2.24),GOLD,1.69).light_energy=.52
	heater=_lamp(EVA.RECOVERY+Vector3(-.739,1.24,0.),GOLD,2.49)
	heater.light_energy=0.
	heat_sound=SFX.loop(self,"hiss",-13.,4.)
	heat_sound.position=EVA.RECOVERY
	fragments=FX.particles(Color("b4ebff"),68,.76,.063,.76,2.91,Vector3.DOWN*6.,96.,true)
	fragments.position=EVA.RECOVERY+Vector3.UP*.94
	add_child(fragments)
	_batch()

func _winch():
	var hub:=EVA.WINCH
	# The hook hangs below the reel on the left jamb.
	_box(4.54,1.845,-3.213,.153,1.976,.466,HULL)
	_box(4.449,1.871,-3.191,.046,1.829,.374,PLATE)
	for j in 15:
		var z:float=hub.z-.132+j*.018
		_rail(Vector3(hub.x,hub.y,z),Vector3(hub.x,hub.y,z+.016),.214 if j%2 else .209,INK)
	for s in [-1,1]:
		var z:float=hub.z+s*.162
		for i in 3:
			_rail(Vector3(hub.x,hub.y,z+i*.021),Vector3(hub.x,hub.y,z+.023+i*.021),[.245,.23,.102][i],[INK,STRIPE,PLATE][i])
		_rail(Vector3(4.301,1.52,z),Vector3(4.301,2.218,z),.018,STRIPE)
	for y in [1.525,2.211]:
		_rail(Vector3(hub.x,y,hub.z-.159),Vector3(hub.x,y,hub.z+.159),.019,STRIPE)
	_rail(hub+Vector3(0,0,.2),hub+Vector3(0,0,.305),.047,INK)
	_rail(hub+Vector3(-.117,-.165,0),hub+Vector3(-.117,-.486,0),.021,INK)
	_box(4.423,2.46,-3.176,.095,.297,.289,INK)
	for i in 2:
		var ring:=MeshInstance3D.new()
		var link:=TorusMesh.new()
		link.inner_radius=.035
		link.outer_radius=.05
		ring.mesh=link
		ring.material_override=mats[GOLD]
		ring.rotation=Vector3(0,0,PI*.5)
		ring.position=Vector3(4.367,2.427+i*.073,-3.208+i*.063)
		add_child(ring)

func sync(f,dt:float,t:float):
	var iced:int=f.patient()
	var active:bool=iced!=0 and f.members[iced].warming
	var open:float=(1.-smoothstep(1.63,2.24,t)) if f.occupant else float(iced!=0 or f.chamber.open)
	if open!=door and (door==0. or door==1.): SFX.play(self,EVA.LOCK,"slide",-4.)
	door=f.chamber.lift if f.chamber.owner else move_toward(door,open,dt*2.7)
	f.ship.rig.get_node("Inner").position.y=3.*door
	heater.light_energy=2.75 if active else 0.
	if active and not heat_sound.playing: heat_sound.play()
	elif not active: heat_sound.stop()
	if previous and not iced and f.members.has(previous) and not f.members[previous].frozen:
		fragments.restart()
		SFX.play(self,EVA.RECOVERY,"ice_break",-4.)
	previous=iced
	var frozen:bool=f.members[f.uid].frozen
	if frozen and not previous_frost: SFX.play(self,f.cam.position,"ice_crack",-2.)
	previous_frost=frozen
