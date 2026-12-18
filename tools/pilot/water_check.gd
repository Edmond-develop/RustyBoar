extends SceneTree
# Run with --audio-driver Dummy. Pass a directory after -- for rendered checks.
const SFX := preload("res://scripts/sfx.gd")
var failures:=0
var folder:=""
var scene:Node3D
var cam:Camera3D
var p
var pool:MeshInstance3D
var effects: Array[String]=[]
func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		failures+=1

func sheet(y:float,color:Color)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(70,70)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	if color.a<1.:
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness=.17
	plane.material=mat
	mesh.mesh=plane
	mesh.position.y=y
	scene.add_child(mesh)
	return mesh

func shoot(key:String,eye:Vector3,target:Vector3):
	if folder.is_empty(): return
	cam.position=eye
	cam.look_at(target)
	cam.make_current()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(key+".jpg"),.97)

func advance(n:int):
	for i in n:
		p._update_visual(1./60.,Vector3.FORWARD,2.4,false)

func observe(node: Node):
	if node is AudioStreamPlayer3D and node.stream:
		effects.append(node.stream.resource_path.get_file().get_basename())

func run():
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		folder=args[0]
		DirAccess.make_dir_recursive_absolute(folder)
	var count:=0
	for key in SFX._cache:
		var clip:=SFX.stream(key)
		if not clip.resource_path.contains("/field/"): continue
		count+=1
		check(clip.get_length()>.18 and not clip.stereo and clip.mix_rate==32000,key)
		check((clip.loop_mode==AudioStreamWAV.LOOP_FORWARD)==(key=="embers"),"loop "+key)
	check(count==21,"recordings")
	scene=Node3D.new()
	root.add_child(scene)
	current_scene=scene
	scene.child_entered_tree.connect(observe)
	cam=Camera3D.new()
	scene.add_child(cam)
	cam.fov=43
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.75,.85,1.)
	env.ambient_light_energy=.73
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,157,0)
	sun.light_energy=1.64
	sun.shadow_enabled=true
	scene.add_child(sun)
	sheet(-.01,Color(.61,.74,.85))
	pool=sheet(1.1,Color(.12,.48,.62,.56))
	p=load("res://scenes/player/player.tscn").instantiate()
	p.name="1"
	scene.add_child(p)
	p.process_mode=Node.PROCESS_MODE_DISABLED
	for layer in scene.find_children("*","CanvasLayer",true,false): layer.hide()
	p._net_splash_fx(Vector3.UP)
	p._net_splash_fx(Vector3.UP,true)
	check(effects.count("plunge")==1 and effects.count("surface")==1,"water transitions")
	p.is_swimming=true
	p.velocity=Vector3.FORWARD*2.4
	advance(80)
	var side:=Vector3(2.65,1.96,-2.14)
	var center:=Vector3(0,1.11,0)
	var span:=0.
	var contacts:=[]
	var last:=Vector3.ZERO
	var jump:=0.
	for i in 90:
		advance(1)
		var a:Vector3=p.suit.hand_xform(0).origin
		var b:Vector3=p.suit.hand_xform(1).origin
		if i>0: jump=maxf(jump,a.distance_to(last))
		last=a
		span=maxf(span,absf(a.z-b.z))
		if p.suit._entry_hand>=0: contacts.append(p.suit._entry_hand)
		if i%22==0: await shoot("stroke"+str(i),side,center)
	print("Hand span ",span," largest step ",jump," contacts ",contacts)
	check(span>.45 and jump<.18,"stroke reach and continuity")
	check(contacts.size()>=2 and contacts[0]!=contacts[1],"alternating")
	check(p._wakes[0]!=null and p._wakes[1]!=null,"wake at both hands")
	check(effects.has("stroke1") and effects.has("stroke2"),"stroke samples")
	p.velocity=Vector3.ZERO
	advance(90)
	check(not p._wakes[0].visible and not p._wakes[1].visible,"wake decay")
	check(p.suit._drive<.03 and p.suit._entry_hand==-1,"rest")
	p._set_limbs_net(14)
	p.velocity=Vector3.FORWARD*2.4
	for i in 130:
		advance(1)
		check(p.suit._entry_hand!=0,"missing hand")
	p._set_limbs_net(15)
	p.is_swimming=false
	p.is_diving=true
	pool.hide()
	advance(60)
	check(p.suit._depth_blend>.98 and p.suit._entry_hand==-1,"underwater")
	await shoot("dive",side,center)
	p.is_diving=false
	p.velocity=Vector3.ZERO
	advance(65)
	var eye:=Vector3(1.25,1.51,-3.59)
	await shoot("before",eye,center)
	p.frost=p.frost_max
	p._update_ice_mask()
	p._freeze_solid()
	advance(27)
	check(p._block_grow>.35 and p._block_grow<.6 and p._ice_block.visible,"growth")
	await shoot("rise",eye,center)
	advance(40)
	check(p._block_grow==1. and p._ice_block.visible,"shell")
	await shoot("ice",eye,center)
	p._heat=2.
	p._break_progress=.68
	p._block_jolt=1.
	advance(12)
	await shoot("chips",eye,center)
	p.fp_view=true
	p.controlled=true
	advance(1)
	check(p._ice_inner.visible and not p._ice_block.visible,"inside")
	p.fp_view=false
	p._break_free()
	advance(2)
	check(not p._ice_block.visible and not p._ice_inner.visible and not p.is_frozen,"released")
	for key in ["submerge","ice_lock","ice_chip","thaw","ice_release"]:
		check(effects.count(key)==1,key+" occurs once")
	for node in scene.find_children("*","AudioStreamPlayer3D",true,false): node.stop()
	for i in 8: await process_frame
	print("Water failures ",failures)
	quit(failures)
