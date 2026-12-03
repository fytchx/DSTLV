class_name PlayerCombat
extends Node2D
## Spec state machine: stats, resources, 6-slot abilities, casting, cooldowns,
## buffs, damage intake and the Haste-driven timers. Rendering and movement are
## owned elsewhere; this node only changes state and emits the HUD signals.

signal spec_changed(spec: SpecDefinition)
signal health_changed(current: float, maximum: float)
signal resource_changed(current: float, maximum: float, kind: String)
signal charges_changed(count: int, maximum: int)
signal cast_started(ability_name: String, total: float)
signal cast_progress_changed(progress: float)
signal cast_ended()
signal cast_completed(ability_name: String)
signal cast_interrupted(ability_name: String)
## An ability's own cooldown or a charge came back; the hotbar slot is usable.
signal ability_ready(slot: int)
## The resource first reached its maximum: one pulse, not one per tick.
signal resource_full()
signal ability_failed(reason: String)
signal buffs_changed()
signal player_died()
signal player_respawned()

const SLOT_COUNT := 6
const CHARGES_MAX := 3
const GCD_BASE := 1.5
const OUT_OF_COMBAT_TIME := 5.0
const RESPAWN_TIME := 1.4

var spec: SpecDefinition
## Tuning-panel debug switch: damage is ignored while true. Never saved.
var god_mode: bool = false
var stats: StatBlock
var base_stats: StatBlock
var gear: Dictionary = {}
var weapon: WeaponAutoAttack
var effect_parent: Node
var _vfx: VfxLayer
var auto_target: bool = true
## Cosmetic armour tier: 1 tarnished iron, 2 forged/runed, 3 heroic glow.
@export_range(1, 3) var gear_tier: int = 1

var hp: float = 100.0
var resource_value: float = 0.0
var charges: int = 0
var cooldowns: Array[float] = []
var gcd_left: float = 0.0

var _player: GreyboxPlayer
var _animator: ProceduralAnimator
var _clock: float = 0.0
var _combat_timer: float = 0.0
var _cast_ability: Ability
var _cast_left: float = 0.0
var _cast_total: float = 0.0
var _buff_until: Dictionary = {}
var _absorb: float = 0.0
var _absorb_until: float = 0.0
var _guaranteed_crit_until: float = 0.0
var _dead: bool = false
var _respawn_left: float = 0.0
var _spawn_point: Vector2 = Vector2.ZERO
var _last_failure: String = ""


func setup(player: GreyboxPlayer, animator: ProceduralAnimator) -> void:
	_player = player
	_animator = animator
	weapon = player.get_node_or_null("WeaponAutoAttack") as WeaponAutoAttack
	effect_parent = player.get_parent()
	_vfx = null
	if effect_parent != null:
		_vfx = effect_parent.get_node_or_null("Effects/VfxLayer") as VfxLayer
		if _vfx == null:
			_vfx = VfxLayer.new()
			_vfx.name = "VfxLayer"
			var holder: Node = effect_parent.get_node_or_null("Effects")
			(holder if holder != null else effect_parent).add_child(_vfx)
	_spawn_point = player.global_position
	if weapon != null:
		weapon.setup(player, self, animator)
	for i in SLOT_COUNT:
		cooldowns.append(0.0)
	set_spec("guardian")
	set_gear_tier(gear_tier)


# --- Spec switching ---------------------------------------------------------

func set_spec(spec_id: String) -> void:
	var next: SpecDefinition = SpecCatalog.get_spec(spec_id)
	if next == null:
		push_error("PlayerCombat: unknown spec '%s'" % spec_id)
		return
	spec = next
	base_stats = spec.stats.copy()
	stats = base_stats.copy()
	_buff_until.clear()
	charges = 0
	gcd_left = 0.0
	cooldowns.clear()
	for i in SLOT_COUNT:
		cooldowns.append(0.0)
	_refresh_stats()
	hp = stats.max_hp
	resource_value = float(spec.resource.get("start", 0.0))
	_combat_timer = 0.0
	_cancel_cast()
	_absorb = 0.0
	_guaranteed_crit_until = 0.0
	_dead = false
	if _player != null:
		_player.movement_locked = false
		_player.visible = true
	if weapon != null:
		weapon.auto_target = auto_target
		weapon.configure(spec.weapon)
	if _animator != null:
		_animator.set_loadout(spec.id)
		_animator.set_guard(false)
		_animator.set_gear_tier(gear_tier)
		_animator.set_rest_pose(spec.weapon_rest_angle_deg(), spec.weapon_two_handed())
	spec_changed.emit(spec)
	_emit_vitals()


