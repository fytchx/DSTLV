extends Node
## Headless behaviour checks for Milestone 1.5 + 2.
##
## Run: godot --headless --path . res://tests/run_tests.tscn
## Exit code 0 means every check passed.

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = []
var main: Node2D
var player: GreyboxPlayer
var combat: PlayerCombat
var dummy: TrainingDummy
var weapon: WeaponAutoAttack
var animator: ProceduralAnimator
var chaser: MeleeChaser
var caster: RangedCaster
var hud: BattleHUD


func _ready() -> void:
	await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate() as Node2D
	add_child(main)
	await frames(30)
	player = main.get_node("Player") as GreyboxPlayer
	combat = player.combat
	dummy = main.get_node("Enemies/TrainingDummy") as TrainingDummy
	weapon = player.get_node("WeaponAutoAttack") as WeaponAutoAttack
	animator = player.get_node("Rig") as ProceduralAnimator
	chaser = main.get_node("Enemies/MeleeChaser") as MeleeChaser
	caster = main.get_node("Enemies/RangedCaster") as RangedCaster
	hud = main.get_node("HUD/Root") as BattleHUD
	Settings.reset_defaults()
	# The two active archetypes stay passive for the movement and dummy checks so
	# the arena behaves like the quiet training room those checks describe; the
	# AI checks switch one archetype on at a time.
	chaser.aggressive = false
	caster.aggressive = false

	await test_rig_structure()
	await test_platform_layers()
	await test_joystick_jump()
	await test_drop_through()
	await test_facing_flip()
	await test_haste_formulas()
	await test_melee_autos_while_moving()
	await test_melee_autos_are_haste_scaled()
	await test_ranged_autos_pause_while_moving()
	await test_manual_facing_mode()
	await test_ability_and_cooldown()
	await test_damage_numbers()
	await test_spec_switch()
	await test_scorch_while_moving()
	await test_fireball_empowered_instant()
	await test_fireball_roots_player()
	await test_iron_fortress()
	await test_interrupt()
	await test_mana_regen()
	await test_swing_animation_trigger()
	await test_hit_stop_recovery()
	await test_camera_shake()
	await test_melee_chaser_aggro()
	await test_enemy_notice_beat()
	await test_chaser_climbs_platforms()
	await test_chaser_chains_ledges()
	await test_chaser_stops_hop_loop()
	await test_caster_cast_interrupt()
	await test_death_drops_loot()
	await test_loot_pickup()
	await test_stat_recalc_on_equip()
	await test_bag_overlay()
	await test_perf_overlay()
	await test_settings_store()
	await test_jump_height()
	await test_fall_gravity()
	await test_performance_settings()
	await test_hud_redraw_budget()
	await test_target_rule()
	await test_joystick_controls()
	await test_class_spec_armour()
	await test_world_modules()
	await test_vfx_layer()
	await test_arena_layout()
	await test_arena_reachability()
	await test_arena_camera()
	await test_spawn_markers_and_cap()

	_report()


