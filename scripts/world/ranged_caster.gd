class_name RangedCaster
extends EnemyBase
## Ley-Acolyte: holds a distance band, opens an interruptible cast bar and
## throws a slow bolt the player can walk out of.

@export var keep_min: float = 180.0
@export var keep_max: float = 300.0
@export var bolt_speed: float = 430.0


func _ready() -> void:
	super._ready()
	cast_label = "LEY BOLT"


func _think(delta: float) -> void:
	if not can_act():
		walk(0.0, delta, 0.0)
		return
	var distance: float = player_distance()
	var in_range: bool = distance <= aggro_range
	if in_range and not aggroed:
		spot_player()
	aggroed = in_range
	if not aggroed:
		walk(0.0, delta, 0.0)
		return
	if distance <= attack_range and _attack_wait <= 0.0:
		begin_cast("LEY BOLT", cast_time)
		return
	var dx: float = _player.global_position.x - global_position.x
	if distance < keep_min:
		walk(-signf(dx), delta, move_speed * 0.78)
	elif distance > keep_max:
		walk(signf(dx), delta, move_speed)
	else:
		walk(0.0, delta, 0.0)


func _resolve_cast() -> void:
	super._resolve_cast()
	if animator != null:
		animator.release_cast()
	if _player == null or not is_instance_valid(_player):
		return
	var origin: Vector2 = global_position + Vector2(0, -46)
	var aim: Vector2 = _player.global_position + Vector2(0, -44)
	var bolt := Projectile.new()
	bolt.direction = (aim - origin).normalized()
	bolt.speed = bolt_speed
	bolt.damage = randf_range(damage_min, damage_max)
	bolt.school = damage_school
	bolt.color = UITokens.school_color(damage_school)
	bolt.hostile = true
	bolt.lifetime = 2.4
	var parent: Node = _effects if _effects != null else get_parent()
	parent.add_child(bolt)
	bolt.global_position = origin