func cycle_spec() -> void:
	set_spec(SpecCatalog.next_spec_id(spec.id))


func toggle_auto_target() -> bool:
	auto_target = not auto_target
	if weapon != null:
		weapon.auto_target = auto_target
	return auto_target


# --- Public read-only state used by the HUD ---------------------------------

func is_casting() -> bool:
	return _cast_ability != null


func is_dead() -> bool:
	return _dead


func cast_progress() -> float:
	if _cast_total <= 0.0:
		return 0.0
	return clampf(1.0 - _cast_left / _cast_total, 0.0, 1.0)


func cast_ability_name() -> String:
	return _cast_ability.display_name if _cast_ability != null else ""


func ability_at(slot: int) -> Ability:
	return spec.ability_at(slot) if spec != null else null


func cooldown_at(slot: int) -> float:
	if slot < 0 or slot >= cooldowns.size():
		return 0.0
	return cooldowns[slot]


func cooldown_total(slot: int) -> float:
	var ability: Ability = ability_at(slot)
	if ability == null or ability.cooldown <= 0.0:
		return 0.0
	return stats.effective_cooldown(ability.cooldown, ability.haste_reduces_cd)


func resource_max() -> float:
	return spec.resource_max() if spec != null else 100.0


func resource_kind() -> String:
	return spec.resource_kind() if spec != null else "rage"


func max_hp() -> float:
	return stats.max_hp if stats != null else 100.0


func last_failure() -> String:
	return _last_failure


func buffs() -> Array[String]:
	var active: Array[String] = []
	for id: String in _buff_until.keys():
		if _clock < float(_buff_until[id]):
			active.append(id)
	return active


func has_guaranteed_crit() -> bool:
	return _clock < _guaranteed_crit_until


func consume_guaranteed_crit() -> void:
	_guaranteed_crit_until = 0.0


func absorb_remaining() -> float:
	return _absorb if _clock < _absorb_until else 0.0


# --- Ability activation -----------------------------------------------------

func try_activate(slot: int) -> bool:
	var ability: Ability = ability_at(slot)
	if ability == null or _dead:
		return false
	if is_casting():
		return _fail("busy")
	if cooldown_at(slot) > 0.0:
		return _fail("cooldown")
	if gcd_left > 0.0 and not ability.off_gcd:
		return _fail("gcd")
	if ability.cost > 0.0 and resource_value < ability.cost:
		return _fail("resource")
	if ability.requires_target and _target_in_range(ability) == null:
		return _fail("no_target")
	if ability.max_charges > 0 and ability_charges(ability) <= 0:
		return _fail("no_charge")

	_pay(ability)
	if ability.rage_gain > 0.0:
		add_resource(ability.rage_gain)
	if ability.max_charges > 0:
		_spend_charge(ability)

	var instant_override: bool = ability.id == "fireball" and charges > 0
	if ability.cast_time > 0.0 and not instant_override:
		return _begin_cast(ability, slot)
	_apply_cooldown(slot, ability)
	_resolve(ability, slot)
	return true


func _begin_cast(ability: Ability, slot: int) -> bool:
	_cast_ability = ability
	_cast_total = maxf(stats.effective_time(ability.cast_time), 0.05)
	_cast_left = _cast_total
	if not ability.can_cast_while_moving and _player != null:
		_player.movement_locked = true
		_player.velocity.x = 0.0
	if _animator != null:
		_animator.start_cast(_cast_anim_for(ability))
	cast_started.emit(ability.display_name, _cast_total)
	return true


func _cancel_cast() -> void:
	if _cast_ability == null:
		return
	var cancelled_name: String = _cast_ability.display_name
	_cast_ability = null
	_cast_left = 0.0
	_cast_total = 0.0
	if _player != null:
		_player.movement_locked = false
	if _animator != null:
		_animator.release_cast()
	cast_ended.emit()
	cast_interrupted.emit(cancelled_name)


