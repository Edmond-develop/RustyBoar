extends CharacterBody3D
## Курьер в полярном экзоскафандре (с поддержкой сети).
## Модель, походка, руки и следы повреждений — в exo_suit.gd, верёвка — rope_tool.gd.
##
## Друзья (и боты-курьеры):
##  * E рядом с другом — поднять над головой (для смеха), Q — кинуть, E — поставить;
##    поднятый вырывается, если жмёт Пробел/WASD;
##  * друг барахтается в полынье рядом — E: встаёшь на колено у края и тянешь за руку;
##  * I — инвентарь; верёвка: ЛКМ — раскрутить и бросить, ПКМ — тянуть, ЛКМ — отвязать.
## Грузы держат по-разному: лёгкий — под мышкой, обычный — перед собой,
## тяжёлый — в обнимку (медленно, без прыжков и бега), ящик вдвоём — за ручки.
##
## У каждого дрона есть «хозяин» — игрок, чей номер записан в имени узла.
## Хозяин управляет дроном сам и 30 раз в секунду рассылает его состояние.
## На остальных компьютерах этот дрон — «копия»: плавно повторяет присланное.
##
## Механики (только у хозяина): бег и выносливость, переноска и устойчивость
## посылки, удары, здоровье, шум (для лавин), ветер.
##
## Вода и холод:
##  * упал в полынью — дрон тяжёлый и тонет; вверх плывёт, только пока держишь Пробел;
##  * подо льдом всплыть нельзя — течение может утащить от полыньи, выход ищут
##    по столбам света; глубже pressure_depth вода давит и бьёт по корпусу;
##  * в воде дрон обледеневает (под водой и на глубине — быстрее), а вылезшего
##    мокрого дрона ещё несколько секунд прихватывает морозом;
##  * лёд виден: корка на корпусе и ногах, сосульки, скованная походка;
##    тает долго (~минута), у жаровни — быстро; R — стряхнуть лёд за выносливость;
##  * обледенение дошло до предела — дрон вмерзает в глыбу. Жми кнопки, чтобы
##    расколоть её; друг может помочь (E рядом). В воде глыба всплывает.

signal health_changed(health: float, max_health: float)
signal died
signal respawned
signal landed(fall_speed: float)

@export_group("Движение")
@export var walk_speed := 6.0
@export var sprint_speed := 11.5
@export var quiet_speed := 2.5
@export var acceleration := 40.0
@export var deceleration := 50.0
@export var air_control := 0.35
@export var turn_speed := 12.0
@export var min_grip := 0.04
@export var ice_slide := 1.0           ## Как сильно ледяной склон тянет вниз
@export var skate_push := 0.16         ## Каток: как быстро разгоняешься (доля от обычного разгона)
@export var skate_glide := 0.02        ## Каток: как быстро тормозишь без кнопок (меньше — дольше катишься)
@export var skate_speed_mult := 1.3    ## Каток: насколько быстрее можно разогнаться
@export var ice_speed_mult := 1.1      ## Обычный лёд: на «коньках» чуть быстрее
@export var ice_glide := 0.7           ## Обычный лёд: торможение без кнопок (меньше — дольше катишься)

@export_group("Выносливость")
@export var sprint_hold_time := 0.12
@export var stamina_max := 100.0
@export var stamina_drain := 22.0
@export var stamina_regen := 28.0
@export var stamina_regen_delay := 0.7
@export var carry_stamina_mult := 1.3
@export var exhausted_duration := 2.4
@export var exhausted_pause := 0.6
@export var exhausted_speed_mult := 0.45

@export_group("Здоровье")
@export var max_health := 100.0
@export var hazard_damage := 4.0
@export var wall_damage := 3.0
@export var fall_damage_speed := 12.0
@export var fall_damage := 6.0
@export var respawn_delay := 5.6
@export var invulnerable_time := 1.5

@export_group("Вода")
@export var swim_speed := 2.4           ## Скорость плавания на поверхности
@export var float_depth := 1.1          ## Насколько ноги ниже воды (корпус наполовину в воде)
@export var climb_reach := 1.4          ## С какого расстояния до края можно выбраться
@export var sink_speed := 1.7           ## Как быстро тонет (м/с); обледеневший — быстрее
@export var rise_speed := 2.1           ## Как быстро всплывает, пока держишь Пробел
@export var dive_speed := 2.0           ## Скорость под водой
@export var pressure_depth := 14.0      ## Глубже этого (м) вода давит на корпус
@export var pressure_damage := 1.5      ## Урон в секунду за каждый метр глубже
@export var parcel_soak := 2.5          ## % цены посылки за секунду, пока её держат в воде

@export_group("Холод")
@export var freeze_rate := 0.4          ## Обледенение в секунду на поверхности воды
@export var dive_freeze_rate := 0.6     ## ...под водой
@export var dive_freeze_per_m := 0.05   ## ...и ещё столько за каждый метр глубины
@export var wet_time := 5.0             ## Сколько секунд после воды мокрый корпус обмерзает
@export var wet_freeze := 0.5           ## ...и как быстро
@export var frost_max := 12.0           ## Дошло до этого — дрон вмерзает в глыбу
@export var frost_full := 8.0           ## При таком обледенении — самая медленная ходьба
@export var thaw_rate := 0.03           ## Таяние в секунду вдали от огня (очень медленно — иди к жаровне)
@export var fire_thaw_rate := 1.3       ## Таяние в секунду у жаровни
@export var heat_thaw_mult := 6.0       ## Во сколько раз быстрее раскалывается глыба у жаровни
@export var doom_frost := 0.7           ## Обледенение (доля) после которого вмёрзнешь в любом случае
@export var doom_rate := 0.45           ## Как быстро лёд дорастает до глыбы после этой черты (в секунду)
@export var frost_min_speed := 0.35     ## Скорость при полном обледенении (доля от обычной)
@export var shake_stamina := 30.0       ## R — стряхнуть лёд: сколько стоит выносливости
@export var shake_amount := 1.3         ## ...и сколько льда стряхивает
@export var break_presses := 28         ## (не используется: изнутри глыбу не разбить)
@export var self_thaw := 1.0 / 120.0    ## Глыба на суше без помощи тает за ~2 минуты
@export var bed_crush := 2.6            ## Глыба на дне: урон корпусу в секунду
@export var plunge_speed := 8.8         ## С какой скоростью уходишь под воду, когда падаешь
@export var water_tire_time := 25.0     ## За сколько секунд в воде всплывать становится тяжелее всего
@export var buddy_chip := 0.15          ## Сколько раскалывает один удар друга (E)

@export_group("Прыжок")
@export var jump_velocity := 6.5
@export var rise_gravity_mult := 1.6
@export var fall_gravity_mult := 2.2
@export var jump_cut := 0.5
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

@export_group("Переноска")
@export var carry_speed_mult := 0.8
@export var carry_accel_mult := 0.75
@export var carry_jump_mult := 0.85
@export var heavy_speed_mult := 0.6     ## Скорость, когда несёте тяжёлый груз вдвоём
@export var drag_speed_mult := 0.35     ## Скорость, когда тянешь тяжёлый груз один
@export var heavy_warn_distance := 2.9  ## С какого расстояния предупреждать «держитесь ближе»
@export var throw_speed := 6.0
@export var sprint_instability := 0.16
@export var turn_instability := 0.05
@export var jump_instability := 0.12
@export var landing_instability := 0.15
@export var safe_landing_speed := 7.0
@export var hit_instability := 0.14
@export var stability_recovery := 0.45
@export var fumble_damage := 10.0
@export var hit_damage := 3.0

@export_group("Столкновения")
@export var hit_threshold := 7.0
@export var wall_knockback := 0.6
@export var hazard_knockback := 1.0
@export var light_object_mass := 20.0
@export var kick_strength := 0.8
@export var push_force := 40.0

@export_group("Шум и ветер")
@export var walk_noise := 0.3
@export var run_noise := 1.0
@export var quiet_noise := 0.05
@export var wind_instability := 0.04

@export_group("Анимация и камера")
@export var stride_frequency := 1.9
@export var leg_swing := 0.6
@export var base_fov := 70.0
@export var sprint_fov := 84.0
@export var mouse_sensitivity := 0.0025
@export var joy_look_speed := 3.0
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 35.0
@export var start_pitch_deg := -18.0

@export_group("Прочее")
@export var fall_limit_y := -20.0

const BODY_HEIGHT := 1.15        ## Середина корпуса (грудь) над ногами
const BLOCK_HEIGHT := 0.95       ## Центр ледяной глыбы, когда вмёрз
const SUIT := preload("res://scenes/player/exo_suit.gd")
const ROPE := preload("res://scenes/player/rope_tool.gd")
const INVENTORY_UI := preload("res://scenes/ui/inventory_ui.gd")
const THROW_METER := preload("res://scenes/ui/throw_meter.gd")
const LIMB_PARTS := preload("res://scenes/props/limb_parts.gd")
const SNOW_STATE := preload("res://scenes/player/snow_state.gd")
const FP_VIEW := preload("res://scenes/player/fp_view.gd")
const GAUGES := preload("res://scenes/ui/gauge_panel.gd")
const DEATH_SHADER := preload("res://shaders/death_screen.gdshader")
const REPAIR_TIME := 3.4         ## Сколько держать E, чтобы прикрутить деталь другу (вставить, 4 болта, провода, проверка)
const RIP_TIME := 2.6            ## Сколько держать F, чтобы оторвать другу руку/ногу (4 болта вылетают по одному)
const FLOP_TIME := 1.7           ## Бросили — плюхнулся на спину: сколько лежу и встаю
const RIP_BOLTS := [0.3, 0.47, 0.63, 0.79]   ## на каком прогрессе вылетает очередной болт
const VISOR_SHADER := preload("res://shaders/visor_frost.gdshader")
const THROW_CHARGE_TIME := 1.1   ## Сколько держать Q для броска в полную силу
const FROST_SHADER := preload("res://shaders/drone_frost.gdshader")
const BLOCK_SHADER := preload("res://shaders/ice_block.gdshader")
const FIELD_SFX := preload("res://scripts/sfx.gd")
var _last_chip := 0.
var _thaw_sound := false
const ICE_CHUNK := preload("res://scenes/player/ice_chunk.gd")
const BREAK_KEYS := ["jump", "move_forward", "move_back", "move_left", "move_right", "interact", "shake_ice", "sprint"]
const SEND_INTERVAL := 1.0 / 30.0

# Флаги состояния, которые рассылаются по сети
const F_FLOOR := 1
const F_SPRINT := 2
const F_EXHAUSTED := 4
const F_STAGGER := 8
const F_DEAD := 16
const F_SAFE := 32
const F_ICE := 64
const F_CARRY := 128
const F_SWIM := 256
const F_FROZEN := 512
const F_DIVE := 1024
const F_TUMBLE := 2048
const F_FLOP := 65536            ## (биты 12–15 — руки/ноги, 17–20 — что из них вмёрзло)
const ICE_STAGES := [0.25, 0.5, 0.75]   ## обледенение: 1-я нога, 2-я нога, рука (100% — глыба)
const F_SIT := 1 << 21
const F_BELLY := 1 << 22
const F_SWEPT := 1 << 23          ## лавина несёт
const F_BURIED := 1 << 24         ## завалило снегом
const F_DEEP := 1 << 25           ## иду по рыхлому снегу после лавины
const SIT_TIME := 0.6            ## садится / встаёт
const BELLY_MAX := 12.0          ## быстрее на пузе не разогнаться

@onready var visual: Node3D = $Visual
@onready var body: Node3D = $Visual/Body
@onready var pickup_zone: Area3D = $Visual/PickupZone
@onready var sprint_trail: GPUParticles3D = $Visual/Body/SprintTrail
@onready var steam: GPUParticles3D = $Visual/Body/Steam
@onready var sparks: GPUParticles3D = $Sparks
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var carry_hud: CanvasLayer = $CarryHUD
@onready var parcel_label: Label = $CarryHUD/Panel/ParcelInfo
@onready var stability_row: Control = $CarryHUD/Panel/StabilityRow
@onready var stability_bar: ProgressBar = $CarryHUD/Panel/StabilityRow/Bar
@onready var stamina_row: Control = $CarryHUD/Panel/StaminaRow
@onready var stamina_caption: Label = $CarryHUD/Panel/StaminaRow/Caption
@onready var stamina_bar: ProgressBar = $CarryHUD/Panel/StaminaRow/Bar
@onready var health_bar: ProgressBar = $CarryHUD/Panel/HealthRow/Bar
@onready var damage_flash: ColorRect = $CarryHUD/DamageFlash
@onready var death_label: Label = $CarryHUD/DeathLabel

var peer_id := 1
var is_local := true
var player_name := "Курьер"
var player_color := Color(0.86, 0.45, 0.17)
var _crushed := false

var surface_grip := 1.0
var held_parcel: Parcel = null
var instability := 0.0
var stamina := 100.0
var is_sprinting := false
var health := 100.0
var is_dead := false
var noise := 0.0
var is_swimming := false        ## Плывёт на поверхности полыньи
var is_diving := false          ## Под водой
var is_frozen := false          ## Вмёрз в глыбу льда
var frost := 0.0                ## Обледенение: растёт в воде, медленно тает на суше

var _time := 0.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _pickup_cooldown := 0.0
var _regen_timer := 0.0
var _sprint_hold := 0.0
var _exhausted_timer := 0.0
var _stagger_timer := 0.0
var _stagger_total := 1.0
var _stagger_strength := 0.0
var _hit_cooldown := 0.0
var _dead_timer := 0.0
var _invuln_timer := 0.0
var _shake := 0.0
var _brace := false             ## стойка со щитом (квест с лучом): стоит на месте, смотрит туда же, куда камера
var _speed_fx := 0.0            ## 0..1 — «ощущение скорости» (горка): шире обзор, дальше камера, тряска
var _spawn_position := Vector3.ZERO
var _prev_velocity := Vector3.ZERO
var _was_on_floor := true
var _stride_phase := 0.0
var _wobble_time := 0.0
var _parcel_offset := Vector3.ZERO
var _carry_basis := Basis.IDENTITY
var _thruster_power := 0.3
var _noise_burst := 0.0
var _wind := Vector3.ZERO
var _last_wind := Vector3.ZERO
var _floor_collider: Object = null
@onready var _normal_floor_angle := floor_max_angle
var _alpine_cold := 0.
var _default_death_text := ""
var _releasing := false
var _soft_landing := false     ## После подброса гейзером — без урона от падения
var _release_timer := 0.0

# Сеть: последнее присланное состояние (для копий)
var _send_timer := 0.0
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_prev_vy := 0.0
var _net_yaw := 0.0
var _net_flags := F_FLOOR
var _net_was_floor := true
var _net_frost := 0.0
var _net_aux := 0.0
var _net_hp := 1.0

var _lake: Node = null
var _swim_anchor := Vector3.ZERO
var _edge_point := Vector3.INF
var _edge_timer := 0.0
var _soak_timer := 0.0
var _frost_sparkles: GPUParticles3D
var _splash_fx: GPUParticles3D
var _wakes: Array[MeshInstance3D]=[null,null]
var _water_drops: Array[GPUParticles3D]=[null,null]
var _wake_age := [1.,1.]
var _drips: GPUParticles3D
var _frost_row: Control
var _frost_mark: Control
var _frost_bar: ProgressBar
var _frost_caption: Label

# Холод и глубина
var _break_progress := 0.0      ## Насколько расколота глыба (0..1)
var _wet_timer := 0.0
var _freeze_immunity := 0.0
var _pressure_timer := 0.0
var _heat := 1.0                ## 1 — обычно, больше — рядом жаровня
var _heat_timer := 0.0
var _heavy_timer := 0.0
var _water_time := 0.0           ## сколько уже в воде (чем дольше — тем тяжелее всплывать)
var _plunge_t := 0.0             ## только что упал в воду — по инерции уходит вглубь
var _crush_timer := 0.0
var _in_stream := false          ## несёт сильное подводное течение
var doomed := false              ## обледенение перешло черту — вмёрзнет в любом случае
var rolled_by: Node3D = null     ## я — глыба, меня катит этот дрон
var rolling_block: Node3D = null ## я качу эту глыбу (вмёрзшего друга)
var _frozen_yaw := 0.0
var _roll_basis := Basis.IDENTITY
var _roll_last := Vector3.ZERO
var _ice_spin := Vector3.ZERO
var _net_roll := Quaternion.IDENTITY
const ICE_RADIUS := .86
var _body_shape: Shape3D = null
var _push_point := Vector3.ZERO  ## куда упираюсь руками (толкаю/качу глыбу)
var external_push := Vector3.ZERO ## упираюсь руками в предмет мира (камень у пещеры) — ставит сам предмет
var _push_send_t := 0.0
var _vis_frozen := false
var _ice_warn_t := 0.0           ## лёд под ногами трещит паутиной — балансирую
var limb_mask := 15              ## руки/ноги на месте: 1 — левая рука, 2 — правая, 4 — левая нога, 8 — правая
var ice_mask := 0                ## какие из них вмёрзли (холод 25% — нога, 50% — вторая, 75% — рука)
var _ice_order: Array[String] = []
var _throw_speed := 0.0          ## с какой скоростью меня бросили (урон при приземлении)
var held_limb: Node3D = null     ## чужая (или своя) оторванная деталь в руке
var _repair_kind := ""
var _repair_t := 0.0
var _repair_target: Node3D = null
var _rip_t := 0.0
var _rip_target: Node3D = null
var _rip_kind := ""
var ripped_info := {}            ## меня сейчас тянут за руку/ногу: {kind, to, by, k}
## Что я сейчас делаю с другом (видно у всех): 0 — ничего, 1 — прикручиваю, 2 — отрываю
var act_mode := 0
var act_target: Node3D = null
var act_kind := ""
var act_k := 0.0                 ## прогресс 0..1
var _net_act_k := 0.0
var _act_prev_mode := 0
var _act_prev_k := 0.0
var _act_bolts := 0              ## сколько болтов уже вылетело у того, кого отрываю
var _act_tail := 0               ## сколько раз ещё отправить «ничего не делаю»
var _flop_t := 0.0               ## лежу на спине после броска
var _flail_pitch := 0.0
var _tie_prog := 0.0             ## 0..1 прогресс развязывания верёвки (зависит от числа рук)
var _tie_strg := 0.0             ## 0..1 интенсивность рывков при вырывании
var _tie_rope: Node = null       ## текущая связывающая верёвка
var _tie_tap_cd := 0.0
var _quiet_t := 0.0
var _wind_hold := Vector3.ZERO
var _quiet_moved := false
var _lock_t := 0.0               ## короткая блокировка управления (отлетел после рывка)
var _death_t := 0.0             ## сколько уже лежу сломанным (анимация смерти)
var _death_fx: ColorRect          ## экран тускнеет, помехи
var _wear_stage := 0             ## сколько «четвертей» корпуса уже потеряно (для следов износа)
var _anim_skip_dt := 0.0
var sitting := false             ## сижу на снегу (Ctrl стоя): отдыхаю
var air_cold := 0.0              ## обмерзание на воздухе (в метели), ед./с — ставит метель каждый кадр
var _sit_k := 0.0                ## 0 — стою, 1 — сижу (плавно)
var _sit_t := 0.0
var _plopped := false
var belly := false               ## скольжу на пузе (Ctrl на бегу)
var _belly_k := 0.0
var _belly_t := 0.0
var _belly_slow := 0.0
var _belly_lead: Node3D = null   ## держусь за ботинки друга — едем паровозиком
var _paddle := 0.0               ## гребу руками
var _getup_t := 0.0              ## встаю с пуза
var _anim_frame := 0
var _death_mat: ShaderMaterial
var _visor: ColorRect            ## иней и капли на стекле визора (свой экран)
var _visor_mat: ShaderMaterial
var _visor_wet := 0.0
var _visor_splash := 0.0
var _shake_anim := 0.0
var _block_jolt := 0.0
var _block_grow := 0.0
var _freeze_flash := 0.0
var _last_frost_step := 0
var _frost_mat: ShaderMaterial
var _icicles: Array[MeshInstance3D] = []
var _icicle_info: Array[Vector3] = []   ## (с какого льда появляется, длина, высота крепления)
var _ice_block: MeshInstance3D
var _block_mat: ShaderMaterial
var _ice_inner: MeshInstance3D
var _inner_mat: ShaderMaterial
var _chunks_fx: GPUParticles3D
var _shatter_fx: GPUParticles3D
var _bubbles: GPUParticles3D
var _uw: Node = null

# Скафандр и следы
var suit: Node3D                ## exo_suit.gd
var ice_axes := false           ## шаг 77: в руках ледорубы (мышь — удары ими, верёвка не работает)
var glacier_probe := false      ## шаг 86: в связке на леднике, в руке щуп (ПКМ — щупать, верёвка-кошка не работает)
var force_belly := 0.0          ## шаг 87: гора кладёт на живот (держу сорвавшегося) — у всех
var force_paddle := 0.0
var force_belly_spd := 0.0
var force_dive := 0.0           ## шаг 88: утащило через край — головой вниз
var rope_hold := false          ## шаг 89: держу верёвку правой (спасаю из трещины)
var fp_roll := 0.0              ## шаг 89: крен камеры от 1-го лица (тащит по снегу)
var impact_soft := false        ## шаг 79: в пропасти с выступами удары о скалу и падения мягкие (без потери рук-ног)
var _icicle_base: Array[Vector3] = []
var _burn_timer := 0.0
var _vis_parcel: Node3D = null  ## посылка в руках (и у копий — ищем сами)
var _vis_mode := 0
var _vis_parcel_t := 0.0
var _no_sprint := false
var no_jump := false                ## шаг 99: на шатком подвесном мосту — не прыгнуть и не бежать
var no_sprint := false              ## шаг 106: на мосту не бежать (прыгать можно)

# Боты-курьеры (тот же дрон, но управляет «мозг» courier_brain.gd, только у хоста)
var is_bot := false
var bot_held := {}              ## действие -> зажато
var bot_tap := {}               ## действие -> кадр нажатия
var bot_move := Vector2.ZERO    ## «стик» бота (вперёд = (0, -1))
var input_blocked := false      ## открыто окно (инвентарь) — управление выключено
var controlled := false         ## этим дроном сейчас управляет человек за этим компьютером
var downed := false             ## лежит без сил (команда боту — чтобы поднимать «тушку»)
var _claimed_slot := -1         ## для Ледяного вала (куда встать боту)

# Инвентарь и верёвка
var items: Array[String] = ["rope"]
var rope: Node3D                ## rope_tool.gd (узел "Rope")
var snow: Node3D                ## snow_state.gd (узел "SnowState"): лавина, сугроб, снежные роботы
var on_deep_snow := false       ## стою в рыхлом снегу после лавины (медленнее, прыжок ниже)
var fp_view := false            ## вид от первого лица (fp_view.gd): тело смотрит туда же, куда камера
var _deep_t := 0.0
var _snow_drag := 1.0
var _grip_ray: PhysicsRayQueryParameters3D
var _fov_target := 70.0
var _arm_target := 4.7
var _cam_shake := 0.0
var _render_t := 0.0
var throw_meter: Control         ## шкала силы броска (только свой дрон)
var _charge := -1.0              ## держу Q: 0..1 (−1 — не замахиваюсь)
var _spin_acc := 0.0             ## шаг 124: раскрутка друга — набежавший угол (для толчков камеры)
var _throw_dots: MultiMeshInstance3D
var _throw_ring: MeshInstance3D
var _throw_land := Vector3.INF
var inventory_ui: CanvasLayer

# Друзья: поднять над головой и кинуть, вытащить из полыньи рукой
var carried_by: Node3D = null   ## кто держит меня над головой
var _spun_k := 0.0               ## шаг 124: меня раскручивают как молот (0..1)
var held_friend: Node3D = null  ## кого держу я
var _swap_kind := ""            ## шаг 85: что беру после того, как бросил своё
var _swap_obj: Object = null
var _swap_t := 0.0
var _tumble := false            ## кувыркаюсь после броска
var _struggle := 0
var _held_t := 0.0
var rescue_role := 0            ## 1 — тяну друга из воды рукой, 2 — меня тянут
var rescue_t := 0.0
var rescue_partner: Node3D = null
var _rescue_kneel := Vector3.ZERO
var _rescue_land := Vector3.ZERO
var _rescue_from := Vector3.ZERO


func _enter_tree() -> void:
	if has_meta("bot_id"):
		is_bot = true
		peer_id = int(get_meta("bot_id"))
		set_multiplayer_authority(multiplayer.get_unique_id())
		return
	peer_id = name.to_int() if name.is_valid_int() else 1
	set_multiplayer_authority(peer_id)


# ---------------------------------------------------------------------------
#  Ввод: у человека — клавиатура, у бота — команды «мозга»
# ---------------------------------------------------------------------------
func _ai_driven() -> bool:
	return is_bot and not controlled


var depots: Node
var gear := {}
var on_shift := false
var sale_wait := false
var work_move := Vector2.ZERO
var job_tools: Node3D
var task_grips := []
var job_pressed := false
var torch_type:=""
var torch_on:=true
var _sled: Node3D
var _sled_speed := 0.0

func set_sled(on: bool) -> void:
	if not on:
		gear.erase("sled")
		_sled_speed = 0.
		if is_instance_valid(_sled): _sled.hide()
		return
	if not is_instance_valid(_sled):
		_sled = preload("res://scenes/depot/station.gd").put(visual,"Sled",Vector3(0,0,-.39))
	_sled.show()
	gear.sled = -1.

func _gear_tick(dt: float) -> void:
	if not on_shift: job_pressed=false
	if on_shift or not task_grips.is_empty():
		if not job_tools:
			job_tools=preload("res://scenes/depot/work_tools.gd").new()
			visual.add_child(job_tools)
		job_tools.update(depots.orders.get(peer_id,{}),dt)
		task_grips=job_tools.grips
	if gear.has("sled") and (is_dead or is_swimming or is_diving or is_frozen or carried_by or snow.busy() or arms_count()==0):
		set_sled(false)
	if gear.is_empty(): return
	if is_local and not is_dead:
		if gear.has("stun"):
			_flop_t=FLOP_TIME*.45
			_lock_t=.1
		if gear.has("regen") and health<max_health:
			health=minf(max_health,health+4.*dt)
			health_changed.emit(health,max_health)
	for key in gear.keys():
		if key=="sled": continue
		gear[key]-=dt
		if gear[key]<=0.: gear.erase(key)

