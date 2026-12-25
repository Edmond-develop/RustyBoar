extends Node3D
## Уровень-экспедиция (по сети).
##
## При запуске создаёт дрона каждому игроку из лобби, показывает крупные надписи
## участков, считает время экспедиции и поломки дронов.
## Цель пока одна — исследовать Борею; поиск деталей корабля появится позже.
## Если в сцене уже стоит узел "Player" (старые тестовые уровни) — используется он.
##
## ВРЕМЕННО, для проверки одному: боты-курьеры в скафандрах («+»/«−», панель B,
## G — переселиться в бота), локации по «=», тестовые грузы — всё в test_tools.gd.

@export var ambient_snow := false
@export var spawn_point := Vector3(0, 1, 0)
@export var snow_stop_from_z := 960.0 + IceRiver.SOUTH_SHIFT   ## Южнее снегопад слабеет (база)…
@export var snow_stop_to_z := 1020.0 + IceRiver.SOUTH_SHIFT     ## …и здесь стихает совсем
@export var objective := "Донеси посылку с корабля на вершину Пика — на севере, за Лавинной долиной"
@export var player_scene: PackedScene = preload("res://scenes/player/player.tscn")

const TEST_TOOLS := preload("res://scenes/levels/test_tools.gd")
const PERF_TUNER := preload("res://scripts/perf/perf_tuner.gd")
const GRAPHICS := preload("res://scripts/perf/graphics.gd")

@onready var controls_label: Label = get_node_or_null("LevelHUD/Controls")
@onready var objective_label: Label = get_node_or_null("LevelHUD/Top/Objective")
@onready var info_label: Label = get_node_or_null("LevelHUD/Top/Info")
@onready var banner_label: Label = get_node_or_null("LevelHUD/Banner")
@onready var banner_sub: Label = get_node_or_null("LevelHUD/BannerSub")

var player = null                ## Свой дрон
var elapsed := 0.0
var deaths := 0

var _sync_timer := 0.0
const BANNER_FADE_IN := 0.25
const BANNER_FADE_OUT := 0.5
const BANNER_REPEAT := 8.0
var _banner_t := -1.0            ## сколько уже висит надпись (−1 — нет надписи)
var _banner_hold := 2.0
var _banner_at := -100.0
var _snow: GPUParticles3D


# Flight owns this detached scene until change_scene_to_node. No gameplay,
# cameras or RPCs start while the geometry workers are building it.
var _approach: Thread
var _lake: Node
var _meadow: Node
var _props: Node
var _valley: Node

func prepare_arrival() -> void:
	if not has_node("ZoneA_IceRiver/IceRiver") or "--maze" in OS.get_cmdline_user_args():
		return
	_lake = $ZoneA_IceRiver/IceRiver
	_meadow = $Base/Meadow
	_props = $Expedition
	_valley = $ZoneB_Avalanche
	for node in [_lake, _meadow, _props, _valley]:
		node.owner = null
		node.get_parent().remove_child(node)
	_lake.ice_material = _lake.ice_material.duplicate()
	_lake.water_material = _lake.water_material.duplicate()
	var land: SnowTerrain = $Terrain
	var sample := land.sampler()
	land.prepare_surface(Network.is_online())
	_approach = Thread.new()
	if _approach.start(_build_surroundings.bind(sample), Thread.PRIORITY_LOW) != OK:
		_approach = null
		sample.free()
		$Base.add_child(_meadow)
		$ZoneA_IceRiver.add_child(_lake)
		add_child(_props)
		add_child(_valley)

func _build_surroundings(sample: SnowTerrain) -> void:
	_meadow.grow(sample)
	_lake.prepare_ice(sample)
	_props.populate(sample, _lake)
	_props.terrain = null
	_meadow._terrain = null
	sample.free()

func base_busy() -> bool:
	return has_node("Terrain") and $Terrain is SnowTerrain and $Terrain.base_busy()


func finish_arrival() -> void:
	if has_node("Terrain") and $Terrain is SnowTerrain:
		$Terrain.finish_base()
	if _approach and not _approach.is_alive():
		_approach.wait_to_finish()
		_approach = null
		$Base.add_child(_meadow)
		add_child(_props)

