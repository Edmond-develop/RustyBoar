extends Node3D
## Текст напечатан на лицевой стороне. Открытие не останавливает сетевую игру.
const KIT := preload("res://scenes/world/field_kit.gd")
const REACH := 3.65
const ROUTE := [
	[10.8,2480.6,"Борея",[
		"Доставьте «Полюс-1» на вершину Пика.",
		"WASD — идти, Shift — бежать, Ctrl — присесть.",
		"Пробел — прыжок, L — сменить камеру.",
		"E — поднять или поставить груз.",
		"Q — бросок, I — вещи. Луч Y тратит 20%/с."]],
	[16.8,2471.6,"Грузовая площадка",[
		"Ядро греется на бегу. Идите шагом или вдвоём.",
		"Груз вернётся на склад при поломке или срыве.",
		"Для ремонта держите E с деталью в руках.",
		"B — курьеры, G — смена. M — купленная карта.",
		"E — собрать металл, J — лавка и снаряжение."]],
	[3.15,2330.9,"Береговой лагерь",[
		"Зелёный огонь отмечает место возрождения.",
		"H у стойки включает и выключает прожектор.",
		"У огня можно отогреться и растопить лёд.",
		"E у скамьи — сесть, у котла — приготовить еду.",
		"За берегом держите курс к ледяному лабиринту."]],
	[3.6,2302.6,"Ледяное озеро",[
		"Обходите полыньи и тёмные участки льда.",
		"В воде плывите поперёк течения к свету.",
		"У края держите Пробел, чтобы выбраться.",
		"R — сбить лёд. E — протянуть руку товарищу.",
		"Крюк раскручивайте ЛКМ, тяните ПКМ."]],
	[-70.5,2266.0,"Каток",[
		"E у стойки — взять или вернуть клюшку.",
		"Подъедьте к шайбе и цельтесь в ворота.",
		"Зажмите ЛКМ и отпустите для броска.",
		"Чем дольше замах, тем сильнее удар."]],
	[151.0,2294.0,"Ледяная горка",[
		"Поднимайтесь по восточной стороне.",
		"На вершине зайдите в ледяной жёлоб.",
		"На выезде оставьте место для торможения."]],
	[3.8,2171.9,"Ледяной лабиринт",[
		"Ищите проходы на север к ледяному валу.",
		"Красная вспышка предупреждает о шипах.",
		"У голубого клапана ждите два выброса.",
		"Пройдите после второго и найдите луч.",
		"Отражённый свет должен попасть в печать."]],
	[34.1,1953.8,"Луч маяка",[
		"В одиночку обойдите преграду справа.",
		"Подойдите к зеркалу, вернитесь к огням.",
		"Меняйте угол шагом вбок и клавишей Ctrl.",
		"Вдвоём отразите луч через напарника.",
		"Зарядите печать. Берегитесь ожога."]],
	[3.4,1907.8,"Ледяное поле",[
		"От костра идите к северному завалу.",
		"Держитесь подальше от тёмного льда.",
		"Замёрзшего друга освободите ударами R",
		"или подкатите к огню при помощи E.",
		"Из воды его можно вытянуть крюком."]],
	[4.4,1210.0,"Скальный завал",[
		"Проверьте проходы между скалами.",
		"Следите за движением стен и краем кратера.",
		"Если путь закрыт, ищите обход восточнее."]],
	[3.7,226.0,"Тонкий лёд",[
		"У валунов остаются две узкие полосы льда.",
		"Обходите завал с разных сторон.",
		"Не останавливайтесь и не идите след в след."]],
	[-5.7,161.0,"Подъёмник",[
		"Подойдите под левый трос на настиле.",
		"Удерживайте E до верхней станции.",
		"WASD — баланс, в порывы держите Shift.",
		"Вниз ведёт правый трос. На дне идите к маякам."]],
	[4.8,-33.5,"Снежная гора",[
		"У стойки нажмите E, чтобы взять доску.",
		"W — разгон, S — тормоз, A и D — поворот.",
		"Прыжок через брёвна — Пробел.",
		"В лесу тормозите перед крутыми поворотами.",
		"Уходите от глыбы за шесть метров до удара."]],
	[4.1,-2366.0,"Снежная пустошь",[
		"Держитесь вешек и натянутой верёвки.",
		"На повороте ищите следующую пару огней.",
		"В порыв ветра присядьте за укрытием.",
		"Если друг упал в овраг, бросьте ему крюк.",
		"Перед долиной отогрейтесь у огня."]],
	[4.0,-3437.0,"Лавинная долина",[
		"Идите шагом. Рывок или прыжок сорвёт снег.",
		"E — укрыться в капсуле. Место на одного.",
		"Дальше по долине лавины сходят сами.",
		"Под снегом чередуйте ЛКМ и ПКМ.",
		"Держите E, чтобы откопать товарища."]],
	[4.0,-4198.0,"Разлом",[
		"Мост опускается, пока вы крутите лебёдку.",
		"Один держит E, остальные переходят.",
		"На другом берегу смените напарника.",
		"За разломом лавина уже не достанет."]],
	[-26.0,-4414.0,"Подножие Пика",[
		"К плато ведёт тропа над обрывом.",
		"В порывы ветра присядьте у скалы.",
		"На уступе один держит E, второй прыгает.",
		"У края нажмите E, затем спустите лестницу.",
		"У весов подберите груз и включите рычаги."]],
	[9.5,-4682.0,"Канатная дорога",[
		"C — вызов. E — пульт или хват за поручень.",
		"W и S — ход, R и F — высота, A и D — поворот.",
		"X — стрелка, V — камера, Пробел — стоп.",
		"Прыжок под люком открывает путь на крышу.",
		"Сварка у крепления — ЛКМ. В кабине есть молоток."]],
	[-3.4,-5047.0,"Ночной переход",[
		"Перед выходом согрейтесь в приюте.",
		"В темноте идите по меткам вдоль скалы.",
		"На льду снизьте скорость до поворота.",
		"У стены найдите стойку с ледорубами."]],
	[7.4,-5211.0,"Ледовая стена",[
		"Чередуйте ЛКМ и ПКМ, переставляя ледорубы.",
		"Ветер — обе кнопки или Ctrl с одной рукой.",
		"Одна рука — держите её кнопку и W.",
		"Наверху удерживайте E у ворота лебёдки.",
		"Поставьте посылку в зелёный круг станции."]]
]
var boards: Array[Node3D] = []
var _sheet: CanvasLayer
var _reader: Node
var _active: Node3D
var _closing := false

