extends Control
# Rendered directly onto the console glass, never onto the player's HUD.
const PAPER:=Color("#f5fbff")
const ALERT:=Color("#ff7041")
var flight
var kind:String
var glass_mesh:MeshInstance3D
var font:Font=ThemeDB.fallback_font
const TEAL:=Color("#66ffde")
const AMBER:=Color("#ffb457")
const BACK:=Color("#03132b")
const WELL:=Color("#09294b")
var heading:Font
var accent:Color
static func face(width:float,weight:float,tracking:int)->FontVariation:
	var cut:=FontVariation.new()
	cut.base_font=ThemeDB.fallback_font
	cut.variation_transform=Transform2D(Vector2(width,0.),Vector2(-.058,1.),Vector2.ZERO)
	cut.variation_embolden=weight
	cut.spacing_glyph=tracking
	return cut

func design():
	font=face(.94,.18,1)
	match kind:
		"order":
			heading=face(1.05,.64,2)
			accent=Color("53ebff")
		"lock", "outside":
			heading=face(.95,.62,2)
			accent=TEAL
		"radar":
			heading=face(.91,.42,1)
			accent=Color("6baaff")
		"up", "down":
			heading=face(.95,.51,2)
			accent=AMBER
		_:
			heading=face(.94,.47,1)
			accent=[Color("53ddff"),TEAL,AMBER,Color("af96ff"),AMBER,AMBER][int(kind.trim_prefix("unit"))]




static func mount(owner_node,mode:String,pos:Vector3,width:float,height:float,yaw:=0.,surface:Node3D=null):
	var vp:=SubViewport.new()
	var pixels:int={"order":1440,"radar":1300,"tug":1248}.get(mode,1050)
	vp.size=Vector2i(pixels,roundi(pixels*height/width))
	var canvas:=vp.size
	if mode=="order":
		vp.size_2d_override=canvas
		vp.size_2d_override_stretch=true
		vp.size=canvas*3/2
	vp.disable_3d=true
	vp.transparent_bg=false
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	owner_node.add_child(vp)
	var panel=load("res://scenes/flight/display.gd").new()
	panel.flight=owner_node
	panel.kind=mode
	if mode not in ["order","tug"]: panel.design()
	panel.size=canvas
	vp.add_child(panel)
	var glass:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(width,height)
	var display:=ShaderMaterial.new()
	display.shader=preload("res://scenes/flight/terminal.gdshader")
	display.set_shader_parameter("screen_tex",vp.get_texture())
	display.set_shader_parameter("weather",preload("res://assets/expedition/weather.png"))
	display.set_shader_parameter("order",mode=="order")
	display.set_shader_parameter("rescue",mode=="tug")
	quad.material=display
	glass.mesh=quad
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.rotation.y=yaw
	glass.position=pos
	var parent:Node3D=surface if surface else owner_node
	parent.add_child(glass)
	panel.glass_mesh=glass
	return panel

func refresh():
	get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func line(s:String,x:float,y:float,pt:int,c:=PAPER,w:=1000.):
	if heading and (kind!="radar" or flight.nav.active()):
		var cut:=heading if pt>=45 else font
		var width:=minf(w,size.x-x-22.)
		var span:=cut.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		if span>width: pt=maxi(16,floori(pt*width/span))
		draw_string(cut,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)
	else: draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,w,pt,c)

func tile(x:float,y:float,w:float,h:float,col:Color,r:=16):
	var sb:=StyleBoxFlat.new()
	sb.bg_color=col
	sb.set_corner_radius_all(r)
	draw_style_box(sb,Rect2(x,y,w,h))

const INK:=Color("#020913")
const CYAN:=Color("#39daff")
const MINT:=Color("#83eaff")
const GOLD:=Color("#ffa21e")
const CELL:=Color("#0d3151")
const DIM:=Color("#76b7e7")
const EDGE:=Color("#175483")
const PANEL:=Color("#04172b")
const ACTION:=Rect2(1022,381,385,68)
const SCAN:=preload("res://assets/expedition/courier_scan.svg")
var cursor:=Vector2(1300,422)
var page:=0
var brightness:=1
var grid:=true
var history:=PackedFloat32Array()

func hover()->int:
	for i in 3:
		if Rect2(131+i*292,17,287,59).has_point(cursor): return i
	for i in 4:
		if Rect2(22,83+i*77,74,76).has_point(cursor): return [0,4,2,3][i]
	if Rect2(1312,17,94,59).has_point(cursor): return 3
	return -1

func over_action()->bool:
	if not ACTION.has_point(cursor): return false
	var u:=cursor-ACTION.position
	return u.x>=33.*(1.-u.y/ACTION.size.y)

func click()->bool:
	var hit:=hover()
	if hit>=0: page=hit
	elif page==3:
		for i in 3:
			if Rect2(502+145*i,179,128,57).has_point(cursor):
				brightness=i
				glass_mesh.mesh.material.set_shader_parameter("strength",[.7,1.,1.35][i])
		if Rect2(502,265,418,57).has_point(cursor): grid=not grid
	return over_action()