# --- Harness ----------------------------------------------------------------

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func check(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("  PASS  %s" % name)
	else:
		_failed += 1
		var line: String = "%s%s" % [name, (" (" + detail + ")") if detail != "" else ""]
		_failures.append(line)
		print("  FAIL  %s" % line)


func _report() -> void:
	print("")
	print("RESULT %d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  failed: %s" % failure)
	get_tree().quit(0 if _failed == 0 else 1)


func settle_player(position: Vector2, time_frames: int = 20) -> void:
	player.global_position = position
	player.velocity = Vector2.ZERO
	await frames(time_frames)


func park_joystick() -> void:
	player._joystick.output = Vector2.ZERO
	await frames(2)


# --- Rig --------------------------------------------------------------------

func test_rig_structure() -> void:
	print("[rig]")
	var bones: Array[Bone2D] = animator.bones()
	var names: PackedStringArray = []
	for bone: Bone2D in bones:
		if bone != null:
			names.append(bone.name)
	check("rig has 7 bones", names.size() == 7, str(names))
	check("bone chain Hip -> Torso -> Head",
		animator.get_node_or_null("Hip_Bone/Torso_Bone/Head_Bone") != null)
	check("arm and leg bones present",
		animator.get_node_or_null("Hip_Bone/Torso_Bone/Arm_R_Bone") != null
		and animator.get_node_or_null("Hip_Bone/Torso_Bone/Arm_L_Bone") != null
		and animator.get_node_or_null("Hip_Bone/Leg_L_Bone") != null
		and animator.get_node_or_null("Hip_Bone/Leg_R_Bone") != null)
	var sockets: Dictionary = animator.sockets()
	var missing: PackedStringArray = []
	for key: String in sockets.keys():
		if sockets[key] == null:
			missing.append(key)
	check("all 6 equipment sockets exist", missing.is_empty(), str(missing))
	check("armour pieces hang on their sockets",
		animator.get_node_or_null("Hip_Bone/Torso_Bone/Head_Bone/HelmSocket/Helm_Sprite") != null
		and animator.get_node_or_null("Hip_Bone/Torso_Bone/ChestSocket/Chest_Sprite") != null
		and animator.get_node_or_null("Hip_Bone/Torso_Bone/CloakSocket/Cloak_Sprite") != null
		and animator.get_node_or_null("Hip_Bone/LegsSocket") != null)
	check("feet at origin (hip above 0)", animator._hip.position.y < 0.0)
	check("static rectangle replaced by skeleton root",
		animator is Skeleton2D and main.get_node_or_null("Player/CollisionShape2D") != null)


func test_platform_layers() -> void:
	print("[platforms]")
	var platform_a: StaticBody2D = main.get_node("Arena/PlatformA")
	var shape: CollisionShape2D = platform_a.get_node("PlatformShape")
	check("platforms on one_way_platforms layer 4", platform_a.collision_layer == 8)
	check("platform shapes are one-way", shape.one_way_collision)
	check("player collides with world + one-way layer",
		player.collision_mask & 1 and player.collision_mask & 8)


func test_joystick_jump() -> void:
	print("[joystick jump]")
	await settle_player(Vector2(200, 768), 30)
	check("player starts grounded", player.is_on_floor(), str(player.global_position))
	player._joystick.output = Vector2(0, -0.85)
	await frames(3)
	check("joystick up past -0.60 jumps", player.velocity.y < -200.0, "vy=%.0f" % player.velocity.y)
	await frames(40)
	player._joystick.output = Vector2.ZERO
	await frames(60)
	check("lands again", player.is_on_floor())
	# Below the threshold there must be no jump.
	await settle_player(Vector2(200, 768), 20)
	var before: float = player.velocity.y
	player._joystick.output = Vector2(0, -0.40)
	await frames(3)
	check("soft joystick up does not jump", absf(player.velocity.y - before) < 1.0
		or player.is_on_floor())
	await park_joystick()


func test_drop_through() -> void:
	print("[drop-through]")
	await settle_player(Vector2(230, 610), 40)
	check("lands on one-way platform", player.is_on_floor() and absf(player.global_position.y - 640.0) < 3.0,
		"y=%.1f" % player.global_position.y)
	var start_y: float = player.global_position.y
	player._joystick.output = Vector2(0, 0.9)
	await frames(3)
	check("joystick down triggers drop", player.drop_through_active)
	check("one-way layer disabled while dropping",
		not player.get_collision_mask_value(4))
	await frames(20)
	check("dropped below platform", player.global_position.y > start_y + 10.0,
		"y=%.1f" % player.global_position.y)
	check("collision restored after 0.20 s", player.get_collision_mask_value(4))
	await park_joystick()
	await settle_player(Vector2(200, 768), 20)


func test_facing_flip() -> void:
	print("[facing]")
	player._joystick.output = Vector2(-0.9, 0)
	await frames(4)
	check("rig flips left", is_equal_approx(animator.scale.x, -1.0), str(animator.scale.x))
	var shape: CollisionShape2D = main.get_node("Player/CollisionShape2D")
	check("collision shape unaffected by flip", is_equal_approx(absf(shape.scale.x), 1.0))
	player._joystick.output = Vector2(0.9, 0)
	await frames(4)
	check("rig flips right", is_equal_approx(animator.scale.x, 1.0))
	await park_joystick()


# --- Haste ------------------------------------------------------------------

func test_haste_formulas() -> void:
	print("[haste]")
	var stats := StatBlock.new()
	stats.haste = 0.25
	check("effective APS = base * (1 + haste)",
		is_equal_approx(stats.effective_aps(2.0), 2.5), str(stats.effective_aps(2.0)))
	check("effective cast time = base / (1 + haste)",
		is_equal_approx(stats.effective_time(1.6), 1.28), str(stats.effective_time(1.6)))
	check("GCD floor holds at 0.75 s", is_equal_approx(stats.effective_gcd(1.5), 1.2))
	var slow := StatBlock.new()
	slow.haste = 1.0
	check("GCD clamps to 0.75 floor", is_equal_approx(slow.effective_gcd(1.5), 0.75))
	check("cooldown only scales when flagged",
		is_equal_approx(stats.effective_cooldown(6.0, true), 4.8)
		and is_equal_approx(stats.effective_cooldown(6.0, false), 6.0))


func test_melee_autos_while_moving() -> void:
	print("[melee autos]")
	await settle_player(Vector2(470, 768), 25)
	combat.set_spec("guardian")
	await frames(5)
	var before: int = weapon.swings_fired
	player._joystick.output = Vector2(0.35, 0)
	await frames(90)
	check("melee weapon swings while moving",
		weapon.swings_fired > before and not weapon.is_ranged,
		"swings=%d" % (weapon.swings_fired - before))
	await park_joystick()
	await settle_player(Vector2(470, 768), 15)


func test_melee_autos_are_haste_scaled() -> void:
	print("[haste on autos]")
	var base_interval: float = 1.0 / weapon.aps
	var hasted_interval: float = 1.0 / (weapon.aps * (1.0 + combat.stats.haste))
	check("swing interval shortens with haste", hasted_interval < base_interval,
		"%.3f < %.3f" % [hasted_interval, base_interval])
	check("shield slam cooldown is haste-reduced",
		is_equal_approx(combat.cooldown_total(0), 6.0 / (1.0 + combat.stats.haste)),
		"%.2f" % combat.cooldown_total(0))


func test_ranged_autos_pause_while_moving() -> void:
	print("[ranged autos]")
	combat.set_spec("fire")
	await settle_player(Vector2(400, 768), 20)
	dummy.hp = dummy.max_hp
	var before: int = weapon.swings_fired
	player._joystick.output = Vector2(0.5, 0)
	await frames(70)
	check("ranged weapon does not fire while moving",
		weapon.swings_fired == before, "swings=%d" % (weapon.swings_fired - before))
	await park_joystick()
	await frames(70)
	check("ranged weapon fires when planted", weapon.swings_fired > before,
		"swings=%d" % (weapon.swings_fired - before))


func test_manual_facing_mode() -> void:
	print("[targeting]")
	combat.set_spec("guardian")
	await settle_player(Vector2(400, 768), 15)
	player.facing = -1
	var nearest: Node2D = CombatMath.nearest_enemy(player.global_position, 900.0, 0)
	check("auto-target finds the dummy regardless of facing", nearest == dummy)
	var behind: Node2D = CombatMath.nearest_enemy(player.global_position, 900.0, -1)
	check("manual facing ignores enemies behind", behind != dummy or behind == null)
	combat.auto_target = false
	weapon.auto_target = false
	var before: int = weapon.swings_fired
	await frames(60)
	check("facing mode does not auto-swing at a target behind",
		weapon.swings_fired == before or player.facing > 0,
		"swings=%d" % (weapon.swings_fired - before))
	combat.auto_target = true
	weapon.auto_target = true


# --- Abilities --------------------------------------------------------------

func test_ability_and_cooldown() -> void:
	print("[abilities]")
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 15)
	dummy.hp = dummy.max_hp
	var hp_before: float = dummy.hp
	var rage_before: float = combat.resource_value
	var activated: bool = combat.try_activate(0)
	await frames(3)
	check("shield slam activates", activated)
	check("shield slam damages the dummy", dummy.hp < hp_before,
		"hp %.0f -> %.0f" % [hp_before, dummy.hp])
	check("rage spent and regenerated by the hit",
		combat.resource_value < rage_before + 6.0 + 1.0)
	check("shield slam on cooldown", combat.cooldown_at(0) > 0.0)
	check("GCD started", combat.gcd_left > 0.0)
	var blocked: bool = not combat.try_activate(1)
	check("second ability blocked by GCD", blocked)


func test_damage_numbers() -> void:
	print("[damage numbers]")
	dummy.hp = dummy.max_hp
	combat.gcd_left = 0.0
	combat.cooldowns[0] = 0.0
	combat.try_activate(0)
	await frames(2)
	var count: int = main.find_children("*", "DamageNumber", true, false).size()
	check("floating damage number spawned", count > 0, "count=%d" % count)
	# T2: the weapon auto attack was the named path with no popup.
	weapon._apply_to(dummy, 3.0, false)
	await frames(2)
	var after: int = main.find_children("*", "DamageNumber", true, false).size()
	check("weapon auto attack pops a number", after > count, "count=%d -> %d" % [count, after])


func test_spec_switch() -> void:
	print("[spec switch]")
	combat.cycle_spec()
	await frames(2)
	check("cycled to Fire", combat.spec.id == "fire")
	check("fire uses mana", combat.resource_kind() == "mana")
	check("fire weapon is ranged", weapon.is_ranged)
	check("six abilities loaded", combat.spec.abilities.size() == 6)
	check("fireball roots the caster",
		combat.spec.ability_at(1) != null and not combat.spec.ability_at(1).can_cast_while_moving)
	check("scorch casts while moving",
		combat.spec.ability_at(0) != null and combat.spec.ability_at(0).can_cast_while_moving)
	check("loadout swaps to the staff", animator._off_hand.visible == false)
	check("combat resets vitals on spec change",
		is_equal_approx(combat.hp, combat.max_hp()) and combat.cooldowns[0] == 0.0)