func _restricted() -> bool:
	return on_shift or sale_wait or gear.has("stun") or gear.has("sled")

func _held(a: StringName) -> bool:
	if _restricted(): return false
	if _ai_driven():
		return bool(bot_held.get(a, false))
	if not controlled or input_blocked:
		return false
	return Input.is_action_pressed(a)


func _just(a: StringName) -> bool:
	if _restricted(): return false
	if _ai_driven():
		return int(bot_tap.get(a, -10)) == Engine.get_physics_frames() - 1
	if not controlled or input_blocked:
		return false
	return Input.is_action_just_pressed(a)


func _released(a: StringName) -> bool:
	if _restricted(): return false
	if not controlled or input_blocked:
		return false
	return Input.is_action_just_released(a)


func _move_vec() -> Vector2:
	if sale_wait or gear.has("stun"): return Vector2.ZERO
	if on_shift and _ai_driven():
		var v := camera_pivot.global_basis.inverse()*Vector3(work_move.x,0,work_move.y)
		return Vector2(v.x,v.z)
	var factor := -1. if gear.has("reverse") else 1.
	if _ai_driven():
		return bot_move*factor
	if not controlled or input_blocked:
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")*factor


## Взять / отдать управление этим дроном (G — переселиться в бота и обратно)
func set_controlled(on: bool) -> void:
	controlled = on
	input_blocked = false
	carry_hud.visible = on
	bot_held.clear()
	bot_move = Vector2.ZERO
	if on:
		Network.local_player = self
		spring_arm.add_excluded_object(get_rid())
		camera.fov = base_fov
		camera.make_current()


## Бот «нажал» кнопку (сработает в следующем кадре)
func bot_press(a: StringName) -> void:
	bot_tap[a] = Engine.get_physics_frames()


## Можно ли слать по сети (боты есть только у хоста — им нельзя)
func _online() -> bool:
	return Network.in_game and Network.is_online() and not is_bot


## Человек за этим компьютером управляет этим дроном
func is_human_local() -> bool:
	return is_local and not is_bot


var _shoulder := 0.0
var emitter := preload("res://scenes/player/reactor.gd").new()

func _can_fire() -> bool:
	if _restricted(): return false
	return controlled and not input_blocked and not is_dead and not is_frozen and not is_swimming and not is_diving \
		and carried_by == null and held_friend == null and held_limb == null and held_parcel == null \
		and rolling_block == null and rescue_role == 0 and not is_tied() and not snow.busy() \
		and not sitting and not belly and not downed and _flop_t <= 0.0 and not _tumble \
		and _repair_target == null and _rip_target == null and _lock_t <= 0.0 and not ice_axes \
		and rope.state == ROPE.S.NONE and not _releasing and not _held("interact")

func _ready() -> void:
	add_child(emitter)
	is_local = is_multiplayer_authority()
	add_to_group("player")
	depots = get_tree().get_first_node_in_group("depots")
	process_physics_priority = -10   # раньше посылок: они берут положение рук уже за этот кадр
	floor_snap_length = 0.28         # на быстром беге по волнистому снегу не отрывается от склона
	_grip_ray = PhysicsRayQueryParameters3D.new()
	_grip_ray.exclude = [get_rid()]
	_fov_target = base_fov
	_arm_target = spring_arm.spring_length
	_spawn_position = global_position
	_net_pos = global_position
	stamina = stamina_max
	health = max_health
	_default_death_text = death_label.text
	_apply_identity()
	_make_water_fx()
	_make_throw_aim()
	(func(): LIMB_PARTS.get_manager(get_tree())).call_deferred()
	_setup_dashboard.call_deferred()
	throw_meter = Control.new()
	throw_meter.set_script(THROW_METER)
	carry_hud.add_child(throw_meter)
	_visor = ColorRect.new()
	_visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor_mat = ShaderMaterial.new()
	_visor_mat.shader = VISOR_SHADER
	_visor.material = _visor_mat
	carry_hud.add_child(_visor)
	carry_hud.move_child(_visor, 0)
	snow = Node3D.new()
	snow.set_script(SNOW_STATE)
	snow.name = "SnowState"
	add_child(snow)
	var fpv := Node.new()
	fpv.set_script(FP_VIEW)
	fpv.name = "FPView"
	add_child(fpv)
	rope = Node3D.new()
	rope.set_script(ROPE)
	rope.name = "Rope"
	add_child(rope)
	rope.setup(self)
	if is_local and not is_bot:
		inventory_ui = CanvasLayer.new()
		inventory_ui.set_script(INVENTORY_UI)
		inventory_ui.set("player", self)
		add_child(inventory_ui)

	if is_local and not is_bot:
		controlled = true
		Network.local_player = self
		spring_arm.add_excluded_object(get_rid())
		camera_pivot.rotation.x = deg_to_rad(start_pitch_deg)
		camera.fov = base_fov
		camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.current = false
		carry_hud.visible = false
		_make_name_tag()
	if is_bot:
		collision_layer = 1


func _apply_identity() -> void:
	var info: Dictionary = Network.players.get(peer_id, {})
	if is_bot:
		info = {"name": get_meta("bot_name", "Бот"), "color": int(get_meta("bot_color", 3))}
	player_name = info.get("name", "Курьер")
	player_color = Network.COLORS[int(info.get("color", 0)) % Network.COLORS.size()]
	suit = Node3D.new()
	suit.set_script(SUIT)
	suit.name = "Suit"
	visual.add_child(suit)
	suit.build(body, player_color)
	suit.stroke_entered.connect(_stroke_entered)
	suit.set_number(("Б%d" % (peer_id - 1000)) if is_bot else ("%02d" % (peer_id % 100)))
	sprint_trail.reparent(suit.trail_mount, false)
	sprint_trail.position = Vector3.ZERO
	steam.reparent(suit.steam_mount, false)
	steam.position = Vector3.ZERO


func _stroke_entered(side:int,contact:Vector3,strength:float) -> void:
	if not is_swimming or is_frozen: return
	var eye:=get_viewport().get_camera_3d()
	if not eye or eye.global_position.distance_squared_to(contact)>576.: return
	if not _wakes[side]:
		var ring:=MeshInstance3D.new()
		var plane:=PlaneMesh.new()
		plane.size=Vector2(1.34,1.5)
		var water_material:=ShaderMaterial.new()
		water_material.shader=preload("res://shaders/hand_wake.gdshader")
		water_material.render_priority=8
		plane.material=water_material
		ring.mesh=plane
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level=true
		add_child(ring)
		_wakes[side]=ring
		var drops:=FX.particles(Color(.78,.93,1.,.61),14,.41,.014,.65,2.1,Vector3.DOWN*10.,55.)
		drops.top_level=true
		drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		FX.set_box(drops,Vector3(.059,.015,.069))
		add_child(drops)
		_water_drops[side]=drops
	contact.y=(_lake.water_y(contact.z) if _lake else global_position.y+float_depth)+.023
	_wake_age[side]=0.
	var wake:=_wakes[side]
	wake.global_transform=Transform3D(Basis(Vector3.UP,visual.rotation.y).scaled(Vector3.ONE*lerpf(.69,1.,strength)),contact)
	(wake.mesh.material as ShaderMaterial).set_shader_parameter("age",0.)
	wake.show()
	var drops:=_water_drops[side]
	drops.global_position=contact
	(drops.process_material as ParticleProcessMaterial).direction=(Vector3.UP-velocity*.15).normalized()
	drops.restart()


func _make_water_fx() -> void:
	_splash_fx = FX.particles(Color(0.8, 0.93, 1.0, 0.64), 132, .86, .025, 1.6, 4.65, Vector3(0, -12, 0), 40.0)
	_splash_fx.top_level = true
	FX.set_box(_splash_fx,Vector3(.29,.034,.23))
	add_child(_splash_fx)
	_drips = FX.particles(Color(0.75, 0.9, 1.0, 0.8), 30, 0.7, 0.014, 0.2, 0.6, Vector3(0, -9, 0), 60.0, false)
	FX.set_box(_drips, Vector3(0.35, 0.2, 0.35))
	_drips.position.y = 0.25
	body.add_child(_drips)
	_frost_sparkles = FX.particles(Color(0.9, 0.97, 1.0, 0.9), 24, 1.2, 0.035, 0.1, 0.4, Vector3(0, -1.5, 0), 180.0, false, true)
	FX.set_box(_frost_sparkles, Vector3(0.4, 0.75, 0.35))
	_frost_sparkles.position.y = 0.05
	body.add_child(_frost_sparkles)
	# Пузыри под водой
	_bubbles = FX.particles(Color(0.85, 0.95, 1.0, 0.55), 18, 1.3, 0.045, 0.3, 0.9, Vector3(0, 2.5, 0), 35.0, false)
	FX.set_box(_bubbles, Vector3(0.3, 0.2, 0.3))
	_bubbles.position.y = 0.3
	body.add_child(_bubbles)
	# Куски льда, отваливающиеся при таянии
	_chunks_fx = FX.particles(Color(0.85, 0.94, 1.0, 0.95), 12, 1.0, 0.06, 0.6, 1.8, Vector3(0, -12, 0), 80.0)
	FX.set_box(_chunks_fx, Vector3(0.35, 0.5, 0.3))
	_chunks_fx.position.y = 0.2
	body.add_child(_chunks_fx)
	# Осколки расколотой глыбы
	_shatter_fx = FX.particles(Color(0.8, 0.93, 1.0, 0.95), 60, 1.5, 0.1, 2.5, 6.5, Vector3(0, -14, 0), 180.0)
	FX.set_box(_shatter_fx, Vector3(0.7, 1.0, 0.7))
	_shatter_fx.top_level = true
	add_child(_shatter_fx)
	_make_frost_visuals()
	if is_local:
		var row := HBoxContainer.new()
		row.visible = false
		var cap := Label.new()
		cap.text = "Обледенение"
		_frost_caption = cap
		cap.custom_minimum_size = Vector2(130, 0)
		cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		cap.add_theme_constant_override("outline_size", 6)
		row.add_child(cap)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.step = 0.001
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.modulate = Color(0.6, 0.85, 1.0)
		row.add_child(bar)
		# черта «назад пути нет»: перешёл её — вмёрзнешь
		var mark := ColorRect.new()
		mark.color = Color(1.0, 0.35, 0.25, 0.95)
		mark.anchor_left = doom_frost
		mark.anchor_right = doom_frost
		mark.anchor_top = 0.0
		mark.anchor_bottom = 1.0
		mark.offset_left = -1.5
		mark.offset_right = 1.5
		mark.offset_top = -3.0
		mark.offset_bottom = 3.0
		bar.add_child(mark)
		_frost_mark = mark
		$CarryHUD/Panel.add_child(row)
		_frost_row = row
		_frost_bar = bar


## Приборная панель вместо полосок: старые строки прячем (их значения больше не видны)
func _setup_dashboard() -> void:
	var legacy := Control.new()
	legacy.name = "LegacyBars"
	legacy.visible = false
	carry_hud.add_child(legacy)
	for r in [stability_row, stamina_row, health_bar.get_parent(), _frost_row]:
		if r != null and is_instance_valid(r):
			(r as Node).reparent(legacy)
	var g := Control.new()
	g.name = "Gauges"
	g.set_script(GAUGES)
	g.set("player", self)
	carry_hud.add_child(g)
	carry_hud.move_child(g, 1)
	_death_mat = ShaderMaterial.new()
	_death_mat.shader = DEATH_SHADER
	_death_fx = ColorRect.new()
	_death_fx.name = "DeathScreen"
	_death_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_fx.material = _death_mat
	_death_fx.visible = false
	carry_hud.add_child(_death_fx)
	carry_hud.move_child(_death_fx, death_label.get_index())


## Ледяная корка (поверх всех деталей дрона), сосульки и глыба для полной заморозки
func _make_frost_visuals() -> void:
	_frost_mat = ShaderMaterial.new()
	_frost_mat.shader = FROST_SHADER
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		if not suit.no_frost.has(node):
			(node as MeshInstance3D).material_overlay = _frost_mat

	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.82, 0.93, 1.0, 0.8)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.roughness = 0.08
	ice.metallic_specular = 0.9
	ice.rim_enabled = true
	ice.rim = 0.7
	var cone := CylinderMesh.new()
	cone.top_radius = 0.045
	cone.bottom_radius = 0.003
	cone.height = 1.0
	cone.radial_segments = 5
	cone.rings = 1
	cone.material = ice
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# сосульки под нагрудником, наплечниками, шлемом и котлом
	for m in suit.icicle_mounts:
		var ic := MeshInstance3D.new()
		ic.mesh = cone
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ic.position = m[1]
		ic.visible = false
		(m[0] as Node3D).add_child(ic)
		_icicles.append(ic)
		_icicle_base.append(m[1])
		_icicle_info.append(Vector3(rng.randf_range(0.2, 0.85), rng.randf_range(0.14, 0.32) * float(m[2]), 0.0))

	_block_mat = ShaderMaterial.new()
	_block_mat.shader = BLOCK_SHADER
	_block_mat.set_shader_parameter("relief",preload("res://assets/peak/tex/ice_normal.png"))
	_ice_block = MeshInstance3D.new()
	_ice_block.mesh = ICE_CHUNK.build(int(peer_id) * 7919 + 13, _block_mat)
	_ice_block.position.y = BLOCK_HEIGHT
	_ice_block.rotation.y = 0.4
	_ice_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ice_block.visible = false
	add_child(_ice_block)

	if is_local:
		_inner_mat = ShaderMaterial.new()
		_inner_mat.shader = BLOCK_SHADER
		_inner_mat.set_shader_parameter("relief",preload("res://assets/peak/tex/ice_normal.png"))
		_inner_mat.set_shader_parameter("inner_view", 1.0)
		_inner_mat.set_shader_parameter("grow", 0.0)
		_ice_inner = MeshInstance3D.new()
		_ice_inner.mesh = ICE_CHUNK.build(int(peer_id) * 7919 + 13, _inner_mat, true)
		_ice_inner.position.y = BLOCK_HEIGHT
		_ice_inner.rotation.y = 0.4
		_ice_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ice_inner.visible = false
		add_child(_ice_inner)


func _make_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = player_name
	tag.modulate = player_color.lightened(0.3)
	tag.font_size = 40
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.25, 0)
	add_child(tag)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or not controlled or input_blocked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_rotate_camera(-motion.relative.x * mouse_sensitivity, -motion.relative.y * mouse_sensitivity)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------------------
#  Главный цикл
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_gear_tick(delta)
	_time += delta
	emitter.step(delta, is_local and _held("reactor") and _can_fire())
	if not is_local:
		_puppet_process(delta)
		return

	if controlled and not input_blocked:
		_handle_gamepad_look(delta)
	_update_surface_grip()
	_update_basin_slope()
	if gear.has("spikes"): surface_grip=1.
	_pickup_cooldown -= delta
	_hit_cooldown -= delta
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_invuln_timer -= delta
	_lock_t = maxf(_lock_t - delta, 0.0)
	_flop_t = maxf(_flop_t - delta, 0.0)
	act_mode = 0                     # _limb_actions ниже снова выставит, если я всё ещё занят
	if _releasing:
		_release_timer -= delta
		if _release_timer <= 0.0:
			_releasing = false

	if is_dead:
		_dead_timer -= delta
		if _dead_timer <= 0.0 and not depots:
			respawn()
			return
		_dead_process(delta)
		return

	# --- Друзья: меня держат / спасают / я спасаю ---
	if carried_by != null:
		_carried_process(delta)
		return
	if rescue_role == 2:
		_rescued_process(delta)
		return
	if rescue_role == 1:
		_rescuer_process(delta)
		return
	if snow.busy():
		snow.locked_process(delta)
		return

	# --- Вода и холод ---
	if _lake == null:
		_lake = get_tree().get_first_node_in_group("ice_lake")
		if _lake:
			_uw = _lake.get_node_or_null("Underwater")
	_update_heat(delta)
	_shake_anim = maxf(_shake_anim - delta, 0.0)
	if not is_swimming and not is_diving and _lake and _lake.is_open_water(global_position):
		_enter_water()
	if is_frozen:
		_frozen_process(delta)
		return
	if is_diving:
		_dive_process(delta)
		return
	if is_swimming:
		_swim_process(delta)
		return
	_frost_tick(delta, -1.0)
	if is_frozen:
		_frozen_process(delta)
		return
	if _just("shake_ice") and not is_dead:
		if not _try_chip_buddy():       # R рядом с вмёрзшим другом — бьём по его льду
			_shake_off_ice()

	var on_floor := is_on_floor()
	var exhausted := _exhausted_timer > 0.0
	var paused := exhausted and _exhausted_timer > exhausted_duration - exhausted_pause
	var staggered := _stagger_timer > 0.0 or _lock_t > 0.0 or _flop_t > 0.0
	var mode := _carry_mode()

	# --- Гравитация ---
	if on_floor:
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta
		var mult := rise_gravity_mult if velocity.y > 0.0 else fall_gravity_mult
		velocity += get_gravity() * mult * delta

	# --- Прыжок (с тяжёлым грузом прыгать нельзя) ---
	if _just("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer -= delta

	var tied_now := is_tied()
	var heavy_single := mode == 1 and held_parcel != null and held_parcel.carry_weight() >= 3
	var can_jump := not paused and not staggered and not is_dead and not sitting and not belly and _getup_t <= 0.0 and _sit_k < 0.05 and mode < 2 and not heavy_single and held_friend == null and not downed \
		and legs_count() > 0 and not no_jump and not tied_now
	if can_jump and _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not WasteLayout.on_ravine_bank(global_position):
		velocity.y = jump_velocity * (1.35 if gear.has("spring") else 1.) * (carry_jump_mult if mode == 1 else 1.0) * lerpf(1.0, 0.65, _frost_ratio()) * (0.75 if legs_count() == 1 else 1.0) \
			* (1.0-.33*snow.powder)
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_thruster_power = 6.0
		_noise_burst += 0.5
		if mode == 1:
			instability += jump_instability

	if _released("jump") and velocity.y > 0.0 and not _soft_landing:
		velocity.y *= jump_cut

	# --- Верёвка ---
	rope.local_update(delta)

	# --- Взять / положить / бросить ---
	if not is_dead and not _releasing and not tied_now:
		if _just("interact"):
			if rolling_block:
				_roll_call(rolling_block, false, Vector3(velocity.x, 0.0, velocity.z) * 1.1)
			elif held_friend:
				_put_friend_down()
			elif held_parcel and _try_socket():
				pass
			elif held_limb != null and _start_repair():
				pass
			elif _try_swap():
				pass                     # шаг 85: в руках что-то, рядом другое — бросил своё, беру то
			elif held_parcel:
				_put_down()
			elif held_limb != null:
				_drop_limb(Vector3(velocity.x, 0.5, velocity.z))
			elif _try_untie_friend(true):
				pass
			elif snow.try_interact():
				pass
			elif _try_socket():
				pass
			elif _try_grab_block():
				pass
			elif depots and depots.interact(self):
				pass
			elif _try_hand_rescue():
				pass
			elif _try_pick_limb():
				pass
			elif _try_pick_up():
				pass
			elif ice_axes and _drop_axes():
				pass                     # шаг 142: E — положить ледорубы (поднять — снова E)
			else:
				_try_lift_friend()
		elif _just("rip") and _rip_target == null and arms_count() > 0 and held_limb == null \
				and held_parcel == null and held_friend == null:
			var rv := _rip_candidate()
			if rv != null:
				_rip_target = rv
				_rip_kind = _rip_pick_kind(rv)
				_rip_t = 0.0
		elif _just("throw") and _charge < 0.0:
			if _try_untie_friend(false):
				pass
			elif _can_throw():
				if _ai_driven():
					_do_throw(0.85)      # бот бросает сразу
				else:
					_charge = 0.0        # замах: чем дольше держу Q, тем сильнее
	_swap_tick(delta)
	_limb_actions(delta)
	snow.tick(delta)
	_ripped_process(delta)
	_tied_process(delta)
	_sit_belly_input(delta)
	if _charge >= 0.0:
		if not _can_throw() or is_dead:
			_charge = -1.0
		elif _held("throw") and held_friend != null and snow.held_bot == null:
			# шаг 124: «молот» — раскручиваю друга вокруг себя, всё быстрее; отпустил Q — улетает туда, куда смотрю
			_charge = minf(_charge + delta / (THROW_CHARGE_TIME * 1.9), 1.0)
			var w := lerpf(3.0, 13.5, _charge * _charge * (3.0 - 2.0 * _charge))
			visual.rotation.y = wrapf(visual.rotation.y - w * delta, -PI, PI)
			_spin_acc += w * delta
			if _spin_acc > PI:
				_spin_acc -= PI
				_noise_burst += 0.15
				if controlled:
					_shake = maxf(_shake, 0.04 + 0.1 * _charge)
		elif _held("throw"):
			_charge = minf(_charge + delta / THROW_CHARGE_TIME, 1.0)
			var aim := _throw_aim_dir()
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-aim.x, -aim.z), clampf(delta * 10.0, 0.0, 1.0))
		else:
			_do_throw(_throw_power(_charge))
			_charge = -1.0
	mode = _carry_mode()

	# --- Ввод относительно камеры ---
	var input_dir := _move_vec()
	if paused or staggered or is_dead or _brace or downed:
		input_dir = Vector2.ZERO
	var cam_basis := camera_pivot.global_transform.basis
	var forward := -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized()
	var direction := right * input_dir.x - forward * input_dir.y
	var has_input := direction.length() > 0.1

	# --- Выносливость и скорость ---
	_no_sprint = held_friend != null or (mode == 1 and held_parcel != null and held_parcel.carry_weight() >= 3) or legs_count() < 2 or no_jump or no_sprint or tied_now
	_update_stamina(delta, has_input, mode > 0)
	exhausted = _exhausted_timer > 0.0

	var target_speed := walk_speed
	if is_sprinting:
		target_speed = sprint_speed
	elif _held("quiet"):
		target_speed = quiet_speed
	if exhausted:
		target_speed *= exhausted_speed_mult
	target_speed *= _frost_mult()
	match mode:
		1: target_speed *= [0.95, carry_speed_mult, 0.52][clampi(held_parcel.carry_weight(), 1, 3) - 1] if held_parcel else carry_speed_mult
		2: target_speed *= drag_speed_mult
		3: target_speed *= heavy_speed_mult
	if held_friend != null:
		target_speed *= 0.62          # друг над головой тяжёлый
	if rolling_block != null:
		target_speed *= 0.72          # качу глыбу с другом
	target_speed *= _limb_speed_mult()
	if tied_now:
		target_speed *= 0.28          # связан верёвкой — едва переступает
	if emitter.firing:
		target_speed *= .43
	if _repair_target != null or _rip_target != null:
		target_speed *= 0.2           # занят: прикручиваю / отрываю

	# Каток (у пола есть метка "skate"): разгон медленный, торможение почти нулевое — катимся
	var skating := on_floor and _floor_collider is Object and is_instance_valid(_floor_collider) \
		and (_floor_collider as Object).has_meta("skate")
	if skating:
		target_speed *= skate_speed_mult
	# рыхлый снег после лавины: вязнешь
	# (держится 0.35 с: пока под ногами перестраивается кусок снега, опора на миг пропадает)
	if on_floor and _floor_collider is Object and is_instance_valid(_floor_collider) \
			and (_floor_collider as Object).has_meta("deep_snow"):
		_deep_t = 0.35
	else:
		_deep_t -= get_physics_process_delta_time()
	on_deep_snow = _deep_t > 0.0
	# Слой снега сглаживает усилие по глубине и плотности, в том числе
	# там, где ботинок уже в снегу, а коллизия ещё на самом рельефе.
	if on_deep_snow and not is_sprinting:
		target_speed = minf(target_speed, walk_speed)
	var snow_load:float=snow.powder if on_floor and not skating and not gear.has("sled") else 0.
	_snow_drag=1.
	if snow_load>.001:
		var grade:float=-get_floor_normal().dot(direction)
		_snow_drag=snow.trudging_factor(is_sprinting,mode>0,grade)
	target_speed *= _snow_drag
	# Любой другой скользкий лёд: катимся как на коньках — чуть быстрее и чуть дольше по инерции
	var ice_skate := on_floor and not skating and surface_grip < 0.5 and not belly
	if ice_skate and has_input:
		target_speed *= ice_speed_mult

	if gear.has("speed"): target_speed *= 1.45
	if gear.has("turtle"): target_speed *= .33
	if gear.has("sled"):
		var throttle := -input_dir.y
		var goal := throttle * (22. if throttle>0. else 6.)
		var drive := 18. if throttle*_sled_speed<0. else (8. if has_input else 5.)
		_sled_speed=move_toward(_sled_speed,goal,drive*delta)
		direction=-visual.global_basis.z
		target_speed=_sled_speed
	var target_velocity := direction * target_speed
	_update_push(direction, target_speed, has_input, delta)
	# ветер нарастает быстро, а стихает медленно (дрона ещё какое-то время сносит)
	var w_now := Vector3(_wind.x, 0.0, _wind.z)
	if _wind_hold.length_squared()>.01 and depots and depots.sheltered(global_position): _wind_hold=Vector3.ZERO
	var k_w := 7.0 if w_now.length() >= _wind_hold.length() else 0.9
	_wind_hold = _wind_hold.lerp(w_now, clampf(delta * k_w, 0.0, 1.0))
	_last_wind = _wind_hold * (.15 if gear.has("anchor") or on_shift else 1.)
	if _brace:
		_last_wind *= 0.55     # в стойке дрон упирается — сносит слабее
	_wind = Vector3.ZERO
	target_velocity += _last_wind
	if act_mode == 1 and act_target == self:
		target_velocity = _last_wind
	elif (act_mode == 1 or act_mode == 2) and is_instance_valid(act_target):
		# встаю на удобное расстояние: упереться ногой / дотянуться до гнезда
		var away := global_position - act_target.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else visual.global_basis.z
		var spot: Vector3 = act_target.global_position + away * (1.05 if act_mode == 2 else 0.95)
		var to_spot := spot - global_position
		to_spot.y = 0.0
		target_velocity = (to_spot * 6.0).limit_length(2.5)

	if sitting or _getup_t > 0.0 or _sit_k > 0.05:
		target_velocity = _last_wind * (0.4 if sitting else 1.0)    # сижу — ветер почти не сдвигает
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if (has_input or _last_wind.length() > 0.1) else deceleration
	if mode > 0:
		rate *= carry_accel_mult
	if skating:
		rate = acceleration * skate_push if has_input else deceleration * skate_glide
	elif not on_floor and _soft_landing:
		rate = acceleration * 0.04   # подбросило трамплином/гейзером — летим по инерции
	else:
		rate *= surface_grip if on_floor else air_control
		if ice_skate and not has_input:
			rate *= ice_glide
	if snow_load>.001:
		# Extraction resists acceleration. Snow piles up in front of a stopping boot.
		var pushing:=has_input and horizontal.dot(direction)>=0. and horizontal.length_squared()<target_velocity.length_squared()
		rate*=1.+(-.55 if pushing else .43)*snow_load
	if gear.has("sled"): rate = 24. if on_floor else 1.2
	if staggered:
		rate *= 0.15
	if belly:
		_belly_move(delta, input_dir, on_floor)
	else:
		horizontal = horizontal.move_toward(target_velocity, rate * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z

	# На скользком склоне дрон съезжает вниз (и разгоняется на ледяных спусках)
	if on_floor and surface_grip < 0.5:
		var n := get_floor_normal()
		velocity.x += n.x * 9.8 * ice_slide * delta
		velocity.z += n.z * 9.8 * ice_slide * delta

	# Верёвка: держу груз или друга / меня держат
	velocity = rope.adjust_velocity(velocity, delta)

	# --- Движение и столкновения ---
	var pre_move_velocity := velocity
	move_and_slide()
	_handle_collisions(pre_move_velocity, delta)

	var now_on_floor := is_on_floor()
	var just_landed := now_on_floor and not _was_on_floor
	if just_landed and _soft_landing:
		_soft_landing = false
		pre_move_velocity.y = maxf(pre_move_velocity.y, -safe_landing_speed)
	if just_landed and _tumble:
		# плюх на спину: лежу, звёздочки, потом встаю
		_tumble = false
		_flop_t = FLOP_TIME
		body.scale = Vector3(1.25, 0.75, 1.25)
		if _throw_speed > 3.0:
			# шмякнулся: чем сильнее бросили, тем больнее (4–10% корпуса)
			var k := clampf((_throw_speed - 4.0) / 6.0, 0.0, 1.0)
			take_damage(max_health * lerpf(0.04, 0.1, k), "thrown")
		_throw_speed = 0.0
		_shake = maxf(_shake, 0.3)
		velocity.x *= 0.3
		velocity.z *= 0.3
		suit.emote(SUIT.Mood.DIZZY, FLOP_TIME)
	if just_landed:
		landed.emit(-pre_move_velocity.y)
		_noise_burst += clampf(-pre_move_velocity.y * 0.08, 0.0, 1.5)
		if -pre_move_velocity.y > fall_damage_speed:
			take_damage((-pre_move_velocity.y - fall_damage_speed) * fall_damage, "fall")

	_update_carry(delta, just_landed, pre_move_velocity)
	_update_throw_aim()
	_update_noise(delta, has_input)
	_update_visual(delta, direction, target_speed, just_landed)
	_update_camera(delta)
	_update_hud()

	_was_on_floor = now_on_floor
	_prev_velocity = velocity

	if global_position.y < fall_limit_y and not is_swimming and not is_diving:
		velocity = Vector3.ZERO
		if not is_dead:
			_die()

	_send_state(delta)


# ---------------------------------------------------------------------------
#  Сеть
# ---------------------------------------------------------------------------

func _send_state(delta: float) -> void:
	if not _online():
		return
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer = SEND_INTERVAL
	var flags := 0
	if is_on_floor(): flags |= F_FLOOR
	if is_sprinting: flags |= F_SPRINT
	if _exhausted_timer > 0.0: flags |= F_EXHAUSTED
	if _stagger_timer > 0.0: flags |= F_STAGGER
	if is_dead: flags |= F_DEAD
	if is_on_safe_ground(): flags |= F_SAFE
	if surface_grip < 0.5: flags |= F_ICE
	if held_parcel != null: flags |= F_CARRY
	if is_swimming: flags |= F_SWIM
	if is_frozen: flags |= F_FROZEN
	if is_diving: flags |= F_DIVE
	if _tumble: flags |= F_TUMBLE
	if _flop_t > 0.0: flags |= F_FLOP
	flags |= limb_mask << 12
	flags |= ice_mask << 17
	if sitting: flags |= F_SIT
	if belly: flags |= F_BELLY
	if snow.swept: flags |= F_SWEPT
	if snow.buried: flags |= F_BURIED
	if on_deep_snow: flags |= F_DEEP
	if act_mode != 0:
		_act_tail = 8
	if act_mode != 0 or _act_tail > 0:
		_act_tail -= 1
		var tid: int = int(act_target.peer_id) if act_target != null and is_instance_valid(act_target) else 0
		_net_act.rpc(act_mode, tid, SUIT.LIMBS.find(act_kind), act_k)
	_net_state.rpc(global_position, velocity, visual.rotation.y, flags, noise, frost, _break_progress, health / max_health, suit.scorch, emitter.direction, _roll_basis.get_rotation_quaternion() if is_frozen else Quaternion.IDENTITY)


@rpc("authority", "call_remote", "unreliable_ordered")
func _net_state(pos: Vector3, vel: Vector3, yaw: float, flags: int, net_noise: float, net_frost: float, aux: float, hp: float, scorch: Vector4, aim: Vector3, spin: Quaternion) -> void:
	_net_roll = spin
	emitter.receive(aim)
	suit.scorch = scorch
	_net_pos = pos
	_net_prev_vy = _net_vel.y
	_net_vel = vel
	_net_yaw = yaw
	_net_flags = flags
	noise = net_noise
	_net_frost = net_frost
	_net_aux = aux
	_net_hp = hp


## Что делает с другом (копия повторяет позу и эффекты)
@rpc("authority", "call_remote", "unreliable_ordered")
func _net_act(m: int, tid: int, ki: int, k: float) -> void:
	if m != 0 and act_mode == 0:
		act_k = k
	act_mode = m
	act_target = Network.find_player(tid) if tid != 0 else null
	act_kind = SUIT.LIMBS[ki] if ki >= 0 and ki < 4 else ""
	_net_act_k = k
	if m == 0:
		act_target = null


## Друг ударил по моей глыбе (E рядом) — она трескается сильнее
@rpc("any_peer", "call_remote", "reliable")
func _rpc_chip_ice() -> void:
	if is_local and is_frozen:
		_break_progress += buddy_chip
		_block_jolt = 1.0


@rpc("authority", "call_remote", "reliable")
func _net_splash_fx(pos: Vector3, surfacing := false) -> void:
	FIELD_SFX.nearby(self,pos,"surface" if surfacing else "plunge",-10. if surfacing else -3.,29.)
	_splash_fx.global_position = pos
	_splash_fx.restart()


@rpc("authority", "call_remote", "reliable")
func _net_hit_fx(pos: Vector3) -> void:
	sparks.global_position = pos
	sparks.restart()


## Копия чужого дрона: плавно повторяем присланное состояние.
func _puppet_process(delta: float) -> void:
	if global_position.distance_to(_net_pos) > 6.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, clampf(delta * 15.0, 0.0, 1.0))
	velocity = _net_vel
	is_sprinting = (_net_flags & F_SPRINT) != 0
	is_dead = (_net_flags & F_DEAD) != 0
	_exhausted_timer = 1.0 if (_net_flags & F_EXHAUSTED) != 0 else 0.0
	if (_net_flags & F_STAGGER) != 0:
		if _stagger_timer <= 0.0:
			_stagger_total = 0.6
			_stagger_timer = 0.6
			_stagger_strength = 0.7
		_stagger_timer = maxf(_stagger_timer - delta, 0.05)
	else:
		_stagger_timer = 0.0
	surface_grip = 0.1 if (_net_flags & F_ICE) != 0 else 1.0
	is_swimming = (_net_flags & F_SWIM) != 0
	is_diving = (_net_flags & F_DIVE) != 0
	frost = _net_frost
	var was_frozen := is_frozen
	is_frozen = (_net_flags & F_FROZEN) != 0
	var nm := (_net_flags >> 12) & 15
	if nm != limb_mask:
		limb_mask = nm               # подключился позже — вид рук/ног как у хозяина
		suit.set_limbs(nm)
	sitting = (_net_flags & F_SIT) != 0
	belly = (_net_flags & F_BELLY) != 0
	snow.swept = (_net_flags & F_SWEPT) != 0
	snow.buried = (_net_flags & F_BURIED) != 0
	on_deep_snow = (_net_flags & F_DEEP) != 0
	var im := (_net_flags >> 17) & 15
	if im != ice_mask:
		ice_mask = im
		suit.set_ice(im)
	if is_frozen and not was_frozen:
		_block_grow = 0.0
		_chunks_fx.restart()
	elif was_frozen and not is_frozen:
		_play_shatter()
	if _net_aux > _break_progress + 0.01:
		_block_jolt = 1.0
	_break_progress = _net_aux

	var grounded := is_grounded()
	var just_landed := grounded and not _net_was_floor
	if just_landed:
		landed.emit(-_net_prev_vy)
	_net_was_floor = grounded

	_tumble = (_net_flags & F_TUMBLE) != 0
	if (_net_flags & F_FLOP) != 0:
		_flop_t = FLOP_TIME if _flop_t <= 0.0 else maxf(_flop_t - delta, 0.02)
	else:
		_flop_t = 0.0
	if carried_by != null and is_instance_valid(carried_by):
		global_position = carried_by.global_position + Vector3.UP * 1.95
	_update_visual(delta, Vector3.ZERO, walk_speed, just_landed)
	if carried_by == null and not _tumble and rescue_role == 0:
		visual.rotation.y = lerp_angle(visual.rotation.y, _net_yaw, clampf(delta * 15.0, 0.0, 1.0))