func _draw():
	if not flight: return
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	match kind:
		"order": _manifest()
		"radar":
			if flight.nav.active():
				draw_set_transform(Vector2.ZERO,0.,size/Vector2(1050.,360.))
				chart(flight)
			else: _navigation()
		_: _service()
		"tug": _rescue()

# All glyphs and scales are drawn in the same coordinate system as the pointer.
func trace(points:Array,col:Color,width:=2.):
	draw_polyline(PackedVector2Array(points),col,width,true)

func panel(x:float,y:float,w:float,h:float,fill:Color,edge:=EDGE,slant:=0.,glow:=false):
	var c:=minf(12.,h*.21)
	var path:=PackedVector2Array([Vector2(x+maxf(0.,-slant),y+c),Vector2(x+c+maxf(0.,-slant),y),Vector2(x+w-maxf(0.,slant)-c,y),
		Vector2(x+w-maxf(0.,slant),y+c),Vector2(x+w,y+h-c),Vector2(x+w-c,y+h),
		Vector2(x+c,y+h),Vector2(x,y+h-c),Vector2(x+maxf(0.,-slant),y+c)])
	draw_colored_polygon(path,fill)
	if glow:
		draw_polyline(path,Color(edge,.1),17.,true)
		draw_polyline(path,Color(edge,.34),7.,true)
	draw_polyline(path,edge,2. if glow else 1.15,true)

func halo(p:Vector2,r:float,c:Color):
	for i in range(5,0,-1):
		draw_circle(p,r*i,Color(c,.025*(6-i)))
	draw_circle(p,r*.51,c,true,-1.,true)

func glyph(name:String,p:Vector2,c:Color,k:=1.,rotation:=0.):
	draw_set_transform(p,rotation,Vector2.ONE*k)
	match name:
		"nav":
			draw_colored_polygon(PackedVector2Array([Vector2(-17,0),Vector2(17,-17),Vector2(5,17),Vector2(-3,6),Vector2(8,-7),Vector2(-6,2)]),c)
			trace([Vector2(-6,6),Vector2(-11,14)],c,3.)
		"route":
			for y in [-13,1]:
				trace([Vector2(-15,y+12),Vector2(0,y),Vector2(15,y+12)],c,6.)
		"box":
			trace([Vector2(0,18),Vector2(16,9),Vector2(16,-9),Vector2(0,-18),Vector2(-16,-9),Vector2(-16,9),Vector2(0,18),Vector2(0,0),Vector2(-16,-9)],c,3.)
			trace([Vector2(0,0),Vector2(16,-9)],c,3.)
			trace([Vector2(-8,-13),Vector2(8,-5),Vector2(8,3)],c,3.)
		"stats":
			for i in 3: draw_rect(Rect2(-16+i*12,4-i*11,8,11+i*11),c)
		"gear":
			draw_arc(Vector2.ZERO,12.,0.,TAU,32,c,8.,true)
			for i in 8:
				var v:=Vector2.from_angle(PI*.25*i)
				draw_line(v*13.,v*19.,c,6.,true)
		"pin":
			draw_circle(Vector2(0,-5),15.,c,true,-1.,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-13,2),Vector2(0,21),Vector2(13,2)]),c)
			draw_circle(Vector2(0,-5),6.,INK,true,-1.,true)
		"bag":
			draw_arc(Vector2(0,-7),7.,PI,TAU,20,c,4.,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-13,-6),Vector2(13,-6),Vector2(17,16),Vector2(-17,16)]),c)
			draw_circle(Vector2(0,3),3.,INK)
			draw_line(Vector2(0,4),Vector2(0,9),INK,3.)
		"power":
			draw_colored_polygon(PackedVector2Array([Vector2(2,-18),Vector2(11,-18),Vector2(3,-3),Vector2(12,-3),Vector2(-6,18),Vector2(-2,3),Vector2(-11,3)]),c)
		"cool":
			for i in 6:
				var v:=Vector2.from_angle(i*PI/3.)
				draw_line(Vector2.ZERO,v*18.,c,3.,true)
				trace([v*13.+v.orthogonal()*5.,v*8.,v*13.-v.orthogonal()*5.],c,2.)
		"hull":
			trace([Vector2(-12,10),Vector2(-7,-12),Vector2(0,-17),Vector2(7,-12),Vector2(12,10),Vector2(0,16),Vector2(-12,10)],c,4.)
			draw_line(Vector2(0,-14),Vector2(0,13),c,3.)
	draw_set_transform(Vector2.ZERO)

func ellipse(p:Vector2,r:Vector2,c:Color,width:=1.,a:=0.,b:=TAU):
	var path:=PackedVector2Array()
	for i in 97: path.append(p+Vector2.from_angle(lerpf(a,b,i/96.))*r)
	draw_polyline(path,c,width,true)

func orbit(center:Vector2,r:Vector2):
	if grid:
		for i in 5: ellipse(center,r*(.58+i*.12),Color("#134375"),1.)
		for i in 72:
			var v:=Vector2.from_angle(TAU*i/72.)*r
			draw_line(center+v*.49,center+v*1.03,Color("#0b2842") if i%6 else EDGE,1.,true)
			draw_line(center+v*.97,center+v,Color("#2682bb"),1.7)
			if i%12==0: halo(center+v*.817,3.,MINT)
	ellipse(center,r*.755,Color("#1685cc"),1.6)
	ellipse(center,r*.757,GOLD,2.,2.46,PI)
	var target:=center-Vector2(r.x*.757,0)
	halo(target,11.,GOLD)
	draw_arc(target,16.,0.,TAU,48,GOLD,3.8,true)
	var a:float=1.116+flight.distance/flight.LENGTH*(PI-1.116)
	var here:=center+Vector2.from_angle(a)*r*.755
	halo(here,8.,CYAN)
	glyph("nav",here,PAPER,.92,1.56+a)