func _stream_route() -> void:
	# Leave the first network frames free for the ready and clock packets.
	if Network.is_online() and not Network.in_game:
		await Network.game_started
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree(): return
	if _approach:
		while _approach.is_alive():
			await get_tree().process_frame
			if not is_inside_tree(): return
		_approach.wait_to_finish()
		_approach = null
		$Base.add_child(_meadow)
		add_child(_props)
	$ZoneA_IceRiver.add_child(_lake)
	await get_tree().process_frame
	if not is_inside_tree(): return
	$Depots.seed_route()
	await near_route(-2300.0)
	add_child(_valley)

# Start each remote sector well ahead of the leading player, including peers.
func near_route(z: float) -> void:
	while true:
		for p in get_tree().get_nodes_in_group("player"):
			if p.process_mode != Node.PROCESS_MODE_DISABLED and p.global_position.z <= z:
				return
		await get_tree().create_timer(0.5).timeout

func cancel_arrival() -> void:
	if _approach:
		_approach.wait_to_finish()
		_approach = null
	for node in [_lake, _meadow, _props, _valley]:
		if is_instance_valid(node) and not node.get_parent():
			node.free()
	if has_node("Terrain") and $Terrain is SnowTerrain:
		$Terrain.cancel_surface()

func _exit_tree() -> void:
	cancel_arrival()


func _ready() -> void:
	add_to_group("level")
	if _lake and not _lake.get_parent():
		_stream_route()
	if banner_label:
		banner_label.modulate.a = 0.0
		banner_sub.modulate.a = 0.0

	var maze_start := "--maze" in OS.get_cmdline_user_args() and multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if maze_start:
		var start: Array = TEST_TOOLS.LOCATIONS[TEST_TOOLS.MAZE_ENTRY]
		spawn_point = Vector3(start[1], 0.4, start[2])
	_spawn_players()
	player = Network.local_player
	if player:
		player.died.connect(_on_local_died)
	Network.player_left.connect(_on_player_left)
	var tools := Node.new()
	tools.set_script(TEST_TOOLS)
	tools.name = "TestTools"
	tools.set("level", self)
	if maze_start:
		tools.set("_loc", TEST_TOOLS.MAZE_ENTRY)
	add_child(tools)

	if ambient_snow:
		_snow = FX.particles(Color(1, 1, 1, 0.9), 700, 5.0, 0.03, 0.5, 1.5, Vector3(0.3, -1.2, 0.0), 30.0, false)
		FX.set_box(_snow, Vector3(25.0, 2.0, 25.0))
		(_snow.process_material as ParticleProcessMaterial).direction = Vector3.DOWN
		_snow.emitting = true
		add_child(_snow)

	# оптимизация: дальнее — не рисуем, дальние ловушки засыпают (после того, как мир достроится)
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(self):
			var tuner := Node.new()
			tuner.set_script(PERF_TUNER)
			tuner.name = "PerfTuner"
			tuner.set("level", self)
			add_child(tuner)
			# шаг 74: настройки графики (F2) и автонастройка по скорости кадров
			var gfx := CanvasLayer.new()
			gfx.set_script(GRAPHICS)
			gfx.name = "Graphics"
			add_child(gfx))

	if scene_file_path == Network.level_scene and not maze_start:
		var landing := preload("res://scenes/flight/landing.gd").new()
		landing.name = "Landing"
		add_child(landing)
		if Network.arriving and Network.is_online():
			# The scene may be ready while the renderer is still preparing its
			# first frame. Don't start the shared clock until both have drawn.
			await get_tree().process_frame
			await get_tree().process_frame
	Network.report_level_ready()
	if maze_start and player:
		print("Borea maze start ", player.global_position)


func _spawn_players() -> void:
	Network.ensure_players()
	if has_node("Player"):
		return   # старый уровень с готовым дроном
	var container := Node3D.new()
	container.name = "Players"
	add_child(container)
	var ids: Array = Network.players.keys()
	ids.sort()
	for i in ids.size():
		var p: Node3D = player_scene.instantiate()
		p.name = str(ids[i])
		var pos := spawn_point + Vector3((i - (ids.size() - 1) * 0.5) * 2.5, 0.0, 0.0)
		# ставим на землю: рельеф на базе неровный
		var terrain := get_tree().get_first_node_in_group("terrain")
		if terrain:
			pos.y = maxf(pos.y, terrain.height_at(pos.x, pos.z) + 0.6)
		p.position = pos
		container.add_child(p)


