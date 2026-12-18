extends CanvasLayer
## Шаг 74: настройки графики (F2) и автонастройка.
##   Авто — игра сама снижает качество, при устойчивых просадках или регулярных длинных кадрах, и возвращает, когда снова легко;
##   Приоритет FPS / Высокое / Среднее / Низкое — вручную. Сохраняется в user://graphics.cfg.
## Что меняется: разрешение 3D (с FSR-сглаживанием), тени солнца (дальность, точность), SSAO, свечение,
## снежинки и частицы, дальность мелких предметов, детализация дальних моделей.

const CFG := "user://graphics.cfg"
const NAMES := ["Низкое", "Среднее", "Высокое"]
const SCALE := [0.67, 0.83, 1.0]
const SHADOW := [40.0, 65.0, 90.0]
const PARTS := [0.4, 0.7, 1.0]
const LOD_T := [8.0, 5.0, 3.0]

var fast := false
var auto := true
var level := 2
var show_fps := false
var _panel: PanelContainer
var _buttons := {}
var _fps_label: Label
var _acc := 0.0
var _frames := 0
var _slow_frames := 0
var _bad := 0
var _good := 0
var _cooldown := 0.0
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _base_ssao := true
var _base_glow := true
var _env: Environment
var _sun: DirectionalLight3D
var _part_base := {}
var _particles_cache: Array[GPUParticles3D] = []
var _omnis_cache: Array[OmniLight3D] = []
var _nodes_scanned := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_build_ui()
	_apply.call_deferred()


func _load(path := CFG) -> void:
	var c := ConfigFile.new()
	if c.load(path) == OK:
		auto = bool(c.get_value("g", "auto", true))
		level = clampi(int(c.get_value("g", "level", 2)), 0, 2)
		fast = level == 0 and bool(c.get_value("g", "fast", false))
		show_fps = bool(c.get_value("g", "fps", false))


func _save(path := CFG) -> void:
	var c := ConfigFile.new()
	c.set_value("g", "auto", auto)
	c.set_value("g", "level", level)
	c.set_value("g", "fast", fast)
	c.set_value("g", "fps", show_fps)
	c.save(path)


var _person
var _toggle: Button
var _base_shadows := true
var _profile: Label

