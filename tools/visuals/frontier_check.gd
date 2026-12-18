extends SceneTree


var land
var space: PhysicsDirectSpaceState3D
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func ground(x:float,z:float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x,1100,z),Vector3(x,-400,z))
	query.hit_back_faces=false
	var hit:=space.intersect_ray(query)
	checks+=1
	if hit.is_empty() or not hit.collider.is_in_group("safe_ground"):
		if failures<10: print("No floor at ",x," ",z)
		failures+=1
		return 0.
	return hit.position.y

func run():
	var World=load("res://scenes/world/frontier.gd")
	var start:=Time.get_ticks_msec()
	land=load("res://scenes/world/terrain.gd").new()
	root.add_child(land)
	await physics_frame
	await physics_frame
	space=land.get_world_3d().direct_space_state
	print("terrain ms ",Time.get_ticks_msec()-start," children ",land.get_child_count())
	for i in World.OLD_HALF.size():
		var z:float=(World.Z[i]+World.Z[i+1])*.5
		var width:float=land.world_half_width(z)
		assert(width == [810.,2970.,7902.,1548.,1356.][i])
		for side in [-1.,1.]:
			ground(side*(width-5.),z)
			for x in [270,522,810,1356,1548,2970]:
				if x>=width: continue
				for p in 44:
					var v := lerpf(World.Z[i]-3.,World.Z[i+1]+3.,p/43.)
					var a:=ground(side*(x-.035),v)
					var b:=ground(side*(x+.035),v)
					if absf(a-b)>2.:
						if failures<10: print("Split ",x," ",v," ",a-b)
						failures+=1
			if i>0:
				for x in range(60,mini(width,World.OLD_HALF[i-1]*3.)-5,37):
					for offset in [-.04,.04]: ground(side*x, World.Z[i]+offset)
	var flanks=load("res://scenes/world/flank_mesh.gd")
	var cache:={}
	for j in 400:
		var z:=lerpf(2540.,-5310.,j/400.)
		for x0 in [270.,522.,810.,1548.,2970.]:
			var x:float=(x0+fmod(j*.35,2.9))*(-1. if j%2==0 else 1.)
			if absf(x)>land.world_half_width(z)-3.: continue
			var err:=absf(ground(x,z)-flanks.surface(land,x,z,cache))
			if err>.035:
				if failures<10: print("Height mismatch ",x," ",z," ",err)
				failures+=1
	for p in World.CAMPS:
		var offset:float=ground(p.x,p.y)-land.height_at(p.x,p.y)
		if absf(offset)>.08:
			print("Unlevel camp ",p," ",offset)
			failures+=1
	for z in [2452.,1260.,-960.,-2950.,-3700.,-4640.]:
		for side in [-1.,1.]:
			var first := 50 if z>2300. else (560 if z>0. else (211 if z<-4250. else 120))
			var prev:=ground(first*side,z)
			var steep:=0
			for i in range(first+3,int(land.world_half_width(z))-140,3):
				var y:=ground(i*side,z)
				if absf(y-prev)>2.7:
					if steep<3: print("Steep at ",i*side," y ",y)
					steep+=1
				prev=y
			print("TRAVERSE ",side," ",z," steep ",steep)
	print("FLOOR ",checks," misses ",failures)
	quit(1 if failures>0 else 0)