func _process(delta: float) -> void:
	elapsed += delta
	_update_banner(delta)
	if multiplayer.is_server():
		_sync_timer -= delta
		if _sync_timer <= 0.0 and Network.in_game and Network.is_online():
			_sync_timer = 1.0
			_level_state.rpc(elapsed)

	if _snow and player:
		_snow.global_position = player.global_position + Vector3.UP * 9.0
		# над лугом базы снег не идёт (плавно стихает к югу)
		_snow.amount_ratio = 1.0 - smoothstep(snow_stop_from_z, snow_stop_to_z, player.global_position.z)
	_update_hud()


## Боты-курьеры (раньше тут были летающие дроны-помощники) — в test_tools.gd
func _add_bot() -> void:
	var tools := get_node_or_null("TestTools")
	if tools:
		tools.add_courier()


func _remove_bot() -> void:
	var tools := get_node_or_null("TestTools")
	if tools:
		tools.remove_courier()


@rpc("authority", "call_remote", "unreliable_ordered")
func _level_state(new_elapsed: float) -> void:
	elapsed = new_elapsed


func _update_hud() -> void:
	if player == null or objective_label == null:
		return
	var rider = Network.local_player
	var riding: bool = is_instance_valid(rider) and rider.snow.climb in [51, 52]
	if controls_label:
		controls_label.visible = false
	objective_label.visible = false
	if info_label:
		info_label.visible = not riding
	if riding:
		return
	var p: Vector3 = player.global_position
	if info_label:
		# шаг 72–73: цель — вершина Пика (высота и сколько осталось)
		var top := MountainLayout.summit()
		var dist := Vector2(p.x - top.x, p.z - top.z).length()
		if MountainLayout.on_mountain(p):
			info_label.text = "Время экспедиции %s     Высота: %d из %d м     Поломок: %d" % [_format_time(elapsed), roundi(maxf(p.y - MountainLayout.BASE_Y, 0.0)), roundi(MountainLayout.PEAK), deaths]
		else:
			info_label.text = "Время экспедиции %s     До Пика: %d м     Поломок: %d" % [_format_time(elapsed), roundi(dist), deaths]


# Общий для всей экспедиции лимит на клиенте, включая повторные входы и возрождения.
var _shown := {"avalanche": 0, "boulder": 0}

func warn_hazard(kind: String) -> void:
	if not _shown.has(kind) or _shown[kind] >= 2 or _banner_t >= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _banner_at < BANNER_REPEAT:
		return
	_shown[kind] += 1
	_banner_at = now
	banner_label.text = "Лавина!" if kind == "avalanche" else "Глыбы!"
	banner_sub.text = ""
	_banner_hold = 1.65
	_banner_t = 0.0


func show_banner(_title: String, _subtitle: String) -> void:
	# Совместимость с сетевыми событиями и старыми модулями локаций.
	pass


func _update_banner(delta: float) -> void:
	if banner_label == null:
		return
	if _banner_t < 0.0:
		banner_label.modulate.a = 0.0
		banner_sub.modulate.a = 0.0
		return
	_banner_t += delta
	var a := 1.0
	if _banner_t < BANNER_FADE_IN:
		a = _banner_t / BANNER_FADE_IN
	elif _banner_t > _banner_hold:
		a = 1.0 - (_banner_t - _banner_hold) / BANNER_FADE_OUT
	if a <= 0.0:
		_banner_t = -1.0
		a = 0.0
	banner_label.modulate.a = a
	banner_sub.modulate.a = a


## Надпись у всех игроков (вызывает хост).
func announce(title: String, subtitle: String) -> void:
	if multiplayer.is_server():
		_announce_rpc.rpc(title, subtitle)


@rpc("authority", "call_local", "reliable")
func _announce_rpc(title: String, subtitle: String) -> void:
	show_banner(title, subtitle)


func _on_local_died() -> void:
	_report_death.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _report_death() -> void:
	if multiplayer.is_server():
		deaths += 1
		_deaths_sync.rpc(deaths)


@rpc("authority", "call_remote", "reliable")
func _deaths_sync(n: int) -> void:
	deaths = n


func _on_player_left(peer_id: int) -> void:
	if multiplayer.is_server():
		for p in get_tree().get_nodes_in_group("parcel"):
			p.server_remove_holder(peer_id)
	var node := get_node_or_null("Players/%d" % peer_id)
	if node:
		node.queue_free()
	show_banner("%s покинул игру" % Network.get_player_name(peer_id), "")


func _format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]
