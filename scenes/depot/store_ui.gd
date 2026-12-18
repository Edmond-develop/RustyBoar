extends CanvasLayer
const Atlas := preload("res://scenes/depot/atlas.gd")
const Catalog := preload("res://scenes/depot/catalog.gd")
const Station := preload("res://scenes/depot/station.gd")
const BASE := Color("082337")
const TILE := Color("123951")
const AQUA := Color("8cf0dc")
const GOLD := Color("ffce79")
var depot
var person
var panel: PanelContainer
var body: VBoxContainer
var tab:=0
var signature: Array
var scroll: ScrollContainer
var interval:=0.
var previous_mouse

func _ready():
	layer=61
	hide()

func _input(event):
	if event.is_action_pressed("atlas"):
		var p=Network.local_player
		if not is_instance_valid(p) or p.is_dead or not depot.stock.get(p.peer_id,{}).has("atlas"): return
		if visible and tab==6: close()
		elif visible: choose(6)
		elif not p.input_blocked: open(p,true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("depot") or (visible and event.is_action_pressed("ui_cancel")):
		if visible:
			close()
		else:
			var p=Network.local_player
			if not is_instance_valid(p) or p.input_blocked or p.is_dead: return
			open(p)
		get_viewport().set_input_as_handled()

func open(p,atlas:=false):
	person=p
	p.input_blocked=true
	previous_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	tab=0 if depot.near(p.global_position)>=0 and not p.on_shift else 4
	if atlas: tab=6
	show()
	refresh()

func close():
	if is_instance_valid(person): person.input_blocked=false
	Input.mouse_mode=previous_mouse
	hide()
	if is_instance_valid(panel): panel.queue_free()
	signature=[]

func _process(dt):
	if not visible: return
	if not is_instance_valid(person) or person.is_dead or person!=Network.local_player:
		close()
		return
	if tab==6: return
	interval-=dt
	if interval>0.: return
	interval=.2
	var state: Array=[depot.cash,depot.checkpoint,depot.near(person.global_position),depot.stock.hash(),depot.scrap.hash(),depot.orders.size(),depot.safety.size(),person.gear.keys(),person.health>=person.max_health,person.is_frozen,person.held_limb!=null]
	for f in get_tree().get_nodes_in_group("player"):
		state.append([f.peer_id,f.is_dead,depot.orders.get(f.peer_id,{}).get("cost",0)])
	if state!=signature:
		signature=state
		refresh()

func surface(color: Color,radius:=14,pad:=12) -> StyleBoxFlat:
	var b:=StyleBoxFlat.new()
	b.bg_color=color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	return b

func row(parent,gap:=12):
	var r:=HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

func column(parent,gap:=8):
	var c:=VBoxContainer.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation",gap)
	parent.add_child(c)
	return c

func label(parent,t: String,size:=17,color:=Color.WHITE,wrap:=false):
	var l:=Label.new()
	l.text=t
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if wrap: l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent,t,fn,active:=false,enabled:=true):
	var b:=Button.new()
	b.text=t
	b.disabled=not enabled
	b.custom_minimum_size=Vector2(112,43)
	b.add_theme_font_size_override("font_size",16)
	for kind in ["normal","hover","pressed","focus","disabled"]:
		var bg = GOLD if active else TILE
		if kind=="hover" or kind=="focus": bg=Color("ffe7a4") if active else Color("185f71")
		if kind=="pressed": bg=Color("f4b24e") if active else Color("137671")
		if kind=="disabled": bg=Color("103249")
		b.add_theme_stylebox_override(kind,surface(bg,13,9))
		b.add_theme_color_override("font_"+("" if kind=="normal" else kind+"_")+"color",Color("a7d6e5") if kind=="disabled" else BASE if active else Color.WHITE)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func choose(i):
	tab=i
	refresh(true)

func act(action: String,key:="",id:=0):
	if action=="use" and key=="atlas":
		choose(6)
		return
	depot.send(person,action,key,id)
	if action=="use": close()
	else: refresh()