func test_scorch_while_moving() -> void:
	print("[scorch]")
	await settle_player(Vector2(400, 768), 15)
	dummy.hp = dummy.max_hp
	dummy.global_position = Vector2(400, 768)
	var charges_before: int = combat.charges
	player._joystick.output = Vector2(0.6, 0)
	await frames(3)
	combat.gcd_left = 0.0
	var ok: bool = combat.try_activate(0)
	await frames(2)
	check("scorch activates while running", ok and not combat.is_casting())
	check("scorch builds a Heating Up charge", combat.charges == charges_before + 1,
		"charges=%d" % combat.charges)
	await park_joystick()


func test_fireball_empowered_instant() -> void:
	print("[fireball]")
	combat.set_spec("fire")
	await settle_player(Vector2(420, 768), 15)
	dummy.global_position = Vector2(460, 768)
	dummy.hp = dummy.max_hp
	combat.charges = 2
	combat.gcd_left = 0.0
	var hp_before: float = dummy.hp
	var ok: bool = combat.try_activate(1)
	await frames(4)
	check("charged fireball is instant", ok and not combat.is_casting())
	check("charged fireball consumes charges", combat.charges == 0)
	check("charged fireball hits hard", dummy.hp < hp_before - 30.0,
		"hp %.0f -> %.0f" % [hp_before, dummy.hp])


func test_fireball_roots_player() -> void:
	print("[fireball cast]")
	combat.set_spec("fire")
	await settle_player(Vector2(420, 768), 15)
	dummy.global_position = Vector2(460, 768)
	combat.gcd_left = 0.0
	var ok: bool = combat.try_activate(1)
	await frames(2)
	check("unempowered fireball starts a cast", ok and combat.is_casting())
	check("cast locks movement", player.movement_locked)
	check("cast time is haste-reduced",
		combat._cast_total < 1.6 and combat._cast_total > 1.0,
		"cast=%.2f" % combat._cast_total)
	var swings_before: int = weapon.swings_fired
	await frames(40)
	check("auto-attacks pause during a cast", weapon.swings_fired == swings_before,
		"swings=%d" % (weapon.swings_fired - swings_before))
	await frames(90)
	check("cast completes and unlocks", not combat.is_casting() and not player.movement_locked)
	check("cast left a cooldown-free ability on GCD", combat.gcd_left > 0.0)


func test_iron_fortress() -> void:
	print("[iron fortress]")
	combat.set_spec("guardian")
	await frames(2)
	combat.gcd_left = 0.0
	var ok: bool = combat.try_activate(4)
	await frames(3)
	check("iron fortress activates", ok)
	check("shield arm raises", animator.guard_active)
	var hp_before: float = combat.hp
	combat.hurt(100.0, "Physical")
	var taken: float = hp_before - combat.hp
	check("damage reduction applies", taken < 80.0, "taken=%.1f" % taken)
	combat._buff_until["iron_fortress"] = 0.0
	await frames(3)
	check("guard drops when the buff expires", not animator.guard_active)


func test_interrupt() -> void:
	print("[interrupt]")
	combat.set_spec("guardian")
	await settle_player(Vector2(440, 768), 15)
	dummy.global_position = Vector2(480, 768)
	dummy._cast_left = 1.0
	dummy.cast_total = 1.3
	check("dummy is casting", dummy.is_casting())
	combat.gcd_left = 0.0
	combat.cooldowns[3] = 0.0
	var ok: bool = combat.try_activate(3)
	await frames(2)
	check("interrupt activates", ok)
	check("enemy cast cancelled", not dummy.is_casting())


func test_mana_regen() -> void:
	print("[mana]")
	combat.set_spec("fire")
	combat.resource_value = 30.0
	var before: float = combat.resource_value
	await frames(30)
	check("mana regenerates over time", combat.resource_value > before + 1.0,
		"%.1f -> %.1f" % [before, combat.resource_value])


func test_swing_animation_trigger() -> void:
	print("[animation]")
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 15)
	combat.gcd_left = 0.0
	combat.cooldowns[0] = 0.0
	animator._swing_blend = 0.0
	combat.try_activate(0)
	await frames(1)
	check("melee ability triggers the swing arc", animator._swing_blend > 0.5,
		"blend=%.2f" % animator._swing_blend)
	check("arm bone actually rotates", absf(animator._arm_r.rotation) > 0.05,
		"rot=%.2f" % animator._arm_r.rotation)
	await frames(40)
	check("swing settles back to neutral", animator._swing_blend < 0.1)


# --- Milestone 3: juice, archetypes and loot --------------------------------

func test_hit_stop_recovery() -> void:
	print("[hit stop]")
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 10)
	CombatFeedback.hit_stop(0.05)
	check("hit stop slows the clock to 0.05", is_equal_approx(Engine.time_scale, 0.05),
		str(Engine.time_scale))
	check("hit stop reports itself active", CombatFeedback.is_hit_stop_active())
	# The stop timer ignores time_scale, so recovery is 0.2 real seconds, not 4.
	await get_tree().create_timer(0.2, true, false, true).timeout
	check("hit stop recovers to normal speed", is_equal_approx(Engine.time_scale, 1.0),
		str(Engine.time_scale))
	check("clock is clean for later checks", not CombatFeedback.is_hit_stop_active())


func test_camera_shake() -> void:
	print("[camera shake]")
	var camera := main.get_node("Camera") as ShakeCamera
	# Silence auto-attacks: their own small hit shakes would restart the envelope
	# while the check waits for the camera to settle.
	weapon.set_process(false)
	weapon.set_physics_process(false)
	camera.reset()
	await get_tree().process_frame
	CombatFeedback.shake(0.8, 0.2)
	await get_tree().process_frame
	await get_tree().process_frame
	check("shake bumps the camera", camera.offset.length() > 0.5, str(camera.offset))
	check("shake tracked as active", camera.is_shaking())
	await get_tree().create_timer(0.35).timeout
	check("shake settles back to zero", camera.offset.is_zero_approx(), str(camera.offset))
	weapon.set_process(true)
	weapon.set_physics_process(true)


func test_melee_chaser_aggro() -> void:
	print("[enemy aggro]")
	combat.set_spec("guardian")
	await settle_player(Vector2(460, 768), 8)
	chaser.global_position = Vector2(250, 768)
	chaser.velocity = Vector2.ZERO
	chaser._attack_wait = 2.0
	chaser.aggressive = true
	var start_distance: float = chaser.player_distance()
	await frames(30)
	check("chaser closes on the player", chaser.player_distance() < start_distance - 20.0,
		"%.0f -> %.0f" % [start_distance, chaser.player_distance()])
	check("chaser flagged as aggroed", chaser.aggroed)

	chaser.global_position = player.global_position + Vector2(-50, 0)
	chaser._attack_wait = 0.0
	var hp_before: float = combat.hp
	await frames(6)
	check("chaser telegraphs its swing", chaser.is_casting(),
		"cast=%.2f" % chaser._cast_left)
	check("telegraph costs no hp yet", is_equal_approx(combat.hp, hp_before))
	await frames(60)
	check("telegraphed swing lands", chaser.attacks_landed > 0)
	check("swing took player hp", combat.hp < hp_before,
		"%.0f -> %.0f" % [hp_before, combat.hp])
	chaser.aggressive = false


