extends Control
# Rendered directly onto the console glass, never onto the player's HUD.
const PAPER:=Color("#f5fbff")
const TEAL:=Color("#66ffde")
const AMBER:=Color("#ffb457")
const ALERT:=Color("#ff7041")
const BACK:=Color("#03132b")
const WELL:=Color("#09294b")
var flight
var kind:String
var font:=ThemeDB.fallback_font

static func mount(owner_node,mode:String,pos:Vector3,width:float,height:float,yaw:=0.):
	var vp:=SubViewport.new()
	vp.size=Vector2i(1050,roundi(1050.*height/width))
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	owner_node.add_child(vp)
	var panel=load("res://scenes/flight/display.gd").new()
	panel.flight=owner_node
	panel.kind=mode
	panel.size=vp.size
	vp.add_child(panel)
	var glass:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(width,height)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=vp.get_texture()
	mat.disable_fog=true
	quad.material=mat
	glass.mesh=quad
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.rotation.y=yaw
	glass.position=pos
	owner_node.add_child(glass)
	return panel

func refresh():
	get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func line(s:String,x:float,y:float,pt:int,c:=PAPER,w:=1000.):
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,w,pt,c)

func tile(x:float,y:float,w:float,h:float,col:Color,r:=16):
	var sb:=StyleBoxFlat.new()
	sb.bg_color=col
	sb.set_corner_radius_all(r)
	draw_style_box(sb,Rect2(x,y,w,h))

func key_tile(x:float,y:float,text:String,lit:bool,tint:=TEAL):
	tile(x,y,284,64,tint if lit else WELL,15)
	draw_string(font,Vector2(x,y+44.),text,HORIZONTAL_ALIGNMENT_CENTER,284,32,BACK if lit else PAPER)

func pilot_panel(f):
	line("%d м/с"%roundi(f.speed),696,62,36,AMBER if f.speed<0. else PAPER)
	line("E  Встать",866,62,32)
	line("Руль   Мышь / WASD",445,154,31)
	key_tile(440,177,"Space   Форсаж",f.drive==f.Drive.BOOST)
	key_tile(737,177,"Shift   Стоп",f.drive==f.Drive.BRAKE,AMBER)
	key_tile(440,254,"Ctrl   Назад",f.drive==f.Drive.REVERSE,AMBER)
	var charge:float=f.dash_cooldown
	var dash_text:="Q / ЛКМ   Рывок" if charge<=0. else "Рывок   %.1f с"%maxf(.1,charge)
	key_tile(737,254,dash_text,charge>f.DASH_COOLDOWN-f.DASH_TIME)
	if charge>0.:
		tile(743,323,maxf(8.,272.*(1.-charge/f.DASH_COOLDOWN)),8,TEAL,4)

