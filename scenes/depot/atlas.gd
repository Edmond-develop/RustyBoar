extends Control
## North-up survey. Only markers move every tick. Sample terrain over a
## number of frames so opening the atlas doesn't stall multiplayer.
const World := preload("res://scenes/world/frontier.gd")
const HILL := preload("res://scenes/world/snow_hill_layout.gd")
const Station := preload("res://scenes/depot/station.gd")
const SEA := Color("08243a")
const PAPER := Color("0d3a51")
const GRID := Color("34768f80")
const GOLD := Color("ffcb6e")
const MINT := Color("6bffe0")
const FRIEND := Color("ff9f91")
const W := 292
const H := 192
var depot
var person
var menu
var land
var lake
var maze
var focus: Node3D
var center := Vector2.ZERO
var zoom := 2.4
var path := PackedVector2Array()
var source: Image
var relief: ImageTexture
var sample_origin := Vector2.ZERO
var extent := Vector2.ZERO
var sample_i := 0
var refresh_in := .0
var track: VBoxContainer
var targets := []
var statuses := []
var dragging := false
var overview := false
var _ui_time := 0.

func setup(owner_menu,side):
	menu=owner_menu
	depot=menu.depot
	person=menu.person
	land=get_tree().get_first_node_in_group("terrain")
	lake=get_tree().get_first_node_in_group("ice_lake")
	maze=get_tree().current_scene.find_child("Toros",true,false)
	clip_contents=true
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	var controls=menu.row(side,8)
	for k in [-1,1]:
		var b=menu.button(controls,"−" if k<0 else "+",magnify.bind(1.7 if k>0 else 1./1.7))
		b.custom_minimum_size.x=96
	menu.button(side,"Весь мир",show_world)
	menu.button(side,"Весь маршрут",show_route)
	track=menu.column(side,5)
	roster()
	locate(person)
	resized.connect(rebuild)
	path.append(Vector2(7.5,2479))
	for z in [2320,2170,1940,1903,1620,1200,630,225,164,-44]:
		path.append(Vector2(0,z))
	for i in 202: path.append(HILL.at(HILL.total()*i/201.))
	for i in 86: path.append(WasteLayout.point_at(WasteLayout.length()*i/85.))
	for i in 65: path.append(xz(AvalancheLayout.path_point(AvalancheLayout.LENGTH*i/64.)))
	for i in 280: path.append(xz(MountainLayout.point(i/279.)))
	for i in 41: path.append(xz(MountainLayout.road_at(MountainLayout.road_len()*i/40.)))
	path.append(xz(MountainLayout.summit()))

func xz(v:Vector3)->Vector2:
	return Vector2(v.x,v.z)

func project(v:Vector2)->Vector2:
	var local:=v-center
	if overview: local=Vector2(-local.y,local.x)
	return local*zoom+size*.5

func roster():
	var now: Array=[person]
	var shipment=get_tree().get_first_node_in_group("shipment")
	if shipment: now.append(shipment)
	for f in get_tree().get_nodes_in_group("player"):
		if f!=person and f.can_process(): now.append(f)
	if now!=targets:
		targets=now
		statuses.clear()
		for c in track.get_children():
			c.hide()
			c.queue_free()
		for f in now:
			var title: String="Полюс-1"
			if f==person: title="Вы"
			elif f!=shipment: title=("Дрон %d"%(f.peer_id-1000) if f.is_bot else Network.get_player_name(f.peer_id)).left(16)
			var b=menu.button(track,title,locate.bind(f))
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text=true
			b.custom_minimum_size=Vector2(200,37)
			statuses.append(menu.label(track,"",14,MINT if f==person else GOLD if f==shipment else FRIEND))
	for i in targets.size():
		var f=targets[i]
		var d:float=f.global_position.distance_to(person.global_position)
		var dist: String=("%d м"%roundi(d)) if d<1000 else ("%.2f км"%(d*.001))
		if f==person: dist="Высота  %d м"%roundi(person.global_position.y)
		elif f==shipment:
			dist+="   Доставлен" if f.is_delivered else "   Корпус %d%%"%roundi(f.get_condition()*100.)
		elif f.is_dead: dist+="   Сломан"
		elif f.on_shift: dist+="   На складе"
		statuses[i].text=dist

func locate(node):
	if not is_instance_valid(node): return
	focus=node
	overview=false
	center=xz(node.global_position)
	zoom=maxf(zoom,2.4)
	rebuild()

func show_world():
	focus=null
	overview=false
	center=Vector2(0,World.CENTER_Z)
	zoom=clampf(minf((size.x-32.)/(World.MAX_X*2.),(size.y-64.)/(World.Z[0]-World.Z[-1])),.008,24.)
	rebuild()

