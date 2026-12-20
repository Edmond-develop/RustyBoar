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
			_mark(target,"",MINT if aligned else GOLD)
			draw_circle(center,2.,Color.WHITE)
			if p.distance_to(target)<2.7 and f.damage.grade==f.Hatch.SPLIT: _ring(center,f.repair/f.REPAIR_TIME,MINT)
		elif not m.reel: _mark(f.EXIT,"",MINT)
		if m.cable: _ring(Vector2(62,size.y-65),p.distance_to(f.ANCHOR)/f.TETHER,MINT if m.reel else GOLD)
		return
	if m.clip>0. or m.cut>0.: _ring(center,maxf(m.clip,m.cut/f.CUT_TIME),GOLD)
	var bay:int=f.systems.near(p)
	if bay>=0 and f.systems.doors[bay]:
		draw_circle(center,2.,MINT)
		if f.systems.levels[bay]<1.: _ring(center,f.systems.levels[bay],GOLD)
	if f.pilot==f.uid: return
	if lost and not f.rescuer: _mark(f.RACK+Vector3.UP*1.35,"SOS",RED)

const PAGES:=[
	["Мостик","01   Приём груза","У левого терминала нажмите E. Выберите вкладку мышью или Tab. Нажмите «Принять» или Enter. Esc закрывает экран.",
	"02   Полёт","E — штурвал. WASD и мышь меняют курс. Пробел — форсаж, Ctrl — назад, Shift — тормоз. Q — рывок. M открывает карту, 1–6 выбирают цель, R возвращает к Борее.",
	"03   Безопасность","E в кормовом лифте ведёт в машинный зал. Устраните аварии на пультах с помощью E и ЛКМ. Запчасти соберите в мастерской. Один отказ допускает резервный ход."],
	["Выход и ремонт","01   Снаряжение","E — скафандр у стойки и карабин у барабана. После щелчка нажмите E у шлюза. Q у стойки — быстрый выход. Без троса топливо ограничено, без скафандра вы замёрзнете.",
	"02   Сварка","Снаружи используйте WASD, пробел и Ctrl. Совместите прицел с началом разрыва. Удерживая ЛКМ, ведите дугу за светящейся точкой. R подтягивает к шлюзу. E возвращает внутрь.",
	"03   Технические отсеки","Красная полоса на левом борту отмечает неисправность. Откройте крышку клавишей E. Наведитесь на автомат или вентиль и удерживайте ЛКМ до зелёного сигнала."],
	["Спасение","01   Сигнал SOS","Удержание F у барабана сбрасывает трос напарника. Вылетайте на SAR 02 или нажмите P у барабана, чтобы отправить аварийный буксир.",
	"02   Посадка в SAR 02","У капсулы над шлюзом нажмите E. Мышь задаёт курс, WASD, пробел и Ctrl дают тягу. ЛКМ включает форсаж, ПКМ — точный ход. Shift тормозит. Tab включает курсор, L меняет вид.",
	"03   Захват и стыковка","Подведите захват к напарнику. На зелёной метке нажмите E. Вернитесь к причалу, замедлитесь до 3 м/с и нажмите E. Шлюз примет напарника первым. Подтянитесь на R и войдите на E."]]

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
	for i in 3:
		draw_string(font,Vector2(54,412+i*43),"%02d    "%(i+1)+PAGES[i][0],0,403,22,accent if page==i else ink)
	draw_string(font,Vector2(52,564),"←   /   →      Листать                       B    Закрыть",0,427,19,ink)
	draw_string(font,Vector2(856,562),"0%d   /   03"%(page+1),0,125,21,accent)
