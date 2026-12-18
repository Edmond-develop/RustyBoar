extends SceneTree
# Contact and failure tests with unmodified mountain scripts on a quiet test stage.
const M:=preload("res://scenes/world/mountain_layout.gd")
class Stage extends Node3D:
	var actors:={}
	func drone_by_id(id:int): return actors.get(id)
	var builder
	var surface:=StandardMaterial3D.new()
	func mat(_type): return surface
	func _online(): return false

class Boot extends Node3D:
	var snow
	var peer_id:=1
	var is_bot:=false
	var is_local:=false
	var is_dead:=false
	var is_sprinting:=false
	var velocity:=Vector3.ZERO
	var cargo:=false
	var planted:=true
	func busy(): return false
	func is_grounded(): return planted
	func is_carrying(): return cargo

var failures:=0
var scene:=Stage.new()
var ice
var sp
var boot:=Boot.new()

func _initialize():
	run.call_deferred()

func check(ok:bool,what:String):
	if not ok:
		push_error(what)
		failures+=1

func sample(kind:String,offset:=0)->int:
	for i in ice.pieces.size():
		var pc:Dictionary=ice.pieces[i]
		var lat:float=(pc.la+pc.lb)*.5
		if pc.kind!=kind or not pc.ok or absf(lat)>14.: continue
		var span:=M.gl_span(ice.cr[pc.ci],lat)
		if not span.is_finite(): continue
		var mid:float=(span.x+span.y)*.5
		if ice._piece_at(mid,lat)!=i: continue
		if offset>0:
			offset-=1
			continue
		boot.position=ice.W(mid,lat)
		return i
	return -1

func hit(point:Vector3)->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.74,point-Vector3.UP*.62)
	return scene.get_world_3d().direct_space_state.intersect_ray(query)

func ledge_test(piece:int):
	var pc:Dictionary=ice.pieces[piece]
	for j in 35:
		var lat:float=pc.la-.4+.08*j
		var span:=M.gl_span(ice.cr[pc.ci],lat)
		if not span.is_finite(): continue
		var center:float=(span.x+span.y)*.5
		if ice._piece_at(center,lat)>=0: continue
		var neighbor:int=ice._piece_at(center,lat-.48)
		if neighbor<0 or ice._piece_at(center,lat+.48)>=0: continue
		boot.position=ice.W(center,lat)
		boot.velocity=Vector3(1.,0.,0.)
		ice._drop[boot.peer_id]=[pc.ci,0.]
		ice._drop_pull(boot,Vector2(center,lat),1./60.)
		var projected:=M.gl_local(boot.position.x,boot.position.z)
		check(projected.y>lat+.01 and boot.velocity.y<0.,"Slip into clear space")
		check(ice.pieces[neighbor].ok,"Support under the other player")
		ice._drop_end(boot)
		print("Edge slip ",snappedf(projected.y-lat,.001)," m, neighbor intact")
		return
	check(false,"No shared edge found")


func rescue_test(piece:int):
	var pc:Dictionary=ice.pieces[piece]
	var lat:float=(pc.la+pc.lb)*.5
	var span:=M.gl_span(ice.cr[pc.ci],lat)
	var ally:=Boot.new()
	scene.add_child(ally)
	ally.peer_id=2
	ally.snow=ally
	ally.position=ice.W(span.x-4.,lat)
	scene.actors={1:boot,2:ally}
	var f:Dictionary=ice._new_faller(pc.ci,lat,-1.,1.9)
	f.mode="haul"
	var h:Dictionary=ice._new_holder(ally,f.edge)
	ice.rescue={"team":[1,2],"phase":"fall","t":0.,"T":10.,"ci":pc.ci,"lat":lat,
		"side":-1.,"edge":f.edge,"F":{1:f},"H":{2:h}}
	var anchored:=false
	for i in 420:
		ice._rescue_server(1./60.)
		if ice.rescue.phase=="drag": ice._req_act(2,"arrest",true)
		if ice.rescue.phase=="hold":
			anchored=true
			ice._req_act(2,"haul",true)
		if ice.rescue.phase in ["out","lost"]: break
	print("Rope rescue ",ice.rescue.phase)
	check(anchored and ice.rescue.phase=="out","Anchor, haul and exit")