func _manifest():
	var active:bool=flight.terminal
	var hit:=hover() if active else -1
	var current:=0 if page==4 else page
	for i in 3:
		var x:=131+i*292
		var on:=current==i
		var hot:=on or hit==i
		panel(x,17,284,59,Color("#033664") if on else (CELL if hot else Color("#020e1d")),CYAN if hot else EDGE,25.,on)
		glyph(["nav","route","hull"][i],Vector2(x+59,46),MINT if hot else DIM)
		line(["Навигация","Маршрут","Диагностика"][i],x+94,55,24,PAPER if hot else DIM)
	panel(1312,17,94,59,CELL if hit==3 or page==3 else INK,CYAN if hit==3 or page==3 else EDGE)
	glyph("gear",Vector2(1358,46),DIM)
	trace([Vector2(1007,68),Vector2(1032,68),Vector2(1045,56),Vector2(1291,56),Vector2(1300,65)],EDGE,1.4)
	for i in 10: draw_rect(Rect2(1130+9*i,51,4,10),EDGE)
	for i in 4:
		var idx:int=[0,4,2,3][i]
		var lit:=page==idx or hit==idx
		var y:=83+i*77
		panel(22,y,74,76,Color("#073561") if lit else Color("#020e1d"),CYAN if lit else CELL,0.,lit)
		glyph(["nav","box","stats","gear"][i],Vector2(59,y+37),MINT if lit else DIM)
	panel(125,96,349,352,Color("#02152c"),EDGE)
	var center:=Vector2(298,315)
	if grid:
		for i in 4: ellipse(center,Vector2(162,86)*(1.-i*.227),EDGE)
		for i in 24:
			var v:=Vector2.from_angle(i*PI/12.)*Vector2(162,86)
			draw_line(center+v*.4,center+v*1.038,CELL,1.3,true)
			if i%4==0: halo(center+v,4.,CYAN)
		ellipse(Vector2(298,245),Vector2(159,87),Color("#135186"))
	draw_texture_rect(SCAN,Rect2(125,107+sin(Time.get_ticks_msec()*.002)*4.,347,279),false)
	trace([Vector2(125,412),Vector2(125,429),Vector2(145,448),Vector2(209,448)],CYAN)
	if page==0:
		panel(489,96,455,185,PANEL)
		line("Орбитальная почта",515,137,26,DIM)
		glyph("pin",Vector2(538,188),DIM,1.18)
		line("Борея",579,206,51)
		line("Станция «Пик»   /   700 м",519,252,26)
		for i in 2:
			var x:=489+i*232
			panel(x,301,218,82,PANEL)
			glyph("box" if i==0 else "bag",Vector2(x+36,343),DIM)
			line("Груз" if i==0 else "Оплата",x+71,331,18,DIM)
			line("1 контейнер" if i==0 else "1 000 кр",x+71,364,22)
	else: _details()
	panel(489,401,455,47,Color("#051526"),EDGE,-24.)
	var x:=526.
	for i in 76:
		var bar:=1.+float(i*19%7)*.39
		draw_rect(Rect2(x,411,bar,27),Color("#9dbbd6"))
		x+=bar+1.77
	line("RB-007",852,431,18,DIM)
	orbit(Vector2(1197,227),Vector2(210,144))
	var hot:=active and over_action()
	var accepted:bool=flight.accepted
	var tint:=Color("#0ab5ed") if accepted else (Color("#ff9719") if hot else Color("#ff8210"))
	panel(ACTION.position.x,ACTION.position.y,ACTION.size.x,ACTION.size.y,tint,MINT if accepted else Color("#ffcb53"),-33.,true)
	line("В работе" if accepted else "Принять",1133,426,32,INK)
	trace([Vector2(1343,403),Vector2(1355,415),Vector2(1343,427)],INK,6.)
	if active: _pointer()

func _pointer():
	var pts:=PackedVector2Array([cursor,cursor+Vector2(4,27),cursor+Vector2(10,20),cursor+Vector2(19,31),cursor+Vector2(24,27),cursor+Vector2(16,16),cursor+Vector2(26,14)])
	draw_polyline(pts,INK,4.,true)
	draw_colored_polygon(pts,PAPER)

