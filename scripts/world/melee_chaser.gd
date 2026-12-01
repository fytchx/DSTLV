class_name MeleeChaser
extends EnemyBase
## Vault Grunt: patrols its post, aggroes on sight, chases the player across
## platforms and lands a telegraphed cleave the player has time to step out of.

@export var patrol_range: float = 96.0
@export var patrol_speed: float = 44.0
@export var jump_power: float = 660.0

var _home: Vector2
var _patrol_dir: int = 1


func _ready() -> void:
	super._ready()
	_home = global_position
	cast_label = "GRUNT CLEAVE"


func _think(delta: float) -> void:
	if not can_act():
		_patrol(delta)
		return
	var distance: float = player_distance()
	aggroed = distance <= aggro_range
	if not aggroed:
		_patrol(delta)
		return
	if distance <= attack_range and _attack_wait <= 0.0:
		begin_cast("GRUNT CLEAVE", cast_time)
		return
	var dx: float = _player.global_position.x - global_position.x
	walk(signf(dx), delta, move_speed)
	if is_on_floor() and _player.global_position.y < global_position.y - 60.0 \
			and absf(dx) < 160.0:
		jump(jump_power)


func _resolve_cast() -> void:
	super._resolve_cast()
	if animator != null:
		animator.play_melee_swing(1.4)
	hit_player()


func _patrol(delta: float) -> void:
	var offset: float = global_position.x - _home.x
	if offset >= patrol_range:
		_patrol_dir = -1
	elif offset <= -patrol_range:
		_patrol_dir = 1
	walk(float(_patrol_dir), delta, patrol_speed)