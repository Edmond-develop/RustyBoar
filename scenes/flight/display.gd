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

static func mount(owner_node,mode:String,pos:Vector3,width:float,height:float,yaw:=0.,surface:Node3D=null):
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
	var parent:Node3D=surface if surface else owner_node
	parent.add_child(glass)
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
	var limited:bool=f.systems.down(0) or f.systems.down(1)
	key_tile(440,177,"Нет форсажа" if limited else "Space   Форсаж",limited or f.drive==f.Drive.BOOST,ALERT if limited else TEAL)
	key_tile(737,177,"Shift   Стоп",f.drive==f.Drive.BRAKE,AMBER)
	key_tile(440,254,"Ctrl   Назад",f.drive==f.Drive.REVERSE,AMBER)
	var charge:float=f.dash_cooldown
	var dash_text:="Q / ЛКМ   Рывок" if charge<=0. else "Рывок   %.1f с"%maxf(.1,charge)
	key_tile(737,254,"Нет рывка" if f.systems.down(2) else dash_text,f.systems.down(2) or charge>f.DASH_COOLDOWN-f.DASH_TIME,ALERT if f.systems.down(2) else TEAL)
	if charge>0.:
		tile(743,323,maxf(8.,272.*(1.-charge/f.DASH_COOLDOWN)),8,TEAL,4)

func lift_panel(e,upper:bool):
	line("ПАЛУБА   /   01" if upper else "ПАЛУБА   /   02",43,73,43,TEAL)
	line("Машинный зал" if upper else "Мостик",40,179,84)
	line("Грузовой слева     /     Мастерская справа" if upper else "Штурвал     /     Шлюз",45,247,40)
	tile(39,290,970,153,WELL,22)
	var damage:bool=flight.breach>=0
	var report:String=flight.Hatch.DAMAGE[flight.damage.grade]+"   /   Узлы: %d из 3"%(3-e.faults()) if damage else e.summary()
	line(report,68,355,47,ALERT if damage or e.faults() else TEAL)
	line("Запчасти: %d    /    Захваты: %d из 2"%[e.state.kits,[0,1,1,2][e.state.clamps]],68,411,38)
	tile(39,482,970,120,AMBER,26)
	var text:="E    Спуститься" if upper else "E    Подняться"
	if flight.members.get(flight.uid,{}).get("step",0)>0: text="Сначала вернитесь из шлюза"
	line(text,72,562,56,BACK)

func service_panel(e,i:int):
	var s:Dictionary=e.state
	var title:String
	var info:String
	var action:String
	var bar:=-1.
	var band:=false
	var color:=TEAL
	if i>=e.LATCH:
		var locked:bool=bool(s.clamps & (1<<(i-e.LATCH)))
		title="Захват   /   0%d"%(i-e.LATCH+1)
		info="Два захвата сохранят детали при ударе"
		action="Груз закреплён" if s.clamps==3 else ("Затянут   /   Нужен второй" if locked else "E    Натянуть ремень")
		if s.clamps!=3: color=AMBER
	elif i==e.WORK:
		title="Ремкомплекты   /   %d из 3"%s.kits
		info="Детали поступают прямо к узлам"
		action="E    Собрать комплект" if s.kits<3 else "Запас полон"
		if s.press>0.:
			bar=1.-s.press/3.
			action="Пресс работает"
	else:
		title=e.NAMES[i]
		info="Диагностика пройдена"
		action="В работе"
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
	else:
		line("Обшивка повреждена   /   Шлюз наверху" if flight.breach>=0 else "Обшивка герметична",42,239,37,AMBER if flight.breach>=0 else TEAL)
	tile(35,282,980,110,WELL,22)
	line(action,59,355,46 if action.length()<31 else 41,color)

func _draw():
	if not flight: return
	var f=flight
	var state=f.members.get(f.uid,{})
	var broken:bool=f.breach>=0
	var status:String="%02d   /   "%(f.breach+1)+f.Hatch.DAMAGE[f.damage.grade] if broken else "Обшивка в норме"
	draw_rect(Rect2(Vector2.ZERO,size),BACK)
	if kind.begins_with("unit"):
		service_panel(f.systems,int(kind.trim_prefix("unit")))
		return
	match kind:
		"down", "up": lift_panel(f.systems,kind=="down")
		"order":
			line("RUSTY BOAR     /     ЗАКАЗ  07",48,68,35,TEAL)
			line("Борея",44,176,94)
			line("Станция «Пик»    /    700 м",48,237,43)
			line("Груз    1 контейнер",49,319,41)
			line("Лифт за спиной   /   Нижняя палуба" if f.accepted else "Награда    1 000 кр",49,376,38,AMBER)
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
				line(status,442,155,40,ALERT)
				line("Удар %d м/с    /    Отказы: %d"%[roundi(f.damage.normal_speed),f.systems.faults()],442,211,34,AMBER)
				line("Скафандр справа",442,266,36)
				if f.systems.faults(): line("К узлам через кормовой лифт",442,317,31,TEAL)
			elif not f.accepted:
				line("Примите заказ",442,189,49)
				line("Терминал слева",442,268,42,AMBER)
			elif f.outside_count()>0:
				line("Экипаж за бортом",442,184,47,AMBER)
				line("Дождитесь возвращения",442,262,36)
			elif f.systems.faults() and not f.pilot:
				line(f.systems.summary(),442,168,31,ALERT)
				line("Кормовой лифт к узлам",442,231,36)
				if f.systems.faults()==1: line("E    Резервный режим",442,291,39,AMBER)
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
			line("E   Авто     /     ЛКМ   Вести по метке" if broken else ("Авария узлов   /   Лифт на корме" if f.systems.faults() else "Все системы в норме"),35,330,43)
		"outside":
			line("ШЛЮЗ     /     E    На борт",34,90,64,TEAL)
			line("Зажать E    /    Space вверх    Ctrl вниз" if broken else "Ремонт завершён",34,192,46,AMBER)
			tile(36,248,974,44,WELL)
			tile(36,248,maxf(24.,974.*f.repair/f.REPAIR_TIME),44,TEAL)
		_:
			var id:=int(kind)
			line("ОБШИВКА     /     %02d"%(id+1),38,96,60,TEAL)
			if f.breach!=id:
				line("Герметично",38,212,80,TEAL)
				return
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
			var prompt:="E   Авто     /     ЛКМ   Вести по метке"
			if state.get("trip",false): prompt="Перегрев   /   Охлаждение"
			elif state.get("heat",0.)>.68: prompt="Нагрев   /   Отпустите ЛКМ"
			line(prompt,38,260,46,ALERT if state.get("heat",0.)>.68 else PAPER)
			tile(38,300,970,28,WELL,12)
			tile(38,300,maxf(20.,970.*p),28,TEAL,10)