func _details():
	var f=flight
	panel(489,96,455,287,PANEL)
	if page==1:
		line("До входа в атмосферу",515,136,24,DIM)
		line("%d м"%ceili(f.LENGTH-f.distance),515,195,46)
		for j in 3:
			draw_circle(Vector2(527,240+49*j),7.,GOLD if j==1 else CYAN)
			if j<2: draw_line(Vector2(527,247+49*j),Vector2(527,282+49*j),EDGE,2.)
			line(["Выход с орбиты","Пояс астероидов","Посадочная площадка"][j],553,248+49*j,24)
	elif page==2:
		for i in 5:
			var readout:String=["Пробоина" if f.breach>=0 else "Норма","%d %%"%roundi(100.*f.systems.levels[0]),"%d %%"%roundi(100.*f.systems.levels[1]),"%d кПа"%roundi(f.pressure()*101.),str(f.outside_count())][i]
			line(["Обшивка","Питание","Охлаждение","Шлюз","За бортом"][i],515,143+i*51,24,DIM)
			line(readout,762,143+i*51,24,ALERT if i<3 and _health(i)<1. else PAPER)
	elif page==3:
		line("Яркость терминала",515,144,26)
		for i in 3:
			var hot:=Rect2(502+145*i,179,128,57).has_point(cursor)
			panel(502+145*i,179,128,57,CELL if brightness==i or hot else INK,CYAN if brightness==i else (DIM if hot else EDGE))
			line(["70 %","100 %","135 %"][i],527+i*145,216,23)
		panel(502,265,418,57,CELL if grid else INK,DIM if Rect2(502,265,418,57).has_point(cursor) else EDGE)
		line("Сетка орбит",524,302,24)
		line("Вкл" if grid else "Выкл",829,302,24,MINT)
	else:
		line("Грузовая ведомость",515,145,27,DIM)
		line("RB-007",515,211,45)
		line("1 контейнер",515,264,27)
		line("Станция «Пик»",515,304,27)
		line("В работе" if f.accepted else "Ожидает подтверждения",515,352,23,MINT if f.accepted else GOLD)

func _health(index:int)->float:
	if index==0: return flight.repair/flight.REPAIR_TIME if flight.breach>=0 else 1.
	return flight.systems.levels[index-1]

func _navigation():
	var f=flight
	var mid:=Vector2(631,187)
	var radius:=Vector2(314,167)
	var now:=Time.get_ticks_msec()*.001
	panel(6,6,1287,387,Color("#020e1f"),EDGE)
	panel(18,19,302,361,Color("#03162a"),EDGE,22.)
	panel(958,19,322,361,Color("#03162a"),EDGE,-22.)
	for j in range(1,11):
		ellipse(mid,radius*.1*j,Color("#1673a8") if j%2==0 else CELL,1.65 if j%2==0 else 1.)
	for i in 72:
		var v:=Vector2.from_angle(TAU*i/72.)*radius
		if i%3==0: draw_line(mid+v*.12,mid+v,Color("#154473"),1.25,true)
		draw_line(mid+v*.96,mid+v*1.012,DIM if i%6==0 else EDGE,1.4,true)
		if i%18==0:
			draw_line(mid+v*.135,mid+v,CYAN,1.45,true)
			for k in [4,6,8]: halo(mid+v*.1*k,4.,CYAN)
	var sweep:=now*1.13
	for j in 9:
		draw_line(mid,mid+Vector2.from_angle(sweep-.021*j)*radius,Color(CYAN,.33-j*.035),2.,true)
	var danger:=false
	var nearest:=INF
	var warning:int=f.forecast(3.).index if f.pilot else -1
	for i in f.field.bodies.size():
		var rock=f.field.bodies[i]
		var pos:Vector3=rock.center(f.field.clock)
		var dz:float=pos.z-f.distance
		if rock.broken or dz<0. or dz>174.: continue
		var offset:Vector2=(Vector2(pos.x,pos.y)-f.offset)*Vector2(1.,-1.)
		var dir:=offset.limit_length(36.)/36.
		var at:=mid+dir*radius
		var risk:bool=i==warning
		var color:=Color("#ff3720") if risk else GOLD
		var r:float=rock.radius/36.
		if risk:
			danger=true
			nearest=minf(nearest,dz)
		draw_dashed_line(mid,at,Color(color,.66),1.6,7.)
		if risk: ellipse(at,radius*r,color,3.+sin(now*7.))
		halo(at,12.-.039*dz,color)
		draw_arc(at,11.,0.,TAU,32,color,3.,true)
	halo(mid,18.,CYAN)
	var pointer:=PackedVector2Array([mid+Vector2(-45,20),mid+Vector2(0,-38),mid+Vector2(45,20),mid+Vector2(0,5),mid+Vector2(-45,20)])
	draw_colored_polygon(pointer,Color("#128fe5"))
	draw_polyline(pointer,PAPER,4.,true)
	trace([mid+Vector2(-31,11),mid+Vector2(0,-9),mid+Vector2(31,11)],MINT,4.)
	line("БОРЕЯ   /   07",47,64,28,CYAN)
	line("%d м"%ceili(f.LENGTH-f.distance),43,132,48)
	line("ДО ЦЕЛИ",46,169,22,DIM)
	draw_line(Vector2(44,190),Vector2(267,190),EDGE,1.8)
	line(("%.1f м/с"%f.speed).replace(".",","),44,246,39)
	line("СКОРОСТЬ",46,282,22,DIM)
	for j in 13:
		var x:=51+j*17
		draw_line(Vector2(x,351),Vector2(x+8,312),GOLD if j<f.speed*13./28. else CELL,11.,true)
	line("КОНТУРЫ",990,62,26,CYAN)
	for i in 3:
		var amount:=_health(i)
		var tint:=CYAN if amount>=1. else ALERT
		var y:=114+i*66
		glyph(["hull","power","cool"][i],Vector2(1002,y+5),GOLD if i==1 else tint)
		line(["Корпус","Питание","Охлаждение"][i],1033,y,22)
		var percent:="%d%%"%roundi(100.*amount)
		draw_string(font,Vector2(1181,y),percent,HORIZONTAL_ALIGNMENT_RIGHT,78,22,PAPER if amount>=1. else ALERT)
		tile(1034,y+12,223,8,CELL,3)
		if amount>0.: tile(1034,y+12,223*amount,8,tint,3)
	var status:String="АВАРИЯ" if f.breach>=0 or not f.systems.healthy() else ("ШЛЮЗ" if f.outside_count() or f.occupant else ("РИСК УДАРА" if danger and f.pilot else ("В ПОЛЁТЕ" if f.pilot else "СТОЯНКА")))
	var critical:=status=="АВАРИЯ" or status=="РИСК УДАРА"
	if not critical and f.systems.faults()>0: status=f.systems.summary()
	elif not critical and f.pilot and f.dash_cooldown>0.: status="РЫВОК   %.1f с"%f.dash_cooldown
	if status=="РИСК УДАРА": status+="   %d м"%ceili(nearest)
	draw_string(font,Vector2(406,381),status,HORIZONTAL_ALIGNMENT_CENTER,451,23,ALERT if critical else MINT)
	# Live trace of main and lateral thrust.
	history.append(clampf((f.speed+.75*f.drift.length())/40.,0.,1.))
	if history.size()>61: history.remove_at(0)
	panel(990,291,272,74,INK)
	for i in 16:
		draw_line(Vector2(1003+i*16,297),Vector2(1003+i*16,358),CELL)
	for i in history.size():
		var x:=1248-(history.size()-1-i)*4
		var y:=354.-history[i]*52.
		draw_line(Vector2(x,355),Vector2(x,y),EDGE,2.)
		if i>0: draw_line(Vector2(x-4,354.-history[i-1]*52.),Vector2(x,y),CYAN,2.,true)