func _finish_cast() -> void:
	var ability: Ability = _cast_ability
	var slot: int = _cooldowns_slot_for(ability)
	_cast_ability = null
	_cast_left = 0.0
	_cast_total = 0.0
	if _player != null:
		_player.movement_locked = false
	if _animator != null:
		_animator.release_cast()
	cast_ended.emit()
	if ability != null:
		cast_completed.emit(ability.display_name)
		_apply_cooldown(slot, ability)
		_resolve(ability, slot)


func _cooldowns_slot_for(ability: Ability) -> int:
	if spec == null:
		return 0
	return spec.abilities.find(ability)


func _pay(ability: Ability) -> void:
	if ability.cost <= 0.0:
		return
	_set_resource(resource_value - ability.cost)


func _apply_cooldown(slot: int, ability: Ability) -> void:
	if slot >= 0 and slot < cooldowns.size():
		# A charge pool runs on its own recharge, not the slot cooldown.
		if ability.max_charges <= 0:
			cooldowns[slot] = stats.effective_cooldown(ability.cooldown, ability.haste_reduces_cd)
	if not ability.off_gcd:
		gcd_left = stats.effective_gcd(GCD_BASE)


# --- Charge pools -----------------------------------------------------------

var _charge_count: Dictionary = {}
var _charge_timer: Dictionary = {}


## Charges left for an ability, or 0 when it has no pool.
func ability_charges(ability: Ability) -> int:
	if ability == null or ability.max_charges <= 0:
		return 0
	return int(_charge_count.get(ability, ability.max_charges))


func ability_charge_max(ability: Ability) -> int:
	return ability.max_charges if ability != null else 0


## Seconds until the next charge, or 0 when the pool is full or absent.
func ability_recharge_left(ability: Ability) -> float:
	if ability == null or ability.max_charges <= 0:
		return 0.0
	if ability_charges(ability) >= ability.max_charges:
		return 0.0
	return float(_charge_timer.get(ability, 0.0))


func _spend_charge(ability: Ability) -> void:
	var left: int = ability_charges(ability)
	_charge_count[ability] = maxi(left - 1, 0)
	# The first missing charge starts its own timer; later ones queue behind it.
	if not _charge_timer.has(ability) or float(_charge_timer[ability]) <= 0.0:
		_charge_timer[ability] = maxf(ability.recharge, 0.1)
	charges_changed.emit(ability_charges(ability), ability.max_charges)


func _tick_charges(delta: float) -> void:
	if spec == null:
		return
	for ability: Ability in spec.abilities:
		if ability.max_charges <= 0:
			continue
		var left: int = ability_charges(ability)
		if left >= ability.max_charges:
			_charge_timer[ability] = 0.0
			continue
		var timer: float = float(_charge_timer.get(ability, 0.0)) - delta
		if timer <= 0.0:
			left += 1
			_charge_count[ability] = left
			if left >= ability.max_charges:
				_charge_timer[ability] = 0.0
			else:
				timer = maxf(ability.recharge, 0.1)
			charges_changed.emit(left, ability.max_charges)
			ability_ready.emit(spec.abilities.find(ability))
		_charge_timer[ability] = timer


func add_resource(amount: float) -> void:
	_set_resource(resource_value + amount)


func _set_resource(value: float) -> void:
	var was_full: bool = spec != null and resource_value >= resource_max()
	resource_value = clampf(value, 0.0, resource_max())
	resource_changed.emit(resource_value, resource_max(), resource_kind())
	if not was_full and spec != null and resource_value >= resource_max():
		resource_full.emit()


func _set_charges(value: int) -> void:
	charges = clampi(value, 0, CHARGES_MAX)
	charges_changed.emit(charges, CHARGES_MAX)


func _fail(reason: String) -> bool:
	_last_failure = reason
	ability_failed.emit(reason)
	return false


# --- Effect resolution (behaviour per data id) ------------------------------