func _ready() -> void:
	add_to_group("trail_guides")
	_build.call_deferred()


func _build() -> void:
	var land = get_tree().get_first_node_in_group("terrain")
	for info in ROUTE:
		var x: float = info[0]
		var z: float = info[1]
		var y: float = land.height_at(x,z)
		if z > 160 and z < 2315:
			y = IceRiver.river_y(z)
		_place(Vector3(x,y,z), 0.0, info[2], info[3])
	_hill(.161,"Ледорубы",[
		"Возьмите ледорубы у стойки перед пропастью.",
		"Цепляйтесь за выступы по очереди.",
		"Одна рука — держите её кнопку и W.",
		"Перевезите груз в люльке при помощи рычага."])
	_hill(.379,"Ледник",[
		"Не выходите на подозрительный снег вдвоём.",
		"Остерегайтесь скрытых трещин.",
		"Держите крюк наготове для страховки."])
	_hill(.568,"Старый мост",[
		"Пристегнитесь клавишей E перед переходом.",
		"Страховка на одного. Держите дистанцию 2 м.",
		"Берите доски на том берегу и бросайте их Q.",
		"ЛКМ — чинить, E у лебёдки — натянуть мост."])
	_hill(.652,"Карнизы",[
		"Идите у скалы по одному.",
		"Над пустотой снег может обломиться.",
		"Доберитесь до плато и вызовите кабину."])


func _hill(u: float, title: String, lines: Array) -> void:
	var pos := MountainLayout.point(u)
	var dir := (MountainLayout.point(u+.001) - pos).normalized()
	var side := Vector3(dir.z,0,-dir.x).normalized()
	var land = get_tree().get_first_node_in_group("terrain")
	# Ставим у края тропы, на более ровной стороне.
	for offset in [2.65,-2.65,2.1,-2.1]:
		var place: Vector3 = pos + side * offset
		var h: float = land.height_at(place.x,place.z)
		if absf(h-pos.y) < .75:
			pos = Vector3(place.x,h,place.z)
			break
	_place(pos,atan2(-dir.x,-dir.z),title,lines)


