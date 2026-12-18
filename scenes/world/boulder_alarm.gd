extends Node3D
## Предупреждение «ГЛЫБЫ!» на экране, пока дрон на участке ледяных холмов
## и вот-вот сойдёт волна глыб. Время то же, что у boulder_spawner.gd.

@export var z_max := 236.0
@export var z_min := 194.0
@export var wave_period := 12.0
@export var warning_time := 1.8
@export var first_wave_at := 8.0

var _local_t := 0.0
var _warning := false


func _physics_process(delta: float) -> void:
	_local_t += delta
	var t: float = Network.game_time if Network.in_game else _local_t
	var since := t - first_wave_at
	var cycle := fposmod(since, wave_period)
	var warning := cycle > wave_period - warning_time
	var me = Network.local_player
	var inside := false
	if me:
		var z: float = me.global_position.z
		inside = z < z_max and z > z_min
	if inside and warning and not _warning:
		get_tree().call_group("level", "warn_hazard", "boulder")
	_warning = inside and warning
	if inside and warning:
		me.add_shake(0.05)