func test_chaser_climbs_platforms() -> void:
	print("[enemy platforming]")
	check("enemy gravity matches the player's", is_equal_approx(EnemyBase.GRAVITY, player.gravity),
		"%.0f vs %.0f" % [EnemyBase.GRAVITY, player.gravity])
	chaser.aggressive = true
	chaser.aggro_range = 900.0
	chaser.attack_interval = 99.0
	chaser._attack_wait = 99.0

	# Player parked on the low ledge (top y=640); chaser starts on the ground.
	await settle_player(Vector2(230, 630), 30)
	chaser.global_position = Vector2(120, 768)
	chaser.velocity = Vector2.ZERO
	var low_ok: bool = await chaser_settles(func(y: float) -> bool: return y < 660.0, 600)
	check("chaser climbs onto the low ledge", low_ok, "feet y=%.0f" % chaser.global_position.y)

	# Player back on the ground; chaser stranded on the low ledge must come down.
	await settle_player(Vector2(230, 768), 30)
	chaser.global_position = Vector2(230, 630)
	chaser.velocity = Vector2.ZERO
	var down_ok: bool = await chaser_settles(func(y: float) -> bool: return y > 740.0, 600)
	check("chaser drops off a ledge to reach the player", down_ok, "feet y=%.0f" % chaser.global_position.y)
	chaser.aggressive = false
	chaser.aggro_range = 300.0
	chaser.attack_interval = 2.4
	chaser.global_position = Vector2(110, 768)
	chaser.velocity = Vector2.ZERO


## Run physics frames until the chaser stands on a floor whose feet-y passes
## `at_height`, or give up. Hit-stop slows game time, so a frame budget alone
## would make this flaky.
func chaser_settles(at_height: Callable, max_frames: int) -> bool:
	for i in max_frames:
		await get_tree().physics_frame
		if chaser.is_on_floor() and at_height.call(chaser.global_position.y):
			return true
	return false


func test_chaser_chains_ledges() -> void:
	print("[enemy ledge chain]")
	chaser.aggressive = true
	chaser.aggro_range = 900.0
	chaser.attack_interval = 99.0
	chaser._attack_wait = 99.0
	chaser._hop_fails = 0
	chaser._hop_rest = 0.0

	# Player parked on the high ledge (top y=508), out of one-hop reach from the
	# ground: the grunt must land on the low ledge (top y=640) first, then jump
	# again from there.
	await settle_player(Vector2(500, 498), 30)
	chaser.global_position = Vector2(120, 768)
	chaser.velocity = Vector2.ZERO
	var chained: bool = await chaser_settles(func(y: float) -> bool: return y < 530.0, 900)
	check("chaser chains low ledge then high ledge", chained,
		"feet y=%.0f x=%.0f" % [chaser.global_position.y, chaser.global_position.x])
	chaser.aggressive = false
	chaser.aggro_range = 300.0
	chaser.attack_interval = 2.4
	chaser.global_position = Vector2(110, 768)
	chaser.velocity = Vector2.ZERO


## A hop that lands back at the height it took off from is no progress. Two of
## those in a row must make the grunt stop hopping for a few seconds instead of
## bouncing in place forever.
func test_chaser_stops_hop_loop() -> void:
	print("[enemy hop fatigue]")
	chaser.aggressive = false
	chaser._hop_fails = 0
	chaser._hop_rest = 0.0
	await settle_player(Vector2(620, 768), 6)
	chaser.global_position = Vector2(150, 768)
	chaser.velocity = Vector2.ZERO
	await frames(6)

	for attempt in 2:
		chaser._hop_wait = 0.0
		chaser._hop(10.0, 1.0)
		await frames(1)
		var landed: bool = false
		for i in 90:
			await get_tree().physics_frame
			if not chaser._hop_airborne:
				landed = true
				break
		check("dud hop %d comes back down" % (attempt + 1), landed and chaser.is_on_floor(),
			"airborne=%s" % str(chaser._hop_airborne))

	check("two dud hops start a rest", chaser._hop_rest > 2.0, "rest=%.2f" % chaser._hop_rest)
	chaser._hop_wait = 0.0
	chaser._hop(10.0, 1.0)
	await frames(3)
	check("no hopping while resting", chaser.is_on_floor() and chaser.velocity.y >= -1.0,
		"vy=%.0f rest=%.2f" % [chaser.velocity.y, chaser._hop_rest])

	chaser._hop_rest = 0.0
	chaser._hop_fails = 0
	chaser.global_position = Vector2(110, 768)
	chaser.velocity = Vector2.ZERO


func test_caster_cast_interrupt() -> void:
	print("[caster interrupt]")
	# Keep the dummy (which telegraphs swings of its own) out of interrupt range.
	dummy.global_position = Vector2(680, 768)
	caster.aggressive = true
	caster.global_position = Vector2(560, 768)
	caster.velocity = Vector2.ZERO
	caster._attack_wait = 0.0
	await settle_player(Vector2(440, 768), 4)
	await frames(20)
	check("acolyte opens a visible cast", caster.is_casting(),
		"progress=%.2f" % caster.cast_progress())
	combat.gcd_left = 0.0
	combat.cooldowns[3] = 0.0
	combat._cast_ability = null
	var activated: bool = combat.try_activate(3)
	check("interrupt activates against a casting enemy", activated, combat.last_failure())
	check("acolyte cast cancelled", caster.last_cast_interrupted)
	check("cast bar cleared", not caster.is_casting())
	caster.aggressive = false


func test_death_drops_loot() -> void:
	print("[death loot]")
	chaser.global_position = Vector2(360, 768)
	await frames(4)
	var before_count: int = get_tree().get_nodes_in_group("loot").size()
	chaser.hp = 1.0
	chaser.take_damage(500.0, "Physical", true, player)
	await frames(2)
	check("enemy dies from the blow", not chaser.is_alive())
	var dropped: int = get_tree().get_nodes_in_group("loot").size() - before_count
	check("death drops 1-2 pickups", dropped >= 1 and dropped <= 2, "drops=%d" % dropped)
	chaser._respawn_left = 0.05
	await frames(8)
	check("enemy respawns for continuous testing",
		chaser.is_alive() and is_equal_approx(chaser.hp, chaser.max_hp),
		"hp=%.0f" % chaser.hp)


func test_loot_pickup() -> void:
	print("[loot pickup]")
	await settle_player(Vector2(460, 768), 6)
	var bag_before: int = player.inventory.bag.size()
	var item := LootTable.roll_gear()
	var pickup := LootPickup.for_item(item)
	var parent: Node2D = main.get_node("Enemies") as Node2D
	parent.add_child(pickup)
	pickup.global_position = player.global_position + Vector2(76, -30)
	await frames(3)
	check("pickup bounces in the arena",
		is_instance_valid(pickup) and pickup.velocity.length() > 0.0)
	await frames(90)
	check("pickup magnetizes into the bag", player.inventory.bag.has(item),
		"bag %d -> %d" % [bag_before, player.inventory.bag.size()])