# ---------------------------------------------------------------------------
#  Публичные функции (для уровня, опасностей и посылок)
# ---------------------------------------------------------------------------

func is_grounded() -> bool:
	return is_on_floor() if is_local else (_net_flags & F_FLOOR) != 0


func is_carrying() -> bool:
	return held_parcel != null if is_local else (_net_flags & F_CARRY) != 0


func is_on_safe_ground() -> bool:
	if not is_local:
		return (_net_flags & F_SAFE) != 0
	return is_on_floor() and _floor_collider != null and is_instance_valid(_floor_collider) \
		and (_floor_collider as Node).is_in_group("safe_ground")


func get_floor_body() -> Object:
	return _floor_collider


func get_noise() -> float:
	return noise


## Шаг 74: E у гнезда механизма (поставить/снять деталь) или у щита с трубами (повернуть колено)
func _try_socket() -> bool:
	for n in get_tree().get_nodes_in_group("part_sockets"):
		if n.try_socket(self):
			return true
	return false


func get_held_parcel() -> Parcel:
	return held_parcel


## Где держать обычную посылку (у хозяина — с покачиванием)
func get_carry_transform() -> Transform3D:
	var p: Parcel = held_parcel if held_parcel != null else _vis_parcel as Parcel
	var w := p.carry_weight() if p else 2
	return suit.carry_transform(_carry_basis, _parcel_offset, w, suit.extents(p))


## Точка захвата тяжёлого груза (груз висит между носильщиками на уровне рук)
func get_heavy_hold_point() -> Vector3:
	return global_position + Vector3.UP * 0.95


## Куда тянуть тяжёлый груз волоком
func get_drag_point() -> Vector3:
	return global_position + (-visual.global_basis.z) * 1.3 + Vector3.UP * 0.45


## Посылка сообщает, что список носильщиков изменился
func on_parcel_holders_changed(p: Parcel) -> void:
	var mine := p.holders.has(peer_id)
	if mine and held_parcel != p:
		held_parcel = p
		instability = 0.0
		_parcel_offset = Vector3.ZERO
		_carry_basis = Basis.IDENTITY
		_releasing = false
	elif not mine and held_parcel == p:
		held_parcel = null
		instability = 0.0
		_releasing = false
		_pickup_cooldown = 0.4


## Урон корпусу. kind — чем ударило (для следов на броне):
## "burn" — луч, "hit" — удар, "pierce" — шипы, "scald" — пар/кипяток,
## "fall" — падение, "pressure" — давление на глубине. point — куда пришёлся удар.
func take_damage(amount: float, kind: String = "", point: Vector3 = Vector3.INF) -> void:
	if not is_local or is_dead or _invuln_timer > 0.0 or amount <= 0.0:
		return
	if on_shift: return
	if gear.has("armor"): amount*=.5
	if gear.has("cushion") and kind in ["fall","thrown"]: amount*=.1
	if impact_soft and kind in ["hit", "fall", "thrown", ""]:
		amount *= 0.15
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	damage_flash.color.a = clampf(0.15 + amount * 0.01, 0.15, 0.45)
	_damage_marks(amount, kind, point)
	_wear_marks()
	if amount >= 4.0 and sitting:
		_stand_up()
	_maybe_lose_limb(amount, kind, point)
	if health <= 0.0:
		_die()


## Чем меньше корпуса, тем потрёпаннее: каждая потерянная четверть — ещё горсть вмятин и царапин
func _wear_marks() -> void:
	var stage := int(floor((1.0 - health / max_health) * 4.0 + 0.001))
	if stage <= _wear_stage:
		return
	var center := global_position + Vector3.UP * BODY_HEIGHT
	while _wear_stage < stage:
		_wear_stage += 1
		for k in 3:
			var off := Vector3(randf_range(-0.32, 0.32), randf_range(-0.95, 0.5), randf_range(-0.28, 0.28))
			var kind := SUIT.Mark.SCRATCH if k != 1 else SUIT.Mark.DENT
			_mark(kind, center + visual.global_basis * off, randf_range(0.08, 0.13), 0.0)


## Следы на броне (у себя и — по сети — у копий)
func _damage_marks(amount: float, kind: String, point: Vector3) -> void:
	var center := global_position + Vector3.UP * BODY_HEIGHT
	var r := clampf(0.05 + amount * 0.006, 0.05, 0.14)
	match kind:
		"burn":
			suit.add_scorch(point if point != Vector3.INF else center, amount / (0.78 * max_health))
			_burn_timer -= get_physics_process_delta_time()
			if _burn_timer > 0.0:
				return
			_burn_timer = 0.3
			_mark(SUIT.Mark.BURN, point if point != Vector3.INF else center, 0.11, 1.0)
			if randf() < 0.3:
				suit.emote(SUIT.Mood.HURT, 0.4)
			return
		"pierce":
			_mark(SUIT.Mark.PIERCE, point if point != Vector3.INF else center, 0.05, 0.0)
			_mark(SUIT.Mark.DENT, point if point != Vector3.INF else center, r, 0.0)
		"scald":
			for k in 3:
				var off := Vector3(randf_range(-0.3, 0.3), randf_range(-0.9, 0.2), randf_range(-0.25, 0.25))
				_mark(SUIT.Mark.SCALD, center + visual.global_basis * off, 0.14, 0.0)
		"fall":
			for k in 2:
				var off := Vector3(randf_range(-0.2, 0.2), randf_range(-1.05, -0.6), randf_range(-0.25, 0.1))
				_mark(SUIT.Mark.DENT, center + visual.global_basis * off, r, 0.0)
				_mark(SUIT.Mark.SCRATCH, center + visual.global_basis * (off + Vector3(0, 0.15, -0.05)), r * 1.3, 0.0)
		"pressure":
			# давление: корпус сминается складками
			var off := Vector3(randf_range(-0.3, 0.3), randf_range(-0.6, 0.5), randf_range(-0.25, 0.25))
			_mark(SUIT.Mark.CRUMPLE, center + visual.global_basis * off, 0.1, 0.0)
			_mark(10, center, 0.06, 0.0)   # трещины на визоре
		"hit":
			# столкновение: царапины вдоль удара, сильное — ещё и вмятина
			var at := point if point != Vector3.INF else center
			_mark(SUIT.Mark.SCRATCH, at, r * 2.0, 0.0)
			if amount >= 4.0:
				_mark(SUIT.Mark.DENT, at, r * 1.35, 0.0)
			if point != Vector3.INF and point.y > global_position.y + 1.4:
				_mark(10, center, 0.12, 0.0)
		"thrown":
			# плюхнулся спиной: царапины на ранце и спине
			for k in 2:
				var off := Vector3(randf_range(-0.25, 0.25), randf_range(-0.3, 0.4), 0.3)
				_mark(SUIT.Mark.SCRATCH, center + visual.global_basis * off, r * 1.6, 0.0)
		_:
			if amount >= 3.0:
				_mark(SUIT.Mark.DENT, center + visual.global_basis * Vector3(randf_range(-0.3, 0.3), randf_range(-0.5, 0.4), -0.2), r, 0.0)
	if amount >= 3.0:
		suit.emote(SUIT.Mood.HURT, 0.6)


func _mark(kind: int, point: Vector3, radius: float, heat: float) -> void:
	_apply_mark(kind, point, radius, heat)
	if _online():
		_net_mark.rpc(kind, visual.global_transform.affine_inverse() * point, radius, heat)


func _apply_mark(kind: int, point: Vector3, radius: float, heat: float) -> void:
	if kind == 10:
		suit.crack_visor(radius * 2.0)
		return
	if kind == SUIT.Mark.BURN:
		heat = 1.0
	suit.add_mark(kind, point, radius, 1.0 if kind != SUIT.Mark.BURN else 0.8, heat)


@rpc("authority", "call_remote", "reliable")
func _net_mark(kind: int, local_point: Vector3, radius: float, heat: float) -> void:
	_apply_mark(kind, visual.global_transform * local_point, radius, heat)


@rpc("authority", "call_remote", "reliable")
func _net_respawned() -> void:
	suit.clear_marks()


func receive_hit(direction: Vector3, strength: float, contact: Vector3, kind: String = "hit") -> void:
	if not is_local or is_dead or _invuln_timer > 0.0:
		return
	var spark_point := (global_position + Vector3.UP * BODY_HEIGHT).lerp(contact, 0.5)
	_take_impact(direction, strength, spark_point, hazard_knockback, strength * hazard_damage, kind)


func receive_avalanche(push_dir: Vector3) -> void:
	if not is_local or is_dead or _invuln_timer > 0.0:
		return
	if held_parcel != null:
		_fumble()
	_hit_cooldown = 0.0
	_take_impact(push_dir, 13.0, global_position + Vector3.UP * BODY_HEIGHT, 1.1, 35.0)
	suit.set("_snow", 0.85)    # засыпало снегом
	_stagger_total = 1.4
	_stagger_timer = 1.4
	_shake = 0.5


func kill(reason: String = "") -> void:
	if not is_local or is_dead or on_shift:
		return
	if reason != "":
		death_label.text = reason + "\nВозвращаемся в лагерь..."
	_die()


func crush_kill(reason: String = "Раздавлен в лепёшку смыкающимися стенами!") -> void:
	if not is_local or is_dead or on_shift:
		return
	_crushed = true
	if body:
		body.scale = Vector3(1.55, 0.14, 1.55)
	kill(reason)


## Подбросить вверх (трамплин, гейзер). Можно добавить урон и раскачку посылки.
func launch(up_speed: float, damage: float = 0.0, parcel_shake: float = 0.0, parcel_damage: float = 0.0, soft_landing: bool = false, damage_kind: String = "hit") -> void:
	if not is_local or is_dead:
		return
	velocity.y = maxf(velocity.y, up_speed)
	if soft_landing:
		_soft_landing = true
	_coyote_timer = 0.0
	_thruster_power = 5.0
	_noise_burst += 0.6
	body.scale = Vector3(0.85, 1.15, 0.85)
	if damage > 0.0:
		take_damage(damage, damage_kind)
		_shake = maxf(_shake, 0.2)
	if held_parcel != null:
		if parcel_shake > 0.0 and _carry_mode() != 2:
			instability += parcel_shake
		if parcel_damage > 0.0:
			held_parcel.take_damage(parcel_damage)


## Резкий удар ветра: дрона толкает вбок и чуть подбрасывает, на миг он теряет опору
## (управление слабое), корпус качает. Урона нет.
func wind_shove(dir: Vector3, speed: float) -> void:
	if depots and depots.sheltered(global_position): return
	if gear.has("anchor"): speed*=.15
	if not is_local or is_dead or is_swimming or is_diving or is_frozen:
		return
	dir.y = 0.0
	dir = dir.normalized()
	velocity.x += dir.x * speed
	velocity.z += dir.z * speed
	velocity.y = maxf(velocity.y, 2.2)
	_stagger_total = 0.45
	_stagger_timer = 0.45
	_stagger_strength = 0.5
	_shake = maxf(_shake, 0.25)


func apply_wind(wind_velocity: Vector3) -> void:
	if is_local and not on_shift and not (depots and depots.sheltered(global_position)):
		_wind += wind_velocity


## Контрольная точка: после поломки дрон появится здесь
func set_checkpoint(pos: Vector3) -> void:
	_spawn_position = pos


## Стойка со щитом (квест «Живые зеркала»)
func set_brace(on: bool) -> void:
	if is_local:
		_brace = on and not is_dead


## Горка и т.п.: «ощущение скорости» (0..1), держится, пока его подают каждый кадр
func set_speed_fx(amount: float) -> void:
	if is_local:
		_speed_fx = maxf(_speed_fx, clampf(amount, 0.0, 1.0))


func add_shake(amount: float) -> void:
	if is_local:
		_shake = maxf(_shake, amount)


func respawn() -> void:
	snow.reset()
	global_position = _spawn_position
	velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	is_dead = false
	_crushed = false
	if body:
		body.scale = Vector3.ONE
	health = max_health
	stamina = stamina_max
	_exhausted_timer = 0.0
	_stagger_timer = 0.0
	_invuln_timer = invulnerable_time
	body.rotation = Vector3.ZERO
	frost = 0.0
	_update_ice_mask()
	_leave_water_state()
	is_frozen = false
	doomed = false
	_set_block_shape(false)
	_end_rolls()
	_break_progress = 0.0
	_block_grow = 0.0
	_freeze_flash = 1.0
	_wet_timer = 0.0
	_freeze_immunity = 0.0
	death_label.text = _default_death_text
	health_changed.emit(health, max_health)
	suit.clear_marks()
	_wear_stage = 0
	if _online():
		_net_respawned.rpc()
	respawned.emit()


## Сломан: тело падает (гравитация), анимация «отказ систем», камера и интерфейс живут
func _dead_process(delta: float) -> void:
	var still := is_frozen or is_diving or is_swimming or carried_by != null
	if not still:
		if not is_on_floor():
			velocity += get_gravity() * fall_gravity_mult * delta
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		move_and_slide()
	else:
		velocity = Vector3.ZERO
	var on_floor := is_on_floor()
	var just_landed := on_floor and not _was_on_floor
	_was_on_floor = on_floor
	_update_visual(delta, Vector3.ZERO, walk_speed, just_landed)
	_update_camera(delta)
	_update_hud()
	_send_state(delta)


func _die() -> void:
	if depots:
		death_label.text=death_label.text.get_slice("\n",0)+"\nОжидание ремонта"
		if held_friend: _lift_call(held_friend,false,Vector3.ZERO)
		if carried_by: carried_by._lift_call(self,false,Vector3.UP)
	_repair_target = null
	_rip_target = null
	_repair_t = 0.0
	act_mode = 0
	if is_instance_valid(held_limb):
		_drop_limb(Vector3.UP)
	if is_local and not is_bot and int(snow.climb) == 51:
		var hill := get_tree().get_first_node_in_group("snow_hill")
		if hill != null and hill.has_method("_drop_loose_for"):
			hill._drop_loose_for(self, Vector3.INF, velocity)
	snow.reset()
	is_dead = true
	_dead_timer = respawn_delay
	is_sprinting = false
	_shake = 0.4
	sparks.global_position = global_position + Vector3.UP * BODY_HEIGHT
	sparks.restart()
	if held_parcel != null:
		_release_held(held_parcel.global_transform, Vector3(velocity.x, 1.5, velocity.z))
	died.emit()


# ---------------------------------------------------------------------------
#  Вода: плавание, выход на лёд, обледенение
# ---------------------------------------------------------------------------

func _frost_ratio() -> float:
	return clampf(frost / frost_full, 0.0, 1.0)


func _frost_mult() -> float:
	if ice_mask != 0:
		return lerpf(1.0, 0.75, _frost_ratio())    # и так волоку ногу / ползу
	return lerpf(1.0, frost_min_speed, _frost_ratio())


## Направление ввода относительно камеры (по горизонтали)
func _camera_direction() -> Vector3:
	var input_dir := _move_vec()
	var cam_basis := camera_pivot.global_transform.basis
	var forward := -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized()
	return right * input_dir.x - forward * input_dir.y


# The actor owns its existing frost meter and replicates it with F_FROZEN.
# Use terrain elevation instead of camera height, so jumping, a lift or
# standing on the ship never exposes the player to high-altitude cold.
func _update_basin_slope() -> void:
	_alpine_cold = 0.
	floor_max_angle = _normal_floor_angle
	var p := global_position
	if not SnowTerrain.basin_slope(p): return
	if _hill_ter == null:
		_hill_ter = get_tree().get_first_node_in_group("terrain")
	if not _hill_ter is SnowTerrain: return
	floor_max_angle = deg_to_rad(61.)
	if p.y <= 18.: return
	var altitude := minf(p.y, _hill_ter.height_at(p.x,p.z))
	_alpine_cold = smoothstep(18.,52.,altitude)


