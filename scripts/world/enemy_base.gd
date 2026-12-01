class_name EnemyBase
extends CharacterBody2D
## Shared greybox enemy body: HP bar, cast bar, hit flash, aggro, death, loot
## drop and respawn. Subclasses only decide how the body moves and what a
## finished cast does (`_think` and `_resolve_cast`).
##
## Contract matched by TrainingDummy and read by CombatMath / PlayerCombat:
## is_alive(), is_casting(), cast_progress(), interrupt_cast() and
## take_damage(amount, school, crit, source) -> float.

signal died(enemy: EnemyBase)
signal respawned(enemy: EnemyBase)

## Keep equal to GreyboxPlayer.gravity so enemies and the hero fall alike
## (a test enforces it).
const GRAVITY := 1900.0
## Tallest ledge an enemy can hop, in px. The hero's own jump apex is ~144.
const MAX_JUMP_HEIGHT := 160.0
const ONE_WAY_BIT := 8
const ACCEL := 1600.0

@export var display_name: String = "Vault Grunt"
@export var max_hp: float = 170.0
@export var armor: float = 24.0
@export var move_speed: float = 118.0
@export var aggro_range: float = 300.0
@export var attack_range: float = 76.0
@export var damage_min: float = 7.0
@export var damage_max: float = 12.0
@export var damage_school: String = "Physical"
@export var cast_time: float = 0.55
@export var attack_interval: float = 2.4
@export var respawn_time: float = 4.0
@export var body_tint: Color = Color(0.58, 0.66, 0.54)
@export var aggressive: bool = true
@export var drops_loot: bool = true
@export var is_elite: bool = false
@export var gear_spec: String = "guardian"
## Seconds an enemy spends noticing the hero before it may move or cast.
@export var aggro_notice: float = 0.45

var hp: float = 170.0
var dead: bool = false
var cast_total: float = 0.0
var cast_label: String = ""
var last_cast_interrupted: bool = false
var aggroed: bool = false
var attacks_landed: int = 0
var hits_taken: int = 0

var _cast_left: float = 0.0
var _attack_wait: float = 1.4
var _notice_left: float = 0.0
var _spotted: bool = false
var _respawn_left: float = 0.0
var _flash: float = 0.0
var _spawn: Vector2
var _player: Node2D
var _effects: Node
var _facing: int = -1
var _rig_base_scale: float = 1.0
var _drop_left: float = 0.0

@onready var animator: ProceduralAnimator = get_node_or_null("Rig") as ProceduralAnimator


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_spawn = global_position
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_effects = get_tree().get_first_node_in_group("effects")
	if _effects == null:
		_effects = get_parent()
	if animator != null:
		_rig_base_scale = absf(animator.scale.x)
		_face_to_player()
		if gear_spec != "guardian":
			animator.set_loadout(gear_spec)
		animator.modulate = body_tint
	queue_redraw()


# --- Contract ---------------------------------------------------------------

func is_alive() -> bool:
	return not dead


func is_casting() -> bool:
	return _cast_left > 0.0


func cast_progress() -> float:
	if cast_total <= 0.0:
		return 0.0
	return clampf(1.0 - _cast_left / cast_total, 0.0, 1.0)


func interrupt_cast() -> bool:
	if _cast_left <= 0.0:
		return false
	last_cast_interrupted = true
	_cast_left = 0.0
	cast_total = 0.0
	_attack_wait = attack_interval * 0.5
	if animator != null:
		animator.release_cast()
	_spawn_text("INTERRUPTED", UITokens.GUARD)
	queue_redraw()
	return true


func take_damage(amount: float, school: String, crit: bool, _source: Node = null) -> float:
	if dead:
		return 0.0
	var dealt: float = CombatMath.armor_mitigation(amount, armor)
	hp = maxf(0.0, hp - dealt)
	hits_taken += 1
	_flash = 1.0
	aggroed = true
	var tint: Color = UITokens.CRIT if crit else UITokens.school_color(school)
	CombatMath.pop_damage(_effects, global_position + Vector2(randf_range(-12.0, 12.0), -96.0),
		dealt, tint, crit)
	if hp <= 0.0:
		_die()
	queue_redraw()
	return dealt