func test_stat_recalc_on_equip() -> void:
	print("[equipment]")
	var inventory: Inventory = player.inventory
	var haste_before: float = combat.stats.haste
	var aps_before: float = weapon.effective_aps()
	var hp_before: float = combat.max_hp()
	var item := LootItem.new()
	item.display_name = "Warden's Ember Sallet"
	item.slot = "helm"
	item.rarity = "rare"
	item.bonuses = {"haste": 0.10, "strength": 6.0, "stamina": 2.0}
	inventory.add_item(item)
	check("gear lands in the bag", inventory.bag.has(item))
	inventory.equip(item)
	check("tap-to-equip fills the slot", inventory.equipped_in("helm") == item)
	check("haste recalculated on equip",
		is_equal_approx(combat.stats.haste, haste_before + 0.10),
		"%.3f -> %.3f" % [haste_before, combat.stats.haste])
	check("haste raises weapon speed", weapon.effective_aps() > aps_before,
		"%.2f -> %.2f" % [aps_before, weapon.effective_aps()])
	check("strength recalculated on equip",
		is_equal_approx(combat.stats.strength, combat.base_stats.strength + 6.0),
		"%.1f vs %.1f" % [combat.stats.strength, combat.base_stats.strength + 6.0])
	check("stamina raises max hp", combat.max_hp() > hp_before,
		"%.0f -> %.0f" % [hp_before, combat.max_hp()])
	check("weapon dps sheet value is live", combat.weapon_dps() > 0.0,
		"%.1f" % combat.weapon_dps())
	inventory.unequip("helm")
	inventory.bag.erase(item)
	check("unequip restores the base haste",
		is_equal_approx(combat.stats.haste, haste_before),
		"%.3f" % combat.stats.haste)


func test_bag_overlay() -> void:
	print("[bag overlay]")
	var button := hud.get_node("BagButton") as Button
	check("bag button sits in the console header", button != null)
	var item := LootItem.new()
	item.display_name = "Cindered Treads"
	item.slot = "legs"
	item.rarity = "uncommon"
	item.bonuses = {"haste": 0.03}
	player.inventory.add_item(item)
	button.pressed.emit()
	await frames(2)
	check("bag overlay opens over the console", hud.bag.is_open())
	var rows: int = hud.bag.find_children("*", "Button", true, false).size()
	check("overlay lists the picked-up item", rows >= 2, "buttons=%d" % rows)
	button.pressed.emit()
	await frames(2)
	check("bag overlay closes", not hud.bag.is_open())
	player.inventory.bag.erase(item)


func test_enemy_notice_beat() -> void:
	print("[enemy notice]")
	chaser.aggressive = false
	chaser.aggroed = false
	chaser._spotted = false
	chaser._notice_left = 0.0
	chaser._cast_left = 0.0
	chaser.global_position = player.global_position + Vector2(-40, 0)
	chaser._attack_wait = 0.0
	chaser.aggressive = true
	await frames(2)
	check("first sight starts a notice beat", chaser.notice_left() > 0.0,
		"%.2f" % chaser.notice_left())
	var accepted: bool = chaser.begin_cast("Cleave", 0.4)
	check("no cast may start during the notice", not accepted and not chaser.is_casting())
	await frames(int(ceil(chaser.aggro_notice * 60.0)) + 8)
	check("notice expires", chaser.notice_left() <= 0.0, "%.2f" % chaser.notice_left())
	chaser.aggressive = false


func test_class_spec_armour() -> void:
	print("[class spec armour]")
	combat.set_spec("guardian")
	await frames(2)
	var guardian_helm: Sprite2D = animator.gear_piece("helm")
	check("guardian helm loads its texture", guardian_helm != null and guardian_helm.texture != null)
	check("guardian spec is recorded", animator.gear_spec() == "guardian", animator.gear_spec())
	var guardian_texture: Texture2D = guardian_helm.texture if guardian_helm != null else null
	animator.equip_spec_set("fire")
	await frames(2)
	var fire_helm: Sprite2D = animator.gear_piece("helm")
	check("fire helm loads a different design",
		fire_helm != null and fire_helm.texture != null and fire_helm.texture != guardian_texture)
	check("armour covers all four slots",
		animator.gear_piece("helm") != null and animator.gear_piece("chest") != null
		and animator.gear_piece("legs") != null and animator.gear_piece("cloak") != null)
	var boot_l: Sprite2D = animator.get_node_or_null("Hip_Bone/Leg_L_Bone/Boot_L") as Sprite2D
	var boot_r: Sprite2D = animator.get_node_or_null("Hip_Bone/Leg_R_Bone/Boot_R") as Sprite2D
	check("legs texture feeds two rigid boot sprites",
		boot_l != null and boot_r != null and boot_l.texture == boot_r.texture
		and boot_l.region_rect.position.x == 0.0 and boot_r.region_rect.position.x == 64.0)

	animator.set_gear_tier(1)
	await frames(2)
	var t1: Color = fire_helm.modulate if fire_helm != null else Color.WHITE
	var t1_glow: float = animator.gear_glow()
	animator.set_gear_tier(3)
	await frames(2)
	var t3: Color = fire_helm.modulate if fire_helm != null else Color.WHITE
	check("tier 3 brightens the armour", t3.v > t1.v, "%.2f -> %.2f" % [t1.v, t3.v])
	check("tier 3 turns the rune glow on", animator.gear_glow() > t1_glow)
	combat.set_gear_tier(2)
	check("tier runs through combat to the rig", animator.gear_tier() == 2)
	combat.set_gear_tier(1)
	combat.set_spec("guardian")
	await frames(2)


func test_world_modules() -> void:
	print("[world modules]")
	var chamber: Node2D = load("res://scenes/world/dungeon_chamber.tscn").instantiate() as Node2D
	add_child(chamber)
	await frames(2)
	var kinds: Array[int] = []
	for child: Node in chamber.get_children():
		if child is ArenaModule:
			kinds.append(int((child as ArenaModule).kind))
	check("chamber offers floor, platform, one-way ledge and hazard",
		kinds.has(0) and kinds.has(1) and kinds.has(2) and kinds.has(3), str(kinds))
	var ledge: ArenaModule = chamber.get_node("LedgeOneWay") as ArenaModule
	check("one-way ledge sits on the one-way layer", ledge.collision_layer == 8)
	check("module adds its own collision shape",
		ledge.get_node_or_null("CollisionShape2D") != null)
	chamber.queue_free()
	await frames(2)

	var env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	check("main scene has a WorldEnvironment", env != null)
	if env != null and env.environment != null:
		check("HDR glow is enabled at 0.6", env.environment.glow_enabled
			and is_equal_approx(env.environment.glow_intensity, 0.6),
			"%.2f" % env.environment.glow_intensity)
		check("glow threshold sits at 1.0", is_equal_approx(env.environment.glow_hdr_threshold, 1.0))


