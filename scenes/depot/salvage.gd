extends RefCounted
const HILL := preload("res://scenes/world/snow_hill_layout.gd")

# Stable indices on all peers, including bends and switchbacks.
static func route(tree: SceneTree) -> Array[Vector3]:
	var land = tree.get_first_node_in_group("terrain")
	var lake = tree.get_first_node_in_group("ice_lake")
	var spots: Array[Vector3] = []
	if not land:
		return spots
	var points := [Vector2(3,2480),Vector2(14,2466),Vector2(-6,2422),Vector2(9,2388),
		Vector2(-7,2340),Vector2(-9,2308),Vector2(2,1910)]
	# Corridor centres; skip water cuts after the ice layout has been built.
	var maze=tree.current_scene.find_child("Toros",true,false)
	if maze and maze.has_method("_cell_center"):
		for r in range(0,maze._rows,2):
			for shift in [-8,0,9]:
				var c:int=maze._cols/2+shift+roundi(3.*sin(r*2.+shift))
				if c>=0 and c<maze._cols and not maze._crev_cells.has(Vector2i(c,r)):
					points.append(maze._cell_center(c,r))
	for i in 32:
		points.append(Vector2(15.*sin(i*4.8),1858-i*54))
	for i in 42:
		points.append(HILL.at(HILL.total()*(i+.33)/42.)+Vector2(4.*sin(i*7.),0))
	for i in 22:
		points.append(WasteLayout.point_at(WasteLayout.length()*(i+.15)/22.)+Vector2(3.*cos(i),0))
	for i in 17:
		var v := AvalancheLayout.path_point(AvalancheLayout.LENGTH*(i+.4)/17.)
		points.append(Vector2(v.x+2.6*sin(i),v.z))
	for v in points:
		var y: float = land.height_at(v.x,v.y)
		if v.y>160 and v.y<2315:
			if lake and lake.is_hole(v.x,v.y,1.): continue
			y = IceRiver.river_y(v.y)
		spots.append(Vector3(v.x,y+.085,v.y))
	for i in 39:
		var u := (i+.35)/39.
		if (u>.58 and u<.63) or MountainLayout.spire_d(u)<2.: continue
		var m := MountainLayout.point(u)
		if MountainLayout.in_glacier(u):
			var along := (u-MountainLayout.GL_U0)*MountainLayout.len_per_u(MountainLayout.GL_U0)
			if MountainLayout.gl_crack_at(along,0.,.6)>=0: continue
			m.y=MountainLayout.gl_h(along,0.)
		spots.append(m+Vector3.UP*.09)
	for i in 8:
		spots.append(MountainLayout.road_at(MountainLayout.road_len()*(i+.33)/8.)+Vector3.UP*.1)
	# Append so existing metal IDs remain stable across peers.
	if land.has_method("world_half_width"):
		for site in preload("res://scenes/world/frontier.gd").CAMPS:
			for offset in [Vector2(2.2,1.9), Vector2(-1.6,3.8), Vector2(1.1,-3.3), Vector2(-6.3,-1.3)]:
				var p:Vector2 = site+offset
				spots.append(Vector3(p.x,land.height_at(p.x,p.y)+.085,p.y))
	return spots