func _resolve(ability: Ability, slot: int) -> void:
	_play_ability_anim(ability)
	match ability.id:
		"shield_slam", "heroic_strike", "slam":
			var target: Node2D = _target_in_range(ability)
			if target != null:
				_deal(ability, target)
		"cleave":
			var hit: Array[Node] = _enemies_in_arc(ability.radius_px())
			if ability.max_targets > 0 and hit.size() > ability.max_targets:
				hit = hit.slice(0, ability.max_targets)
			for enemy: Node in hit:
				_deal(ability, enemy as Node2D)
		"charge":
			_do_charge(ability)
		"interrupt":
			_do_interrupt(ability)
		"iron_fortress":
			_add_buff("iron_fortress", ability.duration)
			if _animator != null:
				_animator.set_guard(true)
		"battle_shout":
			_add_buff("battle_shout", ability.duration)
		"scorch":
			var scorch_target: Node2D = _target_in_range(ability)
			if scorch_target != null:
				_deal(ability, scorch_target)
			if _animator != null:
				_animator.play_shoot()
			if ability.charges_gained > 0:
				_set_charges(charges + ability.charges_gained)
		"fireball":
			var bonus: float = 1.0
			if charges > 0:
				bonus += ability.charge_damage_bonus
				_set_charges(0)
			var fireball_target: Node2D = _target_in_range(ability)
			if fireball_target != null:
				_deal(ability, fireball_target, bonus)
			if _animator != null:
				_animator.play_shoot()
		"fire_blast":
			var blast_target: Node2D = _target_in_range(ability)
			if blast_target != null:
				_deal(ability, blast_target)
			_guaranteed_crit_until = _clock + ability.grants_guaranteed_crit
			if _animator != null:
				_animator.play_shoot()
		"flamestrike":
			_spawn_zone(ability)
		"arcane_barrier":
			_absorb = ability.magnitude
			_absorb_until = _clock + ability.duration
			_add_buff("arcane_barrier", ability.duration)
		"combustion":
			_add_buff("combustion", ability.duration)
		_:
			push_warning("PlayerCombat: no behaviour for ability id '%s'" % ability.id)
	_play_ability_vfx(ability)


func _play_ability_vfx(ability: Ability) -> void:
	if _vfx == null:
		return
	var facing: int = 1
	if _player != null:
		facing = int(_player.facing)
	if ability.kind.begins_with("melee") or ability.id in ["shield_slam", "cleave", "charge"]:
		_vfx.play("slash", global_position + Vector2(20.0 * facing, -34.0),
			ability.trail_color(), facing)
	else:
		_vfx.play(ability.effect_style(), global_position + Vector2(0, -38),
			ability.trail_color())


func _melee_anim(ability: Ability = null) -> void:
	if _animator == null:
		return
	if ability != null and ability.anim != "":
		_animator.play_ability_anim(ability.anim, ability.anim_speed)
		return
	if weapon != null:
		_animator.play_melee_swing(stats.effective_aps(weapon.aps))


## Motion template for a cast: the ability's own if it names one, else a raise.
func _cast_anim_for(ability: Ability) -> String:
	if ability != null and ability.anim != "" and ProceduralAnimator.TEMPLATES.has(ability.anim):
		return ability.anim
	return "cast_raise"


## An ability that names an animation template owns the arms for its duration;
## ones that do not fall back to the weapon swing (melee) or the shoot pose.
func _play_ability_anim(ability: Ability) -> void:
	if _animator == null or ability == null or ability.anim == "":
		return
	if ability.kind.begins_with("melee"):
		_melee_anim(ability)
	elif ProceduralAnimator.TEMPLATES.has(ability.anim):
		_animator.play_ability_anim(ability.anim, ability.anim_speed)


func _target_in_range(ability: Ability) -> Node2D:
	var facing_filter: int = 0 if auto_target else _player.facing
	return CombatMath.nearest_enemy(_player.global_position, ability.range_px(), facing_filter)


func _enemies_in_arc(radius: float) -> Array[Node]:
	var facing_filter: int = 0 if auto_target else _player.facing
	return CombatMath.enemies_in_radius(_player.global_position, radius,
		facing_filter, PI * 0.5)