func show_route():
	focus=null
	overview=true
	center=Vector2(0,-1440)
	zoom=maxf(.04,(size.x-88.)/8130.)
	rebuild()

func magnify(factor:float):
	overview=false
	zoom=clampf(zoom*factor,.008,24.)
	rebuild()

func _gui_input(event):
	if overview:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_WHEEL_UP]:
			var v:Vector2=(event.position-size*.5)/zoom
			center+=Vector2(v.y,-v.x)
			zoom=1.35
			overview=false
			rebuild()
			accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: dragging=event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor:Vector2=event.position-size*.5
			var before:=center+anchor/zoom
			magnify(1.4 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.4)
			center=before-anchor/zoom
			focus=null
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			dragging=false
			return
		focus=null
		overview=false
		center-=event.relative/zoom
		rebuild()

func rebuild():
	refresh_in=.09
	source=null
	queue_redraw()

func _process(dt):
	if not is_visible_in_tree() or size.x<10.: return
	_ui_time-=dt
	if _ui_time<=0.:
		_ui_time=.1
		roster()
		if is_instance_valid(focus):
			center=xz(focus.global_position)
			if relief and source==null and refresh_in<=0. and (center-sample_origin-extent*.5).length()*zoom>48.: rebuild()
		queue_redraw()
	if refresh_in>0.:
		refresh_in-=dt
		if refresh_in<=0.:
			extent=(size+Vector2(150,150))/zoom
			sample_origin=center-extent*.5
			sample_i=0
			relief=null
			source=Image.create_empty(W,H,false,Image.FORMAT_RGB8)
	if source: sample()

func sample():
	var until:=Time.get_ticks_usec()+1700
	var step:=extent/Vector2(W,H)
	var previous:=0.
	while sample_i<W*H:
		var col:=sample_i%W
		var row:=sample_i/W
		var v:=sample_origin+Vector2(col,row)*step
		var color:=SEA
		if overview:
			var rel:=v-center
			v=center+Vector2(rel.y,-rel.x)
		if land and World.inside(v.x,v.y):
			if v.y>160 and v.y<2315 and absf(v.x)<IceRiver.hw_at(v.y):
				color=Color("155672")
				if lake and lake.is_hole(v.x,v.y): color=SEA
			else:
				var h:float=land.height_at(v.x,v.y)
				var grade:=clampf((h-previous)/step.x,-1.,1.) if col>0 else 0.
				var light:=clampf(.27+h*.00073-grade*.22,.04,.96)
				color=PAPER.lerp(Color("52a697"),light)
				if fposmod(h,25.)<1.6 and h>3: color=color.lightened(.11)
				previous=h
		source.set_pixel(col,row,color)
		sample_i+=1
		if sample_i%48==0 and Time.get_ticks_usec()>until: return
	relief=ImageTexture.create_from_image(source)
	source=null
	queue_redraw()

