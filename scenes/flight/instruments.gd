extends Control

const MINT:=Color("#71f6d5")
const GOLD:=Color("#ffb85b")
const RED:=Color("#ff8360")
const INK:=Color(.018,.039,.071,.89)
var flight
var font:=ThemeDB.fallback_font

func _mark(point:Vector3,label:String,tint:Color):
	var camera:Camera3D=flight.cam
	var p:=camera.unproject_position(point)
	var center:=size*.5
	var d:=p-center
	if camera.is_position_behind(point): d=-d.normalized()*size.length()
	if d.length()<.1 and camera.is_position_behind(point): d=Vector2.RIGHT*size.x
	var k:=maxf(absf(d.x)/(center.x-109.),absf(d.y)/(center.y-109.))
	p=center+d/maxf(1.,k)
	if flight.rescuer==flight.uid and not flight.boat.third and p.y>center.y*.89:
		if p.y>center.y:
			k=2.
			d.y=maxf(1.,d.y)
		p.y=center.y*.89
	if k>1.:
		var dir:=d.normalized()
		draw_colored_polygon(PackedVector2Array([p+dir*25.,p+dir*13.+dir.orthogonal()*7.,p+dir*13.-dir.orthogonal()*7.]),tint)
	draw_arc(p,16.,0.,TAU,32,tint,2.,true)
	if label.is_empty(): return
	var offset:=Vector2(-94.,-25.)
	if flight.rescuer==flight.uid:
		offset=Vector2(12.,-21.) if p.x<size.x-214. else Vector2(-201.,-21.)
	draw_string_outline(font,p+offset,label,HORIZONTAL_ALIGNMENT_CENTER,188.,16,5,INK)
	draw_string(font,p+offset,label,HORIZONTAL_ALIGNMENT_CENTER,188.,16,tint)

func _ring(at:Vector2,value:float,color:Color):
	draw_arc(at,23.,0.,TAU,48,INK,6.,true)
	draw_arc(at,23.,-PI*.5,TAU*clampf(value,.001,1.)-PI*.5,48,color,4.,true)

func _close_gauge(e,part:int,at:Vector2):
	var s:Dictionary=e.state
	var solo:bool=flight.members.size()==1
	var value:float
	var goal:float
	if part==e.WHEEL:
		value=s.temp
		goal=s.goal
	elif part==e.ROTOR:
		if s.stage[2]==e.ALIGN:
			value=e.phase()
			goal=s.phase_goal
		else:
			value=s.rpm*100.
			goal=0.
	else: return
	var info:="%d%%"%roundi(value)
	if solo: info+="   /   %d%%"%roundi(goal)
	draw_string_outline(font,at+Vector2(-105,52),info,HORIZONTAL_ALIGNMENT_CENTER,210,21,5,INK)
	draw_string(font,at+Vector2(-105,52),info,HORIZONTAL_ALIGNMENT_CENTER,210,21,MINT)
	_ring(at,value*.01,GOLD)