const RESCUE_BUTTONS:=[Rect2(498,314,230,83),Rect2(737,314,224,83),Rect2(970,314,239,83)]

func rescue_hit()->int:
	for i in RESCUE_BUTTONS.size():
		if RESCUE_BUTTONS[i].has_point(cursor): return i
	return -1

func _rescue():
	var f=flight
	var pod=f.boat
	var id:int=f.lost_id()
	var sos:bool=id!=0 and not f.passenger
	var destination:Vector3=f.members[id].pos if sos else f.DOCK
	var drift:Vector3=f.members[id].vel if sos else Vector3.ZERO
	var delta:Vector3=destination-f.tug_pos
	var ready:bool=pod.can_grip(f) if sos else pod.can_dock(f)
	var color:=MINT if ready else GOLD
	var bearing:Vector3=Basis.looking_at(f.tug_aim,Vector3.UP).inverse()*delta
	var center:=Vector2(260,210)
	var radius:=Vector2(213,166)
	var aim:=Vector2(bearing.x,bearing.z)
	var at:=center+aim.normalized()*radius*clampf(aim.length()/46.,.36,.91)
	var now:=Time.get_ticks_msec()*.001
	panel(8,8,1232,416,Color("#010e1d"),EDGE)
	panel(23,24,454,382,Color("#03132b"),EDGE)
	for k in range(1,7):
		ellipse(center,radius*k/6.,CYAN if k==6 else EDGE,2. if k%2==0 else 1.)
	for i in 48:
		var v:=Vector2.from_angle(i*TAU/48.)*radius
		if i%6==0:
			draw_line(center+v*.17,center+v,EDGE,1.8,true)
			halo(center+.83*v,4.,CYAN)
		draw_line(center+.94*v,center+v,DIM,1.5,true)
	var a:=now*1.5
	for i in 12:
		draw_line(center,center+radius*Vector2.from_angle(a-.018*i),Color(CYAN,.31-.025*i),3.,true)
	if delta.length()>.1:
		draw_dashed_line(center,at,color,2.5,8.)
		halo(at,12.,color)
		draw_arc(at,18.+2.*sin(now*4.),0.,TAU,32,color,3.,true)
		if absf(bearing.y)>.6:
			var up:=signf(bearing.y)
			trace([at+Vector2(-9,-25*up),at+Vector2(0,-33*up),at+Vector2(9,-25*up)],color,3.)
	halo(center,16.,CYAN)
	glyph("hull",center,MINT,1.85)
	for side in [-1,1]:
		trace([center+Vector2(side*21,-7),center+Vector2(side*41,20),center+Vector2(side*24,16)],CYAN,6.)
		draw_line(center+Vector2(side*14,28),center+Vector2(side*14,33+pod.spool*12),PAPER,4.)
	line("SAR 02",43,57,21,MINT)
	line("46 м",399,389,21,DIM)
	panel(498,25,711,87,PANEL)
	glyph("pin" if sos else "hull",Vector2(546,68),color,1.23)
	var target:="Сигнал SOS" if sos else ("На борту" if f.passenger else "Причал 02")
	if pod.mode==pod.Mode.ALIGN: target="Стыковка"
	elif pod.mode==pod.Mode.GRIP: target="Захват"
	elif pod.mode==pod.Mode.PARKED: target="В резерве"
	line(target,590,83,39,PAPER)
	var mode:="ФОРСАЖ" if pod.boost else ("ТОЧНЫЙ ХОД" if pod.trim else ("ТОРМОЗ" if pod.braking else "МАРШЕВЫЙ"))
	if pod.mode!=pod.Mode.FLIGHT: mode="АВТО"
	draw_string(font,Vector2(923,79),mode,HORIZONTAL_ALIGNMENT_RIGHT,261,27,GOLD if pod.boost else CYAN)
	var speed:float=(f.tug_vel-drift).length()
	line("ОТН. СКОРОСТЬ",510,158,24,DIM)
	line("ДИСТАНЦИЯ",886,158,24,DIM)
	line(("%.1f м/с"%speed).replace(".",","),506,220,53,PAPER)
	line(("%.1f м"%delta.length()).replace(".",","),882,220,53,PAPER)
	glyph("power",Vector2(524,271),GOLD)
	for j in 20:
		var lit:bool=pod.charge*20.>j
		tile(561+j*27,256,22,29,(GOLD if pod.boost else CYAN) if lit else CELL,3)
	line("%d%%"%roundi(pod.charge*100.),1111,282,29,MINT)
	var active:bool=pod.panel_mode and f.uid==f.rescuer
	for i in 3:
		var box:Rect2=RESCUE_BUTTONS[i]
		var lit:bool=[pod.boost,pod.trim,ready][i]
		var disabled:bool=pod.mode!=pod.Mode.FLIGHT or (i==0 and not pod.boost and not pod.can_boost(f)) or (i==2 and not ready)
		var tint:=GOLD if i==0 else CYAN
		var hot:bool=active and rescue_hit()==i and not disabled
		panel(box.position.x,box.position.y,box.size.x,box.size.y,tint if lit and not disabled else PANEL,EDGE if disabled else tint,0.,hot)
		var text_color:=DIM if disabled else (INK if lit else PAPER)
		var label:String=["Форсаж","Точный ход","Захват" if sos else "Стыковка"][i]
		draw_string(font,box.position+Vector2(0,37),label,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,27,text_color)
		draw_string(font,box.position+Vector2(0,68),["ЛКМ","ПКМ","E"][i],HORIZONTAL_ALIGNMENT_CENTER,box.size.x,22,text_color if lit or disabled else tint)
	if active: _pointer()

