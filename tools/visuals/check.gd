extends SceneTree
# godot --headless --path . --script tools/visuals/check.gd
var errors := 0

func _initialize():
	run.call_deferred()

func verify(ok: bool, msg: String):
	if not ok:
		printerr(msg)
		errors += 1

func run():
	var kit = load("res://scenes/world/field_kit.gd")
	var keys = ["Sastrugi","Drystone","Schist","GuidePost","LampStand","Guide","Cargo","Freight","Cache","Tank","Drum","Relay","Crawler","Container",
		"Sledge","Stand","Board","Ski","Shelter","Bivouac","Beacon","PackIce",
		"Stake","Platform","Blade","Shaft","Dasher"]
	for i in 7:
		keys.append("Scree%d" % i)
	for key in keys:
		var mesh = kit.mesh(key)
		verify(mesh != null and mesh.get_surface_count() == 1,key)
		if mesh == null: continue
		var arrays = mesh.surface_get_arrays(0)
		var count = arrays[Mesh.ARRAY_VERTEX].size()
		for attr in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
			verify(arrays[attr] != null and arrays[attr].size() == count, key+" channel "+str(attr))
		verify(mesh.surface_get_material(0) is ShaderMaterial,key+" finish")
	for prop in ["parcel","heavy_parcel","barrel"]:
		var scene = load("res://scenes/props/%s.tscn"%prop).instantiate()
		root.add_child(scene)
		var model = scene.get_node("Mesh")
		var shape = scene.get_node("CollisionShape3D").shape
		var box = model.transform * model.get_aabb()
		var target = shape.size if shape is BoxShape3D else Vector3(shape.radius*2,shape.height,shape.radius*2)
		verify((box.size/target - Vector3.ONE).abs().length() < 0.1, prop+" bounds")
		scene.free()
	# A graphics event can arrive before meadow generation is finished.
	var meadow = load("res://scenes/world/alien_meadow.gd").new()
	meadow.set_gfx_level(0)
	for reach in [20., 44.]:
		var patch := MultiMeshInstance3D.new()
		patch.set_meta("reach", reach)
		meadow.add_child(patch)
		meadow._patches.append(patch)
	meadow.set_gfx_level(meadow._quality)
	verify(not meadow._patches[0].visible and meadow._patches[1].visible, "low ground cover")
	meadow.set_gfx_level(1)
	verify(meadow._patches[0].visible and meadow._patches[1].visibility_range_end < 44., "medium grass distance")
	meadow.set_gfx_level(2)
	verify(meadow._patches[1].visibility_range_end == 44., "restore grass distance")
	meadow.free()
	var graphics = load("res://scripts/perf/graphics.gd").new()
	root.add_child(graphics)
	graphics.auto = true
	graphics.level = 2
	for i in 320:
		graphics._process(0.026 if i%4 == 0 else 0.009)
	verify(graphics.level == 1,"Slow frames did not lower automatic quality")
	for i in 2800:
		graphics._process(.01)
	verify(graphics.level == 2,"Automatic quality did not recover")
	graphics.auto = false
	for i in 180:
		graphics._process(.05)
	verify(graphics.level == 2,"Manual quality changed")
	graphics.auto = true
	graphics.level = 0
	graphics._cooldown = 0.
	for i in 200: graphics._process(.034)
	verify(graphics.fast and graphics.level == 0,"sustained slow frames select priority mode")
	var tmp := "user://world_test_%d.cfg" % OS.get_process_id()
	graphics.auto = false
	graphics._save(tmp)
	graphics.fast = false
	graphics._load(tmp)
	verify(graphics.fast and not graphics.auto,"manual priority mode survives reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	graphics._open()
	verify(graphics._panel.visible and graphics._active()=="fast","graphics panel opens")
	graphics._close()
	verify(not graphics._panel.visible,"graphics panel closes")
	graphics.free()
	print("Checked ",keys.size()," Blender meshes, 3 props and adaptive settings. Failures ",errors)
	quit(1 if errors else 0)