## Обледенение за кадр. water_depth: глубина в воде (м) или -1 — на воздухе.
func _frost_tick(delta: float, water_depth: float) -> void:
	_freeze_immunity -= delta
	doomed = frost >= frost_max * doom_frost and _freeze_immunity <= 0.0 and not is_frozen
	if water_depth >= 0.0:
		var rate := freeze_rate
		if is_diving:
			rate = dive_freeze_rate + dive_freeze_per_m * water_depth
		# Глубокое озеро у ворот подогревают ключи со дна — там стынешь вчетверо медленнее
		rate *= IceRiver.water_cold(global_position.x, global_position.z)
		frost += rate * delta * (.25 if gear.has("insulate") else 1.)
	elif _alpine_cold > 0. and (_heat <= 1. or doomed):
		# A short exposure on the lower shoulder is survivable. Higher up,
		# insulation buys time but cannot defeat the cold at the crest.
		var rate := frost_max * _alpine_cold / 2.45
		if gear.has("insulate"): rate *= lerpf(.5,1.,_alpine_cold)
		if _wet_timer > 0.:
			_wet_timer -= delta
			rate += wet_freeze
		frost += maxf(rate,doom_rate if doomed else air_cold) * delta
	elif doomed:
		# за чертой: лёд сам дорастает до глыбы — даже на суше и у огня
		frost += doom_rate * delta
		if _wet_timer > 0.0:
			_wet_timer -= delta
	elif _wet_timer > 0.0 and _heat <= 1.0:
		_wet_timer -= delta          # мокрый корпус на морозе ещё обмерзает
		frost += wet_freeze * delta
	elif air_cold > 0.0 and _heat <= 1.0:
		frost += air_cold * delta    # метель (snow storm): медленно обмерзаешь — отогреться у огня
	else:
		_wet_timer = 0.0
		frost -= (fire_thaw_rate * (1.7 if sitting else 1.0) if _heat > 1.0 else thaw_rate) * delta
	frost = clampf(frost, 0.0, frost_max)
	_update_ice_mask()
	if frost >= frost_max:
		if _freeze_immunity > 0.0:
			frost = frost_max - 0.01   # только что вырвался из глыбы — даём время
		elif not is_frozen and not is_dead:
			_freeze_solid()


## Холод сковывает по очереди: 25% — нога, 50% — вторая, 75% — рука (тает в обратном порядке)
func _update_ice_mask() -> void:
	var fv := clampf(frost / frost_max, 0.0, 1.0)
	if fv < ICE_STAGES[0] - 0.05 and ice_mask == 0:
		_ice_order.clear()
	if _ice_order.is_empty() and fv >= ICE_STAGES[0] - 0.05:
		var legs: Array[String] = ["leg_l", "leg_r"]
		legs.shuffle()
		_ice_order = [legs[0], legs[1], "arm_l" if randf() < 0.5 else "arm_r"]
	var m := 0
	for k in _ice_order.size():
		var kind: String = _ice_order[k]
		var b := _limb_bit(kind)
		var th: float = ICE_STAGES[k]
		var was := (ice_mask & b) != 0
		if has_limb(kind) and (fv >= th or (was and fv >= th - 0.03)):
			m |= b
	if m != ice_mask:
		_set_ice(m)


func _set_ice(m: int) -> void:
	var newly := m & ~ice_mask
	ice_mask = m
	suit.set_ice(m)
	if newly != 0 and is_local:
		_shake = maxf(_shake, 0.25)
	_after_limb_change()


## Есть ли рядом жаровня (проверяем пару раз в секунду)
func _update_heat(delta: float) -> void:
	_heat_timer -= delta
	if _heat_timer > 0.0:
		return
	_heat_timer = 0.4
	_heat = 1.0
	for h in get_tree().get_nodes_in_group("heat_source"):
		var r: float = h.get("heat_radius") if h.get("heat_radius") != null else 6.0
		if (h as Node3D).global_position.distance_to(global_position) < r:
			_heat = heat_thaw_mult
			return


## R — стряхнуть лёд (стоит выносливости)
func _shake_off_ice() -> void:
	if frost < 0.3 or _shake_anim > 0.0 or stamina < shake_stamina * 0.5:
		return
	if doomed:
		# лёд уже слишком толстый — не стряхнуть, только трясёт
		_shake_anim = 0.45
		_shake = maxf(_shake, 0.15)
		return
	stamina = maxf(stamina - shake_stamina, 0.0)
	_regen_timer = stamina_regen_delay
	frost = maxf(frost - shake_amount, 0.0)
	_shake_anim = 0.45
	_chunks_fx.restart()
	_noise_burst += 0.3


## Вмёрз в глыбу
func _freeze_solid() -> void:
	_tumble = false
	_flop_t = 0.0
	is_frozen = true
	doomed = false
	_break_progress = 0.0
	_block_grow = 0.0
	_freeze_flash = 1.0
	is_sprinting = false
	_wet_timer = 0.0
	_charge = -1.0
	_shake = maxf(_shake, 0.35)
	_noise_burst += 0.8
	_chunks_fx.restart()
	if held_parcel != null:
		_release_held(held_parcel.global_transform, Vector3(velocity.x * 0.5, 1.0, velocity.z * 0.5))
	if held_friend != null:
		_lift_call(held_friend, false, Vector3.ZERO)
	if rolling_block != null:
		_roll_call(rolling_block, false, Vector3.ZERO)
	_crush_timer = 0.0
	_frozen_yaw = visual.rotation.y
	_roll_basis = Basis.IDENTITY
	_roll_last = global_position
	_set_block_shape(true)
	if is_swimming:
		is_swimming = false
		is_diving = true      # в воде глыба тонет и ложится на дно (это делает _frozen_process)


## Глыба: на суше скользит и катится (её можно толкать и катить), в воде тонет на дно
## и там медленно ломает корпус. Жмёшь кнопки — раскалываешь. Верёвкой — вытаскивают.
func _frozen_process(delta: float) -> void:
	# изнутри лёд не разбить — только дёргаешься (глыба чуть вздрагивает).
	# Раскалывают друзья (R рядом), боты и жаровня.
	for a in BREAK_KEYS:
		if _just(a):
			_block_jolt = maxf(_block_jolt, 0.35)
	var roped: Node = rope.roped_by(self)

	if is_diving:
		var water: float = _lake.water_y(global_position.z)
		var p := global_position
		var in_hole: bool = _lake.is_hole(p.x, p.z, -0.4)
		var hauled: bool = roped != null and roped.pulling
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		if hauled:
			# тянут верёвкой: подо льдом — к ближайшей полынье; в полынье — вверх,
			# а у поверхности — по воде к спасателю, к краю льда (там выволакивают)
			var goal: Vector3 = roped.p.global_position
			var float_lvl := water - 1.0
			if not in_hole:
				var hole := _nearest_hole()
				if hole != Vector3.INF:
					goal = hole
			elif p.y < float_lvl - 1.2:
				goal = p                     # сначала поднимаем со дна
			var to := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
			var want := to.normalized() * minf(to.length() * 1.5, 2.6) if to.length() > 0.3 else Vector3.ZERO
			hv = hv.move_toward(want, 6.0 * delta)
			velocity.y = move_toward(velocity.y, 2.0 if in_hole else 0.5, 4.0 * delta)
			_block_jolt = maxf(_block_jolt, 0.25)
		else:
			# глыба со скафандром тяжелее воды — тонет и ложится на дно (течение тащит её и по дну)
			# тяжёлую глыбу на дне течение не сдвигает (её всегда можно найти и вытащить)
			var stw := IceRiver.stream_at(p.x, p.z) * (0.0 if is_on_floor() else 0.2)
			hv = hv.move_toward(stw, 1.5 * delta)
			velocity.y = move_toward(velocity.y, -2.6, 3.0 * delta)
		velocity.x = hv.x
		velocity.z = hv.z
		move_and_slide()
		if hauled:
			# упёрлась в тонкий лёд над полыньёй — глыба пробивает его
			for i in get_slide_collision_count():
				var col := get_slide_collision(i)
				var thin := _thin_ice_of(col.get_collider())
				if thin:
					thin.request_break_at(col.get_position())
					_block_jolt = 1.0
		p = global_position
		if in_hole:
			var float_y := water - 1.0
			if p.y > float_y:
				global_position.y = float_y
				velocity.y = 0.0
			# у поверхности и тянут — у края выволакивают на лёд (в сторону спасателя)
			if hauled and p.y > float_y - 0.4:
				var to_owner: Vector3 = roped.p.global_position - p
				to_owner.y = 0.0
				var edge: Vector3 = _lake.nearest_ice(p, 2.3, to_owner.normalized())
				if edge != Vector3.INF:
					_haul_block_out(edge, to_owner.normalized())
					return
		elif p.y > water - 2.3:
			global_position.y = water - 2.3
			velocity.y = minf(velocity.y, 0.0)
		# на дне корпус медленно ломается
		if is_on_floor() and not hauled:
			_crush_timer -= delta
			if _crush_timer <= 0.0:
				_crush_timer = 0.5
				take_damage(bed_crush * 0.5, "pressure")
				_block_jolt = maxf(_block_jolt, 0.35)
				if _uw:
					_uw.set("hurt", 0.6)
	else:
		# на суше лёд очень медленно подтаивает (≈2 минуты), у жаровни — быстро
		_break_progress += (0.35 if _heat > 1.0 else self_thaw) * delta
		if rolled_by != null and is_instance_valid(rolled_by):
			# меня катят: глыба перед катящим, у самой земли
			var r := rolled_by
			var fwd: Vector3 = -r.visual.global_basis.z
			fwd.y = 0.0
			var goal: Vector3 = r.global_position + fwd.normalized() * 1.4
			var to := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
			var want := to * 9.0
			if want.length() > 9.0:
				want = want.normalized() * 9.0
			velocity.x = want.x
			velocity.z = want.z
			if not is_on_floor():
				velocity += get_gravity() * fall_gravity_mult * delta
			move_and_slide()
		else:
			if rolled_by != null:
				rolled_by = null
			if is_on_floor():
				var normal := get_floor_normal()
				# Solid sphere inertia I = 2/5 mr². Rolling resistance acts
				# along the contact plane, not independently on X and Z.
				# CharacterBody clears downward Y on contact. Recover it from
				# the contact plane, or each tick loses the downhill momentum.
				if is_zero_approx(velocity.y) and normal.y>.01:
					velocity.y = -(normal.x*velocity.x+normal.z*velocity.z)/normal.y
				var tangent := velocity.slide(normal)
				tangent += get_gravity().slide(normal) * (5.0 / 7.0) * delta
				var drag := surface_grip * lerpf(1.46,.32,smoothstep(0.,.16,1.-normal.y))
				velocity = tangent.move_toward(Vector3.ZERO,drag*delta)
			else:
				velocity += get_gravity() * fall_gravity_mult * delta
			velocity = rope.adjust_velocity(velocity,delta)
			move_and_slide()
		if global_position.y < fall_limit_y and not is_dead:
			velocity = Vector3.ZERO
			is_frozen = false
			_set_block_shape(false)
			_die()

	if _break_progress >= 1.0:
		_break_free()

	_update_noise(delta, false)
	_update_visual(delta, Vector3.ZERO, 0.0, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


## Плитка тонкого льда (frozen_lake.gd), в которую упёрлись
func _thin_ice_of(obj: Object) -> Node:
	var n := obj as Node
	for k in 3:
		if n == null:
			return null
		if n.has_method("request_break_at"):
			return n
		n = n.get_parent()
	return null


## Глыбу вытянули верёвкой из полыньи на лёд
func _haul_block_out(edge: Vector3, dir: Vector3) -> void:
	_leave_water_state()
	_wet_timer = 0.0
	global_position = edge + Vector3.UP * 0.25
	velocity = dir * 2.5 + Vector3.UP * 2.5
	_was_on_floor = false
	_block_jolt = 1.0
	_shake = maxf(_shake, 0.25)
	var splash_pos := Vector3(edge.x, _lake.water_y(edge.z) + 0.2, edge.z)
	_net_splash_fx(splash_pos)
	if _online():
		_net_splash_fx.rpc(splash_pos)


## Глыба раскололась
func _break_free() -> void:
	# мороз оставил следы: краска потрескалась сеткой и побелела
	var c0 := global_position + Vector3.UP * BODY_HEIGHT
	for k in 6:
		var off := Vector3(randf_range(-0.35, 0.35), randf_range(-0.95, 0.55), randf_range(-0.3, 0.3))
		_mark(SUIT.Mark.FROSTBITE, c0 + visual.global_basis * off, randf_range(0.09, 0.15), 0.0)
	is_frozen = false
	_break_progress = 0.0
	frost = frost_max * 0.35      # корка ещё осталась, но ниже черты
	doomed = false
	_update_ice_mask()
	_freeze_immunity = 6.0
	_set_block_shape(false)
	if rolled_by != null and is_instance_valid(rolled_by):
		rolled_by._roll_call(self, false, Vector3.ZERO)
	rolled_by = null
	_play_shatter()
	_shake = maxf(_shake, 0.3)
	body.scale = Vector3(1.15, 0.85, 1.15)
	_noise_burst += 1.0
	if is_diving:
		velocity.y = 0.6
	else:
		velocity.y = 2.5


## Пока во льду — тело шире (шар), чтобы глыбу было удобно толкать и катить
func _set_block_shape(on: bool) -> void:
	var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs == null:
		return
	if on:
		if _body_shape == null:
			_body_shape = cs.shape
		var sp := SphereShape3D.new()
		sp.radius = ICE_RADIUS
		cs.shape = sp
		cs.position.y = 0.88
	elif _body_shape != null:
		cs.shape = _body_shape
		cs.position.y = 0.875


func _play_shatter() -> void:
	FIELD_SFX.nearby(self,global_position+Vector3.UP,"ice_release",-7.,28.)
	_block_grow = 0.0
	_ice_block.visible = false
	if _ice_inner:
		_ice_inner.visible = false
	_shatter_fx.global_position = global_position + Vector3.UP * BLOCK_HEIGHT
	_shatter_fx.restart()


## Друг рядом вмёрз — E раскалывает его глыбу
func _find_frozen_buddy() -> Node:
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or not d.is_frozen:
			continue
		var to: Vector3 = (d as Node3D).global_position - global_position
		if Vector2(to.x, to.z).length() < 2.4 and absf(to.y) < 2.6:
			return d
	return null


func _try_chip_buddy() -> bool:
	if arms_count() == 0:
		return false
	var buddy = _find_frozen_buddy()
	if buddy == null:
		return false
	buddy._block_jolt = 1.0
	if buddy.is_local:
		buddy._rpc_chip_ice()
	elif _online():
		buddy._rpc_chip_ice.rpc_id(buddy.peer_id)
	suit.punch()
	_noise_burst += 0.3
	return true


# ---------------------------------------------------------------------------
#  Глыба с другом: упрись — толкаешь (катится и скользит по льду),
#  E — взять и катить перед собой, E — отпустить (катится дальше), Q — разогнать и толкнуть.
# ---------------------------------------------------------------------------
func _block_near(max_dist: float) -> Node3D:
	var best: Node3D = null
	var bd := max_dist
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or not d.is_frozen or d.is_diving or d.is_swimming or d.is_dead:
			continue
		var to: Vector3 = (d as Node3D).global_position - global_position
		var dist := Vector2(to.x, to.z).length()
		if dist < bd and absf(to.y) < 1.5:
			bd = dist
			best = d
	return best


func _try_grab_block() -> bool:
	if held_parcel != null or held_friend != null or rolling_block != null or not is_on_floor():
		return false
	if arms_count() == 0 or held_limb != null:
		return false
	var b := _block_near(2.1)
	if b == null or b.rolled_by != null:
		return false
	_roll_call(b, true, Vector3.ZERO)
	return true


func _roll_call(block: Node3D, on: bool, vel: Vector3) -> void:
	if is_bot or block.get("is_bot") or not (Network.in_game and Network.is_online()):
		_rpc_roll(int(block.peer_id), on, vel)
	else:
		_rpc_roll.rpc(int(block.peer_id), on, vel)


@rpc("any_peer", "call_local", "reliable")
func _rpc_roll(block_id: int, on: bool, vel: Vector3) -> void:
	var b = Network.find_player(block_id)
	if b == null:
		return
	if on:
		if rolling_block != null or b.rolled_by != null:
			return
		rolling_block = b
		b.rolled_by = self
		add_collision_exception_with(b)
		b.add_collision_exception_with(self)
		suit.reach()
	else:
		if rolling_block == b:
			rolling_block = null
		if b.rolled_by == self:
			b.rolled_by = null
			if b.is_local and vel != Vector3.ZERO:
				b.velocity = Vector3(vel.x, maxf(b.velocity.y, 0.0), vel.z)
		var me := self
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(me) and is_instance_valid(b):
				me.remove_collision_exception_with(b)
				b.remove_collision_exception_with(me))


## Сбросить все «катания» (телепорт, возрождение)
func _end_rolls() -> void:
	if rolling_block != null and is_instance_valid(rolling_block):
		_roll_call(rolling_block, false, Vector3.ZERO)
	rolling_block = null
	if rolled_by != null and is_instance_valid(rolled_by):
		rolled_by._roll_call(self, false, Vector3.ZERO)
	rolled_by = null


## Иду в глыбу — толкаю её. Качу — руки упираются в лёд.
func _update_push(direction: Vector3, target_speed: float, has_input: bool, delta: float) -> void:
	_push_point = Vector3.ZERO
	_push_send_t -= delta
	if rolling_block != null:
		if not is_instance_valid(rolling_block) or not rolling_block.is_frozen:
			rolling_block = null
			return
		var to := rolling_block.global_position - global_position
		to.y = 0.0
		_push_point = rolling_block.global_position + Vector3.UP * 0.95 - to.normalized() * 0.82
		return
	if not has_input or held_parcel != null or held_friend != null:
		return
	var b := _block_near(1.85)
	if b == null or b.rolled_by != null:
		return
	var to := b.global_position - global_position
	to.y = 0.0
	var n := to.normalized()
	if direction.normalized().dot(n) < 0.45:
		return
	_push_point = b.global_position + Vector3.UP * 0.95 - n * 0.82
	if _push_send_t <= 0.0:
		_push_send_t = 0.1
		b.push_block(n * target_speed * 0.95)


## Меня (глыбу) толкнули
func push_block(v: Vector3) -> void:
	if is_local:
		_apply_push(v)
	elif _online():
		_rpc_push.rpc_id(get_multiplayer_authority(), v)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_push(v: Vector3) -> void:
	_apply_push(v)


func _apply_push(v: Vector3) -> void:
	if not is_frozen or is_diving or rolled_by != null:
		return
	var sp := v.length()
	if sp < 0.01:
		return
	var n := v / sp
	var along := velocity.x * n.x + velocity.z * n.z
	if along < sp:
		velocity.x += n.x * (sp - along)
		velocity.z += n.z * (sp - along)
	_block_jolt = maxf(_block_jolt, 0.2)


func _enter_water() -> void:
	_tumble = false
	_flop_t = 0.0
	is_diving = true          # дрон тяжёлый — сразу уходит под воду
	is_swimming = false
	_swim_anchor = global_position
	_edge_point = Vector3.INF
	_edge_timer = 0.0
	_wet_timer = 0.0
	_heavy_timer = 0.0
	if _lake is PhysicsBody3D:
		add_collision_exception_with(_lake)
	# тяжёлый скафандр по инерции ощутимо уходит на глубину — сразу к поверхности не выскочить
	velocity.y = -clampf(plunge_speed + maxf(-velocity.y, 0.0) * 0.25, 8.5, 11.5)
	_plunge_t = 1.45
	_water_time = 0.0
	_charge = -1.0
	is_sprinting = false
	_exhausted_timer = 0.0
	_stagger_timer = 0.0
	_noise_burst += 1.0
	_shake = maxf(_shake, 0.2)
	var splash_pos := Vector3(global_position.x, _lake.water_y(global_position.z) + 0.2, global_position.z)
	_net_splash_fx(splash_pos)
	if _online():
		_net_splash_fx.rpc(splash_pos)
	# Посылка выскальзывает из рук и плавает рядом (детали ворот — водонепроницаемые, их держим)
	if held_parcel != null and not held_parcel.get("dive_ok"):
		held_parcel.take_damage(5.0)
		_release_held(held_parcel.global_transform, Vector3(velocity.x * 0.3, 0.5, velocity.z * 0.3))


func _leave_water_state() -> void:
	_in_stream = false
	_water_time = 0.0
	_plunge_t = 0.0
	if (is_swimming or is_diving) and _lake is PhysicsBody3D:
		remove_collision_exception_with(_lake)
	if (is_swimming or is_diving) and frost > 1.0:
		_wet_timer = wet_time
	is_swimming = false
	is_diving = false
	_edge_point = Vector3.INF


## Вынырнул в полынье
func _surface() -> void:
	_in_stream = false
	is_diving = false
	is_swimming = true
	_heavy_timer = 0.0
	_swim_anchor = global_position
	velocity.y = 0.0
	var splash_pos := Vector3(global_position.x, _lake.water_y(global_position.z) + 0.2, global_position.z)
	_net_splash_fx(splash_pos,true)
	if _online():
		_net_splash_fx.rpc(splash_pos,true)


func _start_dive() -> void:
	is_swimming = false
	is_diving = true
	_heavy_timer = 0.0
	velocity.y = -1.0