# --- Frame loop -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.0)
	if animator != null and not dead:
		animator.modulate = body_tint.lerp(Color(2.6, 2.6, 2.6), _flash)
	if dead:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn()
		queue_redraw()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _cast_left > 0.0:
		_cast_left = maxf(0.0, _cast_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		if animator != null:
			animator.set_cast_progress(cast_progress())
		if _cast_left <= 0.0:
			_resolve_cast()
	else:
		_notice_left = maxf(0.0, _notice_left - delta)
		_attack_wait = maxf(0.0, _attack_wait - delta)
		_think(delta)
	if _drop_left > 0.0:
		_drop_left -= delta
		if _drop_left <= 0.0:
			collision_mask |= ONE_WAY_BIT
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	move_and_slide()
	queue_redraw()


## Subclass hook: set horizontal movement / jump. Called only while not casting.
func _think(_delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, ACCEL * 0.016)


## Subclass hook: what happens the moment a cast bar fills.
func _resolve_cast() -> void:
	cast_total = 0.0
	_cast_left = 0.0


# --- Movement helpers -------------------------------------------------------

func player_distance() -> float:
	if _player == null or not is_instance_valid(_player):
		return INF
	return _player.global_position.distance_to(global_position)


func player_in_range(range_px: float) -> bool:
	return player_distance() <= range_px


func player_alive() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var combat: Node = _player.get("combat") as Node
	if combat != null and combat.has_method("is_dead"):
		return not bool(combat.call("is_dead"))
	return true


func can_act() -> bool:
	return aggressive and not dead and player_alive()


## First sight of the hero: a short "!" beat where the enemy is rooted and
## cannot cast, so the player always gets a read before the fight starts.
func spot_player() -> void:
	if _spotted:
		return
	_spotted = true
	_notice_left = maxf(aggro_notice, 0.0)
	_attack_wait = maxf(_attack_wait, _notice_left + 0.15)
	_spawn_text("!", UITokens.ACCENT)
	if animator != null:
		animator.play_hurt()


func notice_left() -> float:
	return _notice_left


func walk(direction: float, delta: float, speed: float) -> void:
	velocity.x = move_toward(velocity.x, direction * speed, ACCEL * delta)
	if absf(direction) > 0.01:
		_face(direction)


func jump(power: float = 640.0) -> void:
	if is_on_floor():
		velocity.y = -power


## Jump just high enough to rise `height` px (clamped to what a body can hop).
func jump_height(height: float) -> void:
	if is_on_floor():
		velocity.y = -sqrt(2.0 * GRAVITY * clampf(height, 40.0, MAX_JUMP_HEIGHT))


## Fall through the one-way ledge underfoot (same trick the hero uses).
func drop_through() -> void:
	if not is_on_floor():
		return
	_drop_left = 0.22
	collision_mask &= ~ONE_WAY_BIT
	global_position.y += 2.0


func begin_cast(label: String, duration: float) -> bool:
	# The notice beat: an enemy that just spotted the hero holds its first
	# swing so the player always gets a read before the fight starts.
	if _notice_left > 0.0:
		return false
	cast_label = label
	cast_total = maxf(duration, 0.05)
	_cast_left = cast_total
	_attack_wait = attack_interval
	if animator != null:
		animator.start_cast()
	queue_redraw()
	return true


func _face(direction: float) -> void:
	var next: int = 1 if direction > 0.0 else -1
	if next == _facing:
		return
	_facing = next
	if animator != null:
		animator.scale = Vector2(_rig_base_scale * float(_facing), animator.scale.y)


func _face_to_player() -> void:
	if _player != null and is_instance_valid(_player):
		_face(signf(_player.global_position.x - global_position.x))


func hit_player() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if not _player.has_method("receive_damage"):
		return
	if player_distance() > attack_range + 24.0:
		return
	_player.call("receive_damage", randf_range(damage_min, damage_max), damage_school)
	attacks_landed += 1


# --- Death, loot and respawn ------------------------------------------------

func _die() -> void:
	dead = true
	hp = 0.0
	_cast_left = 0.0
	cast_total = 0.0
	velocity = Vector2.ZERO
	_respawn_left = respawn_time
	aggroed = false
	if animator != null:
		animator.visible = false
	_drop_loot()
	died.emit(self)
	queue_redraw()


func _respawn() -> void:
	dead = false
	hp = max_hp
	global_position = _spawn
	velocity = Vector2.ZERO
	_drop_left = 0.0
	collision_mask |= ONE_WAY_BIT
	_attack_wait = 1.2
	_flash = 0.0
	if animator != null:
		animator.visible = true
		animator.modulate = body_tint
	respawned.emit(self)
	queue_redraw()


func _drop_loot() -> void:
	if not drops_loot:
		return
	var parent := get_parent() as Node2D
	if parent == null:
		return
	var gold_pickup := LootPickup.for_gold(LootTable.roll_gold(null, 9 if is_elite else 4))
	_add_pickup(parent, gold_pickup, -18.0)
	if randf() < (0.8 if is_elite else 0.55):
		var gear := LootTable.roll_gear(null, is_elite)
		_add_pickup(parent, LootPickup.for_item(gear), 20.0)


func _add_pickup(parent: Node2D, pickup: LootPickup, offset_x: float) -> void:
	var spawn: Vector2 = global_position + Vector2(offset_x, -24.0)
	pickup.position = parent.to_local(spawn)
	parent.add_child(pickup)


# --- Greybox drawing --------------------------------------------------------

func _spawn_text(text: String, color: Color) -> void:
	var parent: Node = _effects if _effects != null else get_parent()
	if parent == null:
		return
	var number := DamageNumber.new()
	number.label_text = text
	number.tint = color
	parent.add_child(number)
	number.global_position = global_position + Vector2(0, -110)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var bar := Rect2(-42.0, -112.0, 84.0, 7.0)
	draw_rect(bar, UITokens.HEALTH_MISS)
	var fill: Color = UITokens.ACCENT if is_elite else UITokens.HEALTH
	draw_rect(Rect2(bar.position,
		Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)), fill)
	draw_rect(bar, UITokens.BORDER, false, 1.0)
	draw_string(font, Vector2(-70.0, -118.0), display_name.to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, 140.0, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
	if _cast_left > 0.0:
		var cast_bar := Rect2(-46.0, -146.0, 92.0, 8.0)
		draw_rect(cast_bar, Color(0.12, 0.10, 0.11))
		draw_rect(Rect2(cast_bar.position,
			Vector2(cast_bar.size.x * cast_progress(), cast_bar.size.y)), UITokens.DANGER)
		draw_rect(cast_bar, UITokens.BORDER, false, 1.0)
		draw_string(font, Vector2(-80.0, -152.0), cast_label,
			HORIZONTAL_ALIGNMENT_CENTER, 160.0, UITokens.FONT_MICRO, UITokens.DANGER)
	if dead:
		draw_string(font, Vector2(-50.0, -96.0), "DOWN", HORIZONTAL_ALIGNMENT_CENTER,
			100.0, UITokens.FONT_SMALL, UITokens.TEXT_DIM)
		draw_arc(Vector2(0, -18), 26.0, 0.0, TAU, 28,
			Color(0.62, 0.42, 1.0, 0.30), 2.0)
	elif aggroed and can_act():
		draw_string(font, Vector2(46.0, -138.0), "!", HORIZONTAL_ALIGNMENT_LEFT,
			-1, UITokens.FONT_TITLE, UITokens.DANGER)