func _box(fill: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

func _button(parent: Control, title: String, fn: Callable) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(0,42)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.pressed.connect(fn)
	b.focus_entered.connect(_paint.bind(b))
	b.focus_exited.connect(_paint.bind(b))
	parent.add_child(b)
	_paint(b)
	return b

func _paint(b: Button):
	var active:=b.button_pressed
	var normal:=Color("ffce79") if active else Color("123951")
	var hover:=Color("ffe7a4") if active else Color("17647a")
	b.add_theme_stylebox_override("normal",_box(hover if b.has_focus() else normal,14,9))
	b.add_theme_stylebox_override("hover",_box(hover,14,9))
	b.add_theme_stylebox_override("pressed",_box(hover if b.has_focus() else normal,14,9))
	b.add_theme_stylebox_override("hover_pressed",_box(hover,14,9))
	for color in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(color,Color("082337") if active else Color.WHITE)

func _toggle_fps():
	show_fps=not show_fps
	_fps_label.visible=show_fps
	_refresh_buttons()
	_save()

func _build_ui() -> void:
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel=PanelContainer.new()
	_panel.add_theme_stylebox_override("panel",_box(Color("082337"),24,24))
	_panel.custom_minimum_size.x=406
	center.add_child(_panel)
	_panel.hide()
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",9)
	_panel.add_child(v)
	var header:=HBoxContainer.new()
	v.add_child(header)
	var title:=Label.new()
	title.text="Графика"
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size",25)
	header.add_child(title)
	_button(header,"Закрыть   F2",_close)
	_profile=Label.new()
	_profile.add_theme_color_override("font_color",Color("8cf0dc"))
	_profile.add_theme_font_size_override("font_size",15)
	_profile.custom_minimum_size.y=34
	v.add_child(_profile)
	for key in ["auto","2","1","0","fast"]:
		var text: String = "Авто" if key=="auto" else ("Приоритет FPS" if key=="fast" else NAMES[int(key)])
		var b:=_button(v,text,_pick.bind(key))
		b.toggle_mode=true
		_buttons[key]=b
	_toggle=_button(v,"",_toggle_fps)
	_fps_label=Label.new()
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps_label.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	_fps_label.position+=Vector2(-12,10)
	_fps_label.add_theme_stylebox_override("normal",_box(Color("082337"),12,8))
	_fps_label.add_theme_font_size_override("font_size",16)
	_fps_label.visible=show_fps
	add_child(_fps_label)

func _active() -> String:
	return "auto" if auto else ("fast" if fast else str(level))

func _refresh_buttons() -> void:
	for key in _buttons:
		var b:Button=_buttons[key]
		b.set_pressed_no_signal(key==_active())
		_paint(b)
	_toggle.text="Счётчик FPS    " + ("Включён" if show_fps else "Выключен")
	_profile.text="Качество    %s      3D    %d%%" % ["Минимальное" if fast else NAMES[level],roundi(get_viewport().scaling_3d_scale*100.)]

func _pick(key: String) -> void:
	auto = key=="auto"
	if not auto:
		fast=key=="fast"
		level=0 if fast else int(key)
	_bad=0
	_good=0
	_acc=0.
	_frames=0
	_slow_frames=0
	_cooldown=3.
	_apply()
	_save()

func _open():
	_person=Network.local_player
	if is_instance_valid(_person):
		if _person.input_blocked: return
		_person.input_blocked=true
	_mouse_before=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	_panel.show()
	_refresh_buttons()
	_buttons[_active()].grab_focus()

func _close():
	if not _panel.visible: return
	_panel.hide()
	if is_instance_valid(_person): _person.input_blocked=false
	_person=null
	Input.mouse_mode=_mouse_before

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F2:
		if _panel.visible: _close()
		else: _open()
		get_viewport().set_input_as_handled()
	elif _panel.visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if show_fps:
		_fps_label.text = "%d кадр/с" % Engine.get_frames_per_second()
	if not auto or get_tree().paused:
		return
	_cooldown -= delta
	_acc += delta
	_frames += 1
	# Один длинный кадр при загрузке не должен переключать пресет.
	if delta > 0.022:
		_slow_frames += 1
	if _acc < 2.0:
		return
	var fps := _frames / _acc
	var slow_share := float(_slow_frames) / _frames
	_slow_frames = 0
	_acc = 0.0
	_frames = 0
	if _cooldown > 0.0:
		return
	if (fps < 52.0 or slow_share > 0.16) and not fast:
		_bad += 1
		_good = 0
		if _bad >= 2:
			_bad = 0
			if level==0: fast=true
			else: level -= 1
			_cooldown = 6.0
			_apply()
			_refresh_buttons()
	elif fps > 76.0 and slow_share < 0.035 and level < 2:
		_good += 1
		_bad = 0
		if _good >= 8:
			_good = 0
			if fast: fast=false
			else: level += 1
			_cooldown = 20.0
			_apply()
			_refresh_buttons()
	else:
		_bad = 0
		_good = maxi(_good - 1, 0)


func _scan_once() -> void:
	if _nodes_scanned:
		return
	_nodes_scanned = true
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if _env == null and n is WorldEnvironment:
			_env = (n as WorldEnvironment).environment
			if _env:
				_base_ssao = _env.ssao_enabled
				_base_glow = _env.glow_enabled
		elif _sun == null and n is DirectionalLight3D:
			_sun = n as DirectionalLight3D
			_base_shadows = _sun.shadow_enabled
		elif n is GPUParticles3D:
			var gp := n as GPUParticles3D
			if not gp.one_shot:
				_particles_cache.append(gp)
		elif n is OmniLight3D:
			var ol := n as OmniLight3D
			if not ol.has_meta("g_shadow"):
				ol.set_meta("g_shadow", ol.shadow_enabled)
			_omnis_cache.append(ol)


func _apply() -> void:
	var vp := get_viewport()
	var compat := String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus")) == "gl_compatibility" \
		or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if level>0: fast=false
	vp.scaling_3d_scale = .56 if fast else SCALE[level]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if compat or level == 2 else Viewport.SCALING_3D_MODE_FSR
	vp.mesh_lod_threshold = 12. if fast else LOD_T[level]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	_scan_once()
	if _env:
		_env.ssao_enabled = _base_ssao and level == 2
		_env.glow_enabled = _base_glow and level >= 1
	if _sun:
		_sun.shadow_enabled = _base_shadows and not fast
		_sun.directional_shadow_max_distance = SHADOW[level]
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(1024 if level==0 else 2048, true)
	# постоянные частицы (снег, дым, пар) — поменьше на слабом (кэшируем список без повторных обходов дерева)
	var p_ratio: float = .22 if fast else PARTS[level]
	for gp in _particles_cache:
		if is_instance_valid(gp):
			gp.amount_ratio = p_ratio
	# точечные лампы без теней на низком
	for ol in _omnis_cache:
		if is_instance_valid(ol):
			ol.shadow_enabled = bool(ol.get_meta("g_shadow")) and level >= 1
	# шаг 84: кто сам упрощает себя (выступы пропасти)
	get_tree().call_group("gfx_listeners", "set_gfx_level", level)
	_refresh_buttons()