func _deal(ability: Ability, target: Node2D, multiplier: float = 1.0) -> void:
	if target == null or not is_instance_valid(target):
		return
	var guaranteed: bool = has_guaranteed_crit()
	var hit: Dictionary = CombatMath.roll_hit(ability.damage_min, ability.damage_max,
		stats, 1.0 if guaranteed else 0.0)
	if guaranteed:
		consume_guaranteed_crit()
	if not ability.has_damage():
		return
	var amount: float = float(hit["amount"]) * multiplier
	var dealt: Variant = target.call("take_damage", amount, ability.school,
		bool(hit["crit"]), self)
	var heavy: bool = ability.id == "slam" or ability.id == "fireball"
	if heavy or bool(hit["crit"]):
		CombatFeedback.impact(0.55 if heavy else 0.24, 0.22 if heavy else 0.16, heavy)
	if _vfx != null:
		_vfx.play("impact", target.global_position + Vector2(0, -26),
			_vfx.school_color(ability.school.to_lower()))
	on_damage_dealt(float(dealt) if dealt != null else amount)


func _do_charge(ability: Ability) -> void:
	var target: Node2D = _target_in_range(ability)
	var landing: Vector2 = _player.global_position + Vector2(
		_player.facing * ability.distance_tiles * CombatMath.TILE, 0.0)
	if target != null:
		landing = _charge_landing(target)
	var direction: int = 1 if landing.x >= _player.global_position.x else -1
	var distance: float = absf(landing.x - _player.global_position.x)
	_player.apply_dash(direction, distance / 0.16, 0.16)
	var dash_radius: float = 1.3 * CombatMath.TILE
	await get_tree().create_timer(0.18).timeout
	if not is_instance_valid(self) or _player == null:
		return
	if target != null and is_instance_valid(target):
		# The platform the target stands on is where the hero must end up, even
		# if that ledge is above the one the charge started from.
		_player.global_position = landing
		_player.velocity = Vector2.ZERO
	for enemy: Node in CombatMath.enemies_in_radius(_player.global_position, dash_radius):
		_deal(ability, enemy as Node2D)


## The spot the hero ends a Charge on: the surface the target stands on, beside
## it on the side the hero came from, pulled in toward the target until the
## ground is solid (ledge edge, wall). Falls back to the nearest valid spot.
func _charge_landing(target: Node2D) -> Vector2:
	var surface_y: float = _surface_y(target.global_position)
	if is_inf(surface_y):
		return target.global_position
	var side: float = -1.0
	if _player.global_position.x > target.global_position.x:
		side = 1.0
	var x: float = target.global_position.x + side * 52.0
	var fallback: Vector2 = Vector2(target.global_position.x + side * 40.0, surface_y)
	var probe := Vector2(x, target.global_position.y)
	for i in 14:
		var ground: float = _surface_y(probe)
		if absf(ground - surface_y) < 4.0:
			return Vector2(x, surface_y)
		if not is_inf(ground) and absf(x - target.global_position.x) < 44.0:
			fallback = Vector2(x, ground)
		x = move_toward(x, target.global_position.x, 8.0)
		probe.x = x
	return fallback


## Y of the solid surface under a world point, or INF when there is none.
## Layer 1 is the ground and walls; layer 8 is the one-way ledges.
func _surface_y(point: Vector2) -> float:
	var space: PhysicsDirectSpaceState2D = _player.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(
		point + Vector2(0, -12), point + Vector2(0, 120), 1 | 8)
	query.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return INF
	return (hit["position"] as Vector2).y


func _do_interrupt(ability: Ability) -> void:
	var best: Node2D = null
	for enemy: Node in CombatMath.enemies_in_radius(_player.global_position,
			ability.range_px()):
		var body := enemy as Node2D
		if body == null or not CombatMath.is_on_screen(body):
			continue
		if enemy.has_method("is_casting") and bool(enemy.call("is_casting")):
			best = body
			break
	if best != null:
		best.call("interrupt_cast")
		if _animator != null:
			_animator.play_melee_swing(stats.effective_aps(weapon.aps))
		CombatMath.pop_damage(effect_parent, best.global_position + Vector2(0, -96),
			0.0, UITokens.GUARD)