func _place(pos: Vector3, yaw: float, title: String, lines: Array) -> void:
	var panel := StaticBody3D.new()
	panel.name = "Guide%02d" % (boards.size()+1)
	panel.transform = Transform3D(Basis(Vector3.UP,yaw),pos)
	panel.set_meta("heading",title)
	panel.set_meta("lines",lines)
	boards.append(panel)
	add_child(panel)
	KIT.put(panel,"Guide",Vector3.ZERO)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.35,2.0,.17)
	col.position.y = 1.72
	col.shape = shape
	panel.add_child(col)
	_ink(panel, title, 2.37, 64, Color("ffcb73"))
	for i in lines.size():
		_ink(panel, lines[i], 2.08-.213*i, 44, Color.WHITE)
	_ink(panel,"E    Читать", .96, 42, Color("ffcb73"))


func _ink(panel: Node3D, line: String, y: float, size: int, tint: Color) -> void:
	var ink := Label3D.new()
	ink.font_size = size
	ink.text = line
	ink.outline_size = 0
	ink.shaded = false
	ink.double_sided = false
	ink.modulate = tint
	var metric := ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	ink.pixel_size = minf(.00335,2.96 / maxf(metric.x,1.0))
	ink.position = Vector3(0,y,.081)
	ink.visibility_range_end = 17.0
	ink.visibility_range_end_margin = 1.0
	panel.add_child(ink)


func nearest(player: Node3D) -> Node3D:
	if not is_instance_valid(player) or player.is_dead:
		return null
	for board in boards:
		var p := board.to_local(player.global_position)
		if p.z > .02 and p.z < REACH and absf(p.x) < 2.0 and absf(p.y) < 1.65:
			return board
	return null

func _input(event: InputEvent) -> void:
	if _closing:
		return
	if is_instance_valid(_sheet):
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			_close()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("interact"):
		return
	var player = Network.local_player
	var focus := nearest(player)
	if focus == null or player.input_blocked or player.sitting or player.snow.climb != 0:
		return
	_open(player,focus)
	get_viewport().set_input_as_handled()


func _open(player: Node, board: Node3D) -> void:
	_reader = player
	_active = board
	_reader.input_blocked = true
	_sheet = CanvasLayer.new()
	_sheet.layer = 56
	add_child(_sheet)
	var center := CenterContainer.new()
	_sheet.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("072b40")
	bg.set_corner_radius_all(26)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		bg.set_content_margin(edge,32.0)
	panel.add_theme_stylebox_override("panel",bg)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",16)
	panel.add_child(column)
	var lines: Array = board.get_meta("lines")
	var sections := [board.get_meta("heading"),"\n".join(lines),"E    Закрыть"]
	var sizes := [36,25,18]
	# Весь текст вписывается и при уменьшении окна.
	var area := center.get_viewport_rect().size - Vector2(106,140)
	var ratio := minf(1.0,area.y / 300.0)
	for line in lines:
		var width := ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
		ratio = minf(ratio,area.x/maxf(width,1))
	for i in sections.size():
		var label := Label.new()
		label.text = sections[i]
		label.add_theme_font_size_override("font_size",maxi(10,floori(sizes[i]*ratio)))
		label.add_theme_constant_override("line_spacing",8)
		label.add_theme_color_override("font_color",Color.WHITE if i == 1 else Color("ffcb73"))
		column.add_child(label)


func _close() -> void:
	_sheet.queue_free()
	_sheet = null
	_active = null
	_closing = true


func _physics_process(_delta: float) -> void:
	if _closing:
		if not Input.is_action_pressed("interact") and not Input.is_action_just_pressed("interact"):
			if is_instance_valid(_reader):
				_reader.input_blocked = false
			_closing = false
			_reader = null
	elif _sheet and (not is_instance_valid(_reader) or _reader != Network.local_player or nearest(_reader) != _active):
		_close()