func test_vfx_layer() -> void:
	print("[vfx]")
	check("combat owns a pooled vfx layer", combat._vfx != null)
	var layer := VfxLayer.new()
	add_child(layer)
	await frames(2)
	check("pools are prewarmed", layer.pool_size("impact") >= 4 and layer.pool_size("slash") >= 2,
		"impact=%d slash=%d" % [layer.pool_size("impact"), layer.pool_size("slash")])
	layer.play("impact", Vector2.ZERO, Color.ORANGE)
	layer.play("slash", Vector2.ZERO, Color.ORANGE, 1)
	check("impact plays from the pool", layer.active_count("impact") == 1)
	check("slash plays from the pool", layer.active_count("slash") == 1)
	check("schools have their own colours",
		layer.school_color("fire") != layer.school_color("frost"))
	layer.queue_free()
	await frames(2)


# --- Arena ------------------------------------------------------------------

func ledge_rect(path: String) -> Rect2:
	var body: StaticBody2D = main.get_node(path)
	var shape: CollisionShape2D = body.get_node("PlatformShape")
	var rect := shape.shape as RectangleShape2D
	return Rect2(body.position - rect.size * 0.5, rect.size)


func test_arena_layout() -> void:
	print("[arena layout]")
	var ground_shape: CollisionShape2D = main.get_node("Arena/Ground/GroundShape")
	var ground_rect := ground_shape.shape as RectangleShape2D
	check("arena is 1536 x 832", is_equal_approx(ground_rect.size.x, 1536.0)
		and is_equal_approx(ground_rect.size.y, 64.0)
		and is_equal_approx((main.get_node("Arena/Backdrop") as Polygon2D).polygon[2].x, 1536.0))
	check("walls sit at both arena ends",
		is_equal_approx((main.get_node("Arena/WallLeft") as Node2D).position.x, 8.0)
		and is_equal_approx((main.get_node("Arena/WallRight") as Node2D).position.x, 1528.0))

	var expected := {
		"Arena/PlatformA": Rect2(128, 640, 256, 24),
		"Arena/PlatformB": Rect2(320, 512, 256, 24),
		"Arena/PlatformC": Rect2(640, 640, 256, 24),
		"Arena/PlatformD": Rect2(960, 512, 256, 24),
		"Arena/PlatformE": Rect2(1152, 640, 256, 24),
		"Arena/PlatformPerch": Rect2(640, 384, 256, 24),
	}
	var ok := true
	var detail := ""
	for path: String in expected:
		var rect: Rect2 = ledge_rect(path)
		if not rect.is_equal_approx(expected[path]):
			ok = false
			detail += "%s=%s " % [path, rect]
	check("six ledges sit on the ARENA.md tiers", ok, detail)
	check("every ledge is a one-way platform",
		(main.get_node("Arena/PlatformPerch/PlatformShape") as CollisionShape2D).one_way_collision
		and (main.get_node("Arena/PlatformPerch") as StaticBody2D).collision_layer == 8)


func test_arena_reachability() -> void:
	print("[arena reachability]")
	var apex: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	check("hero jump apex clears one tier", apex >= 128.0, "apex=%.0f" % apex)
	var ledges: Array[Rect2] = []
	for path: String in ["Arena/PlatformA", "Arena/PlatformB", "Arena/PlatformC",
			"Arena/PlatformD", "Arena/PlatformE", "Arena/PlatformPerch"]:
		ledges.append(ledge_rect(path))
	var ground := Rect2(0, 768, 1536, 24)
	var reached: Array[Rect2] = [ground]
	var changed := true
	while changed:
		changed = false
		for ledge: Rect2 in ledges:
			if reached.has(ledge):
				continue
			for source: Rect2 in reached:
				if can_jump(source, ledge, apex):
					reached.append(ledge)
					changed = true
					break
	var unreached: Array[String] = []
	for i in ledges.size():
		if not reached.has(ledges[i]):
			unreached.append(str(ledges[i].position))
	check("every ledge is reachable in jumps from the floor", unreached.is_empty(), str(unreached))


## True when a hero standing on `from` can land on `to` with a plain jump.
func can_jump(from: Rect2, to: Rect2, apex: float) -> bool:
	var rise: float = from.position.y - to.position.y
	if rise > apex:
		return false
	if rise <= 0.0:
		return true
	var gap: float = maxf(0.0, maxf(to.position.x - (from.position.x + from.size.x),
		from.position.x - (to.position.x + to.size.x)))
	var window: float = 2.0 * sqrt(player.jump_velocity * player.jump_velocity
		- 2.0 * player.gravity * rise) / player.gravity
	return gap <= player.move_speed * window


func test_arena_camera() -> void:
	print("[arena camera]")
	var camera := main.get_node("Camera") as ShakeCamera
	check("camera spans the arena and follows the hero",
		is_equal_approx(camera.arena_width, 1536.0) and camera.target == player)

	await settle_player(Vector2(800, 768), 45)
	check("camera scrolls toward the hero", camera.position.x > 760.0,
		"x=%.0f" % camera.position.x)

	await settle_player(Vector2(1500, 768), 90)
	check("camera stops at the right wall", camera.position.x <= 1176.01,
		"x=%.0f" % camera.position.x)

	await settle_player(Vector2(20, 768), 90)
	check("camera stops at the left wall", camera.position.x >= 359.99,
		"x=%.0f" % camera.position.x)
	await settle_player(Vector2(200, 768), 20)


func test_spawn_markers_and_cap() -> void:
	print("[spawn markers]")
	var spawner := main.get_node("Spawner") as EnemySpawner
	var ground_markers := 0
	var ledge_markers := 0
	for marker: SpawnMarker in spawner.markers:
		if marker.on_ledge:
			ledge_markers += 1
		else:
			ground_markers += 1
	check("arena has eight spawn markers", spawner.markers.size() == 8, str(spawner.markers.size()))
	check("five markers on the ground, three on ledges",
		ground_markers == 5 and ledge_markers == 3,
		"ground=%d ledges=%d" % [ground_markers, ledge_markers])
	check("living-enemy cap is 12", spawner.max_alive == 12)

	var dummy_scene: PackedScene = load("res://scenes/enemies/training_dummy.tscn")
	var marker: SpawnMarker = spawner.markers[0]
	var spawned: Node2D = spawner.spawn_at(marker, dummy_scene)
	check("spawner places an enemy on a marker",
		spawned != null and spawned.global_position.is_equal_approx(marker.global_position))
	if spawned != null:
		spawned.queue_free()
	await frames(2)

	var fakes: Array[Node2D] = []
	for i in spawner.max_alive:
		var fake := Node2D.new()
		fake.add_to_group("enemies")
		add_child(fake)
		fakes.append(fake)
	check("cap counts living enemies", spawner.alive_count() >= 12, str(spawner.alive_count()))
	check("spawner refuses past the cap", not spawner.can_spawn()
		and spawner.spawn_at(marker, dummy_scene) == null)
	for fake: Node2D in fakes:
		fake.queue_free()
	await frames(2)


