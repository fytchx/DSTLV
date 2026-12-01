class_name MeleeChaser
extends EnemyBase
## Vault Grunt: patrols its post, aggroes on sight, chases the player across
## platforms and lands a telegraphed cleave the player has time to step out of.

@export var patrol_range: float = 96.0
@export var patrol_speed: float = 44.0
## Horizontal speed multiplier while hopping up a ledge, so a jump clears
## the gap between ledges.
const HOP_BOOST := 1.6
const CLIMB_REACH := 146.0
## Hops in a row that fail to land the grunt on a higher ledge before it
## gives up on hopping for a moment and just walks at the player.
const HOP_FAILS_BEFORE_REST := 2
## Seconds the grunt stops hopping once it has burned both attempts.
@export var hop_rest_time: float = 3.0

var _home: Vector2
var _patrol_dir: int = 1
var _hop_dir: int = 0
var _hop_wait: float = 0.0
var _hop_rest: float = 0.0
var _hop_fails: int = 0
var _hop_airborne: bool = false
var _hop_left_ground: bool = false
var _hop_start_y: float = 0.0


func _ready() -> void:
	super._ready()
	_home = global_position
	cast_label = "GRUNT CLEAVE"


func _think(delta: float) -> void:
	_hop_wait = maxf(0.0, _hop_wait - delta)
	_hop_rest = maxf(0.0, _hop_rest - delta)
	_settle_hop()
	if not can_act():
		_patrol(delta)
		return
	var distance: float = player_distance()
	var in_range: bool = distance <= aggro_range
	if in_range and not aggroed:
		spot_player()
	aggroed = in_range
	if not aggroed:
		_patrol(delta)
		return
	if distance <= attack_range and _attack_wait <= 0.0:
		begin_cast("GRUNT CLEAVE", cast_time)
		return
	_chase(delta)


## Walk at the player, hop up to ledges, and step down through them.
func _chase(delta: float) -> void:
	var dx: float = _player.global_position.x - global_position.x
	# Mid-hop: keep the push toward the ledge, steer toward the player.
	if not is_on_floor() and _hop_dir != 0:
		_hop_dir = 1 if dx > 0.0 else -1
		velocity.x = float(_hop_dir) * move_speed * HOP_BOOST
		_face(float(_hop_dir))
		return
	_hop_dir = 0
	var rise: float = global_position.y - _player.global_position.y
	# Player is below: drop through the ledge once above them.
	if rise < -70.0 and absf(dx) < 50.0:
		drop_through()
		return
	var goal_x: float = _player.global_position.x
	if rise > 40.0:
		if rise <= CLIMB_REACH:
			walk(signf(dx), delta, move_speed)
			if _within_hop_reach(rise):
				_hop(rise, signf(dx))
			return
		# Too high for one jump: head for a stepping-stone ledge.
		var step: Node2D = _pick_step_ledge()
		if step != null:
			goal_x = step.global_position.x
			var half_w: float = _ledge_half_width(step)
			var step_up: float = global_position.y - _ledge_top(step)
			if absf(goal_x - global_position.x) < half_w - 24.0:
				_hop(step_up, signf(_player.global_position.x - global_position.x))
				return
	walk(signf(goal_x - global_position.x), delta, move_speed)


## True once the near edge of the ledge the player stands on is close enough
## for one boosted hop to land on it.
func _within_hop_reach(rise: float) -> bool:
	var ledge: Node2D = _ledge_under_player()
	if ledge == null:
		return absf(_player.global_position.x - global_position.x) < 200.0
	var edge_gap: float = maxf(0.0,
		absf(ledge.global_position.x - global_position.x) - _ledge_half_width(ledge))
	var launch: float = sqrt(2.0 * GRAVITY * clampf(rise + 20.0, 40.0, MAX_JUMP_HEIGHT))
	var airtime: float = (launch + sqrt(maxf(0.0, launch * launch - 2.0 * GRAVITY * rise))) / GRAVITY
	return edge_gap <= move_speed * HOP_BOOST * airtime - 14.0


func _ledge_under_player() -> Node2D:
	for node: Node in get_tree().get_nodes_in_group("one_way_platforms"):
		var ledge: Node2D = node as Node2D
		if ledge == null:
			continue
		if absf(_ledge_top(ledge) - _player.global_position.y) <= 8.0 \
				and absf(ledge.global_position.x - _player.global_position.x) <= _ledge_half_width(ledge):
			return ledge
	return null


func _hop(height: float, direction: float) -> void:
	if _hop_rest > 0.0 or _hop_wait > 0.0 or not is_on_floor():
		return
	jump_height(height + 20.0)
	_hop_dir = 1 if direction >= 0.0 else -1
	_hop_wait = 0.5
	_hop_airborne = true
	_hop_left_ground = false
	_hop_start_y = global_position.y


## Count a finished hop as progress only when it lands the grunt on a ledge
## above where it took off. After HOP_FAILS_BEFORE_REST duds in a row it stops
## hopping for a rest, so it walks at the player instead of looping in place.
func _settle_hop() -> void:
	if not _hop_airborne:
		return
	if not is_on_floor():
		_hop_left_ground = true
		return
	if not _hop_left_ground:
		return
	_hop_airborne = false
	if global_position.y < _hop_start_y - 8.0:
		_hop_fails = 0
		return
	_hop_fails += 1
	if _hop_fails >= HOP_FAILS_BEFORE_REST:
		_hop_fails = 0
		_hop_rest = maxf(hop_rest_time, 0.0)


## The ledge we can reach from here that is closest to the player's height
## without being above it (so it is a step, not an overshoot).
func _pick_step_ledge() -> Node2D:
	var best: Node2D = null
	var best_gap: float = INF
	for node: Node in get_tree().get_nodes_in_group("one_way_platforms"):
		var ledge: Node2D = node as Node2D
		if ledge == null:
			continue
		var top: float = _ledge_top(ledge)
		var step_up: float = global_position.y - top
		if step_up < 30.0 or step_up > CLIMB_REACH:
			continue
		if top < _player.global_position.y - 8.0:
			continue
		var gap: float = absf(top - _player.global_position.y)
		if gap < best_gap:
			best_gap = gap
			best = ledge
	return best


func _ledge_shape(ledge: Node2D) -> RectangleShape2D:
	var owner_shape: CollisionShape2D = ledge.get_node_or_null("PlatformShape") as CollisionShape2D
	return owner_shape.shape as RectangleShape2D if owner_shape != null else null


func _ledge_top(ledge: Node2D) -> float:
	var shape: RectangleShape2D = _ledge_shape(ledge)
	return ledge.global_position.y - (shape.size.y * 0.5 if shape != null else 12.0)


func _ledge_half_width(ledge: Node2D) -> float:
	var shape: RectangleShape2D = _ledge_shape(ledge)
	return shape.size.x * 0.5 if shape != null else 90.0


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