func key_tile(x:float,y:float,text:String,lit:bool,tint:=TEAL):
	tile(x,y,284,64,tint if lit else WELL,15)
	draw_string(font,Vector2(x,y+44.),text,HORIZONTAL_ALIGNMENT_CENTER,284,32,BACK if lit else PAPER)

func chart(f):
	var n=f.nav
	var s:Dictionary=n.state
	var i:int=s.focus
	var origin:=Vector2(205,181)
	tile(12,12,390,size.y-24,WELL,22)
	for r in [54.,101.,149.]: draw_arc(origin,r,0.,TAU,80,Color("1a6592"),2.,true)
	var here:=origin+Vector2(s.pos.x,s.pos.z)*.043
	for j in n.NAMES.size():
		var p:=origin+Vector2(n.CENTERS[j].x,n.CENTERS[j].z)*.043
		var c:Color=[AMBER,accent,TEAL,ALERT,Color("daacff"),Color("42caff")][j]
		if j==i: draw_line(here,p,c,3.,true)
		draw_circle(p,19.,c,true,-1.,true)
		draw_string(heading,p+Vector2(-19.,10.),str(j+1),HORIZONTAL_ALIGNMENT_CENTER,38,28,BACK)
	draw_arc(here,11.,0.,TAU,24,PAPER,4.,true)
	if s.menu:
		for j in n.NAMES.size():
			line(str(j+1)+"    "+n.NAMES[j],437,48+j*47,36,TEAL if j==i else PAPER)
		line("M    Закрыть       R    К Борее",437,334,33,accent)
		return
	line(n.NAMES[i] if i>=0 else "Борея",434,64,47,TEAL,578.)
	if not f.pilot:
		line("Экипаж за бортом" if f.outside_count() else "E    Занять штурвал",438,190,43,AMBER)
		return
	if s.u<1.:
		tile(438,91,565,14,WELL,7)
		tile(438,91,maxf(14.,565.*s.u),14,TEAL,7)
		line("Стоп" if s.stopped else "Переход   %d%%"%int(100.*s.u),438,162,36,AMBER)
		line("Space   Быстрее     Shift   Стоп",438,216,34)
	else:
		line("%d км"%roundi(100.*s.range),438,122,35,AMBER)
		line("WASD    Облёт",693,122,35,accent)
		line("Space   Ближе     Ctrl   Дальше",438,191,34)
		line("M    Карта",438,254,34,TEAL)
	line("L    Обзор      E    Встать",438,322,35)
	if i>=0: line("R    К Борее",763,254,34,AMBER)