func test_perf_overlay() -> void:
	print("[perf overlay]")
	var settings := hud.settings
	var overlay := hud.perf_overlay
	check("settings panel and perf overlay exist", settings != null and overlay != null)
	check("perf overlay starts hidden", not overlay.visible)

	var settings_button := hud.get_node("SettingsButton") as Button
	settings_button.pressed.emit()
	await frames(2)
	check("settings button opens the settings panel", settings.is_open())

	Settings.set_value("perf_overlay", true)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check("perf setting shows the overlay", overlay.visible)
	check("overlay reports FPS", overlay._fps_label.text.contains("FPS"),
		overlay._fps_label.text)
	check("overlay reports frame time", overlay._ms_label.text.contains("ms"),
		overlay._ms_label.text)
	check("overlay reports draw calls", overlay._draw_label.text.contains("draw calls"),
		overlay._draw_label.text)
	check("frame time is measured", overlay.frame_ms > 0.0, "%.2f" % overlay.frame_ms)

	Settings.set_value("perf_overlay", false)
	await frames(2)
	check("perf setting hides the overlay", not overlay.visible)

	(settings.get_node("CloseButton") as Button).pressed.emit()
	await frames(2)
	check("settings closes from its X", not settings.is_open())
	check("settings button label resets", settings_button.text == "SETTINGS",
		settings_button.text)


func test_settings_store() -> void:
	print("[settings store]")
	Settings.reset_defaults()
	var rows: Node = hud.settings.get_node("Scroll/Rows")
	check("settings list every option", rows.get_child_count() >= Settings.definitions().size(),
		"%d rows" % rows.get_child_count())
	var sections_seen: Dictionary = {}
	for option: Dictionary in Settings.definitions():
		sections_seen[option["section"]] = true
		check("row exists for %s" % option["id"],
			hud.settings.rows.has(option["id"]))
	check("all four sections are present", sections_seen.size() == 4,
		str(sections_seen.keys()))

	Settings.set_value("joystick_radius", 124.0)
	Settings.load_values()
	check("settings persist to disk", is_equal_approx(float(Settings.value("joystick_radius")), 124.0),
		str(Settings.value("joystick_radius")))
	Settings.set_value("fps_cap", 30)
	check("fps cap applies live", Engine.max_fps == 30, str(Engine.max_fps))
	Settings.set_value("joystick_deadzone", 0.99)
	check("range values clamp", is_equal_approx(float(Settings.value("joystick_deadzone")), 0.40),
		str(Settings.value("joystick_deadzone")))
	Settings.set_value("fps_cap", 60)
	Settings.reset_defaults()


# --- T30: jump height, gravity and performance settings ---------------------

func full_jump_height() -> float:
	return player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)


func park_for_jump() -> void:
	player.global_position = Vector2(200, 768)
	player.velocity = Vector2.ZERO
	player._joystick.is_active = false
	player._joystick.output = Vector2.ZERO
	player._jumping = false
	player._jump_from_stick = false
	player._buffer_from_stick = false
	player._joy_jump_latch = false
	player._jump_buffer = 0.0
	player._jump_pressed = false
	await frames(25)


func jump_rise(from_y: float = -1.0) -> float:
	var start_y: float = player.global_position.y if from_y < 0.0 else from_y
	var apex: float = start_y
	for i in 80:
		await get_tree().physics_frame
		apex = minf(apex, player.global_position.y)
	return start_y - apex


func test_jump_height() -> void:
	print("[jump height]")
	Settings.reset_defaults()
	var full: float = full_jump_height()
	check("a full jump is a sane arc", full > 100.0, "%.0f px" % full)

	await park_for_jump()
	player.request_jump()
	var rise: float = await jump_rise()
	check("button jump with the stick at neutral reaches full height",
		rise >= full * 0.9, "%.0f of %.0f px" % [rise, full])

	await park_for_jump()
	var tap_y: float = player.global_position.y
	player._joystick.is_active = true
	for i in 3:
		player._joystick.output = Vector2(0, -0.9)
		await get_tree().physics_frame
	player._joystick.is_active = false
	player._joystick.output = Vector2.ZERO
	rise = await jump_rise(tap_y)
	check("a quick stick tap keeps at least 60% of a full jump",
		rise >= full * 0.6, "%.0f%% of %.0f px" % [rise / full * 100.0, full])

	await park_for_jump()
	var hold_y: float = player.global_position.y
	player._joystick.is_active = true
	for i in 3:
		player._joystick.output = Vector2(0, -0.9)
		await get_tree().physics_frame
	player._joystick.output = Vector2.ZERO
	rise = await jump_rise(hold_y)
	player._joystick.is_active = false
	check("easing a held stick back still shortens the jump", rise < full * 0.95,
		"%.0f of %.0f px" % [rise, full])
	check("a shortened jump never drops below 60%", rise >= full * 0.6,
		"%.0f of %.0f px" % [rise, full])

	await park_for_jump()
	var start_y: float = player.global_position.y
	var apex: float = start_y
	player.request_jump()
	for i in 80:
		var nudging: bool = i >= 6 and i < 9
		player._joystick.is_active = nudging
		player._joystick.output = Vector2(0, -0.75) if nudging else Vector2.ZERO
		await get_tree().physics_frame
		apex = minf(apex, player.global_position.y)
	player._joystick.is_active = false
	rise = start_y - apex
	check("stick movement never cuts a jump the button started", rise >= full * 0.9,
		"%.0f of %.0f px" % [rise, full])


func test_fall_gravity() -> void:
	print("[fall gravity]")
	Settings.reset_defaults()
	await park_for_jump()
	player.global_position = Vector2(200, 560)
	player.velocity = Vector2.ZERO
	var start_y: float = player.global_position.y
	var fastest: float = 0.0
	var count: int = 15
	for i in count:
		await get_tree().physics_frame
		fastest = maxf(fastest, player.velocity.y)
	var t: float = count / 60.0
	var expected_speed: float = player.gravity * t
	var expected_drop: float = 0.5 * player.gravity * t * t
	var drop: float = player.global_position.y - start_y
	check("a fall speeds up at normal gravity",
		absf(fastest - expected_speed) <= expected_speed * 0.10,
		"%.0f vs %.0f px/s" % [fastest, expected_speed])
	check("a fall covers the normal distance",
		absf(drop - expected_drop) <= expected_drop * 0.15,
		"%.0f vs %.0f px" % [drop, expected_drop])
	check("nothing slows or boosts the fall", fastest > 0.0 and fastest <= expected_speed * 1.1,
		"%.0f px/s" % fastest)
	check("enemies fall at the hero's gravity",
		is_equal_approx(MeleeChaser.GRAVITY, player.gravity))


