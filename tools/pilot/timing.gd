extends SceneTree
# Uncapped paired samples, fixed spectator camera, no readback while timing.
func _initialize():
	run.call_deferred()

func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var net=root.get_node("Network")
	net.play_offline(false)
	await scene_changed
	var gfx=current_scene.get_node_or_null("Graphics")
	while not gfx:
		await process_frame
		gfx=current_scene.get_node_or_null("Graphics")
	gfx.auto=false
	gfx.level=2
	gfx._apply()
	var p=net.local_player
	p.camera_pivot.rotation.x=-.11
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=49
	cam.global_position=p.global_position+Vector3(3.21,1.63,-1.7)
	cam.look_at(p.global_position+Vector3(0,1.08,-1.21))
	cam.make_current()
	for i in 45: await process_frame
	print("Viewport ",root.size)
	for fire in [false,true,true,false]:
		p.health=100.
		if fire: Input.action_press("reactor")
		else: Input.action_release("reactor")
		for i in 30: await process_frame
		var samples=[]
		var start=Time.get_ticks_usec()
		var last=start
		while last-start<2250000:
			await process_frame
			var now=Time.get_ticks_usec()
			samples.append((now-last)*.001)
			last=now
		samples.sort()
		print("Shot ",p.emitter.firing," fps ",snappedf(samples.size()*1000000./(last-start),.1)," p95 ",samples[int(.95*samples.size())]," max ",samples.back()," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	Input.action_release("reactor")
	quit()