func lift_panel(e,upper:bool):
	line("ПАЛУБА   01" if upper else "ПАЛУБА   02",43,73,41,accent)
	line("Машинный зал" if upper else "Мостик",40,179,84)
	line("← Грузовой             Мастерская →" if upper else "Штурвал и шлюз",45,247,40)
	tile(39,290,970,153,WELL,22)
	var damage:bool=flight.breach>=0
	var report:String=flight.Hatch.DAMAGE[flight.damage.grade]+"   /   Узлы: %d из 3"%(3-e.faults()) if damage else e.summary()
	line(report,68,355,47,ALERT if damage or e.faults() else TEAL)
	line("Запчасти: %d    /    Захваты: %d из 2"%[e.state.kits,[0,1,1,2][e.state.clamps]],68,411,38)
	tile(39,482,970,120,AMBER,26)
	var text:="E    Спуститься" if upper else "E    Подняться"
	if flight.members.get(flight.uid,{}).get("cable",false): text="Верните трос в шлюз"
	line(text,72,562,56,BACK)

func service_panel(e,i:int):
	var s:Dictionary=e.state
	var title:String
	var info:String
	var action:String
	var bar:=-1.
	var band:=false
	var color:=accent
	if i>=e.LATCH:
		var locked:bool=bool(s.clamps & (1<<(i-e.LATCH)))
		title="Захват   /   0%d"%(i-e.LATCH+1)
		info="Страховка груза"
		action="Груз закреплён" if s.clamps==3 else ("Затянут   /   Нужен второй" if locked else "E    Натянуть ремень")
		if s.clamps!=3: color=AMBER
	elif i==e.WORK:
		title="Ремкомплекты   /   %d из 3"%s.kits
		info="Гидропресс"
		action="E    Собрать комплект" if s.kits<3 else "Запас полон"
		if s.press>0.:
			bar=1.-s.press/3.
			action="Пресс работает"
	else:
		title=e.NAMES[i]
		info="Номинальный режим"
		action=""
		if e.down(i):
			color=ALERT
			info=e.FAULTS[i]+"   /   "+e.LOSS[i]
		var v:float=s.value[i]
		match s.stage[i]:
			e.TRIPPED: action="E    "+e.ISOLATE[i]
			e.DRAIN:
				bar=v
				action=["Разряд", "Сброс давления", "Выбег"][i]+"   %d%%"%ceili(v*100.)
			e.DIAGNOSE:
				color=ALERT if s.retry[i] else AMBER
				match i:
					0:
						info="Цепь F%d   /   "%[s.probe+1]+("Обрыв" if s.probe==s.blown else "0,2 Ом")
						action="Q   Сменить цепь     E   Снять вставку"
					1:
						info="Воздух   /   Слева %d     Справа %d"%s.air
						action="Q   Стравить слева     E   Справа"
					2:
						info="Шлицы   /   %d°   →   0°"%(s.teeth*30)
						action="Q   Повернуть на 30°     E   Стопор"
				tile(35,282,980,110,WELL,22)
				line(title,40,78,59,color)
				line(info,42,158,42)
				var help:String=["Снимите вставку с обрывом","Чередуйте клапаны","Совместите метки"][i]
				if s.retry[i]: help=["Исправна, проверьте другую", "Перекос, прокачайте заново", "Стопор не вошёл в паз"][i]
				line(help,42,239,38,color)
				line(action,59,355,41,PAPER)
				return
			e.EMPTY:
				info="Контур отключён   /   Детали: %d"%s.kits
				action="E    "+e.REPLACE[i] if s.kits>0 else "За деталями в мастерскую  ›"
			e.FIT,e.TEST:
				bar=v
				color=AMBER
				info="Узел изолирован"
				action="Монтаж" if s.stage[i]==e.FIT else ["Проверка цепи","Проверка герметичности","Пробный пуск"][i]
			e.TUNE:
				bar=v
				band=true
				color=AMBER
				info=("Повтор   /   " if s.retry[i] else "")+(["Заряд", "Давление", "Фаза"][i])+"   %.1f"%(v*e.SCALE[i])+e.UNITS[i]
				action="Зажмите E, отпустите на зелёном" if i!=2 else "Нажмите E в зелёной зоне"
	line(title,40,78,59,color)
	line(info,42,158,42)
	if band:
		tile(42,199,960,45,WELL,12)
		tile(42+960*e.LOW[i],199,960*(e.HIGH[i]-e.LOW[i]),45,TEAL,12)
		tile(35+960*bar,186,14,71,PAPER,7)
	elif bar>=0.:
		tile(42,205,960,30,WELL,12)
		tile(42,205,maxf(20.,bar*960.),30,color,10)
	elif action.is_empty():
		for j in 28: tile(43+j*34,259,24,80 if j%7==0 else 52,accent if j%7==0 else WELL,10)
		return
	tile(35,282,980,110,WELL,22)
	line(action,59,355,46 if action.length()<31 else 41,color)