func _spawn_zone(ability: Ability) -> void:
	var position: Vector2 = _player.global_position
	var target: Node2D = _target_in_range(ability)
	if target != null:
		position = target.global_position
	var zone := DamageZone.new()
	zone.radius = ability.radius_px()
	zone.duration = ability.duration
	zone.tick_interval = ability.tick_interval
	zone.damage_min = ability.damage_min
	zone.damage_max = ability.damage_max
	zone.school = ability.school
	zone.color = UITokens.school_color(ability.school)
	effect_parent.add_child(zone)
	zone.global_position = position


func spawn_projectile(origin: Vector2, direction: Vector2, amount: float,
		school: String, crit: bool) -> void:
	var projectile := Projectile.new()
	projectile.direction = direction
	projectile.damage = amount
	projectile.school = school
	projectile.crit = crit
	projectile.color = UITokens.school_color(school)
	projectile.source_combat = self
	effect_parent.add_child(projectile)
	projectile.global_position = origin


# --- Buffs ------------------------------------------------------------------

func _add_buff(id: String, duration: float) -> void:
	_buff_until[id] = _clock + maxf(duration, 0.1)
	_refresh_stats()
	buffs_changed.emit()


func _buff_active(id: String) -> bool:
	return _buff_until.has(id) and _clock < float(_buff_until[id])


func _expire_buffs() -> void:
	var changed: bool = false
	for id: String in _buff_until.keys():
		if _clock >= float(_buff_until[id]):
			_buff_until.erase(id)
			changed = true
			if id == "iron_fortress" and _animator != null:
				_animator.set_guard(false)
			if id == "arcane_barrier":
				_absorb = 0.0
	if changed:
		_refresh_stats()
		buffs_changed.emit()


func _refresh_stats() -> void:
	if base_stats == null:
		return
	var before_max: float = stats.max_hp if stats != null else base_stats.max_hp
	stats = base_stats.copy()
	if _buff_active("battle_shout"):
		stats.strength += 8.0
		stats.max_hp += 30.0
	if _buff_active("combustion"):
		stats.haste += 0.20
		stats.crit_chance += 0.20
	_apply_gear()
	if stats.max_hp > before_max:
		hp += stats.max_hp - before_max
	hp = minf(hp, stats.max_hp)


## Equipped gear is additive on top of the spec base and any live buff.
func _apply_gear() -> void:
	if gear.is_empty():
		return
	stats.strength += float(gear.get("strength", 0.0))
	stats.intellect += float(gear.get("intellect", 0.0))
	stats.armor += float(gear.get("armor", 0.0))
	stats.max_hp += float(gear.get("stamina", 0.0)) * 10.0
	stats.haste = clampf(stats.haste + float(gear.get("haste", 0.0)), 0.0, 1.5)
	stats.crit_chance = clampf(stats.crit_chance + float(gear.get("crit", 0.0)), 0.0, 0.9)
	if weapon != null:
		weapon.gear_dps_bonus = float(gear.get("weapon_dps", 0.0))


# --- Equipment --------------------------------------------------------------

## Called by Inventory whenever the equipped set changes.
func set_gear(bonus: Dictionary) -> void:
	gear = bonus.duplicate()
	var before_max: float = max_hp()
	_refresh_stats()
	hp = minf(hp + maxf(0.0, max_hp() - before_max), max_hp())
	health_changed.emit(hp, max_hp())
	# Re-tinting in place: the rig keeps its textures, only the tier look moves.
	if _animator != null:
		_animator.set_gear_tier(gear_tier)


## Upgrade or downgrade the cosmetic armour/spec look while playing.
func set_gear_tier(value: int) -> void:
	gear_tier = clampi(value, 1, 3)
	if _animator != null:
		_animator.set_gear_tier(gear_tier)


func gear_bonus(key: String) -> float:
	return float(gear.get(key, 0.0))


## Weapon DPS as the player feels it: swing damage scaled by the primary stat,
## crits and Haste. The bag sheet shows exactly this number.
func weapon_dps() -> float:
	if weapon == null or spec == null:
		return 0.0
	var low: float = weapon.damage_min
	var high: float = weapon.damage_max
	var swing: float = (low + high) * 0.5
	var primary: float = stats.intellect if stats.intellect > stats.strength else stats.strength
	var crit_bonus: float = 1.0 + stats.crit_chance * (CombatMath.CRIT_MULTIPLIER - 1.0)
	return swing * (1.0 + primary / 100.0) * crit_bonus * weapon.effective_aps()


