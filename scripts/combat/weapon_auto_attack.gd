class_name WeaponAutoAttack
extends Node2D
## Weapon swing timer, separate from class abilities.
##
## Melee weapons swing freely while moving. Ranged weapons are plant-and-shoot:
## the swing timer freezes whenever the body has any horizontal velocity.
## Every swing auto-targets the nearest enemy (or fires along facing when the
## HUD's auto-target toggle is off) and pauses entirely during a spell cast.

signal swung(is_ranged: bool)

@export var damage_min: float = 9.0
@export var damage_max: float = 14.0
@export var aps: float = 1.9
@export var range_tiles: float = 1.15
@export var damage_school: String = "Physical"
@export var is_ranged: bool = false
@export var weapon_name: String = "Ironroot Sword"

var swing_timer: float = 0.0
var auto_target: bool = true
var swings_fired: int = 0
## Equipped gear adds weapon DPS; it is converted to damage per swing here.
var gear_dps_bonus: float = 0.0

var _player: GreyboxPlayer
var _combat: PlayerCombat
var _animator: ProceduralAnimator


func setup(player: GreyboxPlayer, combat: PlayerCombat, animator: ProceduralAnimator) -> void:
	_player = player
	_combat = combat
	_animator = animator
	swing_timer = _interval()


func configure(weapon: Dictionary) -> void:
	weapon_name = str(weapon.get("name", weapon_name))
	damage_min = float(weapon.get("damage_min", damage_min))
	damage_max = float(weapon.get("damage_max", damage_max))
	aps = float(weapon.get("aps", aps))
	range_tiles = float(weapon.get("range_tiles", range_tiles))
	damage_school = str(weapon.get("damage_school", damage_school))
	is_ranged = bool(weapon.get("is_ranged", is_ranged))
	swing_timer = _interval()


func range_px() -> float:
	return range_tiles * CombatMath.TILE


func _interval() -> float:
	return 1.0 / maxf(effective_aps(), 0.05)


func effective_aps() -> float:
	if _combat == null or _combat.stats == null:
		return aps
	return _combat.stats.effective_aps(aps)


## Flat damage per swing from an equipped weapon item with its own DPS budget.
func gear_damage_per_swing() -> float:
	return gear_dps_bonus / maxf(effective_aps(), 0.2)


func _physics_process(delta: float) -> void:
	if _player == null or _combat == null or _combat.is_dead():
		return
	# Spell casts lock auto-attacks out entirely.
	if _combat.is_casting():
		return
	# Plant-and-shoot: a ranged weapon's timer only runs while standing still.
	if is_ranged and _player.velocity != Vector2.ZERO:
		return
	swing_timer -= delta
	if swing_timer > 0.0:
		return
	var target: Node2D = _find_target()
	if target == null:
		swing_timer = 0.15
		return
	_fire_at(target)


func _find_target() -> Node2D:
	var facing_filter: int = 0 if auto_target else _player.facing
	return CombatMath.nearest_enemy(_player.global_position, range_px(), facing_filter)


func _fire_at(target: Node2D) -> void:
	swing_timer = _interval()
	swings_fired += 1
	var stats: StatBlock = _combat.stats
	var guaranteed: bool = _combat.has_guaranteed_crit()
	var hit: Dictionary = CombatMath.roll_hit(damage_min, damage_max, stats,
		1.0 if guaranteed else 0.0)
	if guaranteed:
		_combat.consume_guaranteed_crit()

	var amount: float = float(hit["amount"]) + gear_damage_per_swing()
	var crit: bool = bool(hit["crit"])
	if crit:
		CombatFeedback.impact(0.24, 0.16)
	else:
		CombatFeedback.shake(0.12, 0.12)
	if is_ranged:
		var origin: Vector2 = _player.global_position + Vector2(0, -40)
		var aim: Vector2 = target.global_position + Vector2(0, -40)
		_combat.spawn_projectile(origin, (aim - origin).normalized(), amount,
			damage_school, crit)
		if _animator:
			_animator.play_shoot()
	else:
		if _animator:
			_animator.play_melee_swing(stats.effective_aps(aps))
		_apply_to(target, amount, crit)
	swung.emit(is_ranged)


func _apply_to(target: Node2D, amount: float, crit: bool) -> void:
	if not is_instance_valid(target):
		return
	var dealt: Variant = target.call("take_damage", amount, damage_school, crit, self)
	_combat.on_damage_dealt(float(dealt) if dealt != null else amount)