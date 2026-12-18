extends SceneTree
# Offline camera pass through the real mountain. Use --audio-driver Dummy -- OUTPUT_DIR.
const FP := preload("res://scenes/player/fp_view.gd")
const M:=preload("res://scenes/world/mountain_layout.gd")
var pilot
var cam:Camera3D
var folder:String

func _initialize():
	run.call_deferred()

func shot(label:String,pos:Vector3,target:Vector3):
	pilot.teleport_to(pos+Vector3.DOWN*4.)
	cam.global_position=pos
	cam.look_at(target)
	cam.make_current()
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)

func run():
	folder=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	seed(2081)
	var net=root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	while not current_scene.has_node("Graphics"): await process_frame
	var g=current_scene.get_node("Graphics")
	g.auto=false
	g.level=2
	g.fast=false
	g._apply()
	var p=net.local_player
	p.set_process_unhandled_input(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for ui in current_scene.find_children("*","CanvasLayer",true,false): ui.hide()

	pilot=p
	p.set_physics_process(false)
	p.hide()
	cam=Camera3D.new()
	cam.fov=52.
	root.add_child(cam)
	FP.enabled=false
	var peak=get_first_node_in_group("mountain")
	while not peak.glacier or peak.glacier.pieces.is_empty(): await process_frame
	var ice=peak.glacier
	var u:=M.SP_U0
	var a:=M.point(u)
	var t:=M.tangent(u)
	var r:=M.outward(u)
	await shot("approach",Vector3(76,75,M.CZ+316.),Vector3(0,177,M.CZ))
	await shot("ridge",Vector3(-223,105,M.CZ+146.),Vector3(0,177,M.CZ))
	await shot("spires",a-t*3.+Vector3.UP*4.,a+t*29.+r*2.+Vector3.UP)
	await shot("pillars",a+t*22.+r*8.+Vector3.UP*12.,a+t*27.-r*5.)
	await shot("rocks",a+t*23.+r*10.+Vector3.UP*2.,a+t*25.-r*4.-Vector3.UP*1.6)
	var foot:=Vector3(0,M.FOOT_Y,M.FOOT_ZN)
	await shot("wall",foot+Vector3(4,4,14),foot+Vector3.UP*12.)
	await shot("shelf",Vector3(2.,M.pitch_top(1)+2.,M.face_z(1)+2.5),Vector3(-1.,M.pitch_top(1),M.face_z(1)-1.))
	await shot("road",M.road_at(96.)+Vector3.UP*3.,M.road_at(120.))
	var seen:={}
	for j in ice.cr.size():
		var c:Array=ice.cr[j]
		var kind:String=c[6]
		if seen.has(kind) or kind=="hidden": continue
		var lat:float=clampf(0.,c[1]+3.,c[2]-3.)
		var span:=M.gl_span(c,lat)
		if is_nan(span.x): continue
		var mid:Vector3=ice.W((span.x+span.y)*.5,lat)
		var tangent:Vector3=ice._tang(c[0])
		var out:Vector3=ice._out(c[0])
		await shot(kind,mid-tangent*4.+Vector3.UP*4.+out*2.7,mid)
		if kind=="wide": await shot("inside",mid+Vector3.UP*.8,mid-out*2.-Vector3.UP*3.)
		seen[kind]=true
	for j in ice.pieces.size():
		var pc:Dictionary=ice.pieces[j]
		var lat:float=(pc.la+pc.lb)*.5
		if pc.kind!="hidden" or absf(lat)>1.55: continue
		var span:=M.gl_span(ice.cr[pc.ci],lat)
		if is_nan(span.x): continue
		var mid:Vector3=ice.W((span.x+span.y)*.5,lat)
		var tangent:Vector3=ice._tang(span.x)
		var eye:=mid-tangent*3.+Vector3.UP*3.1
		await shot("intact",eye,mid)
		ice._crack_fx(j)
		for i in 5: await physics_frame
		await save_event("stress")
		ice._collapse(j)
		for i in 10: await physics_frame
		await save_event("fracture")
		for i in 60: await physics_frame
		await save_event("hole")
		break
	# Step on an untouched bridge with the regular player controller.
	for j in ice.pieces.size():
		var pc:Dictionary=ice.pieces[j]
		var lat:float=(pc.la+pc.lb)*.5
		if pc.kind!="hidden" or not pc.ok or absf(lat)>2.1: continue
		var span:=M.gl_span(ice.cr[pc.ci],lat)
		if not span.is_finite(): continue
		var mid:Vector3=ice.W((span.x+span.y)*.5,lat)
		if ice._piece_at((span.x+span.y)*.5,lat)!=j: continue
		cam.position=mid-ice._tang(span.x)*3.2+Vector3.UP*2.7
		cam.look_at(mid)
		cam.make_current()
		p.show()
		p.teleport_to(mid+Vector3.UP*.24)
		p.set_physics_process(true)
		var stress_tick:=-1
		var fall_tick:=-1
		for i in 85:
			await physics_frame
			if stress_tick<0 and ice._press.has(j): stress_tick=i
			if fall_tick<0 and not pc.ok: fall_tick=i
			if fall_tick>=0 and i==fall_tick+9: await save_event("fall")
			if mid.y-p.global_position.y>1.3: break
		print("LIVE_BRIDGE detected=",stress_tick," collapsed=",fall_tick," drop=",mid.y-p.global_position.y)
		if stress_tick<0 or fall_tick<=stress_tick or mid.y-p.global_position.y<=1.:
			push_error("Live bridge failure")
			quit(1)
			return
		break
	print("ALPINE_ROUTE_DONE")
	quit()

func save_event(label:String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.97)