func airlock_panel(m:Dictionary):
	var f=flight
	var target:Dictionary=f.EVA.target(f.members)
	for i in 2:
		var on:bool=m.suit if i==0 else m.cable
		var x:=26.+i*508.
		var tone:=TEAL if on else AMBER
		var near:bool=f.EVA.at_rack(m.pos) if i==0 else f.EVA.at_lock(m.pos)
		tile(x,25,490,141,Color("104879") if near else WELL,24)
		var hub:=Vector2(x+74.,95.)
		if i==0:
			draw_arc(hub,41.,-PI,0.,40,tone,8.,true)
			tile(x+33.,91.,82.,38.,tone,16)
			tile(x+43.,91.,62.,22.,BACK,10)
		else:
			for radius in [14.,36.]: draw_arc(hub,radius,0.,TAU,48,tone,8.,true)
			tile(x+104.,93.,10.,46.,tone,5)
		line("Скафандр" if i==0 else "Лебёдка",x+146.,88.,49,PAPER,328.)
		line("R   Вернуть" if on else ("E   Надеть" if i==0 else "E   Пристегнуть"),x+146.,141.,38,tone,328.)
	if f.pilot:
		line("Шлюз заблокирован",42,264,52,AMBER)
		return
	tile(26,186,490,113,TEAL if m.suit and m.cable else AMBER,23)
	line("Q    За борт",71,261,53,BACK,404.)
	if not target.is_empty():
		var action:="P   Буксир"
		if target.probe!=Vector3.ZERO: action="Буксир" if not target.towed else "Возврат"
		line(action+"   %d м"%ceili(target.pos.distance_to(f.EXIT)),550,256,43,TEAL,469.)
	elif not m.suit: line("Замерзание   %d с"%ceili(f.EVA.EXPOSURE*(1.-m.cold)),560,256,43,ALERT)
	elif not m.cable: line("Тяга   %d%%"%roundi(100.*m.gas/f.EVA.PROPELLANT),560,256,43,AMBER)
	else: line("Готов к выходу",560,256,43,TEAL)

func hatch_panel(m:Dictionary):
	var distance:float=m.pos.distance_to(flight.EXIT)
	var title:="E    На борт"
	var info:="Shift    Лебёдка" if m.cable else "Shift    Тормоз"
	var color:=TEAL
	if m.towed:
		title="Буксировка"
		info="До шлюза   %.1f м"%distance
	elif m.probe!=Vector3.ZERO:
		title="Буксир"
		info="До захвата   %.1f м"%m.probe.distance_to(m.pos)
	elif flight.EVA.lost(m) and not m.cable:
		title="Дрейф"
		info="Обмерзание" if not m.suit else "Нет тяги"
		color=ALERT
	else:
		if distance>=flight.EVA.BOARD_RANGE: title="Шлюз   %.1f м"%distance
		if not m.suit:
			color=AMBER
			if not m.cable: info="До отказа   %d с"%ceili((1.-m.cold)*flight.EVA.EXPOSURE)
	tile(42,41,966,244,WELL,48)
	center_text(title.replace(".",","),209,127,color)
	center_text(info.replace(".",","),420,82,PAPER)

func center_text(s:String,y:float,pt:int,c:Color):
	var span:=heading.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	var px:=mini(pt,floori(pt*893./maxf(1.,span)))
	draw_string(heading,Vector2(45.,y),s,HORIZONTAL_ALIGNMENT_CENTER,960,px,c)

func _service():
	if not flight: return
	var f=flight
	var state=f.members.get(f.uid,{})
	draw_rect(Rect2(Vector2.ZERO,size),BACK)
	if kind not in ["lock","outside","radar"]:
		tile(0,32,12,65,accent,6)
		for i in 3: tile(875+47*i,42,33,13,accent if i==0 else WELL,6)
	if kind.begins_with("unit"):
		service_panel(f.systems,int(kind.trim_prefix("unit")))
		return
	match kind:
		"down", "up": lift_panel(f.systems,kind=="down")
		"lock": airlock_panel(state)
		"outside": hatch_panel(state)
		_:
			var id:=int(kind)
			if f.breach!=id: return
			line("СЕКТОР    %02d"%(id+1),38,86,52,accent)
			var p:float=f.repair/f.REPAIR_TIME
			var task:int=f.Hatch.WELD if f.damage.grade==f.Hatch.SPLIT else f.Hatch.task(f.damage.grade,p)
			var label:String=f.Hatch.TASK[task]
			if task==f.Hatch.TORQUE: label+="    %d / 6"%mini(6,1+int(f.Hatch.turn(f.damage.grade,p)))
			if task==f.Hatch.PROOF:
				if f.damage.loose>=0:
					label="Утечка   /   Дотянуть болт"
					p=f.damage.reseat
				else:
					var pressure:=clampi(roundi((p-.90)*750.),0,60)
					label=("Опрессовка" if pressure<60 else "Выдержка")+"    %d кПа"%pressure
			line(label,38,184,63,ALERT if f.damage.loose>=0 else AMBER)
			var prompt:="E   Авто       ЛКМ   Вручную"
			if state.get("trip",false): prompt="Перегрев   /   Охлаждение"
			elif state.get("heat",0.)>.68: prompt="Нагрев   /   Отпустите ЛКМ"
			line(prompt,38,260,46,ALERT if state.get("heat",0.)>.68 else PAPER)
			tile(38,300,970,28,WELL,12)
			tile(38,300,maxf(20.,970.*p),28,TEAL,10)