## Под водой: тонем, пока не держишь Пробел. Подо льдом всплыть нельзя.
func _dive_process(delta: float) -> void:
	var water: float = _lake.water_y(global_position.z)
	var depth := maxf(water - (global_position.y + BODY_HEIGHT), 0.0)
	_frost_tick(delta, depth)
	if is_frozen:
		return
	var carrying_part: bool = held_parcel != null and bool(held_parcel.get("dive_ok"))
	if held_parcel != null and not carrying_part:
		_release_held(held_parcel.global_transform, Vector3(0, 0.5, 0))
	# под водой E — взять со дна деталь ворот / отпустить её
	if _just("interact"):
		if held_parcel != null:
			_release_held(held_parcel.global_transform, Vector3.ZERO)
		else:
			_try_pick_up()

	var fr := _frost_ratio()
	var roped: Node = rope.roped_by(self)
	rope.local_update(delta)
	_water_time += delta
	_plunge_t = maxf(_plunge_t - delta, 0.0)
	# чем дольше в ледяной воде — тем тяжелее всплывать
	var tired := clampf(_water_time / water_tire_time, 0.0, 1.0)
	var plunging := _plunge_t > 0.0
	var rising := (_held("jump") and not plunging) or roped != null
	var target_vy := -5.4 if plunging else -sink_speed * (1.0 + 0.6 * fr) * (1.3 if carrying_part else 1.0)
	if rising:
		# с тяжёлой деталью всплываешь медленнее
		target_vy = rise_speed * lerpf(1.0, 0.5, fr) * lerpf(1.0, 0.35, tired) * (0.6 if carrying_part else 1.0)
		if roped != null:
			target_vy = rise_speed * 1.2
	var acc := 4.5 if plunging else (4.0 if target_vy > velocity.y else 2.5)
	velocity.y = move_toward(velocity.y, target_vy, acc * delta)

	var direction := _camera_direction()
	var current := IceRiver.current_at(global_position.x, global_position.z) * smoothstep(0.8, 2.5, depth)
	if is_on_floor():
		current *= 0.15   # стоящего на дне течение почти не сдвигает
	# сильное течение-«река» подо льдом: утаскивает почти сразу, даже у поверхности
	var stream := IceRiver.stream_at(global_position.x, global_position.z) * smoothstep(0.15, 0.8, depth)
	if is_on_floor():
		stream *= 0.5
	current += stream
	_in_stream = stream.length() > 0.8
	var speed := dive_speed * maxf(_frost_mult(), 0.5)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed + current, (7.0 if _in_stream else 4.0) * delta)
	if roped != null:
		# держусь за верёвку: плыву к ближайшей полынье (подо льдом наверх не выйти)
		var hole := _nearest_hole()
		if hole != Vector3.INF:
			var th := Vector3(hole.x - global_position.x, 0.0, hole.z - global_position.z)
			if th.length() > 0.4:
				horizontal = horizontal.move_toward(th.normalized() * 2.4, 8.0 * delta)
			else:
				horizontal = horizontal.move_toward(Vector3.ZERO, 8.0 * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()

	# В полынье — выныриваем; подо льдом упираемся в лёд
	var p := global_position
	var in_hole: bool = _lake.is_hole(p.x, p.z, -0.35)
	if in_hole and velocity.y > 0.0 and p.y >= water - float_depth - 0.05:
		_surface()   # выныриваем, только когда гребём вверх
	else:
		var ceiling := water - 1.85
		if not in_hole and p.y > ceiling:
			if velocity.y > 1.0:
				_shake = maxf(_shake, 0.12)          # стукнулся о лёд снизу
				body.scale = Vector3(1.15, 0.85, 1.15)
			global_position.y = ceiling
			velocity.y = minf(velocity.y, 0.0)

	# Давление на глубине
	if depth > pressure_depth:
		_pressure_timer -= delta
		if _pressure_timer <= 0.0:
			_pressure_timer = 0.5
			take_damage((depth - pressure_depth) * pressure_damage * 0.5, "pressure")
			_shake = maxf(_shake, 0.1)
			if _uw:
				_uw.set("hurt", 1.0)
	else:
		_pressure_timer = 0.0

	_pickup_cooldown -= delta
	_update_noise(delta, false)
	_update_visual(delta, direction, speed, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


func _swim_process(delta: float) -> void:
	_frost_tick(delta, 0.0)
	_water_time += delta
	if is_frozen:
		return

	# Держимся на плаву
	var water: float = _lake.water_y(global_position.z)
	var target_y := water - float_depth + sin(_time * 2.2) * 0.05
	velocity.y = lerpf(velocity.y, (target_y - global_position.y) * 5.0, clampf(6.0 * delta, 0.0, 1.0))

	var roped: Node = rope.roped_by(self)
	rope.local_update(delta)
	# Обледеневший дрон тяжёлый: без Пробела снова уходит под воду. Ctrl — нырнуть.
	if roped != null:
		_heavy_timer = 0.0        # держусь за верёвку — не тону
	elif _frost_ratio() > 0.6 and not _held("jump"):
		_heavy_timer += delta
	else:
		_heavy_timer = maxf(_heavy_timer - delta * 2.0, 0.0)
	if _heavy_timer > 1.2 or _just("quiet"):
		_start_dive()
		return

	# Гребём относительно камеры
	var direction := _camera_direction()
	var speed := swim_speed * maxf(_frost_mult(), 0.55)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, 8.0 * delta)

	# течение тянет и на поверхности полыньи (к краю, под который оно уходит)
	horizontal += IceRiver.stream_at(global_position.x, global_position.z) * 0.3
	# По поверхности под лёд не заплыть: впереди лёд — останавливаемся у края
	var here := global_position
	if roped != null:
		horizontal = rope.adjust_velocity(horizontal, delta)
		horizontal.y = 0.0
	if horizontal.length() > 0.05:
		var ahead := here + horizontal.normalized() * 0.55
		if not _lake.is_hole(ahead.x, ahead.z):
			horizontal = Vector3.ZERO
	# Если над головой оказался лёд (полынья затянулась/сдвинулись) — уходим под воду
	if not _lake.is_hole(here.x, here.z):
		_start_dive()
		return
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()

	# Посылка в руках мокнет
	if held_parcel != null:
		_soak_timer += delta
		if _soak_timer >= 1.0:
			_soak_timer = 0.0
			held_parcel.take_damage(parcel_soak)

	# Где ближайший край льда (проверяем не каждый кадр)
	_edge_timer -= delta
	if _edge_timer <= 0.0:
		_edge_timer = 0.12
		var prefer := -visual.global_basis.z
		if direction.length() > 0.1:
			prefer = direction.normalized()
		_edge_point = _lake.nearest_ice(global_position, climb_reach, prefer)

	# Посылку можно выловить из воды (E) или отпустить; E рядом с вмёрзшим другом — разбить лёд
	if not _releasing and _just("interact"):
		if held_parcel:
			_release_held(held_parcel.global_transform, Vector3.ZERO)
		else:
			_try_pick_up()
	if _releasing:
		_release_timer -= delta
		if _release_timer <= 0.0:
			_releasing = false
	_pickup_cooldown -= delta

	if _edge_point != Vector3.INF and _just("jump"):
		_climb_out()
		return
	# тянут за верёвку — у края выползаем на лёд сами
	if roped != null and roped.pulling:
		var to_owner: Vector3 = roped.p.global_position - global_position
		to_owner.y = 0.0
		var edge: Vector3 = _lake.nearest_ice(global_position, climb_reach + 0.6, to_owner.normalized())
		if edge != Vector3.INF:
			_edge_point = edge
			_climb_out()
			suit.emote(SUIT.Mood.HAPPY, 1.5)
			return

	_update_noise(delta, false)
	_update_visual(delta, direction, speed, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


func _climb_out() -> void:
	if _edge_point == Vector3.INF:
		return
	var target := _edge_point
	var to := target - global_position
	to.y = 0.0
	_leave_water_state()
	global_position = target
	velocity = to.normalized() * 1.5 + Vector3.UP * 2.0
	_was_on_floor = false
	body.scale = Vector3(0.85, 1.2, 0.85)
	_thruster_power = 4.0
	if to.length() > 0.05:
		visual.rotation.y = atan2(-to.x, -to.z)


# ---------------------------------------------------------------------------
#  Камера
# ---------------------------------------------------------------------------

func _rotate_camera(yaw: float, pitch: float) -> void:
	if snow != null and snow.climb == 51 and absf(yaw) + absf(pitch) > 0.0001:
		snow._cl_data.look_t = 0.65
	camera_pivot.rotation.y += yaw
	camera_pivot.rotation.x = clampf(
		camera_pivot.rotation.x + pitch,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _handle_gamepad_look(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.0:
		_rotate_camera(-look.x * joy_look_speed * delta, -look.y * joy_look_speed * delta)


func _update_camera(delta: float) -> void:
	if not controlled:
		return
	var running := is_sprinting and Vector3(velocity.x, 0.0, velocity.z).length() > walk_speed
	_speed_fx = maxf(_speed_fx - delta * 1.5, 0.0)
	_fov_target = lerpf(sprint_fov if running else base_fov, 102.0, _speed_fx)
	var arm := lerpf(5.3 if running else 4.7, 7.0, _speed_fx)
	# Offset the spring root so that the shooter does not hide the beam.
	var offset := 0.0
	if emitter.firing and not fp_view:
		offset = .89
	if offset > 0.0 or _shoulder > .001:
		_shoulder = lerpf(_shoulder,offset,1.-exp(-12.*delta))
		var start := camera_pivot.global_position
		var axis := camera_pivot.global_basis.x
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+axis*(_shoulder+.22),1,[get_rid()]))
		if not hit.is_empty():
			_shoulder = clampf(start.distance_to(hit.position)-.22,0.,_shoulder)
		spring_arm.position.x = _shoulder if _shoulder > .001 else 0.
		arm = lerpf(arm,2.85,_shoulder)
		_fov_target -= 8.*_shoulder
	if is_diving:
		arm = 3.4    # под водой мутно — камера ближе к дрону
	if is_dead:
		arm = 3.3
		if not _crushed:
			camera_pivot.rotation.y += delta * 0.22 * clampf(_death_t - 0.5, 0.0, 1.0)
		camera_pivot.rotation.x = lerp_angle(camera_pivot.rotation.x, -0.44 if _crushed else -0.32, clampf(delta * 1.5, 0.0, 1.0))
		if absf(_death_t - SUIT.D_HIT) < 0.05:
			_shake = maxf(_shake, 0.3)
	_arm_target = arm
	_shake = maxf(_shake - delta * 1.2, 0.0)
	var shake := _shake + _speed_fx * 0.035
	if fp_view:
		shake *= 0.35           # от 1-го лица тряска — сама камера, мягче
		var gcl := int(snow.climb)
		if snow.busy() and not snow.swept and force_belly < 0.05 and gcl != 12 and gcl != 14 and gcl != 50:
			shake = 0.0         # в сугробе / в капсуле — без тряски, только в потоке лавины и на канатке трясёт
		elif force_belly >= 0.05:
			shake *= 1.8        # шаг 89: тащит верёвкой по снегу — трясёт сильно
	_cam_shake = shake


func _process(delta: float) -> void:
	if not is_local or not controlled:
		return
	_render_t += delta
	camera.fov = lerpf(camera.fov, _fov_target, clampf(6.0 * delta, 0.0, 1.0))
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _arm_target, clampf(4.0 * delta, 0.0, 1.0))
	var tgt_z := -_hill_roll * (0.28 if fp_view else 0.16) if (snow != null and int(snow.mpose) == 50) else 0.0
	camera_pivot.rotation.z = lerp_angle(camera_pivot.rotation.z, tgt_z, clampf(delta * 7.0, 0.0, 1.0))
	if _cam_shake > 0.0005:
		var tt := _render_t
		camera.h_offset = (sin(tt * 37.0) * 0.6 + sin(tt * 23.0 + 1.3) * 0.4) * _cam_shake
		camera.v_offset = (sin(tt * 31.0 + 0.7) * 0.6 + sin(tt * 19.0 + 2.1) * 0.4) * _cam_shake
	elif camera.h_offset != 0.0 or camera.v_offset != 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


# ---------------------------------------------------------------------------
#  Выносливость, шум
# ---------------------------------------------------------------------------

func _update_stamina(delta: float, has_input: bool, carrying: bool) -> void:
	if _exhausted_timer > 0.0:
		_exhausted_timer -= delta
		is_sprinting = false
		stamina = minf(stamina + stamina_regen * 0.5 * delta, stamina_max)
		return

	if gear.has("stamina"):
		stamina=stamina_max
	if _held("sprint"):
		_sprint_hold += delta
	else:
		_sprint_hold = 0.0
	var wants_sprint := _sprint_hold >= sprint_hold_time and has_input and stamina > 0.0 \
		and _frost_ratio() < 0.25 and not _no_sprint
	if wants_sprint and not is_sprinting:
		_thruster_power = 4.0
		body.scale = Vector3(0.88, 1.12, 0.88)
	is_sprinting = wants_sprint

	if is_sprinting:
		stamina -= stamina_drain * (carry_stamina_mult if carrying else 1.0) * delta
		_regen_timer = stamina_regen_delay
		if stamina <= 0.0:
			stamina = 0.0
			is_sprinting = false
			_exhausted_timer = exhausted_duration
			body.scale = Vector3(1.15, 0.85, 1.15)
			if held_parcel:
				instability += 0.2
	else:
		_regen_timer -= delta
		if sitting and _sit_k > 0.9:
			_regen_timer = minf(_regen_timer, 0.0)     # сижу — отдыхаю сразу и быстрее
		if _regen_timer <= 0.0:
			stamina = minf(stamina + stamina_regen * delta * (2.5 if sitting else 1.0), stamina_max)


func _update_noise(delta: float, has_input: bool) -> void:
	var base := 0.0
	var moving := is_on_floor() and Vector3(velocity.x, 0.0, velocity.z).length() > 0.5
	if moving and has_input:
		if is_sprinting:
			base = run_noise
		elif _held("quiet"):
			base = quiet_noise
		else:
			base = walk_noise
	_noise_burst = maxf(_noise_burst - delta * 1.5, 0.0)
	noise = clampf(base + _noise_burst, 0.0, 2.0) * (.2 if gear.has("quiet") else 1.)


# ---------------------------------------------------------------------------
#  Поверхность и столкновения
# ---------------------------------------------------------------------------

func _update_surface_grip() -> void:
	surface_grip = 1.0
	_floor_collider = null
	if not is_on_floor():
		return
	if _grip_ray == null:
		_grip_ray = PhysicsRayQueryParameters3D.new()
		_grip_ray.exclude = [get_rid()]
	_grip_ray.from = global_position + Vector3.UP * 0.3
	_grip_ray.to = global_position + Vector3.DOWN * 0.3
	var hit := get_world_3d().direct_space_state.intersect_ray(_grip_ray)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	_floor_collider = collider
	var mat: PhysicsMaterial = null
	if collider is StaticBody3D:
		mat = (collider as StaticBody3D).physics_material_override
	elif collider is RigidBody3D:
		mat = (collider as RigidBody3D).physics_material_override
	if mat:
		surface_grip = clampf(mat.friction, min_grip, 1.0)


func _handle_collisions(pre_velocity: Vector3, delta: float) -> void:
	var strongest := 0.0
	var hit_normal := Vector3.ZERO
	var hit_point := Vector3.ZERO
	var pre_h := Vector3(pre_velocity.x, 0.0, pre_velocity.z)

	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if absf(n.y) > 0.6 or n.y >= cos(floor_max_angle):
			continue
		var into := -pre_h.dot(n)
		var rb := col.get_collider() as RigidBody3D
		if rb != null:
			# Физику предметов считает хост — пинать их может только он
			if multiplayer.is_server():
				var push_dir := Vector3(-n.x, 0.0, -n.z).normalized()
				var kick := 0.0
				if into > hit_threshold:
					kick = into * minf(rb.mass, 5.0) * kick_strength
				rb.apply_impulse(push_dir * (push_force * delta + kick), col.get_position() - rb.global_position)
			into *= clampf(rb.mass / light_object_mass, 0.0, 1.0)
		if into > strongest:
			strongest = into
			hit_normal = n
			hit_point = col.get_position()

	if strongest > hit_threshold:
		var dmg := (strongest - hit_threshold + 2.0) * wall_damage
		if belly:
			dmg *= 0.5              # на пузе — шлёпнулся мягче
			_belly_end()
		if impact_soft:
			# шаг 79: в пропасти — не отбрасывает от скалы (чтобы успеть вбить ледоруб)
			_take_impact(hit_normal, minf(strongest, 4.0), hit_point, wall_knockback * 0.15, dmg, "hit")
		else:
			_take_impact(hit_normal, strongest, hit_point, wall_knockback, dmg, "hit")


func _take_impact(push_dir: Vector3, strength: float, contact: Vector3, knock_mult: float, health_damage: float, kind: String = "hit") -> void:
	if _hit_cooldown > 0.0:
		return
	_hit_cooldown = 0.3
	_noise_burst += 1.2

	push_dir.y = 0.0
	push_dir = push_dir.normalized()
	velocity.x = push_dir.x * strength * knock_mult
	velocity.z = push_dir.z * strength * knock_mult
	velocity.y = maxf(velocity.y, minf(1.5 + strength * 0.25, 5.0))

	_stagger_total = clampf(0.2 + strength * 0.06, 0.25, 0.9)
	_stagger_timer = _stagger_total
	_stagger_strength = clampf(strength / 8.0, 0.3, 1.0)
	_shake = clampf(strength * 0.03, 0.05, 0.35)
	body.scale = Vector3(1.1, 0.88, 1.1)
	sparks.global_position = contact
	sparks.restart()
	if _online():
		_net_hit_fx.rpc(contact)

	take_damage(health_damage, kind, contact)

	if held_parcel != null:
		held_parcel.take_damage(strength * hit_damage)
		if _carry_mode() != 2:
			instability += strength * hit_instability


# ---------------------------------------------------------------------------
#  Переноска
# ---------------------------------------------------------------------------

## 0 — ничего, 1 — обычная посылка, 2 — тяну тяжёлый груз один, 3 — несём тяжёлый вдвоём
func _carry_mode() -> int:
	if held_parcel == null:
		return 0
	if held_parcel.required_carriers <= 1:
		return 1
	return 3 if held_parcel.is_lifted() else 2


func _find_nearest_parcel() -> Parcel:
	var best: Parcel = null
	var best_dist := INF
	# Carried bodies have collisions disabled. A second courier can still join.
	var capsule := get_tree().get_first_node_in_group("shipment") as Parcel
	if capsule and capsule.is_carried() and capsule.can_be_grabbed_by(peer_id):
		var dist:= (global_position+Vector3.UP).distance_to(capsule.global_position)
		if dist<1.78:
			best=capsule
			best_dist=dist*dist
	for node in pickup_zone.get_overlapping_bodies():
		var p := node as Parcel
		if p == null or not p.can_be_grabbed_by(peer_id):
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func _try_pick_up() -> bool:
	if _pickup_cooldown > 0.0 or _stagger_timer > 0.0 or is_dead or held_parcel != null or held_limb != null:
		return false
	if arms_count() == 0:
		return false
	var p := _find_nearest_parcel()
	if p == null:
		return false
	if arms_count() < 2 and not _one_hand_ok(p):
		return false              # одной рукой — только самые лёгкие
	grab_parcel(p)
	return true


## Можно ли нести одной рукой: только лёгкие посылки на одного
func _one_hand_ok(p: Parcel) -> bool:
	return p != null and p.required_carriers <= 1 and p.carry_weight() <= 1


## Взять конкретную посылку (подтянул верёвкой, бот и т.п.)
func grab_parcel(p: Parcel) -> void:
	if p == null or not p.can_be_grabbed_by(peer_id):
		return
	_pickup_cooldown = 0.3
	suit.reach()
	suit.emote(SUIT.Mood.HAPPY, 1.2)
	p.request_pickup(peer_id)   # хост решит и сообщит всем


func _put_down() -> void:
	if held_parcel == null:
		return
	suit.reach()
	if _carry_mode() == 1:
		var forward := -visual.global_basis.z
		var pos := global_position + forward * 0.9 + Vector3.UP * 0.35
		_release_held(Transform3D(Basis(Vector3.UP, visual.global_rotation.y), pos),
			Vector3(velocity.x, 0.0, velocity.z) * 0.5)
	else:
		_release_held(held_parcel.global_transform, Vector3(velocity.x, 0.0, velocity.z) * 0.5)


func _throw(power := 0.8) -> void:
	play_throw_anim(0, 0.58, 1.0 if (limb_mask & ~ice_mask & 2) != 0 else -1.0)
	_release_held(held_parcel.global_transform, _parcel_throw_vel(power))


# ---------------------------------------------------------------------------
#  Бросок с замахом: держишь Q — шкала растёт, отпускаешь — летит.
#  Пунктир показывает, куда упадёт.
# ---------------------------------------------------------------------------
func _can_throw() -> bool:
	return not is_tied() and (snow.held_bot != null or held_friend != null or rolling_block != null or held_limb != null or (held_parcel != null and _carry_mode() == 1 and not _releasing))


func _throw_power(c: float) -> float:
	return lerpf(0.35, 1.4, clampf(c, 0.0, 1.0))


func _do_throw(power: float) -> void:
	if snow.held_bot != null:
		snow.throw_bot(power)
	elif held_limb != null and _repair_target == null:
		var side := 1.0 if suit.has_limb("arm_r") else -1.0
		play_throw_anim(1, 0.55, side)
		_drop_limb(_throw_aim_dir() * (3.0 + 6.5 * power) + Vector3.UP * (1.8 + 2.2 * power) + Vector3(velocity.x, 0.0, velocity.z) * 0.5)
	elif rolling_block:
		# разогнать глыбу и толкнуть — покатится дальше сама
		play_throw_anim(0, 0.5, 1.0)
		_roll_call(rolling_block, false, _throw_aim_dir() * (3.0 + 6.5 * power) + Vector3(velocity.x, 0.0, velocity.z) * 0.5)
	elif held_friend:
		_throw_friend(power)
	elif held_parcel != null and _carry_mode() == 1:
		_throw(power)
	_throw_land = Vector3.INF


## Куда бросаю: у человека — куда смотрит камера, у бота — куда смотрит сам
func _throw_aim_dir() -> Vector3:
	var fwd := -visual.global_basis.z
	var aim := -camera.global_basis.z if controlled else fwd
	aim.y = 0.0
	if aim.length() < 0.1:
		aim = fwd
		aim.y = 0.0
	return aim.normalized()


func _parcel_throw_vel(power: float) -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z) + _throw_aim_dir() * throw_speed * 1.25 * power \
		+ Vector3.UP * (1.8 + 2.2 * power)


func _friend_throw_vel(power: float) -> Vector3:
	return _throw_aim_dir() * 8.5 * power + Vector3.UP * (4.0 + 3.0 * power) + Vector3(velocity.x, 0.0, velocity.z) * 0.5


func _make_throw_aim() -> void:
	_throw_dots = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 26
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.06
	dot.radial_segments = 8
	dot.rings = 4
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.vertex_color_use_as_albedo = true
	dm.no_depth_test = true
	dot.material = dm
	mm.mesh = dot
	_throw_dots.multimesh = mm
	_throw_dots.top_level = true
	_throw_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_throw_dots.visible = false
	add_child(_throw_dots)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.52
	tm.rings = 28
	tm.ring_segments = 4
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.no_depth_test = true
	rm.albedo_color = Color(1.0, 0.85, 0.3, 0.85)
	tm.material = rm
	_throw_ring = MeshInstance3D.new()
	_throw_ring.mesh = tm
	_throw_ring.top_level = true
	_throw_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_throw_ring.visible = false
	add_child(_throw_ring)


## Пунктир полёта и метка, куда упадёт (видно только тому, кто бросает)
func _update_throw_aim() -> void:
	var show := _charge >= 0.0 and controlled and rolling_block == null
	_throw_dots.visible = show
	_throw_ring.visible = show
	if not show:
		return
	var pw := _throw_power(_charge)
	var from: Vector3
	var vel: Vector3
	var g_up := 9.8
	var g_down := 9.8
	if snow.held_bot != null:
		from = snow.hold_xform().origin
		vel = snow.bot_throw_vel(pw)
	elif held_friend:
		from = held_friend.global_position + Vector3.UP * 0.5
		vel = _friend_throw_vel(pw)
		g_up = 9.8 * rise_gravity_mult
		g_down = 9.8 * fall_gravity_mult
	elif held_limb != null:
		from = held_limb.global_position
		vel = _throw_aim_dir() * (4.0 + 8.0 * pw) + Vector3.UP * (2.0 + 2.5 * pw) + Vector3(velocity.x, 0.0, velocity.z) * 0.5
	else:
		from = held_parcel.global_position
		vel = _parcel_throw_vel(pw)
	# летим по шагам, пока не упрёмся в землю
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	if held_friend:
		ex.append((held_friend as CollisionObject3D).get_rid())
	if held_parcel:
		ex.append(held_parcel.get_rid())
	if held_limb:
		ex.append((held_limb as CollisionObject3D).get_rid())
	var pts: Array[Vector3] = [from]
	var q := from
	var v := vel
	var land := Vector3.INF
	for k in 60:
		var dt := 0.05
		v.y -= (g_up if v.y > 0.0 else g_down) * dt
		var nq := q + v * dt
		var rq := PhysicsRayQueryParameters3D.create(q, nq, 1)
		rq.exclude = ex
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			land = hit["position"]
			pts.append(land)
			break
		pts.append(nq)
		q = nq
		if q.y < global_position.y - 30.0:
			break
	_throw_land = land
	var mm := _throw_dots.multimesh
	var n := mm.instance_count
	var total := pts.size() - 1
	var flow := fmod(_time * 1.6, 1.0)
	var col := Color(0.35, 0.9, 1.0).lerp(Color(1.0, 0.55, 0.2), _charge)
	for i in n:
		var u := (float(i) + flow) / n
		var f := u * total
		var i0 := mini(int(f), total - 1)
		var pt: Vector3 = pts[i0].lerp(pts[i0 + 1], f - i0) if total > 0 else from
		var sc := lerpf(0.6, 1.15, u)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pt))
		mm.set_instance_color(i, Color(col.r, col.g, col.b, lerpf(0.3, 0.95, u)))
	if land != Vector3.INF:
		var pulse := 1.0 + sin(_time * 9.0) * 0.08
		_throw_ring.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(pulse, 1.0, pulse)), land + Vector3.UP * 0.05)
		(_throw_ring.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.85)
	else:
		_throw_ring.visible = false


func _fumble() -> void:
	var forward := -visual.global_basis.z
	var side := visual.global_basis.x * randf_range(-1.5, 1.5)
	var speed := Vector3(velocity.x, 0.0, velocity.z).length()
	held_parcel.take_damage(fumble_damage + speed * 1.5)
	_release_held(held_parcel.global_transform, velocity + forward * 1.5 + side + Vector3.UP * 2.5)


func _release_held(xform: Transform3D, vel: Vector3) -> void:
	if held_parcel == null:
		return
	_releasing = true
	_release_timer = 1.0
	_pickup_cooldown = 0.4
	instability = 0.0
	held_parcel.request_release(peer_id, xform, vel)


func _update_carry(delta: float, just_landed: bool, pre_move_velocity: Vector3) -> void:
	if held_parcel == null or _releasing:
		return
	var mode := _carry_mode()
	if mode == 2:
		instability = 0.0
		return

	var h_vel := Vector3(velocity.x, 0.0, velocity.z)
	var prev_h := Vector3(_prev_velocity.x, 0.0, _prev_velocity.z)
	var accel_vec := (h_vel - prev_h) / delta
	var speed_mult := carry_speed_mult if mode == 1 else heavy_speed_mult
	var carry_walk := walk_speed * speed_mult
	var carry_sprint := sprint_speed * speed_mult

	if is_sprinting and h_vel.length() > carry_walk * 0.9:
		instability += sprint_instability * delta
	var speed_over := clampf((prev_h.length() - carry_walk) / maxf(carry_sprint - carry_walk, 0.01), 0.0, 1.0)
	if _stagger_timer <= 0.0:
		instability += accel_vec.length() * speed_over * turn_instability * delta
	instability += _last_wind.length() * wind_instability * delta
	if just_landed:
		instability += maxf(0.0, -pre_move_velocity.y - safe_landing_speed) * landing_instability
	if not is_sprinting:
		var rec := stability_recovery * (1.0 if h_vel.length() < 0.5 else 0.6)
		instability = maxf(0.0, instability - rec * delta)

	if held_parcel.tandem and mode==3:
		instability=maxf(0.,instability-.25*delta)
	if instability >= 1.0:
		_fumble()
		return

	var target_offset := (-accel_vec * 0.012).limit_length(0.25)
	if _charge > 0.0:
		# замах: посылка уходит назад и вверх
		target_offset += (visual.global_basis.z * 0.26 + Vector3.UP * 0.22) * _charge
	_parcel_offset = _parcel_offset.lerp(target_offset, 10.0 * delta)
	_wobble_time += delta
	var w := instability * 0.4
	_carry_basis = Basis.from_euler(Vector3(
		sin(_wobble_time * 17.0) * w, 0.0, sin(_wobble_time * 13.0 + 1.3) * w))


# ---------------------------------------------------------------------------
#  Анимация (работает и для своего дрона, и для копий)
# ---------------------------------------------------------------------------

## Лёд подо мной вот-вот провалится (зовёт ice_river.gd у всех игроков)
func ice_warning(_center: Vector3) -> void:
	_ice_warn_t = 0.6
	if suit:
		suit.emote(SUIT.Mood.HURT, 1.2)


const HILL_LAYOUT := preload("res://scenes/world/snow_hill_layout.gd")


func tow_grip_frame() -> Transform3D:
	# FPView сглаживает положение visual между тиками, включая сетевых игроков.
	var center := visual.global_transform * (Vector3.UP * HILL_LAYOUT.HANG)
	return Transform3D(HILL_LAYOUT.hanger_basis(_hill_yaw, _hill_sw, _hill_roll), center)


var _hill_n := Vector3.UP
var _hill_yaw := 0.0
var _hill_sw := 0.0
var _hill_roll := 0.0
var _hill_ter: Node = null