func _draw():
	if not flight: return
	var f=flight
	var state=f.members.get(f.uid,{})
	var broken:bool=f.breach>=0
	var status:String="В корпусе пробоина" if broken else "Обшивка в норме"
	draw_rect(Rect2(Vector2.ZERO,size),BACK)
	match kind:
		"order":
			line("RUSTY BOAR     /     ЗАКАЗ  07",48,68,35,TEAL)
			line("Борея",44,176,94)
			line("Станция «Пик»    /    700 м",48,237,43)
			line("Груз    1 контейнер",49,319,41)
			line("Награда    1 000 кр",49,376,41,AMBER)
			for i in 90:
				var a:float=(i-45.)/45.
				var w:=sqrt(maxf(0.,1.-a*a))*134.
				draw_line(Vector2(823.-w,218.+a*134.),Vector2(823.+w,218.+a*134.),Color(.06,.41,.76).lerp(TEAL,.42+.25*cos(a*13.)),3.6)
			draw_arc(Vector2(822,219),159.,-.89,3.8,84,TEAL,3.,true)
			tile(43,419,957,93,TEAL if not f.accepted else WELL,23)
			line("E     Принять заказ" if not f.accepted else "Заказ принят     /     К штурвалу",81,482,46,BACK if not f.accepted else TEAL)
		"radar":
			tile(12,12,397,size.y-24,WELL,22)
			var mid:=Vector2(211.,size.y*.5)
			for r in [49.,98.,149.]: draw_arc(mid,r,0.,TAU,80,Color("#1a6592"),2.,true)
			draw_line(mid-Vector2(177,0),mid+Vector2(177,0),Color("#1a6592"),2.)
			draw_line(mid-Vector2(0,149),mid+Vector2(0,149),Color("#1a6592"),2.)
			var danger:=INF
			var reverse:bool=f.speed<0. or (f.speed==0. and f.drive==f.Drive.REVERSE)
			for rock in f.course:
				var dz:float=(rock.z-f.distance)*(-1. if reverse else 1.)
				if dz< -rock.w-f.RADIUS or dz>f.RADAR_RANGE: continue
				var offset:Vector2=(Vector2(rock.x,rock.y)-f.offset)*Vector2(5.,-5.)
				if absf(offset.x)>162. or absf(offset.y)>134.: continue
				var c:=AMBER
				var radius:float=rock.w+f.RADIUS
				var chord:float=radius*radius-offset.length_squared()/25.
				if dz>=0. and chord>0.:
					c=ALERT
					danger=minf(danger,maxf(0.,dz-sqrt(chord)))
				draw_arc(mid+offset,rock.w*5.,0.,TAU,36,c,3.,true)
				draw_circle(mid+offset,lerpf(12.,2.,maxf(dz,0.)/f.RADAR_RANGE),c)
			var sign_y:=-1 if reverse else 1
			draw_colored_polygon(PackedVector2Array([mid+Vector2(0,-16*sign_y),mid+Vector2(-17,11*sign_y),mid+Vector2(0,6*sign_y),mid+Vector2(17,11*sign_y)]),AMBER if reverse else PAPER)
			if f.pilot:
				var vector:Vector2=(f.drift*Vector2(4.,-4.)).limit_length(120.)
				if vector.length()>16.:
					draw_line(mid,mid+vector,TEAL,5.,true)
					draw_circle(mid+vector,8.,TEAL)
				line("%d м"%ceili(f.LENGTH-f.distance),442,62,38,TEAL)
				if danger<INF:
					tile(805,117,211,45,ALERT,12)
					line("Риск  %d м"%ceili(danger),822,150,30,BACK)
			else:
				line("БОРЕЯ     /     %d м"%ceili(f.LENGTH-f.distance),442,63,40,TEAL)
			tile(444,88,564,15,WELL,7)
			tile(444,88,maxf(14.,564.*f.distance/f.LENGTH),15,TEAL,7)
			if broken:
				line("Сектор  %02d    /    Авария"%(f.breach+1),442,167,42,ALERT)
				line("Скафандр в правом отсеке",442,229,35)
				line("Затем трос и шлюз",442,284,35,TEAL)
			elif not f.accepted:
				line("Примите заказ",442,189,49)
				line("Терминал слева",442,268,42,AMBER)
			elif f.outside_count()>0:
				line("Экипаж за бортом",442,184,47,AMBER)
				line("Дождитесь возвращения",442,262,36)
			elif not f.pilot:
				line("E     Занять штурвал",442,183,47,AMBER)
				line("W A S D     Манёвр",442,265,40)
			else:
				pilot_panel(f)
		"lock":
			line("ШЛЮЗ    /    ВНЕШНИЙ ДОСТУП",35,72,48,TEAL)
			line(status,35,158,62,ALERT if broken else PAPER)
			var step:int=state.get("step",0)
			line(["E    Надеть скафандр","E    Пристегнуть трос","E    Выйти за борт","E    Вернуться"][step] if broken or step else "Доступ при аварии",35,253,55,AMBER)
			line("Ремонт    Удерживайте E у пробоины",35,330,43)
		"outside":
			line("ШЛЮЗ     /     E    На борт",34,90,64,TEAL)
			line("Зажать E    /    Space вверх    Ctrl вниз" if broken else "Ремонт завершён",34,192,46,AMBER)
			tile(36,248,974,44,WELL)
			tile(36,248,maxf(24.,974.*f.repair/f.REPAIR_TIME),44,TEAL)
		_:
			var id:=int(kind)
			line("ОБШИВКА     /     %02d"%(id+1),38,96,60,TEAL)
			line("E    Затянуть крепёж" if f.breach==id else "Герметично",38,212,80,ALERT if f.breach==id else TEAL)
			if f.breach==id:
				for j in 6:
					tile(38+j*163,267,149,58,AMBER if f.repair*6./f.REPAIR_TIME>j+1 else WELL)