func test_performance_settings() -> void:
	print("[performance settings]")
	Settings.reset_defaults()
	var overlay: PerfOverlay = hud.perf_overlay
	Settings.set_value("fps_cap", 30)
	check("fps cap 30 applies", Engine.max_fps == 30, str(Engine.max_fps))
	Settings.set_value("fps_cap", 60)
	check("fps cap 60 applies", Engine.max_fps == 60, str(Engine.max_fps))

	var layer := VfxLayer.new()
	add_child(layer)
	await frames(2)
	Settings.set_value("particle_cap", 32)
	await frames(2)
	var nodes_low: int = get_tree().get_node_count()
	var fx_low: String = ""
	var total_low: int = layer.pool_size("impact") + layer.pool_size("slash") + layer.pool_size("cast")
	check("particle cap 32 shrinks the effect pool",
		layer.cap() == 32 and total_low <= 32, "%d effect nodes" % total_low)

	Settings.set_value("particle_cap", 128)
	await frames(2)
	var nodes_high: int = get_tree().get_node_count()
	var total_high: int = layer.pool_size("impact") + layer.pool_size("slash") + layer.pool_size("cast")
	check("particle cap 128 grows the effect pool", total_high > total_low,
		"%d -> %d effect nodes" % [total_low, total_high])
	check("particle cap 128 stays within its cap", total_high <= 128, str(total_high))
	check("particle cap changes the scene node count", nodes_high > nodes_low,
		"%d -> %d nodes" % [nodes_low, nodes_high])

	Settings.set_value("effects_quality", "low")
	await frames(2)
	layer.play("slash", Vector2.ZERO, Color.ORANGE, 1)
	layer.play("cast", Vector2.ZERO, Color.ORANGE, 1)
	check("low effects quality skips arcs and cast flashes",
		layer.active_count("slash") == 0 and layer.active_count("cast") == 0,
		"slash=%d cast=%d" % [layer.active_count("slash"), layer.active_count("cast")])
	layer.play("impact", Vector2.ZERO, Color.ORANGE)
	check("low effects quality still shows the hit spark",
		layer.active_count("impact") >= 1)

	Settings.set_value("effects_quality", "high")
	await frames(2)
	layer.play("slash", Vector2.ZERO, Color.ORANGE, 1)
	check("high effects quality plays swing arcs", layer.active_count("slash") == 1,
		str(layer.active_count("slash")))

	Settings.set_value("perf_overlay", true)
	await frames(3)
	check("overlay reports live effects and nodes",
		overlay._fx_label.text.contains("fx") and overlay._fx_label.text.contains("nodes"),
		overlay._fx_label.text)
	var text_high: String = overlay._fx_label.text
	check("overlay counts the effect nodes", overlay.nodes > 0, str(overlay.nodes))
	Settings.set_value("particle_cap", 32)
	await frames(3)
	check("overlay numbers follow the particle cap",
		overlay._fx_label.text != text_high,
		"%s -> %s" % [text_high, overlay._fx_label.text])
	Settings.set_value("perf_overlay", false)
	Settings.reset_defaults()
	layer.queue_free()
	await frames(2)


func test_hud_redraw_budget() -> void:
	print("[hud redraw budget]")
	var draws: int = 0
	var counter := func() -> void: draws += 1
	hud.draw.connect(counter)
	for i in 60:
		await get_tree().physics_frame
	hud.draw.disconnect(counter)
	check("the console does not redraw every frame", draws <= 15, "%d redraws in 60 frames" % draws)


func test_target_rule() -> void:
	print("[target rule]")
	var dummy: Node2D = main.get_node("Enemies/TrainingDummy")
	dummy.hp = dummy.max_hp
	await settle_player(Vector2(200, 768), 20)
	# The camera view starts at 0..720; this spot is far off the right edge.
	dummy.global_position = Vector2(1200, 768)
	await frames(2)
	var far_target: Node2D = CombatMath.nearest_enemy(player.global_position, 2000.0)
	check("single-target ignores off-screen enemies", far_target != dummy,
		str(far_target))
	var area: Array[Node] = CombatMath.enemies_in_radius(player.global_position, 2000.0)
	check("area effects still hit off-screen enemies", area.has(dummy))
	dummy.global_position = Vector2(400, 768)
	await frames(2)
	check("single-target picks an on-screen enemy",
		CombatMath.nearest_enemy(player.global_position, 2000.0) == dummy)
	dummy.global_position = Vector2(520, 768)


func test_joystick_controls() -> void:
	print("[joystick controls]")
	Settings.reset_defaults()
	Settings.set_value("joystick_radius", 120.0)
	Settings.set_value("joystick_size", 1.0)
	Settings.set_value("joystick_deadzone", 0.20)
	Settings.set_value("jump_button", true)
	await frames(2)
	check("joystick radius follows settings",
		is_equal_approx(player._joystick.base_radius, 120.0),
		str(player._joystick.base_radius))
	check("knob travels 85% of the base",
		is_equal_approx(player._joystick.max_offset, 102.0),
		str(player._joystick.max_offset))
	check("deadzone follows settings", is_equal_approx(player._joystick.deadzone, 0.20))
	check("jump button follows settings", hud.jump_button.visible)
	Settings.set_value("mirrored_layout", true)
	await frames(2)
	check("mirrored layout moves the joystick right",
		is_equal_approx(player._joystick.position.x, 420.0),
		str(player._joystick.position.x))
	Settings.set_value("mirrored_layout", false)

	await settle_player(Vector2(200, 768), 20)
	player._joystick.output = Vector2(0.70, -0.70)
	await frames(3)
	check("diagonal up is outside the jump cone", player.is_on_floor())
	player._joystick.output = Vector2.ZERO
	await frames(2)
	player._joystick.output = Vector2(0.0, -0.75)
	await frames(3)
	check("near-vertical up jumps", not player.is_on_floor(), "y=%.0f" % player.global_position.y)
	player._joystick.output = Vector2.ZERO
	await frames(30)

	# Jump buffer: press just before landing still jumps on touchdown.
	await settle_player(Vector2(200, 768), 30)
	player.velocity = Vector2(0, 300)
	player.global_position = Vector2(200, 700)
	await frames(2)
	player.request_jump()
	await frames(8)
	check("jump press near landing buffers", player.velocity.y < 0.0,
		"vy=%.0f" % player.velocity.y)
	await settle_player(Vector2(200, 768), 30)

	# Variable height: easing the stick back down cuts the rise short.
	player._joystick.output = Vector2(0.0, -0.75)
	await frames(3)
	var rising: float = player.velocity.y
	player._joystick.output = Vector2.ZERO
	await frames(2)
	var floor_speed: float = -sqrt(2.0 * player.gravity * full_jump_height() * (1.0 - player.MIN_JUMP_FRACTION))
	check("releasing the stick cuts the jump but keeps it above the 60% floor",
		rising < -300.0 and player.velocity.y > rising and player.velocity.y > floor_speed,
		"%.0f -> %.0f (floor %.0f)" % [rising, player.velocity.y, floor_speed])
	await settle_player(Vector2(200, 768), 30)

	# Coyote time: a jump press just after leaving the floor still fires.
	await settle_player(Vector2(200, 768), 10)
	player.global_position = Vector2(200, 720)
	player.velocity = Vector2.ZERO
	await frames(1)
	player.request_jump()
	await frames(3)
	check("coyote time allows a late jump", player.velocity.y < 0.0,
		"vy=%.0f" % player.velocity.y)
	await settle_player(Vector2(200, 768), 30)
	Settings.reset_defaults()
	await frames(2)