## Шаг 139: Снежная гора — 50 бугель, 51 сноуборд (нос доски — +X тела), 52 кувырок
func _hill_visual(delta: float) -> void:
	var mp := int(snow.mpose)
	var raw_dir: Vector3 = snow.mpose_dir
	var raw_roll := clampf(raw_dir.y, -0.7, 0.7)
	var dirv := raw_dir
	dirv.y = 0.0
	if dirv.length() < 0.01:
		dirv = -visual.global_basis.z
	dirv = dirv.normalized()
	var target_yaw := atan2(-dirv.x, -dirv.z)
	if mp == 51:
		target_yaw += PI * 0.5
	_hill_yaw = target_yaw if is_local or mp == 50 else lerp_angle(_hill_yaw, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
	var n := Vector3.UP
	if mp == 51 and float(snow.mpose_k) < 0.5:
		if is_local and is_on_floor():
			n = get_floor_normal()
		else:
			if _hill_ter == null:
				_hill_ter = get_tree().get_first_node_in_group("terrain")
			if _hill_ter != null:
				var p := global_position
				var hx: float = _hill_ter.height_at(p.x + 0.7, p.z) - _hill_ter.height_at(p.x - 0.7, p.z)
				var hz: float = _hill_ter.height_at(p.x, p.z + 0.7) - _hill_ter.height_at(p.x, p.z - 0.7)
				n = Vector3(-hx, 1.4, -hz).normalized()
	_hill_n = _hill_n.lerp(n, clampf(delta * 6.0, 0.0, 1.0)).normalized()
	match mp:
		50:
			# вишу на перекладине: тело — 2-осевой маятник вокруг рук (mpose_k — продольный, raw_roll — боковой крен)
			var sw := float(snow.mpose_k)
			_hill_sw = sw if is_local else lerpf(_hill_sw, sw, clampf(delta * 8.0, 0.0, 1.0))
			_hill_roll = raw_roll if is_local else lerpf(_hill_roll, raw_roll, clampf(delta * 8.0, 0.0, 1.0))
			var rb := Basis(Vector3.UP, _hill_yaw) * Basis(Vector3.RIGHT, _hill_sw * 0.86) * Basis(Vector3.FORWARD, _hill_roll * 0.85)
			var c := Vector3.UP * HILL_LAYOUT.HANG
			visual.transform = Transform3D(rb, c - rb * c)
		51:
			var edge: float = (snow.mpose_pt as Vector3).x
			# от 1-го лица крен на канте мягче (камера в голове — иначе качает)
			var ek := 0.17 if fp_view else 0.3
			var b := Basis(Quaternion(Vector3.UP, _hill_n)) * Basis(Vector3.UP, _hill_yaw) * Basis(Vector3.RIGHT, -edge * ek)
			# доска под ногами — на снегу, а не в нём: тело чуть выше
			visual.transform = Transform3D(b, b.y.normalized() * 0.06)
		52:
			var ph := float(snow.mpose_k)
			var full := TAU * 2.0 + 1.45
			var th := full
			if ph < 1.1:
				var u := ph / 1.1
				th = full * (1.0 - (1.0 - u) * (1.0 - u))
			elif ph > 1.45:
				th = TAU * 2.0 + 1.45 * (1.0 - smoothstep(1.45, 1.9, ph))
			var lie := smoothstep(0.85, 1.1, ph) * (1.0 - smoothstep(1.45, 1.9, ph))
			var roll_k := 1.0 - smoothstep(1.45, 1.9, ph)
			var r := dirv.cross(Vector3.UP).normalized()
			var rb := Basis(r, -th)
			var c := Vector3(0.0, 0.85, 0.0)
			var off := Vector3(0.0, -0.22 * (1.0 - lie) * roll_k - 0.6 * lie, 0.0)
			visual.transform = Transform3D(rb * Basis(Vector3.UP, target_yaw), c - rb * c + off)


func _update_visual(delta: float, direction: Vector3, target_speed: float, just_landed: bool) -> void:
	_ice_warn_t = maxf(_ice_warn_t - delta, 0.0)
	_sit_k = move_toward(_sit_k, 1.0 if sitting else 0.0, delta / SIT_TIME)
	if sitting and _sit_k >= 1.0 and not _plopped:
		_plopped = true
		suit.sit_plop()
	if not belly and _belly_k <= 0.01 and not is_local:
		_belly_lead = null
	elif not is_local and belly:
		var hv3 := Vector3(velocity.x, 0.0, velocity.z)
		_belly_lead = _find_belly_lead(hv3.normalized() if hv3.length() > 0.3 else -visual.global_basis.z)
	_death_t = _death_t + delta if is_dead else 0.0
	_update_ripped()
	_act_visuals(delta)
	var on_floor := is_grounded()
	var h_speed := Vector3(velocity.x, 0.0, velocity.z).length()
	var has_input := direction.length() > 0.1
	var exhausted := _exhausted_timer > 0.0
	var running := is_sprinting and on_floor and h_speed > walk_speed * 0.8
	var in_water := is_swimming or is_diving

	_update_frost_visual(delta)
	for i in 2:
		if _wake_age[i]>=1.: continue
		_wake_age[i]=minf(1.,_wake_age[i]+delta*1.43)
		(_wakes[i].mesh.material as ShaderMaterial).set_shader_parameter("age",_wake_age[i])
		_wakes[i].visible=_wake_age[i]<1.

	if carried_by != null and is_instance_valid(carried_by):
		# лежу на поднятых руках друга: голова вправо от него, лицом в небо
		var h := carried_by
		var hb := Basis(Vector3.UP, h.visual.global_rotation.y)
		var y_axis := hb.x
		var z_axis := Vector3.DOWN
		var x_axis := y_axis.cross(z_axis)
		var center := h.global_position + Vector3.UP * (2.12 + sin(_time * 9.0) * 0.025)
		var t_up := Transform3D(Basis(x_axis, y_axis, z_axis), center - y_axis * 0.95)
		# шаг 124: меня раскручивают как молот — держат за щиколотки, лечу по кругу головой наружу, лицом вверх
		var hk: float = float(h.act_k) if int(h.act_mode) == 3 else 0.0
		_spun_k = move_toward(_spun_k, 1.0 if int(h.act_mode) == 3 else 0.0, delta * 5.0)
		if _spun_k > 0.001:
			var fw: Vector3 = -hb.z
			var yv := (fw + Vector3.UP * (0.02 + 0.3 * hk)).normalized()
			var zv := (Vector3.DOWN - yv * Vector3.DOWN.dot(yv)).normalized()
			var t_sp := Transform3D(Basis(yv.cross(zv), yv, zv), h.global_position + Vector3.UP * (1.12 + 0.15 * hk) + fw * 0.6)
			var sk := smoothstep(0.0, 1.0, _spun_k)
			t_up = Transform3D(Basis(t_up.basis.get_rotation_quaternion().slerp(t_sp.basis.get_rotation_quaternion(), sk)), t_up.origin.lerp(t_sp.origin, sk))
		visual.global_transform = t_up
	elif snow.pose_visual(delta):
		pass
	elif int(snow.mpose) >= 50 and int(snow.mpose) <= 52 and not is_dead:
		_hill_visual(delta)
	elif is_dead and not is_frozen and not in_water:
		if _crushed:
			var yaw_c := visual.rotation.y
			visual.rotation = Vector3(-1.42, yaw_c, 0.0)
			visual.position = Vector3(0.0, -0.25, 0.0)
			body.scale = body.scale.lerp(Vector3(1.62, 0.14, 1.62), clampf(delta * 24.0, 0.0, 1.0))
			return
		# смерть: трясёт, на колени, потом лицом в снег — с отскоком
		var dt := _death_t
		var pitch := 0.0
		if dt > SUIT.D_FALL:
			var u := clampf((dt - SUIT.D_FALL) / (SUIT.D_HIT - SUIT.D_FALL), 0.0, 1.0)
			pitch = 1.42 * u * u
			if dt > SUIT.D_HIT:
				var b := clampf((dt - SUIT.D_HIT) / 0.4, 0.0, 1.0)
				pitch = 1.42 - 0.13 * sin(b * PI) * (1.0 - b * 0.3)
		var yaw := visual.rotation.y
		var w := clampf(pitch / 1.42, 0.0, 1.0)
		visual.rotation = Vector3(-pitch, yaw, 0.0)
		visual.position = Vector3(0.0, 0.2 * w, 0.0)
	elif force_belly > 0.01 and not belly:
		# шаг 87: гора положила на живот (тащит верёвкой / держу сорвавшегося): нос — куда смотрю
		var kk3 := smoothstep(0.0, 1.0, force_belly)
		var yaw3 := visual.rotation.y
		var wob3 := sin(_time * 13.0) * 0.07 * clampf(force_belly_spd / 2.5, 0.0, 1.0) * kk3
		visual.rotation = Vector3(-1.38 * kk3 - 0.95 * force_dive, yaw3, wob3)
		visual.position = Basis(Vector3.UP, yaw3) * Vector3(0.0, 0.24 * kk3 - 0.5 * force_dive, 0.85 * kk3 - 0.3 * force_dive)
	elif belly or _belly_k > 0.01:
		# на пузе: лицом вниз, нос — по ходу, чуть покачивает; встаю — отжимаюсь
		_belly_k = move_toward(_belly_k, 1.0 if belly else 0.0, delta * (4.5 if belly else 2.4))
		var hv2 := Vector3(velocity.x, 0.0, velocity.z)
		var yaw2 := visual.rotation.y
		if belly and hv2.length() > 0.4:
			yaw2 = lerp_angle(yaw2, atan2(-hv2.x, -hv2.z), clampf(delta * 8.0, 0.0, 1.0))
		var kk := smoothstep(0.0, 1.0, _belly_k)
		var wob := sin(_time * 9.0) * 0.05 * clampf(hv2.length() / 6.0, 0.0, 1.0) * kk
		visual.rotation = Vector3(-1.38 * kk, yaw2, wob)
		# поворот — вокруг ступней, поэтому сдвигаю тело назад: середина корпуса над капсулой
		visual.position = Basis(Vector3.UP, yaw2) * Vector3(0.0, 0.24 * kk, 0.85 * kk)
	elif _tumble:
		# лечу в панике: корпус ровно, чуть откидывает назад к земле, покачивает
		var back := clampf(0.12 - velocity.y * 0.06, 0.05, 0.6)
		_flail_pitch = lerpf(_flail_pitch, back, clampf(delta * 5.0, 0.0, 1.0))
		visual.position = Vector3.ZERO
		visual.rotation = Vector3(_flail_pitch, visual.rotation.y, sin(_time * 7.0) * 0.14)
	elif _flop_t > 0.0:
		# плюхнулся на спину, полежал, встаю
		var fp := 1.0 - _flop_t / FLOP_TIME
		var lie := 1.45
		var pitch := 0.0
		if fp < 0.1:
			pitch = lerpf(_flail_pitch, lie, smoothstep(0.0, 1.0, fp / 0.1))
		elif fp < 0.58:
			var u := (fp - 0.1) / 0.48
			pitch = lie - 0.08 * absf(sin(u * PI * 3.0)) * (1.0 - u)
		else:
			pitch = lerpf(lie, 0.0, smoothstep(0.0, 1.0, (fp - 0.58) / 0.42))
		var wl := clampf(pitch / lie, 0.0, 1.0)
		var yaw := visual.rotation.y
		visual.rotation = Vector3(pitch, yaw, 0.0)
		visual.position = Basis(Vector3.UP, yaw) * Vector3(0.0, 0.17 * wl, -0.8 * wl)
	elif not is_frozen:
		if absf(visual.rotation.x) > 0.001 or absf(visual.rotation.z) > 0.001 or visual.position.length() > 0.001:
			visual.transform = Transform3D(Basis(Vector3.UP, visual.global_rotation.y), Vector3.ZERO)
		if gear.has("sled") and is_local:
			visual.rotation.y=rotate_toward(visual.rotation.y,camera_pivot.global_rotation.y,delta*2.35)
		elif emitter.firing and is_local:
			visual.rotation.y = lerp_angle(visual.rotation.y, camera_pivot.global_rotation.y, 1.0-exp(-26.0*delta))
		elif _brace and is_local:
			var cam_yaw := camera_pivot.global_rotation.y
			visual.rotation.y = lerp_angle(visual.rotation.y, cam_yaw, 18.0 * delta)
		elif _vis_mode == 3 and is_instance_valid(_vis_parcel):
			# несём вдвоём — смотрю на ящик, ногами иду куда надо (боком, задом)
			var tp := _vis_parcel.global_position - global_position
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-tp.x, -tp.z), 10.0 * delta)
		elif _towed_dir() != Vector3.ZERO and is_on_floor():
			# волокут на верёвке — разворачивает лицом к тянущему
			var td := _towed_dir()
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-td.x, -td.z), 8.0 * delta)
		elif fp_view and controlled and not sitting and act_mode == 0 and snow._dig_target == null:
			# от первого лица корпус всегда смотрит туда же, куда камера (ноги шагают в сторону движения)
			visual.rotation.y = lerp_angle(visual.rotation.y, camera_pivot.global_rotation.y, clampf(22.0 * delta, 0.0, 1.0))
		elif has_input:
			var target_yaw := atan2(-direction.x, -direction.z)
			visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, turn_speed * delta)

	var thrust_target := 0.3
	if not on_floor:
		thrust_target = 1.5
	if in_water:
		thrust_target = 0.0
	if running:
		thrust_target = 2.5
	_thruster_power = lerpf(_thruster_power, thrust_target, 10.0 * delta)
	sprint_trail.emitting = running
	steam.emitting = exhausted or is_dead or (_heat > 1.0 and frost > 0.5)

	# чужой дрон далеко от камеры — анимирую через кадр (вдали разницы не видно)
	_anim_skip_dt += delta
	var far_anim := false
	if not controlled:
		var cam := get_viewport().get_camera_3d()
		far_anim = cam != null and cam.global_position.distance_squared_to(global_position) > 28.0 * 28.0
	_anim_frame += 1
	if not far_anim or _anim_frame % 2 == 0 or just_landed:
		suit.animate(_anim_skip_dt, _suit_state(direction, target_speed, just_landed, has_input, running))
		_anim_skip_dt = 0.0
	visual.visible = not (_invuln_timer > 0.0 and fmod(_time, 0.2) < 0.07)


## Посылка в руках этого дрона и как её держат (у копий ищем по списку носильщиков)
func _update_vis_parcel(delta: float) -> void:
	if is_local:
		_vis_parcel = held_parcel
		_vis_mode = _carry_mode()
		return
	_vis_parcel_t -= delta
	if _vis_parcel_t > 0.0 and (_vis_parcel == null or is_instance_valid(_vis_parcel)):
		return
	_vis_parcel_t = 0.25
	_vis_parcel = null
	_vis_mode = 0
	if (_net_flags & F_CARRY) == 0:
		return
	for p in get_tree().get_nodes_in_group("parcel"):
		var pc := p as Parcel
		if pc and pc.holders.has(peer_id):
			_vis_parcel = pc
			if pc.required_carriers <= 1:
				_vis_mode = 1
			else:
				_vis_mode = 3 if pc.is_lifted() else 2
			return


## Всё, что нужно скафандру для анимации в этом кадре
func _suit_state(direction: Vector3, target_speed: float, just_landed: bool, has_input: bool, running: bool) -> Dictionary:
	_update_vis_parcel(get_physics_process_delta_time())
	var on_floor := is_grounded()
	var h_speed := Vector3(velocity.x, 0.0, velocity.z).length()
	var rink := is_local and on_floor and _floor_collider is Object and is_instance_valid(_floor_collider) \
		and (_floor_collider as Object).has_meta("skate")
	var icy := on_floor and surface_grip < 0.5 and not rink
	# на любом скользком льду едем «коньковым» шагом (как на катке), если ноги целы и не вмёрзли
	var can_skate := legs_count() >= 2 and not belly and not sitting \
		and held_friend == null and rolling_block == null and _repair_target == null and _rip_target == null
	var skating := rink or (icy and can_skate and (h_speed > 0.9 or (has_input and is_local)))
	if skating:
		icy = false
	var look_yaw := 0.0
	var look_pitch := 0.0
	if is_local:
		look_yaw = wrapf(camera_pivot.global_rotation.y - visual.global_rotation.y, -PI, PI)
		if absf(look_yaw) > 2.0 and snow.mpose != 50:
			look_yaw = 0.0          # камера спереди — смотрим вперёд, а не за спину
		look_pitch = camera_pivot.rotation.x + 0.3
	var stg := 0.0
	if _stagger_timer > 0.0:
		stg = clampf(_stagger_timer / maxf(_stagger_total, 0.01), 0.0, 1.0) * _stagger_strength
	var stick: Node3D = visual.get_node_or_null("HockeyStick") as Node3D
	var r_tied := tether_rope()
	var towed := _towed_dir()
	return {
		"vel": velocity,
		"on_floor": on_floor,
		"powder": snow.powder if on_floor and not skating and not snow.busy() else 0.0,
		"immersion": snow.immersion if on_floor and not skating and not snow.busy() else 0.,
		"step_fx": snow.step_fx,
		"running": running,
		"quiet": is_local and _held("quiet") and on_floor and not is_sprinting,
		"exhausted": _exhausted_timer > 0.0,
		"stagger": stg,
		"dead": is_dead,
		"downed": downed,
		"swim": is_swimming,
		"dive": is_diving,
		"rising": velocity.y > 0.2,
		"frozen": is_frozen,
		"ice_growth": _block_grow,
		"frost": clampf(frost / frost_full, 0.0, 1.0),
		"wind": _last_wind,
		"shake": clampf(_shake_anim / 0.45, 0.0, 1.0),
		"carry": _vis_mode,
		"parcel": _vis_parcel,
		"carry_basis": _carry_basis,
		"carry_offset": _parcel_offset,
		"stick": stick,
		"skating": skating,
		"slipping": icy and has_input and is_local,
		"sliding": icy and not has_input and h_speed > 2.5,
		"target_speed": target_speed,
		"sled": gear.has("sled"),
		"work": task_grips,
		"just_landed": just_landed,
		"land_speed": -_prev_velocity.y if is_local else -_net_prev_vy,
		"thrust": _thruster_power,
		"sit": 1.0 if (snow.buried or snow.swept or snow.capsule >= 0) else smoothstep(0.0, 1.0, _sit_k),
		"sitting": sitting or snow.buried or snow.swept or snow.capsule >= 0,
		"ride": snow.swept,
		"sit_fire": _heat > 1.0,
		"belly": maxf(_belly_k, force_belly),
		"belly_spd": force_belly_spd if force_belly > 0.5 else (Vector3(velocity.x, 0.0, velocity.z).length() if belly else 0.0),
		"belly_paddle": maxf(_paddle, force_paddle),
		"belly_lead": _belly_lead if _belly_lead != null and is_instance_valid(_belly_lead) else null,
		"belly_ice": surface_grip < 0.5,
		"firing": emitter.firing,
		"hp": clampf(health / max_health, 0.0, 1.0) if is_local else _net_hp,
		"look_yaw": look_yaw,
		"look_pitch": look_pitch,
		"stamina": clampf(stamina / stamina_max, 0.0, 1.0),
		"heat": _heat > 1.0,
		"wet": _wet_timer > 0.0,
		"rid": get_rid(),
		"weight": _vis_parcel.carry_weight() if _vis_parcel is Parcel else 2,
		"lift": held_friend if is_instance_valid(held_friend) else (snow if snow.holding_bot() else null),
		"carried": carried_by != null,
		"spin": act_k if act_mode == 3 else -1.0,
		"spun": _spun_k if carried_by != null else 0.0,
		"tumble": _tumble,
		"rescue_role": rescue_role,
		"rescue_t": rescue_t,
		"clasp": rescue_clasp() if rescue_role != 0 else Vector3.ZERO,
		"rope": rope.pose() if rope else {},
		"throw_charge": maxf(_charge, 0.0),
		"push_point": _push_point if _push_point != Vector3.ZERO else external_push,
		"balance": _ice_warn_t > 0.0,
		"repair": _repair_pose(),
		"rip": _rip_pose(),
		"ripped": ripped_info,
		"flop": (1.0 - _flop_t / FLOP_TIME) if _flop_t > 0.0 else -1.0,
		"death_t": _death_t if is_dead else -1.0,
		"carry_limb": held_limb if held_limb != null and is_instance_valid(held_limb) and act_mode != 1 else null,
		"carry_limb_end": held_limb.get("_end") if held_limb != null and is_instance_valid(held_limb) else Vector3(0, -0.7, 0),
		"carry_limb_kind": String(held_limb.kind) if held_limb != null and is_instance_valid(held_limb) else "",
		"plunge": _plunge_t > 0.0 and is_diving,
		"rope_grip": _rope_grip_dir(),
		"tied": r_tied != null,
		"tie_k": float(r_tied.get("tie_break")) if r_tied != null else _tie_prog,
		"tie_struggle": maxf(_tie_strg, float(r_tied.get("tie_struggle")) if r_tied != null else 0.0),
		"tie_pull": towed,
		"wave": is_bot and has_node("Brain") and bool(get_node("Brain").get("calling_help")),
		"self": self,
		"fp": fp_view and controlled,
		"dig": snow._dig_target != null,
		"climb": int(snow.climb) if snow else 0,
		"climb_moving": bool(snow._cl_moving or snow.mpose_moving) if snow else false,
		"tow_frame": tow_grip_frame() if snow and snow.mpose == 50 else Transform3D.IDENTITY,
		"mpose": int(snow.mpose) if snow else 0,
		"ice_axes": ice_axes,
		"probe": glacier_probe,
		"rope_hold": rope_hold,
		"mpose_k": float(snow.mpose_k) if snow else 0.0,
		"mpose_pt": snow.mpose_pt if snow else Vector3.ZERO,
		"mpose_dir": snow.mpose_dir if snow else Vector3.FORWARD,
		"fp_pitch": camera_pivot.rotation.x,
		"fp_yaw": camera_pivot.global_rotation.y,
	}


## Меня вытаскивают верёвкой-петлёй / тянут на верёвке
func _towed_dir() -> Vector3:
	if is_swimming or is_diving or is_frozen or rope == null:
		return Vector3.ZERO
	var r = rope.roped_by(self)
	if r == null:
		return Vector3.ZERO
	var to := Vector2(r.p.global_position.x - global_position.x, r.p.global_position.z - global_position.z)
	var taut: bool = r.mode == 2 and (r.pulling or to.length() > r.length - 0.25)
	if not taut:
		return Vector3.ZERO
	var g := Vector3(to.x, 0.0, to.y)
	return g.normalized() if g.length() > 0.05 else Vector3.ZERO


func _rope_grip_dir() -> Vector3:
	if rope == null:
		return Vector3.ZERO
	var r = rope.roped_by(self)
	if r == null or r.mode != 1:
		return Vector3.ZERO
	var d: Vector3 = (r.hand_point() - (global_position + Vector3.UP * 1.0))
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


## Лёд на дроне: корка, сосульки, отваливающиеся куски, глыба
func _update_frost_visual(delta: float) -> void:
	var vis := clampf(frost / frost_max, 0.0, 1.0)
	if is_frozen:
		vis = 1.0
	# корпус покрывается инеем мягче — главное видно по вмёрзшим рукам/ногам
	_frost_mat.set_shader_parameter("amount", (.58 - .25 * _block_grow) if is_frozen else vis * .58)

	# Сосульки отрастают по одной и покачиваются
	for i in _icicles.size():
		var info := _icicle_info[i]
		var length := info.y * clampf((vis - info.x) / 0.2, 0.0, 1.0)
		var ic := _icicles[i]
		ic.visible = length > 0.01
		if ic.visible:
			ic.scale = Vector3(1.0, length, 1.0)
			ic.position = _icicle_base[i] - Vector3(0, length * 0.5, 0)
			ic.rotation.z = sin(_time * 3.0 + i) * 0.06

	# При таянии и стряхивании лёд отваливается кусками
	var step := int(frost)
	if step < _last_frost_step and not is_swimming and not is_diving and not is_frozen:
		_chunks_fx.restart()
	_last_frost_step = step

	var in_water := is_swimming or is_diving
	_frost_sparkles.emitting = vis > 0.15 and not in_water and not is_frozen
	_drips.emitting = (is_swimming or (vis > 0.25 and _heat > 1.0) or _wet_timer > 0.0) and not is_diving
	_bubbles.emitting = is_diving and not is_frozen

	# Глыба: быстро нарастает, трясётся от ударов, трещины растут, катится
	if is_frozen != _vis_frozen:
		_vis_frozen = is_frozen
		_set_block_shape(is_frozen)
		if is_frozen:
			FIELD_SFX.nearby(self,global_position+Vector3.UP,"ice_lock",-7.,24.)
			_last_chip = 0.
			_thaw_sound = false
			_frozen_yaw = visual.rotation.y
			_ice_spin = Vector3.ZERO
			_roll_basis = Basis.IDENTITY
			_roll_last = global_position
	_block_grow = move_toward(_block_grow, 1.0 if is_frozen else 0.0, delta * 1.07)
	var show_ice := is_frozen and _block_grow > 0.01
	var inner_on := show_ice and fp_view and controlled and _ice_inner != null
	_ice_block.visible = show_ice and not inner_on
	if _ice_inner:
		_ice_inner.visible = inner_on
	if is_frozen:
		var dp := global_position - _roll_last
		_roll_last = global_position
		if not is_local:
			_roll_basis = _roll_basis.slerp(Basis(_net_roll),1.-exp(-delta*32.))
		elif dp.length_squared()<4. and delta>0.:
			if is_on_floor():
				var normal := get_floor_normal()
				var rolling := normal.cross(dp) / (ICE_RADIUS*delta)
				_ice_spin = _ice_spin.lerp(rolling,1.-exp(-delta*32.))
			elif is_diving:
				_ice_spin *= exp(-delta*3.)
			# Conserve angular momentum through short airborne sections.
			if _ice_spin.length_squared()>.00001:
				_roll_basis = (Basis(_ice_spin.normalized(),_ice_spin.length()*delta)*_roll_basis).orthonormalized()
		var c := Vector3(0.0, BLOCK_HEIGHT, 0.0)
		visual.transform = Transform3D(_roll_basis, c) * Transform3D(Basis(Vector3.UP, _frozen_yaw), -c)
	if show_ice:
		if _break_progress > _last_chip + .045 and _block_jolt > .66:
			FIELD_SFX.nearby(self,global_position+Vector3.UP,"ice_chip",-6.,18.)
			_last_chip = _break_progress
		if _heat > 1. and not _thaw_sound:
			FIELD_SFX.nearby(self,global_position+Vector3.UP,"thaw",-10.,9.)
			_thaw_sound = true
		_block_jolt = move_toward(_block_jolt, 0.0, delta * 4.0)
		var j := _block_jolt * 0.07
		var g := smoothstep(0.,1.,_block_grow)
		var jit := Vector3(0., BLOCK_HEIGHT, 0.) + Vector3(.3,.55,.18)*sin(_time*36.)*j
		var rot_b := _roll_basis * Basis(Vector3.UP, 0.4)
		var crush_v := 1.0 - clampf(health / max_health, 0.0, 1.0) if is_diving else 0.0
		if _ice_block.visible:
			_ice_block.transform = Transform3D(rot_b, jit)
			_block_mat.set_shader_parameter("grow",g)
			_block_mat.set_shader_parameter("cracks", _break_progress)
			_block_mat.set_shader_parameter("crush", crush_v)
		if inner_on:
			_ice_inner.transform = Transform3D(rot_b, jit)
			_inner_mat.set_shader_parameter("grow", g)
			_inner_mat.set_shader_parameter("cracks", _break_progress)
			_inner_mat.set_shader_parameter("crush", crush_v)


# ---------------------------------------------------------------------------
#  Интерфейс (только свой дрон)
# ---------------------------------------------------------------------------