func _draw():
	if size.x<10.: return
	draw_rect(Rect2(Vector2.ZERO,size),SEA)
	if relief:
		var origin:=size*.5-extent*zoom*.5 if overview else project(sample_origin)
		draw_texture_rect(relief,Rect2(origin,extent*zoom),false)
	var grid:float=10.**ceilf(log(45./zoom)/log(10.))
	if grid*zoom>180.: grid*=.5
	var gap:=grid*zoom
	var start:=project(Vector2.ZERO)
	var x:=fposmod(start.x,gap)
	while x<size.x:
		draw_line(Vector2(x,0),Vector2(x,size.y),GRID)
		x+=gap
	var y:=fposmod(start.y,gap)
	while y<size.y:
		draw_line(Vector2(0,y),Vector2(size.x,y),GRID)
		y+=gap
	if maze and zoom>.45 and absf(center.y-2062)<120.+size.y*.5/zoom:
		for r in maze._h.size():
			for c in maze._h[r].size():
				if maze._h[r][c]:
					var a:=project(Vector2(maze._x0+c*maze.cell,maze.z_south-r*maze.cell))
					draw_line(a,a+Vector2.RIGHT*maze.cell*zoom,Color("80bac7"),2.)
		for r in maze._v.size():
			for c in maze._v[r].size():
				if maze._v[r][c]:
					var a:=project(Vector2(maze._x0+c*maze.cell,maze.z_south-r*maze.cell))
					draw_line(a,a+Vector2.UP*maze.cell*zoom,Color("80bac7"),2.)
	if not overview:
		for site in World.CAMPS:
			var c := project(site)
			if not Rect2(Vector2.ZERO,size).grow(10.).has_point(c): continue
			draw_colored_polygon(PackedVector2Array([c+Vector2(-6,4),c+Vector2(0,-6),c+Vector2(6,4)]),MINT)
			if zoom>.16: caption(c+Vector2(10,4),"Лагерь",Color.WHITE,14)
		if zoom<.1: caption(Vector2(15,48),"Лагеря с обогревом",MINT,14)
	var trackline:=PackedVector2Array()
	for v in path: trackline.append(project(v))
	if overview or zoom<.65:
		draw_polyline(trackline,Color("93e1cc"),2.3,true)
	else:
		for i in range(1,trackline.size()):
			if path[i-1].y>160.: continue
			if (path[i]-path[i-1]).length()>150: continue
			draw_line(trackline[i-1],trackline[i],Color("72b9a2"),2.,true)
	for s in depot.stations:
		var a:=project(xz(s.global_position))
		var tint:=MINT if depot.checkpoint>=s.index else Color("c2dfe7")
		if zoom>1.:
			draw_rect(Rect2(a+Vector2(-6.2,-8.4)*zoom,Vector2(12.4,9.4)*zoom),Color("0a3145"))
		draw_rect(Rect2(a-Vector2(5,5),Vector2(10,10)),tint)
		var offset:=Vector2(12,-10)
		if overview:
			var left:=clampf(a.x-37.,16.,size.x-148.)
			var top:float=size.y*.5+[-119.,107.,-120.,157.,-166.][s.index]
			var tag:=Vector2(left,top)
			draw_polyline(PackedVector2Array([a,Vector2(a.x,top+9),tag+Vector2(0,9)]),tint,1.3,true)
			offset=tag-a
		elif zoom<.07: continue
		elif zoom<.1: offset=Vector2(18,5) if s.index%2==0 else Vector2(-153,5)
		elif zoom>1.: offset=Vector2(11,-22)
		caption(a+offset,"%02d  %s"%[s.index+1,Station.NAMES[s.index]],tint,14)
	if overview:
		caption(Vector2(15,size.y*.5+107),"СТАРТ",Color.WHITE,14)
		caption(Vector2(size.x-66,size.y*.5-80),"ПИК",Color.WHITE,14)
		caption(Vector2(17,size.y-28),"Выберите участок, чтобы приблизить",MINT,15)
	elif zoom>=.07:
		for landmark in [[Vector2(7.5,2479),"Корабль"],[Vector2(-10,2174),"Вход в лабиринт"],[Vector2(10,1926),"Шлюз"],[xz(MountainLayout.summit()),"Пик"]]:
			caption(project(landmark[0])+Vector2(12,-18),landmark[1],Color.WHITE,15)
	var placed: Array[Vector2]=[]
	for f in targets:
		if not is_instance_valid(f): continue
		var a:=project(xz(f.global_position))
		var pos:=a.clamp(Vector2(14,14),size-Vector2(14,14))
		var cargo:bool=f.is_in_group("shipment")
		var col:=GOLD if cargo else MINT if f==person else FRIEND
		for other in placed:
			if other.distance_to(pos)<19.:
				pos.x+=21 if pos.x<size.x-38 else -21
		placed.append(pos)
		if pos.distance_to(a)>1.:
			draw_line(pos,pos+(a-pos).limit_length(19.),col,1.2,true)
		draw_circle(pos,11.,SEA)
		if cargo:
			draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-10),pos+Vector2(9,0),pos+Vector2(0,10),pos+Vector2(-9,0)]),GOLD)
			if not overview:
				caption((pos+Vector2(14,12)).clamp(Vector2(12,18),size-Vector2(82,8)),"Полюс-1",GOLD,14)
		else:
			var dir:=xz(-f.visual.global_basis.z).normalized()
			if f==person: dir=xz(-person.camera_pivot.global_basis.z).normalized()
			if dir.length_squared()<.01: dir=Vector2.UP
			if overview: dir=Vector2(-dir.y,dir.x)
			var n:=dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([pos+dir*11,pos-dir*6+n*7,pos-dir*4,pos-dir*6-n*7]),col)
			if f!=person:
				var title: String="Дрон %d"%(f.peer_id-1000) if f.is_bot else Network.get_player_name(f.peer_id)
				caption((pos+Vector2(13,5)).clamp(Vector2(12,18),size-Vector2(118,8)),title.left(13),col,14)
	if overview:
		caption(Vector2(16,25),"ЮГ",Color.WHITE,14)
		caption(Vector2(size.x-86,25),"СЕВЕР  →",Color.WHITE,14)
		return
	caption(Vector2(16,25),"↑  СЕВЕР",Color.WHITE,14)
	draw_line(Vector2(16,size.y-19),Vector2(16+gap,size.y-19),Color.WHITE,3)
	caption(Vector2(16,size.y-27),"%d м"%roundi(grid),Color.WHITE,14)

func caption(at:Vector2,title:String,col:Color,px:int):
	draw_string(ThemeDB.fallback_font,at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
