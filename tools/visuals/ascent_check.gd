extends SceneTree
const Cycle := preload("res://scenes/world/solar_cycle.gd")
const Departure := preload("res://scenes/world/departure.gd")
const M:=preload("res://scenes/world/mountain_layout.gd")
class Climber extends CharacterBody3D:
	var arms:=2
	var snow
	var suit
	var peer_id:=1
	var data:Dictionary
	var visual:=Node3D.new()
	func arms_count(): return arms
	func set_mpose(_pose,_phase=0.,_target=null,_forward=null): pass
	func end_scripted(): pass
	func start_scripted(_pose,_owner,params): data=params

var callbacks := 0

func climb(level:Node3D):
	var actor:=Climber.new()
	actor.snow=actor
	actor.add_child(actor.visual)
	level.add_child(actor)
	var face=load("res://scenes/world/mountain_face.gd").new()
	level.add_child(face)
	var floor_body:=StaticBody3D.new()
	level.add_child(floor_body)
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(3.,.3,1.1)
	col.shape=shape
	floor_body.add_child(col)
	floor_body.position=Vector3(M.BX,M.pitch_top(0)+.16-.15,M.face_z(0)-1.)
	await physics_frame
	await physics_frame
	for k in M.PITCHES.size():
		var noise:=FastNoiseLite.new()
		noise.seed=911+k
		noise.frequency=.35
		noise.fractal_octaves=3
		face._bn.append(noise)
		for arms in [1,2]:
			actor.arms=arms
			var base:=M.pitch_base(k)+3.
			var state:={"ax":[NAN if arms==1 else base+2.,base+2.55],"sw":-1,"swt":0.,"y":base,"tgt":base+2.55,"lift_v":-.62}
			for tick in 46:
				face._finish_pose(actor,state,k,0.,M.pitch_top(k))
				var p:=actor.position
				assert(p.is_finite() and p.z>=face._surf(k,p.x-M.BX,p.y)+face.WALL_OFF-.036)
			assert(absf(actor.position.y-base-(.63 if arms==1 else .355))<.01)
			assert(actor.position.x>0.)
	actor.position=Vector3(M.BX,M.pitch_top(0)-2.,M.face_z(0)+.8)
	face._start_mantle(actor,0,0.)
	assert(absf(actor.data.dest.y-M.pitch_top(0)-.195)<.003)
	for i in 61:
		face._drive_mantle(actor,i*face.AX_MANTLE/60.,actor.data)
	assert(actor.position.distance_to(actor.data.dest)<.002)
	print("PASS six pitches, pick loading, single arm, collision clearance and mantle")
	actor.queue_free()
	face.queue_free()
	floor_body.queue_free()


func _initialize():
	run.call_deferred()

func run():
	for clock in [0.,100.,287.,613.,1214.,1849.]:
		assert(is_zero_approx(Cycle.darkness(clock)))
	for clock in [313.,427.,588.,935.,1520.]:
		assert(is_equal_approx(Cycle.darkness(clock),1.))
	for k in range(1,11):
		var t:=300.*k
		assert(is_equal_approx(Cycle.darkness(t),.5))
		assert(absf(Cycle.darkness(t-.01)-Cycle.darkness(t+.01))<.003)
	var level:=Node3D.new()
	root.add_child(level)
	current_scene=level
	await climb(level)
	var cam:=Camera3D.new()
	level.add_child(cam)
	cam.make_current()
	var panel:=CanvasLayer.new()
	level.add_child(panel)
	for skip in [true,false]:
		var cargo:=RigidBody3D.new()
		cargo.freeze=true
		level.add_child(cargo)
		cargo.global_position=Vector3(4,700.75,4)
		var stage:=Departure.new()
		level.add_child(stage)
		stage.build(Vector3(-7.,700.,1.5),Vector3(4,700,4))
		stage.begin(cargo,func(): callbacks+=1)
		stage.begin(cargo,func(): callbacks+=10)
		assert(paused and stage.camera.current and not panel.visible)
		stage.seek(1.9)
		assert(cargo.position.y>702.)
		if skip:
			var ev:=InputEventAction.new()
			ev.action="ui_cancel"
			ev.pressed=true
			stage._input(ev)
		else:
			stage.seek(5.3)
			assert(not cargo.visible and stage.salute.multimesh.visible_instance_count>0)
			stage.seek(8.7)
			assert(stage.ship.position.y>14. and stage.jets[0].visible)
			stage.seek(12.)
			assert(stage.ship.position.y>3900. and stage.camera.environment==stage.space)
			stage._process(5.)
		stage.complete()
		assert(not paused and cam.current and panel.visible and not cargo.visible)
		assert(not stage.ship.visible and stage.hull.collision_layer==0)
		stage.queue_free()
		cargo.queue_free()
		await process_frame
	assert(callbacks==2)
	print("PASS Solar cycle, boarding, salvo, liftoff, orbit, camera and skip")
	quit()