func refresh(reset:=false):
	var old_pos:=0
	if is_instance_valid(panel):
		if not reset and is_instance_valid(scroll): old_pos=scroll.scroll_vertical
		panel.hide()
		panel.queue_free()
	var id: int=person.peer_id
	var site: int=depot.near(person.global_position)
	var can_buy: bool=site>=0 and not depot.orders.has(id) and not person.carried_by and not person.gear.has("stun")
	var count: int=depot.scrap.get(id,0)
	var bag: Dictionary=depot.stock.get(id,{})
	panel=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",surface(BASE,24,24))
	add_child(panel)
	var viewport:=get_viewport().get_visible_rect().size
	var area:=Vector2(minf(1000.,viewport.x-50),minf(646.,viewport.y-40))
	panel.size=area
	panel.position=(viewport-area)*.5
	body=column(panel,14)
	var header=row(body,16)
	if tab==6 and bag.has("atlas"):
		label(header,"Борея    /    Карта местности",24)
		button(header,"Рюкзак",choose.bind(4))
		button(header,"Закрыть   M",close)
		var chart=row(body,16)
		chart.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var atlas:=Atlas.new()
		atlas.name="Atlas"
		chart.add_child(atlas)
		var roster_scroll:=ScrollContainer.new()
		roster_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		roster_scroll.custom_minimum_size.x=238
		chart.add_child(roster_scroll)
		var side=column(roster_scroll,9)
		atlas.setup(self,side)
		return
	var location=Station.NAMES[site] if site>=0 else "В ПУТИ"
	label(header,"Склад    /    "+location,24)
	var money=label(header,"Касса команды    %d"%depot.cash,20,GOLD)
	money.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button(header,"Закрыть   J",close)
	var info=row(body)
	var cp: int=depot.checkpoint
	label(info,("Лагерь" if cp<0 else "Точка %02d    %s"%[cp+1,Station.NAMES[cp]])+"     /     Металл   %d"%count,16,AQUA)
	button(info,"Сдать металл    +%d"%(count*depot.RATE),act.bind("sell"),true,can_buy and count>0)
	var content=row(body,22)
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var nav=column(content,9)
	nav.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	for k in (7 if bag.has("atlas") else 6):
		var b=button(nav,(Catalog.GROUPS+["Рюкзак","Команда","Карта   M"])[k],choose.bind(k),tab==k)
		b.custom_minimum_size.x=165
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	var bar:=scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll",surface(BASE,6,5))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(state,surface(AQUA if state!="grabber" else Color("378496"),6,5))
	content.add_child(scroll)
	var list=column(scroll,12)
	if tab==5:
		label(list,"Общее возрождение бесплатно через 3 с. Выкуп и ремонт доступны из любой точки.",16,AQUA,true)
		for f in get_tree().get_nodes_in_group("player"):
			var fid: int=f.peer_id
			var name_tag: String="Дрон %d"%(fid-1000) if f.is_bot else Network.get_player_name(fid)
			var r=row(list)
			var order=depot.orders.get(fid,{})
			if not order.is_empty():
				label(r,name_tag+"    /    Склад %02d"%(order.at+1))
				button(r,"Выкупить    %d"%order.cost,act.bind("buyout","",fid),true,id!=fid and depot.cash>=order.cost and not person.on_shift)
			elif f.is_dead:
				label(r,name_tag+"    /    Сломан")
				button(r,"Оживить    %d"%depot.REVIVE,act.bind("revive","",fid),true,depot.cash>=depot.REVIVE and not person.on_shift)
			else:
				label(r,name_tag+"    /    В строю")
		label(list,"Оставьте напарника на платформе на 5 с, чтобы получить 80. Он попадёт на следующий склад. Удерживайте E у предмета из задания. За каждое задание выкуп снижается на 30. После 20 с простоя продавец накажет работника.",16,AQUA,true)
	else:
		if tab==4 and bag.is_empty(): label(list,"Рюкзак пуст. Товары можно купить в любом из пяти магазинов.",18,Color.WHITE,true)
		if tab<4 and not can_buy: label(list,"Покупки доступны в торговом зале.",16,AQUA)
		for key in Catalog.ITEMS:
			var item=Catalog.ITEMS[key]
			if (tab==4 and not bag.has(key)) or (tab!=4 and item[2]!=tab): continue
			var tile:=PanelContainer.new()
			tile.add_theme_stylebox_override("panel",surface(Color("0c3046"),16,14))
			list.add_child(tile)
			var r=row(tile,18)
			var details=column(r,4)
			var extra: String="     ×%d"%bag[key] if bag.has(key) else ""
			if item[4]>0: extra+="     %d с"%item[4]
			label(details,item[0]+extra,18)
			label(details,item[3],15,Color("b1e6e9"),true)
			var can_use: bool=depot.available(person,key)
			if tab==4:
				var caption="Применить"
				if key=="atlas":
					caption="Карта   M"
					can_use=true
				elif key in depot.Catalog.TORCHES:
					var active:bool=person.torch_type==key and person.torch_on
					caption="Включён    T" if active else "Включить"
					can_use=can_use and not active
				elif key=="sled": caption="Сойти" if person.gear.has(key) else "Сесть"
				elif person.gear.has(key): caption="Активно"
				elif not can_use and item[2]==3: caption="Нет цели"
				button(r,caption,act.bind("use",key),true,can_use)
			else:
				var owns: bool=key in depot.Catalog.UNIQUE and bag.has(key)
				button(r,"В рюкзаке" if owns else "Купить    %d"%item[1],act.bind("buy",key),true,can_buy and not owns and depot.cash>=item[1])
	scroll.set_deferred("scroll_vertical",old_pos)