func _draw():
	var f=flight
	if not f or f.entrance>=0. or not f.members.has(f.uid): return
	if f.guide:
		_book(f.page)
		return
	if f.terminal: return
	var m:Dictionary=f.members[f.uid]
	var p:Vector3=m.pos
	var center:=size*.5
	if f.occupant==f.uid and (f.returning or f.cycle<3.36):
		_ring(Vector2(62,size.y-65),f.pressure(),GOLD)
		return
	if m.frozen:
		var message:="ЛЁД    /    ОЖИДАНИЕ ПОМОЩИ"
		if m.thaw>0.: message="ПРОГРЕВ    %d%%"%roundi(100.*m.thaw) if m.thaw<1. else "ЛЁД РАЗМЯГЧЁН"
		_station_hint(message)
		return
	if f.pilot==f.uid and f.stern.dump:
		_station_hint("J   Закрыть кормовой шлюз")
	elif m.step!=3 and f.pilot!=f.uid:
		var aft:String=f.stern.hint(p)
		if aft: _station_hint(aft)
	if m.step!=3 and f.EVA.at_lock(p) and not f.occupant and f.pilot!=f.uid:
		var iced:int=f.patient()
		var line:int=f.frozen_line()
		if iced:
			var body:Dictionary=f.members[iced]
			_station_hint("E   Освободить" if body.thaw>=1. else "ЛКМ   Прогреть лёд   %d%%"%roundi(body.thaw*100.))
			_ring(center,body.thaw,GOLD)
		elif f.chamber.owner:
			if f.chamber.owner!=f.uid: _station_hint("Шлюз занят")
			elif f.chamber.open: _station_hint("Пройдите на корабль" if f.chamber.back else "Войдите в шлюз")
			elif f.chamber.lift>0.: _station_hint("Герметизация")
			elif f.chamber.back or sin(f.yaw)>.5: _station_hint("E   Открыть внутреннюю дверь")
			else: _station_hint("E   За борт      R   "+("Отстегнуть трос" if m.cable else "Пристегнуть трос"))
		elif line:
			_station_hint("R   Подтянуть напарника   %.1f м"%f.members[line].pos.distance_to(f.EXIT))
		else:
			_station_hint("E   Открыть шлюз      R   "+("Отстегнуть трос" if m.cable else "Пристегнуть трос"))
	var lost:int=f.lost_id()
	if f.rescuer==f.uid:
		var rescue:bool=lost!=0 and f.passenger==0
		var point:Vector3=f.members[lost].pos if rescue else f.DOCK
		var dist:float=f.tug_pos.distance_to(point)
		if f.boat.mode==f.Tug.Mode.FLIGHT and not f.boat.panel_mode:
			_mark(point,("SOS " if rescue else "02  ")+("%.1f м"%dist).replace(".",","),MINT if (f.boat.can_grip(f) if rescue else f.boat.can_dock(f)) else GOLD)
			var sight:Vector3=f.boat.tug.to_global(Vector3.FORWARD*maxf(3.,dist)+Vector3.UP*.77*float(rescue))
			var reticle:Vector2=f.cam.unproject_position(sight)
			if not f.boat.third: reticle.y=minf(reticle.y,center.y*.89)
			draw_arc(reticle,7.,0.,TAU,24,MINT,1.3,true)
		return
	if m.lost:
		if not f.passenger: _mark(f.tug_pos,"SOS",GOLD)
		return
	if m.step==3:
		if lost and not f.rescuer:
			_mark(f.DOCK+f.Tug.LADDER,"SAR 02",GOLD)
		elif f.breach>=0:
			var target:Vector3=f.target_point()
			var aligned:bool=f.can_reach(p,-f.cam.basis.z)
			if not aligned: _mark(target,("Левый борт" if f.damage.side<0. else "Правый борт") if p.x*f.damage.side<0. else "",GOLD)
			draw_circle(center,2.,Color.WHITE)
		elif not m.reel: _mark(f.EXIT,"",MINT)
		if m.cable: _ring(Vector2(62,size.y-65),f.EVA.length_used(m)/f.TETHER,MINT if m.reel else GOLD)
		return
	if f.below(m):
		if f.systems.faults()>0:
			var time:String=f.systems.timecode()
			if f.systems.state.penalty>0.: time+="    −5 с"
			draw_string_outline(font,Vector2(28,48),time,0,-1,23,5,INK)
			draw_string(font,Vector2(28,48),time,0,-1,23,RED)
		var part:int=f.systems.aim(p,-f.cam.basis.z,m.lift)
		draw_circle(center,1.9,Color.WHITE)
		if f.systems.ready(part,f.members.size()==1):
			draw_arc(center,7.,0.,TAU,24,MINT,1.6,true)
			_close_gauge(f.systems,part,center)
		return
	if m.clip>0. or m.cut>0.: _ring(center,maxf(m.clip,m.cut/f.CUT_TIME),GOLD)
	var bay:int=f.systems.near(p)
	if bay==0:
		draw_circle(center,2.,MINT)
		var hint:="E   Вернуть блок" if f.systems.state.held.has(f.uid) else ("E   Взять блок" if f.systems.state.stock.has(0.) else "Идёт зарядка")
		draw_string_outline(font,center+Vector2(-100,48),hint,HORIZONTAL_ALIGNMENT_CENTER,200,17,5,INK)
		draw_string(font,center+Vector2(-100,48),hint,HORIZONTAL_ALIGNMENT_CENTER,200,17,MINT)
	if f.pilot==f.uid: return
	if lost and not f.rescuer: _mark(f.RACK+Vector3.UP*1.35,"SOS",RED)

func _station_hint(text:String):
	var pos:=Vector2(size.x*.5-235.,size.y-64.)
	draw_rect(Rect2(pos-Vector2(0,25),Vector2(470,39)),INK)
	draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,470,18,MINT)

