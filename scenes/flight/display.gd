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
var font:Font
var heading:Font
var accent:Color
var glass:MeshInstance3D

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
	vp.size=Vector2i(1050,roundi(1050.*height/width))
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	owner_node.add_child(vp)
	var panel=load("res://scenes/flight/display.gd").new()
	panel.flight=owner_node
	panel.kind=mode
	panel.design()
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
	panel.glass=glass
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.rotation.y=yaw
	glass.position=pos
	var parent:Node3D=surface if surface else owner_node
	parent.add_child(glass)
	return panel

func refresh():
	get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func line(s:String,x:float,y:float,pt:int,c:=PAPER,w:=1000.):
	var cut:=heading if pt>=45 else font
	var width:=minf(w,size.x-x-22.)
	var span:=cut.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	if span>width: pt=maxi(16,floori(pt*width/span))
	draw_string(cut,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,c)

func tile(x:float,y:float,w:float,h:float,col:Color,r:=16):
	var sb:=StyleBoxFlat.new()
	sb.bg_color=col
	sb.set_corner_radius_all(r)
	draw_style_box(sb,Rect2(x,y,w,h))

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

func pilot_panel(f):
	line("%d м/с"%roundi(f.speed),696,62,36,AMBER if f.speed<0. else PAPER)
	line("E  Встать",866,62,32)
	line("WASD      M   Космос",445,154,32,accent,348.)
	var limited:bool=f.systems.down(0) or f.systems.down(1)
	key_tile(440,177,"Нет форсажа" if limited else "Space   Форсаж",limited or f.drive==f.Drive.BOOST,ALERT if limited else TEAL)
	key_tile(737,177,"Shift   Стоп",f.drive==f.Drive.BRAKE,AMBER)
	key_tile(440,254,"Ctrl   Назад",f.drive==f.Drive.REVERSE,AMBER)
	var charge:float=f.dash_cooldown
	var dash_text:="Q   Рывок" if charge<=0. else "Рывок   %.1f с"%maxf(.1,charge)
	key_tile(737,254,"Нет рывка" if f.systems.down(2) else dash_text,f.systems.down(2) or charge>f.DASH_COOLDOWN-f.DASH_TIME,ALERT if f.systems.down(2) else TEAL)
	if charge>0.:
		tile(743,323,maxf(8.,272.*(1.-charge/f.DASH_COOLDOWN)),8,TEAL,4)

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
		var action:="F   Спасти"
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

func _draw():
	if not flight: return
	var f=flight
	var state=f.members.get(f.uid,{})
	var broken:bool=f.breach>=0
	var status:String="%02d   /   "%(f.breach+1)+f.Hatch.DAMAGE[f.damage.grade] if broken else "Обшивка в норме"
	draw_rect(Rect2(Vector2.ZERO,size),BACK)
	if kind not in ["lock","outside","radar"]:
		tile(0,32,12,65,accent,6)
		for i in 3: tile(875+47*i,42,33,13,accent if i==0 else WELL,6)
	if kind.begins_with("unit"):
		service_panel(f.systems,int(kind.trim_prefix("unit")))
		return
	match kind:
		"down", "up": lift_panel(f.systems,kind=="down")
		"order":
			line("ДОСТАВКА    07",48,68,35,TEAL)
			line("Борея",44,176,94)
			line("Станция «Пик»    /    700 м",48,237,43)
			line("1 контейнер",49,319,41)
			line("1 000 кр",49,376,38,AMBER)
			for i in 90:
				var a:float=(i-45.)/45.
				var w:=sqrt(maxf(0.,1.-a*a))*134.
				draw_line(Vector2(823.-w,218.+a*134.),Vector2(823.+w,218.+a*134.),Color(.06,.41,.76).lerp(TEAL,.42+.25*cos(a*13.)),3.6)
			draw_arc(Vector2(822,219),159.,-.89,3.8,84,TEAL,3.,true)
			tile(43,419,957,93,TEAL if not f.accepted else WELL,23)
			line("E     Принять заказ" if not f.accepted else "Заказ принят",81,482,46,BACK if not f.accepted else TEAL)
		"radar":
			if f.nav.active():
				chart(f)
				return
			tile(12,12,397,size.y-24,WELL,22)
			var mid:=Vector2(211.,size.y*.5)
			for r in [49.,98.,149.]: draw_arc(mid,r,0.,TAU,80,Color("#1a6592"),2.,true)
			draw_line(mid-Vector2(177,0),mid+Vector2(177,0),Color("#1a6592"),2.)
			draw_line(mid-Vector2(0,149),mid+Vector2(0,149),Color("#1a6592"),2.)
			var danger:=INF
			var reverse:bool=f.speed<0. or (f.speed==0. and f.drive==f.Drive.REVERSE)
			var threat:=-1
			if f.pilot:
				var hit=f.forecast(4.)
				threat=hit.index
				danger=hit.time
			for i in f.field.bodies.size():
				var body=f.field.bodies[i]
				if body.broken: continue
				var rock:Vector3=body.center(f.field.clock)
				var dz:float=(rock.z-f.distance)*(-1. if reverse else 1.)
				if i!=threat and (dz< -body.radius-10. or dz>f.RADAR_RANGE): continue
				var offset:Vector2=(Vector2(rock.x,rock.y)-f.offset)*Vector2(5.,-5.)
				if absf(offset.x)>162. or absf(offset.y)>134.: continue
				var c:=ALERT if i==threat else AMBER
				draw_arc(mid+offset,body.radius*5.,0.,TAU,36,c,3.,true)
				draw_circle(mid+offset,lerpf(12.,2.,clampf(dz/f.RADAR_RANGE,0.,1.)),c)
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
					line(("Риск  %.1f с"%danger).replace(".",","),822,150,30,BACK)
				elif f._glide>0.:
					line("Касание",823,150,30,AMBER)
			else:
				line("БОРЕЯ     /     %d м"%ceili(f.LENGTH-f.distance),442,63,40,TEAL)
			tile(444,88,564,15,WELL,7)
			tile(444,88,maxf(14.,564.*f.distance/f.LENGTH),15,TEAL,7)
			if broken:
				line(status,442,155,40,ALERT)
				line("Удар %d м/с    /    Отказы: %d"%[roundi(f.damage.normal_speed),f.systems.faults()],442,211,34,AMBER)
				line("Шлюз справа",442,266,36)
				if f.systems.faults(): line("К узлам через кормовой лифт",442,317,31,TEAL)
			elif not f.accepted:
				line("Примите заказ",442,189,49)
				line("Терминал слева",442,268,42,AMBER)
			elif f.outside_count()>0:
				line("Экипаж за бортом",442,184,47,AMBER)
				line("Спасение в шлюзе",442,262,36)
			elif f.systems.faults() and not f.pilot:
				line(f.systems.summary(),442,168,31,ALERT)
				line("Кормовой лифт к узлам",442,231,36)
				if f.systems.faults()==1: line("E    Резервный режим",442,291,39,AMBER)
			elif not f.pilot:
				line("E     Занять штурвал",442,183,47,AMBER)

			else:
				pilot_panel(f)
		"lock": airlock_panel(state)
		"outside": hatch_panel(state)
		_:
			var id:=int(kind)
			if f.breach!=id: return
			line("СЕКТОР    %02d"%(id+1),38,86,52,accent)
			var p:float=f.repair/f.REPAIR_TIME
			var task:int=f.Hatch.task(f.damage.grade,p)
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