# --- Frame loop -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock += delta
	if _dead:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn()
		return

	for i in cooldowns.size():
		if cooldowns[i] <= 0.0:
			continue
		cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
		if cooldowns[i] <= 0.0:
			ability_ready.emit(i)
	gcd_left = maxf(0.0, gcd_left - delta)
	_tick_charges(delta)
	_combat_timer += delta
	_expire_buffs()
	_tick_resource(delta)

	if _cast_ability != null:
		_cast_left -= delta
		if _animator != null:
			_animator.set_cast_progress(cast_progress())
		cast_progress_changed.emit(cast_progress())
		if _cast_left <= 0.0:
			_finish_cast()


func _tick_resource(delta: float) -> void:
	if spec == null:
		return
	match resource_kind():
		"rage":
			if _combat_timer > OUT_OF_COMBAT_TIME and resource_value > 0.0:
				_set_resource(resource_value - float(spec.resource.get("decay", 0.0)) * delta)
		"mana":
			var regen: float = float(spec.resource.get("regen", 0.0))
			if regen > 0.0 and resource_value < resource_max():
				_set_resource(resource_value + regen * delta)


# --- Damage in --------------------------------------------------------------

func hurt(amount: float, school: String) -> void:
	if _dead or god_mode:
		return
	var damage: float = amount
	if school == "Fire":
		damage *= (1.0 - stats.fire_res)
	else:
		damage *= (1.0 - stats.phys_res)
	damage = CombatMath.armor_mitigation(damage, stats.armor)
	if _buff_active("iron_fortress"):
		damage *= (1.0 - 0.40)
	var absorbed: float = 0.0
	if _absorb > 0.0 and _clock < _absorb_until:
		absorbed = minf(_absorb, damage)
		_absorb -= absorbed
		damage -= absorbed
		CombatMath.pop_damage(effect_parent, _player.global_position + Vector2(0, -72),
			absorbed, UITokens.SHIELD)
	hp = maxf(0.0, hp - damage)
	_combat_timer = 0.0
	if resource_kind() == "rage":
		add_resource(float(spec.resource.get("gain_on_damage_taken", 0.0)))
	health_changed.emit(hp, max_hp())
	if _animator != null:
		_animator.play_hurt()
	_flash_player()
	if damage > 0.5:
		CombatFeedback.shake(0.42, 0.22)
		if _vfx != null:
			_vfx.play("impact", _player.global_position + Vector2(0, -34),
				_vfx.school_color(school.to_lower()))
	if hp <= 0.0:
		_die()


func on_damage_dealt(_amount: float) -> void:
	_combat_timer = 0.0
	if spec != null and resource_kind() == "rage":
		add_resource(float(spec.resource.get("gain_on_damage_dealt", 0.0)))


func _flash_player() -> void:
	if _player == null:
		return
	_player.modulate = Color(1.0, 0.55, 0.55)
	var tween := create_tween()
	tween.tween_property(_player, "modulate", Color.WHITE, UITokens.MOTION_MED)


func _die() -> void:
	_dead = true
	_respawn_left = RESPAWN_TIME
	_cancel_cast()
	if _player != null:
		_player.velocity = Vector2.ZERO
		_player.movement_locked = true
		if _animator != null:
			_animator.visible = false
	player_died.emit()


func _respawn() -> void:
	_dead = false
	hp = max_hp()
	_set_resource(float(spec.resource.get("start", 0.0)))
	_set_charges(0)
	if _player != null:
		_player.global_position = _spawn_point
		_player.velocity = Vector2.ZERO
		_player.movement_locked = false
		if _animator != null:
			_animator.visible = true
	health_changed.emit(hp, max_hp())
	player_respawned.emit()


func _emit_vitals() -> void:
	health_changed.emit(hp, max_hp())
	resource_changed.emit(resource_value, resource_max(), resource_kind())
	charges_changed.emit(charges, CHARGES_MAX)
	buffs_changed.emit()