func _update_hud() -> void:
	if not controlled:
		return
	_update_death_screen()
	_update_meter()
	_update_visor()
	var mode := _carry_mode()
	if _frost_row:
		_frost_row.visible = frost > 0.05 or is_frozen
		if _frost_mark:
			_frost_mark.visible = not is_frozen
		if is_frozen:
			_frost_caption.text = "Лёд трескается"
			_frost_bar.value = _break_progress
			_frost_bar.modulate = Color(1.0, 1.0, 1.0)
		else:
			_frost_caption.text = "Высотный мороз" if _alpine_cold>0. else "Обледенение"
			var fv := clampf(frost / frost_max, 0.0, 1.0)
			_frost_bar.value = fv
			var col := Color(0.6, 0.85, 1.0)
			if doomed:
				col = Color(1.0, 0.45, 0.35)
			if fv > 0.75 or doomed:   # вот-вот вмёрзнет — полоска мигает
				col = col.lerp(Color(1, 1, 1), (sin(_time * 14.0) + 1.0) * 0.5)
			_frost_bar.modulate = col
	parcel_label.visible = held_parcel != null and not is_diving and not is_frozen
	stability_row.visible = parcel_label.visible and mode != 2 and not is_swimming
	if parcel_label.visible:
		if held_parcel.tandem:
			parcel_label.text="Полюс-1    Корпус %d%%    Нагрев %d%%"%[roundi(held_parcel.get_condition()*100),roundi(held_parcel.get("heat")*100)]
		else:
			parcel_label.text = "%s — %d кр" % [held_parcel.display_name, held_parcel.price]
	if stability_row.visible:
		stability_row.visible = mode != 2
		var s := 1.0 - instability
		stability_bar.value = s
		var col := Color(1, 0.3, 0.25).lerp(Color(0.45, 1, 0.5), s)
		if s < 0.3:
			col = col.lerp(Color.WHITE, (sin(_time * 20.0) + 1.0) * 0.25)
		stability_bar.modulate = col

	var exhausted := _exhausted_timer > 0.0
	stamina_row.visible = exhausted or is_sprinting or stamina < stamina_max - 0.5
	stamina_bar.value = stamina / stamina_max
	if exhausted:
		stamina_caption.text = "Выдохся!"
		stamina_bar.modulate = Color(1, 0.35, 0.3)
	else:
		stamina_caption.text = "Выносливость"
		stamina_bar.modulate = Color(1, 0.85, 0.35)

	var hp := health / max_health
	health_bar.value = hp
	health_bar.modulate = Color(1, 0.3, 0.25).lerp(Color(0.45, 1, 0.5), hp)
	damage_flash.color.a = move_toward(damage_flash.color.a, 0.0, get_physics_process_delta_time() * 0.8)
	death_label.visible = is_dead


## Сломан: экран выцветает в серое с помехами, надпись проявляется, мерцая
func _update_death_screen() -> void:
	if _death_fx == null:
		return
	var k := clampf(_death_t / 2.6, 0.0, 1.0) if is_dead else 0.0
	_death_fx.visible = k > 0.001
	if _death_fx.visible:
		_death_mat.set_shader_parameter("amount", k)
	var la := smoothstep(SUIT.D_HIT - 0.2, SUIT.D_HIT + 0.6, _death_t) if is_dead else 0.0
	if la > 0.0 and la < 1.0 and randf() < 0.3:
		la *= 0.35
	death_label.modulate.a = la


## Стекло визора: иней с краёв (обледенение), капли после воды, всплеск при падении
func _update_visor() -> void:
	if _visor_mat == null:
		return
	var dt := get_physics_process_delta_time()
	var fr := 1.0 if is_frozen else clampf(frost / frost_max, 0.0, 1.0)
	if is_swimming or is_diving:
		_visor_wet = 1.0
	else:
		_visor_wet = move_toward(_visor_wet, 0.0, dt / 9.0)
	if _plunge_t > 0.5:
		_visor_splash = 1.0
	_visor_splash = move_toward(_visor_splash, 0.0, dt * 1.8)
	_freeze_flash = move_toward(_freeze_flash, 0.0, dt * 1.45)
	var vs := get_viewport().get_visible_rect().size
	_visor_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	_visor_mat.set_shader_parameter("frost", fr)
	_visor_mat.set_shader_parameter("wet", _visor_wet if not is_diving else 0.0)
	_visor_mat.set_shader_parameter("splash", _visor_splash)
	var fv_ice := clampf(_block_grow, 0.0, 1.0) if (is_frozen and fp_view) else 0.0
	_visor_mat.set_shader_parameter("frozen", fv_ice)
	_visor_mat.set_shader_parameter("jolt", clampf(_block_jolt, 0.0, 1.0))
	_visor_mat.set_shader_parameter("freeze_flash", _freeze_flash if (is_frozen and fp_view) else 0.0)
	_visor.visible = fr > 0.01 or fv_ice > 0.01 or _freeze_flash > 0.01 or _visor_wet > 0.01 or _visor_splash > 0.01


## Шкала силы: замах Q или раскрутка лассо
func _update_meter() -> void:
	if throw_meter == null:
		return
	if _charge >= 0.0:
		throw_meter.value = maxf(_charge, 0.02)
		throw_meter.distance = Vector2(_throw_land.x - global_position.x, _throw_land.z - global_position.z).length() if _throw_land != Vector3.INF else 0.0
		throw_meter.caption = "Сила броска — отпусти Q" if held_parcel == null else "Сила броска — отпусти Q"
	elif rope and rope.state == ROPE.S.SWING:
		throw_meter.value = maxf(rope.charge(), 0.02)
		throw_meter.distance = rope.range_now()
		throw_meter.caption = "Дальность броска крюка — отпусти ЛКМ"
	else:
		throw_meter.value = 0.0


# ---------------------------------------------------------------------------
#  Инвентарь
# ---------------------------------------------------------------------------
func has_item(id: String) -> bool:
	return items.has(id)


## Кто-то привязал меня верёвкой (или отвязал: owner == null)
func on_roped(owner: Node, rope_mode: int) -> void:
	if owner == null:
		_tie_prog = 0.0
		_tie_strg = 0.0
		_tie_rope = null
		if is_bot and has_node("Brain"):
			get_node("Brain").call("on_roped", null, rope_mode)
		return
	if rope_mode == ROPE.M.RESCUE:
		suit.emote(SUIT.Mood.HAPPY, 2.0)
	elif rope_mode == ROPE.M.TETHER:
		_tie_prog = 0.0
		_tie_strg = 0.5
		suit.emote(SUIT.Mood.HURT, 1.5)
	if is_bot and has_node("Brain"):
		get_node("Brain").call("on_roped", owner, rope_mode)


## Верёвка, которой я связан на суше (M.TETHER), или null
func tether_rope() -> Node:
	if rope == null or is_frozen or is_swimming or is_diving or is_dead:
		return null
	var r = rope.roped_by(self)
	if r != null and int(r.state) == ROPE.S.ATTACHED and int(r.mode) == ROPE.M.TETHER:
		return r
	return null


func is_tied() -> bool:
	return tether_rope() != null


func _tied_buddy_near(max_d: float) -> Node3D:
	for d in get_tree().get_nodes_in_group("player"):
		if d != self and d.has_method("is_tied") and d.is_tied():
			var dist := Vector2((d as Node3D).global_position.x - global_position.x, (d as Node3D).global_position.z - global_position.z).length()
			if dist < max_d and absf((d as Node3D).global_position.y - global_position.y) < 1.8:
				return d
	return null


## Отвязать друга: E — когда подошёл вплотную (< 2.8 м), Q — когда тащишь верёвку или стоишь рядом
func _try_untie_friend(need_close: bool) -> bool:
	if rope and rope.state == ROPE.S.ATTACHED and rope.mode == ROPE.M.TETHER and is_instance_valid(rope.target):
		var d := Vector2(rope.target.global_position.x - global_position.x, rope.target.global_position.z - global_position.z).length()
		if not need_close or d < 2.8:
			rope._detach(-1)
			suit.reach()
			return true
	var bud := _tied_buddy_near(2.6)
	if bud != null:
		var r = bud.tether_rope()
		if r != null and r.has_method("break_free"):
			if r.p.is_local:
				r._detach(-1)
			else:
				r.send_escape(1.0, 1.0)
			suit.reach()
			return true
	return false


func on_tie_broken(_by: Node) -> void:
	_tie_prog = 0.0
	_tie_strg = 0.0
	_tie_rope = null
	if suit:
		suit.jolt(0.45)
		suit.emote(SUIT.Mood.HAPPY, 1.8)
	if is_local:
		velocity += Vector3.UP * 2.2
		_shake = maxf(_shake, 0.28)


## Вырываюсь из верёвки: 2 руки — ~3.2 с, 1 рука — ~16 с, 0 рук — невозможно
func _tied_process(delta: float) -> void:
	var r := tether_rope()
	if r == null:
		_tie_prog = 0.0
		_tie_strg = 0.0
		_tie_rope = null
		return
	if _tie_rope != r:
		_tie_rope = r
		_tie_prog = float(r.get("tie_break"))
		_tie_tap_cd = 0.0
	var arms := arms_count()
	_tie_tap_cd = maxf(_tie_tap_cd - delta, 0.0)
	var pressing := false
	var taps := 0
	if _ai_driven():
		# Бот-курьер пытается вырваться сам: 2 руки — быстро (~3.4с), 1 рука — долго (~16с), 0 рук — никак
		pressing = true
	else:
		for a in BREAK_KEYS:
			if _just(a):
				taps += 1
			if _held(a):
				pressing = true
		if _held("interact") or _held("rip") or _held("use_item"):
			pressing = true
		if _just("interact") or _just("rip"):
			taps += 1
	if taps > 0:
		_tie_tap_cd = 0.28
	var active := pressing or _tie_tap_cd > 0.0
	_tie_strg = move_toward(_tie_strg, 1.0 if active else 0.15, delta * (6.0 if active else 2.5))
	if arms == 0:
		_tie_prog = 0.0
		r.call("send_escape", 0.0, _tie_strg)
		return
	if active:
		var rate := (1.0 / 3.2) if arms >= 2 else (1.0 / 16.0)
		var burst := (0.045 if arms >= 2 else 0.009) * float(taps)
		_tie_prog = clampf(_tie_prog + rate * delta + burst, 0.0, 1.0)
	r.call("send_escape", _tie_prog, _tie_strg)


func play_club_swing(combo := 0) -> void:
	if suit:
		suit.club_swing(combo)
	if is_local and _online():
		_rpc_club_swing.rpc(combo)


@rpc("authority", "call_remote", "unreliable")
func _rpc_club_swing(combo: int) -> void:
	if suit:
		suit.club_swing(combo)


func play_throw_anim(kind := 0, dur := 0.55, side := 1.0) -> void:
	if suit:
		suit.throw_anim(kind, dur, side)
	if is_local and _online():
		_rpc_throw_anim.rpc(kind, dur, side)


@rpc("authority", "call_remote", "unreliable")
func _rpc_throw_anim(kind: int, dur: float, side: float) -> void:
	if suit:
		suit.throw_anim(kind, dur, side)


# ---------------------------------------------------------------------------
#  Друг над головой: поднять (E), кинуть (Q), поставить (E).
#  Поднятый может вырваться — жми Пробел/WASD.
# ---------------------------------------------------------------------------
func _friend_in_front(max_dist: float) -> Node3D:
	var fwd := -visual.global_basis.z
	var best: Node3D = null
	var best_d := max_dist
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or d.on_shift or d.gear.has("sled") or d.is_dead or d.is_frozen or d.is_swimming or d.is_diving:
			continue
		if d.carried_by != null or d.held_friend != null or d.rescue_role != 0 or d.is_carrying():
			continue
		var to: Vector3 = (d as Node3D).global_position - global_position
		var dist := Vector2(to.x, to.z).length()
		if dist < best_d and absf(to.y) < 1.0 and fwd.dot(Vector3(to.x, 0, to.z).normalized()) > 0.1:
			best_d = dist
			best = d
	return best


func _try_lift_friend() -> bool:
	if held_parcel != null or held_friend != null or not is_on_floor() or _stagger_timer > 0.0:
		return false
	if arms_count() < 2 or legs_count() < 2 or held_limb != null:
		return false              # нужны обе руки и обе ноги
	var f := _friend_in_front(1.9)
	if f == null:
		return false
	_lift_call(f, true, Vector3.ZERO)
	return true


## Шаг 85: руки заняты (посылка, деталь/рука, ледорубы, друг), а рядом другой предмет — бросаю своё и беру его
func _try_swap() -> bool:
	if is_bot or is_dead or arms_count() == 0:
		return false
	var busy := held_parcel != null or held_limb != null or held_friend != null or ice_axes
	if not busy:
		return false
	var me_p := global_position
	var kind := ""
	var obj: Object = null
	var bd := INF
	var p := _find_nearest_parcel()
	if p != null and p != held_parcel and (arms_count() >= 2 or _one_hand_ok(p)):
		bd = me_p.distance_to(p.global_position)
		kind = "parcel"
		obj = p
	var l := _limb_near(1.7)
	if l != null and l != held_limb and me_p.distance_to(l.global_position) < bd:
		bd = me_p.distance_to(l.global_position)
		kind = "limb"
		obj = l
	var sp = get_tree().get_first_node_in_group("mountain")
	sp = sp.get("spires") if sp != null else null
	if sp != null and not ice_axes:
		var da: float = sp.axes_spot(self)
		if da < bd:
			bd = da
			kind = "axes"
			obj = null
	if arms_count() >= 2 and legs_count() >= 2 and is_on_floor():
		var f := _friend_in_front(1.9)
		if f != null and f != held_friend and me_p.distance_to(f.global_position) < bd:
			kind = "friend"
			obj = f
	if kind == "":
		return false
	# бросаю своё
	if held_parcel:
		_put_down()
	if held_limb:
		_drop_limb(Vector3(velocity.x, 0.5, velocity.z))
	if held_friend:
		_put_friend_down()
	if ice_axes and sp != null:
		sp.drop_axes(self)
	_swap_kind = kind
	_swap_obj = obj
	_swap_t = 1.5
	return true


## Шаг 142: положить ледорубы перед собой (лежат парой — поднять E)
func _drop_axes() -> bool:
	var mt = get_tree().get_first_node_in_group("mountain")
	var sp = mt.get("spires") if mt != null else null
	if sp == null or snow.busy():
		return false
	sp.drop_axes(self)
	suit.reach()
	return true


## Шаг 85: как только руки свободны — беру то, ради чего бросил своё
func _swap_tick(delta: float) -> void:
	if _swap_t <= 0.0:
		return
	_swap_t -= delta
	if held_parcel != null or held_limb != null or held_friend != null or ice_axes or is_dead:
		return
	var kind := _swap_kind
	var obj := _swap_obj
	_swap_t = 0.0
	_swap_kind = ""
	_swap_obj = null
	match kind:
		"parcel":
			if is_instance_valid(obj) and (obj as Parcel).can_be_grabbed_by(peer_id):
				_pickup_cooldown = 0.0
				_releasing = false
				grab_parcel(obj as Parcel)
		"limb":
			if is_instance_valid(obj):
				suit.reach()
				_limb_manager().pick(obj as Node3D, peer_id)
		"axes":
			var mt = get_tree().get_first_node_in_group("mountain")
			var sp = mt.get("spires") if mt != null else null
			if sp != null:
				sp.take_axes(self)
		"friend":
			if is_instance_valid(obj) and is_on_floor():
				_lift_call(obj as Node3D, true, Vector3.ZERO)


func _put_friend_down() -> void:
	if held_friend:
		suit.reach()
		_lift_call(held_friend, false, Vector3.ZERO)


func _throw_friend(power := 1.0) -> void:
	if held_friend == null:
		return
	var aim := _throw_aim_dir()
	visual.rotation.y = atan2(-aim.x, -aim.z)
	var vel := _friend_throw_vel(power)
	_noise_burst += 0.6
	if _charge > 0.55 and not _ai_driven():
		# раскрутил сильно — после броска самого ведёт (закружилась голова)
		_stagger_timer = 0.25 + 0.4 * _charge
		_stagger_total = _stagger_timer
		_stagger_strength = 0.5
	_lift_call(held_friend, false, vel)


## Поднять/отпустить/кинуть — у всех игроков сразу (боты — только у хоста, без сети)
func _lift_call(friend: Node3D, on: bool, vel: Vector3) -> void:
	if is_bot or friend.get("is_bot") or not (Network.in_game and Network.is_online()):
		_rpc_lift(int(friend.peer_id), on, vel)
	else:
		_rpc_lift.rpc(int(friend.peer_id), on, vel)


@rpc("any_peer", "call_local", "reliable")
func _rpc_lift(friend_id: int, on: bool, vel: Vector3) -> void:
	var sender:=multiplayer.get_remote_sender_id()
	# The carried player can also release themselves by struggling.
	if sender!=0 and sender!=peer_id and (on or sender!=friend_id): return
	var f = Network.find_player(friend_id)
	if f == null:
		return
	if on:
		if f==self or held_friend != null or f.carried_by != null or f.on_shift or on_shift or f.gear.has("sled"):
			return
		held_friend = f
		f.carried_by = self
		f._struggle = 0
		f._held_t = 0.0
		add_collision_exception_with(f)
		f.add_collision_exception_with(self)
		suit.emote(SUIT.Mood.HAPPY, 1.5)
		f.suit.emote(SUIT.Mood.HURT, 0.8)
		if f.is_bot and f.has_node("Brain"):
			f.get_node("Brain").call("on_lifted", self)
	else:
		if held_friend == f:
			held_friend = null
		if f.carried_by == self:
			f.carried_by = null
			if vel != Vector3.ZERO:
				suit.throw_anim()
			if f.is_local:
				f._after_lift(self, vel)
			if depots and vel == Vector3.ZERO:
				depots.dropped(self,f)
		var me := self
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_instance_valid(me) and is_instance_valid(f):
				me.remove_collision_exception_with(f)
				f.remove_collision_exception_with(me))


## Меня отпустили: поставили перед собой или бросили
func _after_lift(holder: Node3D, vel: Vector3) -> void:
	var yaw: float = holder.visual.global_rotation.y + PI
	visual.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	if vel != Vector3.ZERO:
		velocity = vel
		_tumble = true
		_throw_speed = vel.length()
		_flail_pitch = 0.0
		_soft_landing = true
		_was_on_floor = false
		_coyote_timer = 0.0
		suit.emote(SUIT.Mood.PANIC, 3.0)
	else:
		var fwd: Vector3 = -holder.visual.global_basis.z
		global_position = holder.global_position + fwd * 1.1 + Vector3.UP * 0.4
		velocity = Vector3.ZERO


## Меня держат над головой: еду вместе с держащим, можно вырваться
func _carried_process(delta: float) -> void:
	var h := carried_by
	if not is_instance_valid(h) or bool(h.get("is_dead")):
		carried_by = null
		_after_lift(self if not is_instance_valid(h) else h, Vector3.UP * 2.0)
		return
	_held_t += delta
	_flop_t = 0.0
	velocity = h.velocity
	global_position = h.global_position + Vector3.UP * 1.95
	for a in BREAK_KEYS:
		if _just(a):
			_struggle += 1
			_noise_burst += 0.1
	if is_bot and _held_t > 8.0:
		_struggle = 99
	if _struggle >= 10:
		var back: Vector3 = h.visual.global_basis.z
		h._lift_call(self, false, back * 2.5 + Vector3.UP * 4.0)
		return
	_update_noise(delta, false)
	_update_visual(delta, Vector3.ZERO, 0.0, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


# ---------------------------------------------------------------------------
#  Вытащить друга из полыньи рукой: подойди к краю, друг на поверхности рядом — E.
#  Спасатель встаёт на колено и тянет за руку, друг выползает на лёд рядом с ним.
# ---------------------------------------------------------------------------
const RESCUE_TIME := 1.8

func _find_rescue_target() -> Node3D:
	if not is_on_floor() or held_parcel != null or held_friend != null or _lake == null:
		return null
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or not d.is_swimming or d.rescue_role != 0 or d.carried_by != null:
			continue
		var to: Vector3 = (d as Node3D).global_position - global_position
		if Vector2(to.x, to.z).length() < 5.0:
			return d
	return null


func _try_hand_rescue() -> bool:
	if arms_count() == 0 or held_limb != null:
		return false
	var s := _find_rescue_target()
	if s == null:
		return false
	var to := s.global_position - global_position
	to.y = 0.0
	var dir := to.normalized()
	# встаём на колено у самого края (на льду)
	var kneel := global_position
	for k in 16:
		var next := kneel + dir * 0.15
		if _lake.is_hole(next.x, next.z, 0.35):
			break
		kneel = next
	kneel.y = global_position.y
	var side := Vector3(-dir.z, 0.0, dir.x)
	var land := kneel + side * 1.0
	if _lake.is_hole(land.x, land.z, 0.2):
		land = kneel - side * 1.0
		if _lake.is_hole(land.x, land.z, 0.2):
			land = kneel - dir * 1.1
	land.y = global_position.y + 0.1
	if is_bot or s.is_bot or not (Network.in_game and Network.is_online()):
		_rpc_hand_rescue(int(s.peer_id), kneel, land)
	else:
		_rpc_hand_rescue.rpc(int(s.peer_id), kneel, land)
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_hand_rescue(swimmer_id: int, kneel: Vector3, land: Vector3) -> void:
	var s = Network.find_player(swimmer_id)
	if s == null:
		return
	rescue_role = 1
	rescue_t = 0.0
	rescue_partner = s
	_rescue_kneel = kneel
	_rescue_land = land
	s.rescue_role = 2
	s.rescue_t = 0.0
	s.rescue_partner = self
	s._rescue_kneel = kneel
	s._rescue_land = land
	s._rescue_from = s.global_position
	suit.emote(SUIT.Mood.NORMAL, 0.1)


func _rescuer_process(delta: float) -> void:
	rescue_t += delta
	velocity = Vector3.ZERO
	global_position = global_position.lerp(_rescue_kneel, clampf(delta * 8.0, 0.0, 1.0))
	if is_instance_valid(rescue_partner):
		var to := rescue_partner.global_position - global_position
		if Vector2(to.x, to.z).length() > 0.2:
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-to.x, -to.z), clampf(delta * 10.0, 0.0, 1.0))
	if rescue_t >= RESCUE_TIME or not is_instance_valid(rescue_partner):
		rescue_role = 0
		rescue_partner = null
	_update_noise(delta, false)
	_update_visual(delta, Vector3.ZERO, 0.0, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


## Где сомкнутся руки (над головой спасаемого, к спасателю)
func rescue_clasp() -> Vector3:
	var s: Node3D = self if rescue_role == 2 else rescue_partner
	var r: Node3D = rescue_partner if rescue_role == 2 else self
	if not is_instance_valid(s) or not is_instance_valid(r):
		return global_position + Vector3.UP * 1.5
	var to := r.global_position - s.global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	return s.global_position + Vector3.UP * 1.62 + dir * 0.32


func _rescued_process(delta: float) -> void:
	rescue_t += delta
	velocity = Vector3.ZERO
	var to_k := _rescue_kneel - _rescue_from
	to_k.y = 0.0
	var dir := to_k.normalized() if to_k.length() > 0.01 else Vector3.FORWARD
	# сначала подплываю к краю, к руке спасателя
	var near := _rescue_kneel - dir * 1.05
	near.y = _rescue_from.y
	if rescue_t < 0.5:
		global_position = global_position.lerp(near, clampf(delta * 7.0, 0.0, 1.0))
	elif rescue_t < 1.3:
		var u := (rescue_t - 0.5) / 0.8
		var e := u * u * (3.0 - 2.0 * u)
		global_position = near.lerp(_rescue_land, e) + Vector3.UP * sin(u * PI) * 0.75
		if u > 0.1 and (is_swimming or is_diving):
			_splash_fx.global_position = global_position + Vector3.UP * 0.6
			_splash_fx.restart()
			_leave_water_state()
	else:
		if is_swimming or is_diving:
			_leave_water_state()
		global_position = global_position.lerp(_rescue_land, clampf(delta * 12.0, 0.0, 1.0))
	if is_instance_valid(rescue_partner):
		var to := rescue_partner.global_position - global_position
		if Vector2(to.x, to.z).length() > 0.2:
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-to.x, -to.z), clampf(delta * 10.0, 0.0, 1.0))
	if rescue_t >= RESCUE_TIME:
		rescue_role = 0
		rescue_partner = null
		_was_on_floor = false
		suit.emote(SUIT.Mood.HAPPY, 2.0)
	_update_noise(delta, false)
	_update_visual(delta, Vector3.ZERO, 0.0, false)
	_update_camera(delta)
	_update_hud()
	_prev_velocity = velocity
	_send_state(delta)


## Центр ближайшей полыньи (для спасения подо льдом)
func _nearest_hole() -> Vector3:
	if _lake == null:
		return Vector3.INF
	var best := Vector3.INF
	var bd := 60.0
	for c in _lake.get("circles"):
		var cv: Vector3 = c
		var d := Vector2(cv.x - global_position.x, cv.y - global_position.z).length()
		if d < bd:
			bd = d
			best = Vector3(cv.x, global_position.y, cv.y)
	# широкие разводья-прямоугольники: ближайшая точка внутри (с отступом от края)
	for r in _lake.get("rects"):
		var rv: Vector4 = r
		var qx := clampf(global_position.x, rv.x + 1.5, rv.y - 1.5)
		var qz := clampf(global_position.z, rv.z + 1.5, rv.w - 1.5)
		var d2 := Vector2(qx - global_position.x, qz - global_position.z).length()
		if d2 < bd:
			bd = d2
			best = Vector3(qx, global_position.y, qz)
	return best


## Перенести (инструменты проверки): выйти из воды, отпустить всё
func teleport_to(pos: Vector3) -> void:
	if is_swimming or is_diving:
		_leave_water_state()
	if is_frozen:
		is_frozen = false
		_ice_block.visible = false
		if _ice_inner:
			_ice_inner.visible = false
		_set_block_shape(false)
	doomed = false
	_end_rolls()
	if held_friend:
		_lift_call(held_friend, false, Vector3.ZERO)
	if held_parcel:
		_release_held(held_parcel.global_transform, Vector3.ZERO)
	rescue_role = 0
	snow.reset()
	frost = 0.0
	_freeze_flash = 0.0
	_wet_timer = 0.0
	velocity = Vector3.ZERO
	global_position = pos
	_was_on_floor = false