func run():
	root.add_child(scene)
	current_scene=scene
	scene.builder=scene
	var cam:=Camera3D.new()
	scene.add_child(cam)
	boot.snow=boot
	scene.add_child(boot)
	ice=load("res://scenes/world/mountain_glacier.gd").new()
	ice.mtn=scene
	scene.add_child(ice)
	ice.cr=M.gl_cracks()
	ice._ice_mat=ShaderMaterial.new()
	ice._puff=GPUParticles3D.new()
	ice.add_child(ice._puff)
	ice._build_pieces()
	sp=load("res://scenes/world/mountain_spires.gd").new()
	sp.mtn=scene
	scene.add_child(sp)
	sp._u0=M.SP_U0
	sp._u1=M.sp_u1()
	sp._h0=M.height(sp._u0)
	sp._h1=M.height(sp._u1)
	sp._nz.seed=7979
	sp._nz.frequency=.45
	sp._cab_sl=sp._cable_sl()
	sp._gen_layout()
	for e in sp.SPIRES:
		var u:float=M.SP_U0+e[0]/M.len_per_u(M.SP_U0)
		var center:Vector3=M.point(u)+M.outward(u)*e[1]
		center.y=lerpf(sp._h0,sp._h1,e[0]/M.SP_LEN)+e[2]
		var sf:={"c":center,"r":e[3],"type":e[4],"sharp":e[4].ends_with("needle"),"top":center.y,"kind":"cyl"}
		sp.surfs.append(sf)
		sp._build_spire(scene,sf)
	for i in 4: await physics_frame
	var landings:=0
	for i in sp.surfs.size():
		var sf:Dictionary=sp.surfs[i]
		if sf.sharp: continue
		var ray:=hit(sf.c)
		if ray.is_empty() or ray.collider.get_meta("surf_i",-1)!=i:
			print(i," ",sf.type," ",sf.c," ",ray," radius ",sf.r)
		check(not ray.is_empty() and ray.collider.get_meta("surf_i",-1)==i,"Missing landing %d"%i)
		var pick:Vector3=sp._pick_point(sf,1.,sf.top-.64,0)
		check(pick.is_finite() and pick.distance_to(sf.c)<sf.r*2.7+1.,"Axe contact")
		landings+=1
	print("Spire surfaces ",sp.surfs.size()," landing rays ",landings)
	var pi:=sample("hidden")
	check(pi>=0,"Hidden span")
	cam.position=boot.position+Vector3.UP*46.
	check(hit(boot.position).get("collider")==ice.pieces[pi].body,"Support before failure")
	var life:float=ice._strength(pi)
	boot.planted=false
	ice._load_bridges(life,[boot])
	check(ice._press.is_empty(),"Jump crossing")
	boot.planted=true
	boot.velocity.y=-8.
	boot.planted=false
	ice._load_bridges(.016,[boot])
	boot.planted=true
	boot.velocity.y=0.
	ice._load_bridges(.016,[boot])
	check(ice._press[pi]>.11,"Landing impulse")
	ice._load_bridges(1.,[])
	ice._load_bridges(life*.18,[boot])
	check(ice._press.has(pi) and ice.pieces[pi].ok,"First stress")
	ice._load_bridges(life,[])
	check(ice._press.is_empty() and ice.pieces[pi].ok,"Unloading")
	boot.is_sprinting=true
	boot.cargo=true
	ice._load_bridges(life*.35,[boot])
	ice._load_bridges(life*.46,[])
	check(not ice.pieces[pi].ok and ice.pieces[pi].stress.broken,"Delayed break under load")
	for i in 3: await physics_frame
	check(hit(boot.position).is_empty(),"No invisible floor")
	ledge_test(pi)
	var strong:=sample("strong")
	if strong>=0:
		ice._load_bridges(3.,[boot])
		ice._collapse(strong)
		check(ice.pieces[strong].ok,"Strong bridge")
	var weak:=sample("weak")
	if weak>=0:
		boot.is_sprinting=false
		boot.cargo=false
		cam.position=boot.position+Vector3.UP*46.
		var ally:=Boot.new()
		ally.snow=ally
		scene.add_child(ally)
		ally.position=boot.position
		ice._load_bridges(ice._strength(weak)*.53,[boot,ally])
		check(not ice.pieces[weak].ok,"Two players share the load")
	var grip:={"near":true,"t":.13,"win":.7,"tr":.2,"tr0":0.,"rem":1.8}
	check(ice._arrest_try(grip),"Timed arrest")
	ice._arrest_h(grip)
	check(grip.st=="anchor" and grip.grip==1. and grip.tex>0.,"Rope shock absorption")
	rescue_test(pi)
	print("Lids ",ice.pieces.size()," hidden ",pi," strong ",strong," weak ",weak)
	print("ALPINE_CHECK failures=",failures)
	quit(1 if failures else 0)