const PAGES:=[
	["Мостик","01   Приём груза","У левого терминала нажмите E. Выберите вкладку мышью или Tab. Нажмите «Принять» или Enter. Esc закрывает экран.",
	"02   Полёт","E — штурвал. W/S — нос вверх/вниз, A/D — поворот, Z/X — крен. Пробел — форсаж, Ctrl — назад, Shift — тормоз, Q — рывок. M — карта, 1–6 — цель, R — возврат. H — гравитация у руля. J — сброс за борт.",
	"03   Безопасность","Откройте створки у трапа клавишей E и спуститесь пешком. Красные индикаторы указывают на отказ. Долгий форсаж перегревает систему охлаждения."],
	["Выход и ремонт","01   Шлюз","E у стойки — надеть или снять скафандр. R — трос у шлюза. Откройте дверь на E и войдите. После закрытия нажмите E у нужной двери. Без троса вы дрейфуете, без скафандра замёрзнете за 10 с.",
	"02   Сварка","С тросом используйте WASD, пробел и Ctrl. Зажмите ЛКМ и ведите дугу вдоль разрыва. Если прервались, продолжите с конца шва. R подтягивает к шлюзу. E — войти в шлюз, ещё раз E — открыть дверь.",
	"03   Технические отсеки","Пилот передаёт номер блока, температуру и фазу с правого экрана. У стойки справа от трапа E берёт или возвращает запасной блок. Устраните все сбои до взрыва."],
	["Спасение","01   Сигнал SOS","У шлюза держите R, чтобы вернуть замёрзшего на тросе. Без троса — P для буксира или SAR 02. Наведитесь на лёд, держите ЛКМ для прогрева и нажмите E. F отсоединяет трос.",
	"02   Посадка в SAR 02","У капсулы над шлюзом нажмите E. Мышь задаёт курс, WASD, пробел и Ctrl дают тягу. ЛКМ включает форсаж, ПКМ — точный ход. Shift тормозит. Tab включает курсор, L меняет вид.",
	"03   Захват и стыковка","Подведите захват к напарнику. На зелёной метке нажмите E. Вернитесь к причалу, замедлитесь до 3 м/с и нажмите E. Шлюз примет напарника первым. Подтянитесь на R и войдите на E."],
	["Машинный отсек","01   Электросеть","Возьмите блок наверху. ЛКМ выключите рубильник под гнёздами. Нажмите на названный пилотом блок и ещё раз на пустое гнездо. Включите рубильник.",
	"02   Охлаждение","Вентиль слева. ЛКМ снижает температуру, ПКМ повышает. Отпустите у нужного процента и дождитесь проверки. В одиночку цель видна у прицела.",
	"03   Ротор","ЛКМ на ступице тормозит ротор. После остановки ЛКМ увеличивает фазу, ПКМ уменьшает. Выставьте процент и нажмите ЛКМ на кнопку снизу. Ошибка отнимает 5 секунд."]]

func _book(page:int):
	draw_rect(Rect2(Vector2.ZERO,size),Color(.014,.031,.047,.78))
	var k:=minf(size.x/1060.,size.y/650.)
	draw_set_transform((size-Vector2(1010.,596.)*k)*.5,0.,Vector2.ONE*k)
	var paper:=Color("#e9e6d3")
	var ink:=Color("#152e32")
	var accent:=Color("#ad411f")
	draw_rect(Rect2(-8,-8,1026,612),ink)
	draw_rect(Rect2(0,0,1010,596),paper)
	draw_rect(Rect2(0,0,19,596),accent)
	draw_rect(Rect2(498,0,14,596),Color("#c8c8b7"))
	draw_string(font,Vector2(48,57),"RB   /   БОРТОВОЙ СПРАВОЧНИК",0,425,20,accent)
	draw_string(font,Vector2(47,126),PAGES[page][0],0,445,38,ink)
	for i in 3:
		var x:=49 if i==0 else 552
		var y:=[202,64,319][i] as int
		draw_line(Vector2(x,y-34),Vector2(x+417,y-34),ink,2.)
		draw_string(font,Vector2(x,y),PAGES[page][i*2+1],0,434,24,accent)
		draw_multiline_string(font,Vector2(x,y+39),PAGES[page][i*2+2],0,417,20,-1,ink,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND)
	for i in PAGES.size():
		draw_string(font,Vector2(54,410+i*35),"%02d    "%(i+1)+PAGES[i][0],0,403,22,accent if page==i else ink)
	draw_string(font,Vector2(52,564),"←   /   →      Листать                       B    Закрыть",0,427,19,ink)
	draw_string(font,Vector2(856,562),"%02d   /   %02d"%[page+1,PAGES.size()],0,125,21,accent)