# ---------------------------------------------------------------------------
#  Руки и ноги: отлетают от сильных ударов, друг может оторвать (держать F)
#  и прикрутить обратно (поднять деталь E, подойти, держать E). Детали после
#  поломки корпуса не возвращаются — нужен друг или бот.
# ---------------------------------------------------------------------------
static func _limb_bit(kind: String) -> int:
	return 1 << SUIT.LIMBS.find(kind)


func has_limb(kind: String) -> bool:
	return (limb_mask & _limb_bit(kind)) != 0


## Сколько рук/ног работает (на месте и не вмёрзли)
func can_swing(hand: int) -> bool:
	return (limb_mask & ~ice_mask & (1 << hand)) != 0


func solo_step(hand: int) -> bool:
	return arms_count() == 1 and can_swing(hand) and legs_count() > 0 and (_held("move_forward") or _ai_driven())


func arms_count() -> int:
	var w := limb_mask & ~ice_mask
	return int((w & 1) != 0) + int((w & 2) != 0)


func legs_count() -> int:
	var w := limb_mask & ~ice_mask
	return int((w & 4) != 0) + int((w & 8) != 0)


## Одна нога вмёрзла, вторая живая — волоку ледяную
func dragging_leg() -> bool:
	return legs_count() == 1 and (limb_mask & 12) == 12


static func limb_name(kind: String, acc := false) -> String:
	match kind:
		"arm_l":
			return "левую руку" if acc else "левая рука"
		"arm_r":
			return "правую руку" if acc else "правая рука"
		"leg_l":
			return "левую ногу" if acc else "левая нога"
	return "правую ногу" if acc else "правая нога"


## Ctrl: на бегу — плюх на пузо и скольжу; стоя (короткое нажатие) — сесть / встать;
## держать на ходу — тихий шаг (как раньше)
func _sit_belly_input(delta: float) -> void:
	_getup_t = maxf(_getup_t - delta, 0.0)
	var on_floor := is_on_floor()
	var hs := Vector3(velocity.x, 0.0, velocity.z).length()
	var moving_input := _move_vec().length() > 0.1
	if _just("quiet"):
		_quiet_t = 0.0
		_quiet_moved = false
		if belly:
			_belly_end()
		elif (is_sprinting or hs > 5.0) and on_floor and _can_belly():
			_belly_start()
			_quiet_t = 99.0
	if _held("quiet"):
		_quiet_t += delta
		if moving_input:
			_quiet_moved = true
	if _released("quiet") and _quiet_t < 0.3 and not _quiet_moved:
		if sitting:
			_stand_up()
		elif on_floor and hs < 1.2 and _can_sit():
			_sit_down()
	if sitting:
		_sit_t += delta
		if (moving_input or _just("jump")) and _sit_t > 0.3:
			_stand_up()
		elif held_parcel != null or held_friend != null or carried_by != null or is_swimming or is_diving \
				or is_frozen or not on_floor and _sit_t > 0.8:
			_stand_up()
	if belly:
		_belly_t += delta
		if _just("jump") and _belly_t > 0.3:
			_belly_end()
		elif is_swimming or is_diving or is_frozen or carried_by != null or held_friend != null:
			_belly_end()


func _can_sit() -> bool:
	return held_parcel == null and held_friend == null and held_limb == null and rolling_block == null \
		and carried_by == null and not is_frozen and not is_swimming and not is_diving and not downed \
		and (rope == null or rope.state == ROPE.S.NONE) and _repair_target == null and _rip_target == null \
		and legs_count() > 0


func _can_belly() -> bool:
	return held_friend == null and rolling_block == null and carried_by == null and not downed \
		and (held_parcel == null or (_carry_mode() == 1 and held_parcel.carry_weight() <= 2)) \
		and (rope == null or rope.state == ROPE.S.NONE) and arms_count() > 0 and not sitting


func _sit_down() -> void:
	sitting = true
	_sit_t = 0.0
	_plopped = false
	suit.emote(SUIT.Mood.HAPPY, 1.2)


func _stand_up() -> void:
	if not sitting:
		return
	sitting = false
	_sit_t = 0.0


func _belly_start() -> void:
	belly = true
	_belly_t = 0.0
	_belly_slow = 0.0
	is_sprinting = false
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var fwd := hv.normalized() if hv.length() > 0.5 else -visual.global_basis.z
	var spd := minf(hv.length() + 2.5, BELLY_MAX)
	velocity = fwd * spd + Vector3.UP * 2.6
	_was_on_floor = false
	_coyote_timer = 0.0
	_noise_burst += 0.8
	body.scale = Vector3(0.85, 1.15, 0.85)
	suit.emote(SUIT.Mood.HAPPY, 2.0)


func _belly_end() -> void:
	if not belly:
		return
	belly = false
	_belly_lead = null
	_getup_t = 0.45


## Скольжу на пузе: трение мало (на льду — почти нет), с горки разгоняюсь,
## A/D — подруливаю, W на малой скорости — гребу руками (тратит выносливость).
## Сзади друга на пузе — хватаюсь за его ботинки, едем паровозиком.
func _belly_move(delta: float, input_dir: Vector2, on_floor: bool) -> void:
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var spd := hv.length()
	var fwd := hv / spd if spd > 0.05 else -visual.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	fwd = fwd.rotated(Vector3.UP, -input_dir.x * 1.4 * delta * clampf(spd / 3.0, 0.3, 1.0))
	var fr := 2.0
	if surface_grip < 0.5:
		fr = 0.25
	var skating := on_floor and _floor_collider is Object and is_instance_valid(_floor_collider) \
		and (_floor_collider as Object).has_meta("skate")
	if skating:
		fr = 0.12
	if not on_floor:
		fr = 0.0
	spd = maxf(spd - fr * delta, 0.0)
	_paddle = move_toward(_paddle, 0.0, delta * 2.0)
	if input_dir.y < -0.3 and spd < 5.5 and stamina > 1.0:
		spd += 3.2 * delta
		stamina = maxf(stamina - 9.0 * delta, 0.0)
		_regen_timer = stamina_regen_delay
		_paddle = 1.0
	var v := fwd * spd
	if on_floor:
		# под горку — разгоняюсь, в горку — тормозит
		var n := get_floor_normal()
		v += Vector3(n.x, 0.0, n.z) * 9.8 * 0.85 * delta
	v += _last_wind * 0.35 * delta
	# паровозик: впереди друг на пузе — держусь за его ботинки
	_belly_lead = _find_belly_lead(fwd)
	if _belly_lead == null and is_bot:
		# бот догоняет хозяина, чтобы ухватиться за ботинки
		var far := _find_belly_lead(fwd, 9.0)
		if far != null:
			var to2: Vector3 = far.global_position - global_position
			to2.y = 0.0
			var fv: Vector3 = far.velocity
			fv.y = 0.0
			v = v.lerp(fv + to2.normalized() * 2.5, clampf(delta * 3.0, 0.0, 1.0))
	if _belly_lead != null:
		var lv: Vector3 = _belly_lead.velocity
		lv.y = 0.0
		var lf := lv.normalized() if lv.length() > 0.3 else -(_belly_lead.visual.global_basis.z as Vector3)
		var spot: Vector3 = _belly_lead.global_position - lf * 1.35
		var to := spot - global_position
		to.y = 0.0
		v = v.lerp(lv + to * 4.0, clampf(delta * 6.0, 0.0, 1.0))
	if v.length() > BELLY_MAX:
		v = v.normalized() * BELLY_MAX
	velocity.x = v.x
	velocity.z = v.z
	# остановился — встаю
	if v.length() < 0.6 and on_floor and _belly_t > 0.6:
		_belly_slow += delta
		if _belly_slow > 0.5 and _paddle <= 0.0:
			_belly_end()
	else:
		_belly_slow = 0.0


func _find_belly_lead(fwd: Vector3, reach := 2.4) -> Node3D:
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or not bool(d.get("belly")):
			continue
		var rel: Vector3 = (d as Node3D).global_position - global_position
		rel.y = 0.0
		if rel.length() < reach and rel.normalized().dot(fwd) > (0.6 if reach < 3.0 else 0.3):
			return d
	return null


## Насколько быстро могу двигаться без рук/ног
func _limb_speed_mult() -> float:
	match legs_count():
		2:
			return 1.0
		1:
			return 0.5 if dragging_leg() else 0.55   # волоку ледяную ногу / прыгаю на одной
	# Traction peaks during the planted part of each stroke.
	var usable := arms_count()
	if usable == 0: return .068
	var phase := float(suit._crawl) * TAU
	if usable == 1: return .151 + .059*sin(phase if (limb_mask & ~ice_mask & 1) != 0 else phase+PI)
	return .238 - .032*cos(phase*2.0)


const STRONG_HIT := 6.0           ## урон, с которого удар «сильный» (стена на бегу — от 6)
const LIMB_LOSS_CHANCE := 0.9     ## сильный удар: что-то отлетает (1 из 10 — повезло, цел)


## Сильный удар может оторвать руку или ногу
func _maybe_lose_limb(amount: float, kind: String, point: Vector3) -> void:
	if kind in ["burn", "scald", "pressure"] or limb_mask == 0 or is_frozen:
		return
	if impact_soft and kind in ["hit", "fall", "thrown", ""]:
		return                  # шаг 79: в пропасти — только царапины
	# сильный удар (врезался на бегу, упал с высоты, шмякнулся после броска, ловушка) —
	# что-то отлетает 9 раз из 10; шагом в стену урона нет вовсе
	var chance := 0.0
	if amount >= STRONG_HIT or (kind == "thrown" and amount >= 4.0):
		chance = LIMB_LOSS_CHANCE
	elif health < max_health * 0.35 and amount >= 4.0:
		chance = 0.5            # корпус еле живой — хватает и среднего
	if randf() >= chance:
		return
	var have: Array[String] = []
	for k in SUIT.LIMBS:
		if has_limb(k):
			have.append(k)
	if have.is_empty():
		return
	# очень сильный удар — сразу две детали (обе ноги, рука и нога или обе руки)
	var n := 1
	if amount >= 22.0 and have.size() >= 2 and randf() < 0.5:
		n = 2
	var picks: Array[String] = []
	for j in n:
		var pick := ""
		if kind == "fall" and j == 0:
			for k in ["leg_l", "leg_r"]:
				if have.has(k) and (pick == "" or randf() < 0.5):
					pick = k
		if pick == "":
			# куда пришёлся удар — та сторона чаще; руки и ноги — поровну
			var w := []
			var total := 0.0
			var lp := Vector3.ZERO
			if point != Vector3.INF:
				lp = visual.global_basis.inverse() * (point - global_position)
			for k in have:
				var wk := 1.0
				if point != Vector3.INF:
					var on_side: bool = (lp.x < 0.0) == String(k).ends_with("_l")
					wk *= 1.6 if on_side else 0.8
				w.append(wk)
				total += wk
			var r := randf() * total
			for idx in have.size():
				r -= float(w[idx])
				if r <= 0.0:
					pick = have[idx]
					break
			if pick == "":
				pick = have[have.size() - 1]
		picks.append(pick)
		have.erase(pick)
		if have.is_empty():
			break
	for pick in picks:
		var out: Vector3 = suit.socket_point(pick) - (global_position + Vector3.UP * BODY_HEIGHT)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else -visual.global_basis.z
		lose_limb(pick, out * 3.0 + Vector3.UP * randf_range(3.0, 4.5) + Vector3(velocity.x, 0, velocity.z) * 0.5)


## Потерять руку/ногу (только у хозяина). holder_id — деталь сразу в руке у того, кто оторвал.
func lose_limb(kind: String, vel := Vector3.ZERO, holder_id := 0) -> void:
	if not is_local or not has_limb(kind):
		return
	if vel == Vector3.ZERO and holder_id == 0:
		vel = Vector3.UP * 3.0
	var limb_mgr = LIMB_PARTS.get_manager(get_tree())
	if limb_mgr:
		limb_mgr.spawn(peer_id, kind, vel, holder_id)
	_set_limbs_net(limb_mask & ~_limb_bit(kind))
	if holder_id != 0:
		# оторвали рывком — меня отбрасывает от того, кто тянул
		var r = Network.find_player(holder_id)
		if r != null:
			var away: Vector3 = global_position - (r as Node3D).global_position
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else visual.global_basis.z
			velocity += away * 3.5 + Vector3.UP * 2.5
			_shake = maxf(_shake, 0.45)


## Друг прикрутил деталь (зовёт тот, кто крутил)
func restore_limb(kind: String) -> void:
	if is_local:
		_set_limbs_net(limb_mask | _limb_bit(kind))
	elif _online():
		_rpc_restore.rpc_id(get_multiplayer_authority(), kind)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_restore(kind: String) -> void:
	if is_local:
		_set_limbs_net(limb_mask | _limb_bit(kind))


## Оторвать у меня деталь (зовёт тот, кто тянул) — она окажется у него в руке
func request_rip(kind: String, ripper_id: int) -> void:
	if is_local:
		lose_limb(kind, Vector3.ZERO, ripper_id)
	elif _online():
		_rpc_rip.rpc_id(get_multiplayer_authority(), kind, ripper_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_rip(kind: String, ripper_id: int) -> void:
	if is_local:
		lose_limb(kind, Vector3.ZERO, ripper_id)


func _set_limbs_net(mask: int) -> void:
	if _online():
		_rpc_limbs.rpc(mask)
	else:
		_rpc_limbs(mask)


@rpc("any_peer", "call_local", "reliable")
func _rpc_limbs(mask: int) -> void:
	var old := limb_mask
	limb_mask = mask
	suit.set_limbs(mask)
	for i in 4:
		var b := 1 << i
		if (old & b) != 0 and (mask & b) == 0:
			suit.limb_burst(SUIT.LIMBS[i])
			if is_local:
				_shake = maxf(_shake, 0.4)
				_stagger_total = 0.6
				_stagger_timer = 0.6
				_stagger_strength = 0.8
				body.scale = Vector3(1.15, 0.85, 1.15)
		elif (old & b) == 0 and (mask & b) != 0:
			suit.limb_clunk(SUIT.LIMBS[i])
	if is_local:
		_after_limb_change()


## Без рук многое нельзя: роняю то, что держал
func _after_limb_change() -> void:
	if held_parcel != null and (arms_count() == 0 or (arms_count() < 2 and not _one_hand_ok(held_parcel))):
		_release_held(held_parcel.global_transform, Vector3(velocity.x, 1.0, velocity.z))
	if arms_count() < 2:
		if held_friend != null:
			_lift_call(held_friend, false, Vector3.ZERO)
		if rope and rope.state != ROPE.S.NONE:
			rope._set_state(ROPE.S.NONE)
	if arms_count() == 0:
		if held_limb != null:
			_drop_limb(Vector3(velocity.x, 1.0, velocity.z))
		if rolling_block != null:
			_roll_call(rolling_block, false, Vector3.ZERO)
	_repair_target = null
	_rip_target = null


func _limb_manager() -> Node:
	return LIMB_PARTS.get_manager(get_tree())


## Лежащая рядом деталь, которую можно поднять
func _limb_near(max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for p in get_tree().get_nodes_in_group("limb_part"):
		if p.holder != null and is_instance_valid(p.holder):
			continue
		var d := (p as Node3D).global_position.distance_to(global_position + Vector3.UP * 0.5)
		if d < bd:
			bd = d
			best = p
	return best


func _try_pick_limb() -> bool:
	if arms_count() == 0 or held_limb != null or held_parcel != null or held_friend != null:
		return false
	var p := _limb_near(1.7)
	if p == null:
		return false
	suit.reach()
	_limb_manager().pick(p, peer_id)
	return true


func _drop_limb(vel: Vector3) -> void:
	if held_limb == null:
		return
	_limb_manager().release(held_limb, vel)
	held_limb = null


## Универсальная муфта руки разворачивается под свободное плечо.
## Для ноги требуется соответствующая сторона. Донор не обязан быть рядом.
func _socket_for(who: Node3D) -> String:
	return fitting_for(held_limb,who)


static func fitting_for(part: Node3D, who: Node3D) -> String:
	if not is_instance_valid(part) or not is_instance_valid(who) or who.is_dead or who.is_frozen:
		return ""
	var kind: String = part.kind
	if not who.has_limb(kind):
		return kind
	if kind.begins_with("arm_"):
		var other := "arm_l" if kind == "arm_r" else "arm_r"
		if not who.has_limb(other):
			return other
	return ""


func _repair_candidate() -> Node3D:
	if not is_instance_valid(held_limb) or arms_count() == 0:
		return null
	var best: Node3D
	var score := INF
	var facing := _throw_aim_dir()
	for friend in get_tree().get_nodes_in_group("player"):
		if friend == self or _socket_for(friend).is_empty(): continue
		var to: Vector3 = friend.global_position - global_position
		var alignment := facing.dot(to.normalized())
		if to.length() > 1.65 or alignment < -.1: continue
		var rank := to.length() - .56*alignment
		if rank < score:
			best = friend
			score = rank
	if best == null and not _socket_for(self).is_empty():
		best = self
	return best


func _start_repair() -> bool:
	_repair_target = _repair_candidate()
	if _repair_target == null: return false
	_repair_kind = _socket_for(_repair_target)
	_repair_t = 0.0
	_charge = -1.0
	return true


## У кого можно оторвать руку/ногу
func _rip_candidate() -> Node3D:
	var best: Node3D = null
	var bd := 1.9
	for d in get_tree().get_nodes_in_group("player"):
		if d == self or d.on_shift or d.is_dead or d.is_frozen or d.limb_mask == 0 or d.carried_by != null:
			continue
		var dist := (d as Node3D).global_position.distance_to(global_position)
		if dist < bd:
			bd = dist
			best = d
	return best


## Какую деталь у него хватаю: ближайшую к моим рукам (руки — охотнее)
func _rip_pick_kind(v: Node3D) -> String:
	var grip := global_position + Vector3.UP * 1.0 - visual.global_basis.z * 0.5
	var best := ""
	var bd := INF
	for k in SUIT.LIMBS:
		if not v.has_limb(k):
			continue
		var d: float = (v.suit.socket_point(k) as Vector3).distance_to(grip) + (0.0 if String(k).begins_with("arm") else 0.25)
		if d < bd:
			bd = d
			best = k
	return best


func _rip_dir() -> Vector3:
	var to := Vector3.ZERO
	if act_target != null and is_instance_valid(act_target):
		to = act_target.global_position - global_position
		to.y = 0.0
	return to.normalized() if to.length() > 0.01 else -visual.global_basis.z


## Куда тяну руку/ногу друга (там мои руки)
func _rip_grip_point() -> Vector3:
	var h := 0.95 if act_kind.begins_with("arm") else 0.6
	return global_position + Vector3.UP * h + _rip_dir() * 0.5


## Куда упираюсь ногой: другу в живот
func _rip_brace_point() -> Vector3:
	if act_target == null or not is_instance_valid(act_target):
		return global_position
	return act_target.global_position + Vector3.UP * 0.78 - _rip_dir() * 0.27


## Рывки: чем ближе к концу — тем чаще и сильнее (одинаково у всех по прогрессу)
func _rip_pulse() -> float:
	var k := act_k
	return pow(maxf(sin(k * k * 30.0 + k * 12.0), 0.0), 2.0) * (0.4 + 0.6 * k)


func _rip_pose() -> Dictionary:
	if act_mode != 2 or act_target == null or not is_instance_valid(act_target):
		return {}
	return {"grip": _rip_grip_point(), "brace": _rip_brace_point(), "k": act_k, "pulse": _rip_pulse()}


func _repair_pose() -> Dictionary:
	if act_mode != 1 or act_target == null or not is_instance_valid(act_target) \
			or held_limb == null or not is_instance_valid(held_limb):
		return {}
	return {"k": act_k, "part": held_limb, "target": act_target, "kind": act_kind,
		"socket": act_target.suit.socket_point(act_kind)}


func _repair_stage_text() -> String:
	var k := clampf(_repair_t / REPAIR_TIME, 0.0, 1.0)
	var nm := limb_name(held_limb.kind, true) if held_limb != null else ""
	if k < 0.24:
		return "Вставляю %s в гнездо…" % nm
	if k < 0.74:
		return "Закручиваю болт %d из 4…" % (clampi(int((k - SUIT.BOLT_K0) / SUIT.BOLT_DK), 0, 3) + 1)
	if k < 0.86:
		return "Соединяю провода…"
	return "Проверяю крепление…"


## Ремонт и «оторвать» — каждый кадр (свой дрон)
func _limb_actions(delta: float) -> void:
	# прикручиваю
	if _repair_target != null:
		var ok: bool = is_instance_valid(_repair_target) and held_limb != null and _held("interact") \
			and _repair_target.global_position.distance_to(global_position) < 1.8 and arms_count() > 0 \
			and held_limb.holder == self and _socket_for(_repair_target) == _repair_kind
		if not ok:
			if held_limb != null:
				held_limb.repair_target = null
			_repair_target = null
			_repair_t = 0.0
		else:
			_repair_t += delta
			held_limb.repair_target = _repair_target
			held_limb.repair_k = clampf(_repair_t / REPAIR_TIME, 0.0, 1.0)
			if _repair_target != self:
				var to: Vector3 = _repair_target.suit.socket_point(_repair_kind) - global_position
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-to.x, -to.z), 1.0-exp(-12.0*delta))
			if _repair_t >= REPAIR_TIME:
				var part := held_limb
				var who := _repair_target
				_repair_target = null
				_repair_t = 0.0
				who.restore_limb(_repair_kind)
				_limb_manager().consume(part,who.peer_id,_repair_kind)
				held_limb = null
				suit.emote(SUIT.Mood.HAPPY, 1.8)
	# отрываю
	if _rip_target != null:
		var ok2: bool = is_instance_valid(_rip_target) and _held("rip") and arms_count() > 0 \
			and _rip_target.global_position.distance_to(global_position) < 2.4 and _rip_target.has_limb(_rip_kind) \
			and not _rip_target.is_frozen and not _rip_target.is_dead
		if not ok2:
			_rip_target = null
			_rip_t = 0.0
		else:
			_rip_t += delta
			var to2 := _rip_target.global_position - global_position
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-to2.x, -to2.z), clampf(delta * 8.0, 0.0, 1.0))
			if _rip_target.is_bot and not _rip_target.controlled and randf() < delta * 1.2:
				_rip_t = maxf(_rip_t - 0.08, 0.0)        # бот брыкается
			if _rip_t >= RIP_TIME:
				var v := _rip_target
				var kind := _rip_kind
				_rip_target = null
				_rip_t = 0.0
				v.request_rip(kind, peer_id)
				# последний рывок: оторвал — и отлетаю назад
				var back := global_position - v.global_position
				back.y = 0.0
				back = back.normalized() if back.length() > 0.01 else visual.global_basis.z
				velocity = back * 4.5 + Vector3.UP * 2.6
				_lock_t = 0.55
				_was_on_floor = false
				body.scale = Vector3(0.88, 1.12, 0.88)
				_shake = maxf(_shake, 0.35)
	# что делаю — для поз и эффектов (и по сети)
	if _repair_target != null and is_instance_valid(_repair_target) and held_limb != null:
		act_mode = 1
		act_target = _repair_target
		act_kind = _repair_kind
		act_k = clampf(_repair_t / REPAIR_TIME, 0.0, 1.0)
	elif _rip_target != null and is_instance_valid(_rip_target):
		act_mode = 2
		act_target = _rip_target
		act_kind = _rip_kind
		act_k = clampf(_rip_t / RIP_TIME, 0.0, 1.0)
	elif held_friend != null and is_instance_valid(held_friend) and _charge >= 0.0:
		act_mode = 3                 # шаг 124: раскручиваю друга («молот») — поза у всех копий
		act_target = held_friend
		act_kind = ""
		act_k = _charge
	else:
		act_mode = 0
		act_target = null
		act_k = 0.0


## Тянет ли кто-то мою руку/ногу прямо сейчас (у всех копий одинаково — по act_* тянущего)
func _update_ripped() -> void:
	ripped_info = {}
	for d in get_tree().get_nodes_in_group("player"):
		if d != self and is_instance_valid(d) and int(d.act_mode) == 2 and d.act_target == self:
			ripped_info = {"kind": String(d.act_kind), "to": d._rip_grip_point(), "by": int(d.peer_id), "k": float(d.act_k)}
			return


## Вырываюсь: жму кнопки — тянущему труднее
func _ripped_process(_delta: float) -> void:
	if ripped_info.is_empty() or not is_local or _ai_driven():
		return
	for a in BREAK_KEYS:
		if _just(a):
			var r = Network.find_player(int(ripped_info.get("by", 0)))
			if r != null:
				r.rip_resist()


## Эффекты моего действия у всех: болты вылетают, рука отходит от гнезда, отдача после рывка
func _act_visuals(delta: float) -> void:
	if not is_local:
		act_k = move_toward(act_k, _net_act_k, delta * 2.5) if act_mode != 0 else 0.0
	var tgt: Node3D = act_target if act_target != null and is_instance_valid(act_target) else null
	if act_mode == 2 and tgt != null:
		var n := _rip_dir()
		var gk := smoothstep(0.25, 1.0, act_k)
		# шаг 124: деталь выходит из гнезда заметнее (до ~20 см), на рывках — ещё дальше, провода в струну
		tgt.suit.set_strain(act_kind, -n * (gk * 0.19 + _rip_pulse() * 0.07 * gk), act_k)
		var want := 0
		for th in RIP_BOLTS:
			if act_k >= float(th):
				want += 1
		while _act_bolts < want:
			_act_bolts += 1
			tgt.suit.pop_bolt(act_kind, -n)
			suit.jolt(0.4)
			if tgt.is_local:
				tgt._shake = maxf(tgt._shake, 0.25)
	else:
		_act_bolts = 0
	if _act_prev_mode == 2 and act_mode == 0 and _act_prev_k > 0.85:
		suit.recoil()
	_act_prev_mode = act_mode
	_act_prev_k = act_k


func rip_resist() -> void:
	if is_local:
		_rip_t = maxf(_rip_t - 0.14, 0.0)
	elif _online():
		_rpc_resist.rpc_id(get_multiplayer_authority())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_resist() -> void:
	rip_resist()
