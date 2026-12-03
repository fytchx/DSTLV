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
	# The two active archetypes stay passive for the movement and dummy checks so
	# the arena behaves like the quiet training room those checks describe; the
	# AI checks switch one archetype on at a time.
	chaser.aggressive = false
	caster.aggressive = false

	await test_rig_structure()
	await test_platform_layers()
	await test_movement_pad()
	await test_pad_jump()
	await test_jump_windows()
	await test_jump_height_regression()
	await test_fall_matches_gravity()
	await test_drop_through()
	await test_facing_flip()
	await test_haste_formulas()
	await test_melee_autos_while_moving()
	await test_melee_autos_are_haste_scaled()
	await test_ranged_autos_pause_while_moving()
	await test_manual_facing_mode()
	await test_guardian_kit()
	await test_guardian_cleave()
	await test_guardian_slam()
	await test_charge_landing()
	await test_damage_numbers()
	await test_spec_switch()
	await test_scorch_while_moving()
	await test_fireball_empowered_instant()
	await test_fireball_roots_player()
	await test_mana_regen()
	await test_swing_animation_trigger()
	await test_animation_templates()
	await test_hit_stop_recovery()
	await test_camera_shake()
	await test_melee_chaser_aggro()
	await test_enemy_notice_beat()
	await test_chaser_climbs_platforms()
	await test_chaser_chains_ledges()
	await test_chaser_stops_hop_loop()
	await test_caster_opens_cast()
	await test_character_strip()
	await test_cue_bus()
	await test_death_drops_loot()
	await test_loot_pickup()
	await test_stat_recalc_on_equip()
	await test_bag_overlay()
	await test_settings_foundation()
	await test_tuning_panel()
	await test_perf_overlay()
	await test_hud_redraw_budget()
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
	player._pad.release()
	player.release_jump()
	await frames(2)


## Height gained from rise start (`start_y`) until upward speed reaches zero.
func measure_jump_apex(start_y: float, max_frames: int = 120) -> float:
	var top: float = start_y
	for i in max_frames:
		await get_tree().physics_frame
		top = minf(top, player.global_position.y)
		if i > 2 and player.velocity.y >= 0.0:
			break
	return start_y - top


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


## T32: the pad is a 3x3 grid; the outer cells are full-speed directions and
## the middle cell is neutral, so strafing is a slide, not a re-press.
func test_movement_pad() -> void:
	print("[movement pad]")
	await settle_player(Vector2(200, 768), 30)
	var pad: MovementPad = player._pad
	pad.release()
	await frames(2)
	check("neutral pad is no input", pad.axis == 0 and not pad.jump_held)
	pad.set_region(Vector2i(0, 1))
	check("left cell is full left", pad.axis == -1)
	pad.set_region(Vector2i(2, 1))
	check("right cell is full right", pad.axis == 1)
	pad.set_region(Vector2i(1, 1))
	check("middle cell is neutral", pad.axis == 0 and not pad.jump_held)
	pad.set_region(Vector2i(0, 0))
	check("up-left is left while the jump is held", pad.axis == -1 and pad.jump_held)
	pad.release()

	pad.set_region(Vector2i(2, 1))
	var reached_at: int = -1
	for frame in 10:
		await get_tree().physics_frame
		if absf(player.velocity.x - float(Settings.value("run_speed"))) < 1.0:
			reached_at = frame + 1
			break
	check("pad reaches run speed within a few frames", reached_at > 0,
		"vx=%.0f after 10 frames" % player.velocity.x)
	pad.release()
	var stopped := false
	for i in 30:
		await get_tree().physics_frame
		if absf(player.velocity.x) < 1.0:
			stopped = true
			break
	check("releasing the pad stops the hero", stopped, "vx=%.0f" % player.velocity.x)
	await settle_player(Vector2(200, 768), 30)


## T32: up jumps and holding it keeps the full height; a jump is never cut by
## the pad being held level, and a button held over a released stick cuts
## nothing.
func test_pad_jump() -> void:
	print("[pad jump]")
	var full: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	await park_joystick()
	await settle_player(Vector2(200, 768), 30)
	var start: float = player.global_position.y
	player._pad.set_region(Vector2i(1, 0))
	var apex: float = await measure_jump_apex(start)
	check("up cell jumps on press", apex > 100.0, "apex=%.0f" % apex)
	check("holding up keeps the full jump", apex >= full * 0.95,
		"apex=%.0f full=%.0f" % [apex, full])
	await park_joystick()

	# Letting the pad go is a release: cut to the 60% floor, never below.
	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player._pad.set_region(Vector2i(1, 0))
	await frames(2)
	player._pad.release()
	apex = await measure_jump_apex(start)
	check("releasing a held pad jump stops at the 60% floor",
		apex >= full * 0.60, "apex=%.0f full=%.0f" % [apex, full])

	# Button held through the pad release: nothing is cut.
	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player._pad.set_region(Vector2i(1, 0))
	await frames(2)
	player.press_jump()
	player._pad.release()
	apex = await measure_jump_apex(start)
	check("a held button keeps the jump full when the pad is let go",
		apex >= full * 0.95, "apex=%.0f full=%.0f" % [apex, full])
	await park_joystick()


## T32: a jump pressed just before landing still fires, and a jump pressed
## just after walking off a ledge still fires.
func test_jump_windows() -> void:
	print("[jump windows]")
	await park_joystick()
	await settle_player(Vector2(200, 768), 30)
	player.press_jump()
	await frames(2)
	player.release_jump()
	# Fall back down, then press again a hair above the floor.
	for i in 120:
		await get_tree().physics_frame
		if player.velocity.y > 0.0 and player.global_position.y > 700.0:
			break
	player.global_position = Vector2(200, 762)
	player.velocity.y = 380.0
	player.press_jump()
	await frames(1)
	player.release_jump()
	await frames(6)
	check("a press just before landing jumps on landing", player.velocity.y < -200.0,
		"vy=%.0f" % player.velocity.y)

	await settle_player(Vector2(200, 768), 40)
	player.global_position = Vector2(200, 726)
	player.velocity = Vector2(0, 120)
	await frames(1)
	player.press_jump()
	await frames(2)
	player.release_jump()
	check("a press just after leaving the floor jumps (coyote)", player.velocity.y < -200.0,
		"vy=%.0f" % player.velocity.y)
	await park_joystick()
	await settle_player(Vector2(200, 768), 40)


## T30: a jump is a jump, whatever the stick does. Every source reaches the full
## apex and nothing trims upward speed, so a tap or flick is never a stub.
func test_jump_height_regression() -> void:
	print("[jump height]")
	var full: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	await park_joystick()
	await settle_player(Vector2(200, 768), 30)
	var start: float = player.global_position.y
	player.press_jump()
	var apex: float = await measure_jump_apex(start)
	check("button jump with the pad neutral reaches full apex",
		apex >= full * 0.95, "apex=%.0f full=%.0f" % [apex, full])
	player.release_jump()

	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player._pad.set_region(Vector2i(2, 1))
	await frames(1)
	player.press_jump()
	apex = await measure_jump_apex(start)
	check("button jump with the pad held level reaches full apex",
		apex >= full * 0.95, "apex=%.0f full=%.0f" % [apex, full])
	player.release_jump()
	await park_joystick()

	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player._pad.set_region(Vector2i(1, 0))
	apex = await measure_jump_apex(start)
	check("held pad jump reaches full apex",
		apex >= full * 0.95, "apex=%.0f full=%.0f" % [apex, full])
	await park_joystick()

	# A tap: the button is down for exactly one frame.
	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player.press_jump()
	await frames(1)
	player.release_jump()
	apex = await measure_jump_apex(start)
	check("a tap never gives less than 60% of full height",
		apex >= full * 0.60, "apex=%.0f full=%.0f" % [apex, full])

	# A flick: the up cell is held for two frames, then let go.
	await settle_player(Vector2(200, 768), 40)
	start = player.global_position.y
	player._pad.set_region(Vector2i(1, 0))
	await frames(2)
	player._pad.release()
	apex = await measure_jump_apex(start)
	check("a pad flick never gives less than 60% of full height",
		apex >= full * 0.60, "apex=%.0f full=%.0f" % [apex, full])
	await park_joystick()
	await settle_player(Vector2(200, 768), 40)


## T30: falling is plain gravity, with nothing trimming the speed mid-air.
func test_fall_matches_gravity() -> void:
	print("[fall gravity]")
	await park_joystick()
	player.global_position = Vector2(200, 200)
	player.velocity = Vector2.ZERO
	await frames(2)
	player.velocity = Vector2.ZERO
	var monotonic: bool = true
	var previous: float = 0.0
	for i in 18:
		await get_tree().physics_frame
		monotonic = monotonic and player.velocity.y >= previous
		previous = player.velocity.y
	var expected: float = player.gravity * (18.0 / 60.0)
	check("falling speed after 0.3 s matches plain gravity within 5%",
		absf(player.velocity.y - expected) <= expected * 0.05,
		"vy=%.0f expected=%.0f" % [player.velocity.y, expected])
	check("fall speed only grows (nothing cuts the fall)", monotonic,
		"vy=%.0f" % player.velocity.y)
	check("hero is still airborne after 0.32 s", not player.is_on_floor(),
		"y=%.0f" % player.global_position.y)
	await settle_player(Vector2(200, 768), 60)


func test_drop_through() -> void:
	print("[drop-through]")
	await settle_player(Vector2(230, 610), 40)
	check("lands on one-way platform", player.is_on_floor() and absf(player.global_position.y - 640.0) < 3.0,
		"y=%.1f" % player.global_position.y)
	var start_y: float = player.global_position.y
	player._pad.set_region(Vector2i(1, 2))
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
	player._pad.set_region(Vector2i(0, 1))
	await frames(4)
	check("rig flips left", is_equal_approx(animator.scale.x, -1.0), str(animator.scale.x))
	var shape: CollisionShape2D = main.get_node("Player/CollisionShape2D")
	check("collision shape unaffected by flip", is_equal_approx(absf(shape.scale.x), 1.0))
	player._pad.set_region(Vector2i(2, 1))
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
	player._pad.set_region(Vector2i(2, 1))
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
	check("heroic strike cooldown is haste-reduced",
		is_equal_approx(combat.cooldown_total(0), 1.25 / (1.0 + combat.stats.haste)),
		"%.2f" % combat.cooldown_total(0))
	check("slam cooldown is haste-reduced",
		is_equal_approx(combat.cooldown_total(2), 2.0 / (1.0 + combat.stats.haste)),
		"%.2f" % combat.cooldown_total(2))


func test_ranged_autos_pause_while_moving() -> void:
	print("[ranged autos]")
	combat.set_spec("fire")
	await settle_player(Vector2(400, 768), 20)
	dummy.hp = dummy.max_hp
	var before: int = weapon.swings_fired
	player._pad.set_region(Vector2i(2, 1))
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

## A second, damage-soaking target so the kit checks never kill the sparring
## dummy or disturb the arena's own enemies.
func spawn_probe(at: Vector2) -> TrainingDummy:
	var probe := load("res://scenes/enemies/training_dummy.tscn").instantiate() as TrainingDummy
	probe.max_hp = 100000.0
	probe.attack_cooldown = 999.0
	probe._attack_wait = 999.0
	main.get_node("Enemies").add_child(probe)
	probe.global_position = at
	return probe


## The dummy respawns on its own timer; a test that reaches it mid-death or
## after a kill has to put it back on its feet before measured hits land.
func revive(target: TrainingDummy) -> void:
	target.dead = false
	target._dead_wait = 0.0
	target._flash = 0.0
	target.hp = target.max_hp


func test_guardian_kit() -> void:
	print("[guardian kit]")
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 15)
	dummy.global_position = Vector2(-400, 768)
	revive(dummy)
	chaser.global_position = Vector2(-600, 768)
	caster.global_position = Vector2(-800, 768)
	var probe: TrainingDummy = spawn_probe(Vector2(535, 768))
	await frames(3)
	var ids: Array[String] = []
	for slot in 6:
		var ability: Ability = combat.ability_at(slot)
		ids.append(ability.id if ability != null else "-")
	check("hotbar carries the Guardian kit", ids == ["heroic_strike", "cleave", "slam", "charge", "-", "-"],
		str(ids))
	check("Charge has two charges", combat.ability_charges(combat.ability_at(3)) == 2,
		"%d" % combat.ability_charges(combat.ability_at(3)))
	var hp_before: float = probe.hp
	var rage_before: float = combat.resource_value
	player.facing = 1
	var activated: bool = combat.try_activate(0)
	await frames(3)
	check("Heroic Strike activates", activated, combat.last_failure())
	check("Heroic Strike damages the target", probe.hp < hp_before,
		"hp %.0f -> %.0f" % [hp_before, probe.hp])
	check("Heroic Strike builds Rage", combat.resource_value > rage_before,
		"%.1f -> %.1f" % [rage_before, combat.resource_value])
	check("Heroic Strike is on cooldown", combat.cooldown_at(0) > 0.0)
	check("GCD started", combat.gcd_left > 0.0)
	check("second ability blocked by GCD", not combat.try_activate(1))
	probe.queue_free()
	dummy.global_position = Vector2(560, 768)
	chaser.global_position = Vector2(110, 768)
	caster.global_position = Vector2(-200, 768)
	await frames(3)


func test_damage_numbers() -> void:
	print("[damage numbers]")
	revive(dummy)
	dummy.hp = dummy.max_hp
	combat.gcd_left = 0.0
	combat.cooldowns[0] = 0.0
	combat.try_activate(0)
	await frames(2)
	var count: int = main.find_children("*", "DamageNumber", true, false).size()
	check("floating damage number spawned", count > 0, "count=%d" % count)
	# The weapon auto attack was the named path with no popup. The dummy's 30
	# armour cuts a 3.0 swing to 2, and the "normal" damage-number density hides
	# hits under 3, so the old count was the ability's number, not the weapon's.
	# Swing for an amount that clears mitigation and count the delta, so leftover
	# numbers cannot make this pass. Density is at its default here: the settings
	# test resets defaults and runs later.
	var before: int = main.find_children("*", "DamageNumber", true, false).size()
	weapon._apply_to(dummy, 12.0, false)
	var after: int = main.find_children("*", "DamageNumber", true, false).size()
	check("weapon auto attack pops a number", after == before + 1,
		"count=%d -> %d" % [before, after])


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
	player._pad.set_region(Vector2i(2, 1))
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


func test_guardian_cleave() -> void:
	print("[guardian cleave]")
	combat.set_spec("guardian")
	await settle_player(Vector2(300, 768), 15)
	dummy.global_position = Vector2(-400, 768)
	revive(dummy)
	chaser.global_position = Vector2(-600, 768)
	caster.global_position = Vector2(-800, 768)
	var probes: Array[TrainingDummy] = []
	for i in 4:
		probes.append(spawn_probe(Vector2(300 + 20 * (i + 2), 768)))
	var behind: TrainingDummy = spawn_probe(Vector2(245, 768))
	await frames(4)
	combat._set_resource(100.0)
	combat.auto_target = false
	player.facing = 1
	var before: Array[float] = []
	for probe in probes:
		before.append(probe.hp)
	var behind_before: float = behind.hp
	var activated: bool = combat.try_activate(1)
	await frames(4)
	check("Cleave activates", activated, combat.last_failure())
	check("Cleave is on cooldown", combat.cooldown_at(1) > 0.0)
	var damaged: int = 0
	for i in probes.size():
		if probes[i].hp < before[i]:
			damaged += 1
	check("Cleave hits every enemy in the arc", damaged >= 3, "hit=%d" % damaged)
	check("Cleave is capped at three targets", damaged == 3, "hit=%d" % damaged)
	check("Cleave ignores the enemy behind", is_equal_approx(behind.hp, behind_before),
		"hp %.0f -> %.0f" % [behind_before, behind.hp])
	behind.queue_free()
	for probe in probes:
		probe.queue_free()
	await frames(3)
	combat.cooldowns[1] = 0.0
	combat.gcd_left = 0.0
	combat._set_resource(19.0)
	check("Cleave is refused below its 20 Rage cost", not combat.try_activate(1))
	check("refusal names the resource", combat.last_failure() == "resource", combat.last_failure())
	combat.auto_target = true
	dummy.global_position = Vector2(560, 768)
	chaser.global_position = Vector2(110, 768)
	caster.global_position = Vector2(-200, 768)
	await frames(3)


func test_guardian_slam() -> void:
	print("[guardian slam]")
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 15)
	dummy.global_position = Vector2(520, 768)
	revive(dummy)
	var hp_before: float = dummy.hp
	combat._set_resource(100.0)
	var activated: bool = combat.try_activate(2)
	check("Slam activates", activated, combat.last_failure())
	await frames(3)
	check("Slam locks movement while casting", player.movement_locked)
	await frames(100)
	check("Slam completes and unlocks", not combat.is_casting() and not player.movement_locked)
	check("Slam damages the target", dummy.hp < hp_before, "hp %.0f -> %.0f" % [hp_before, dummy.hp])
	check("Slam leaves a cooldown", combat.cooldown_at(2) > 0.0)
	combat.cooldowns[2] = 0.0
	combat.gcd_left = 0.0
	combat._set_resource(0.0)
	check("Slam is refused with no Rage", not combat.try_activate(2))
	check("refusal names the resource", combat.last_failure() == "resource", combat.last_failure())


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


## T12: motion is one shared set of templates, chosen by data; the look is the
## ability's own colour. Layered on purpose so the ability beats the weapon.
func test_animation_templates() -> void:
	print("[animation templates]")
	var ids: Array = ProceduralAnimator.TEMPLATES.keys()
	var complete: bool = not ids.is_empty()
	var sane: bool = true
	for id: String in ids:
		var t: Dictionary = ProceduralAnimator.TEMPLATES[id]
		for key: String in ["duration", "impact", "from", "peak", "follow"]:
			if not t.has(key):
				complete = false
		var d: float = float(t.get("duration", 0.0))
		var imp: float = float(t.get("impact", 0.0))
		if d < 0.10 or d > 0.70 or imp <= 0.0 or imp >= 1.0:
			sane = false
	check("every animation template has a duration, an impact point and an arc",
		complete and sane and ids.size() >= 4, "%d templates" % ids.size())

	var missing: Array[String] = []
	var shared: Array[String] = []
	for spec_id: String in SpecCatalog.spec_ids():
		for ability: Ability in SpecCatalog.get_spec(spec_id).abilities:
			if ability.anim == "":
				continue
			if not ProceduralAnimator.TEMPLATES.has(ability.anim):
				missing.append("%s/%s" % [spec_id, ability.id])
			if ability.anim == "cast_point":
				shared.append("%s/%s" % [spec_id, ability.id])
	check("every ability that names a template names a real one",
		missing.is_empty(), str(missing))
	check("one template is shared across kits (motion separate from look)",
		shared.size() >= 2, str(shared))

	animator.play_ability_anim("slam_overhead", 1.0)
	var blocked: float = animator.play_auto_attack(2.0)
	check("a weapon swing cannot overwrite an ability animation",
		blocked == 0.0 and animator.active_template() == "slam_overhead",
		"active=%s" % animator.active_template())
	await frames(40)
	check("the ability layer releases the arms when it finishes",
		not animator.is_ability_animating() and animator.play_auto_attack(2.0) > 0.0)
	await frames(40)

	combat.set_spec("guardian")
	await frames(2)
	check("Guardian sword rest pose comes from data",
		not animator.is_two_handed()
			and is_equal_approx(animator.rest_angle(), deg_to_rad(-18.0)),
		"%.3f rad" % animator.rest_angle())
	combat.set_spec("fire")
	await frames(2)
	check("Pyromancer staff rest pose is two-handed, from data",
		animator.is_two_handed()
			and is_equal_approx(animator.rest_angle(), deg_to_rad(-8.0)),
		"%.3f rad" % animator.rest_angle())

	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 10)
	animator.start_cast("cast_point")
	player._pad.set_region(Vector2i(2, 1))
	var legs_moved: bool = false
	var previous: float = animator._leg_l.rotation
	for i in 10:
		await get_tree().physics_frame
		if absf(animator._leg_l.rotation - previous) > 0.01:
			legs_moved = true
		previous = animator._leg_l.rotation
	check("legs keep running while the arms hold a cast", legs_moved,
		"leg=%.2f" % animator._leg_l.rotation)
	check("a cast never locks movement", absf(player.velocity.x) > 10.0,
		"vx=%.0f" % player.velocity.x)
	animator.release_cast()
	await park_joystick()
	await settle_player(Vector2(470, 768), 20)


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


func test_charge_landing() -> void:
	print("[charge landing]")
	combat.set_spec("guardian")
	dummy.global_position = Vector2(-400, 768)
	chaser.global_position = Vector2(-600, 768)
	caster.global_position = Vector2(-800, 768)
	var charge: Ability = combat.ability_at(3)
	combat._charge_count.clear()
	combat._charge_timer.clear()
	# Ground to ground.
	var ground_probe: TrainingDummy = spawn_probe(Vector2(600, 768))
	await settle_player(Vector2(450, 768), 8)
	combat.gcd_left = 0.0
	combat._set_resource(100.0)
	var activated: bool = combat.try_activate(3)
	await frames(30)
	check("Charge activates on a ground target", activated, combat.last_failure())
	check("Charge lands beside the ground target", absf(player.global_position.x - 548.0) < 6.0,
		"x=%.1f" % player.global_position.x)
	check("Charge stays on the ground platform", absf(player.global_position.y - 768.0) < 4.0,
		"y=%.1f" % player.global_position.y)
	check("Charge damages the target", ground_probe.hp < ground_probe.max_hp)
	# Ground up to a Tier 1 ledge (top y=640); the ground target goes far away first.
	ground_probe.global_position = Vector2(-1000, 768)
	var ledge_probe: TrainingDummy = spawn_probe(Vector2(768, 640))
	await settle_player(Vector2(650, 768), 8)
	combat.gcd_left = 0.0
	combat._set_resource(100.0)
	activated = combat.try_activate(3)
	await frames(30)
	check("Charge activates on a ledge target", activated, combat.last_failure())
	check("Charge lands on the ledge beside the target",
		absf(player.global_position.y - 640.0) < 4.0, "y=%.1f" % player.global_position.y)
	check("ledge landing is left of the target", player.global_position.x < 768.0,
		"x=%.1f" % player.global_position.x)
	# Tier 1 ledge up to the Tier 3 perch (top y=384).
	ledge_probe.global_position = Vector2(-1100, 768)
	var perch_probe: TrainingDummy = spawn_probe(Vector2(768, 384))
	await settle_player(Vector2(716, 640), 8)
	combat.gcd_left = 0.0
	combat._set_resource(100.0)
	combat._charge_count.clear()
	combat._charge_timer.clear()
	activated = combat.try_activate(3)
	await frames(30)
	check("Charge activates on a higher ledge target", activated, combat.last_failure())
	check("Charge lands on the higher ledge",
		absf(player.global_position.y - 384.0) < 4.0, "y=%.1f" % player.global_position.y)
	# No target: refused, nothing spent.
	perch_probe.global_position = Vector2(-1200, 768)
	await settle_player(Vector2(470, 768), 8)
	combat.gcd_left = 0.0
	combat._charge_count.clear()
	combat._charge_timer.clear()
	combat._set_resource(50.0)
	var charges_before: int = combat.ability_charges(charge)
	var rage_before: float = combat.resource_value
	check("Charge without a target is refused", not combat.try_activate(3))
	check("refusal says No target", combat.last_failure() == "no_target", combat.last_failure())
	check("no target spends no charge", combat.ability_charges(charge) == charges_before,
		"%d -> %d" % [charges_before, combat.ability_charges(charge)])
	check("no target spends no Rage", is_equal_approx(combat.resource_value, rage_before),
		"%.1f -> %.1f" % [rage_before, combat.resource_value])
	# Charges: spend both, then both recharge.
	dummy.global_position = Vector2(520, 768)
	await frames(2)
	combat.gcd_left = 0.0
	var used: int = 1 if combat.try_activate(3) else 0
	await frames(8)
	combat.gcd_left = 0.0
	if combat.try_activate(3):
		used += 1
	await frames(30)
	check("both charges can be spent", used == 2, "used=%d" % used)
	check("both charges are spent", combat.ability_charges(charge) == 0,
		"%d" % combat.ability_charges(charge))
	check("a recharge is running", combat.ability_recharge_left(charge) > 0.0,
		"%.2f" % combat.ability_recharge_left(charge))
	var waited: int = 0
	while combat.ability_charges(charge) < 2 and waited < 700:
		await frames(10)
		waited += 10
	check("both charges recharge", combat.ability_charges(charge) == 2,
		"%d after %d frames" % [combat.ability_charges(charge), waited])
	ground_probe.queue_free()
	ledge_probe.queue_free()
	perch_probe.queue_free()
	await frames(3)
	dummy.global_position = Vector2(560, 768)
	chaser.global_position = Vector2(110, 768)
	caster.global_position = Vector2(-200, 768)
	await frames(3)


func test_character_strip() -> void:
	print("[character strip]")
	var strip := main.get_node_or_null("Player/Strip") as CharacterStrip
	check("strip rides on the hero", strip != null and strip.get_parent() == player)
	if strip == null:
		return
	check("strip sits just below the waistline", strip.BAR_Y > -26.0 and strip.BAR_Y < -8.0,
		"y=%.1f" % strip.BAR_Y)
	check("strip never reaches the feet", strip.PIP_Y + CharacterStrip.PIP_H < 0.0,
		"bottom=%.1f" % (strip.PIP_Y + CharacterStrip.PIP_H))
	check("strip is quiet at rest", not strip.cast_visible and not strip.has_ramp())
	# A Slam shows a growing bar on the hero and clears it when the cast lands.
	combat.set_spec("guardian")
	await settle_player(Vector2(470, 768), 10)
	dummy.global_position = Vector2(520, 768)
	revive(dummy)
	combat.gcd_left = 0.0
	combat.cooldowns[2] = 0.0
	combat._set_resource(100.0)
	var started: bool = combat.try_activate(2)
	await frames(12)
	check("Slam starts the on-hero cast bar", started and strip.cast_visible,
		"visible=%s" % str(strip.cast_visible))
	check("cast bar fills as the cast runs", strip.cast_value > 0.0 and strip.cast_value < 1.0,
		"%.2f" % strip.cast_value)
	await frames(90)
	check("cast bar clears when the cast ends", not strip.cast_visible)
	# Ramp-up support: pips first, then a meter, for classes that add one.
	strip.set_pips(1, 3)
	check("pips render when a spec supplies them", strip.has_ramp() and strip.pips_left == 1
		and strip.pips_max == 3)
	strip.set_pips(0, 0)
	strip.set_meter(40.0, 100.0, UITokens.FIRE)
	check("a meter renders when a spec supplies one", strip.has_ramp()
		and is_equal_approx(strip.meter_value, 40.0))
	strip.set_meter(0.0, 0.0)
	# Cues: readiness flash and the one-shot resource-full pulse.
	strip.flash_ready()
	check("ability-ready flash starts", strip._ready_flash > 0.0)
	var full_pulses: Array[int] = [0]
	combat.resource_full.connect(func() -> void: full_pulses[0] += 1)
	combat._set_resource(0.0)
	combat._set_resource(combat.resource_max())
	combat.add_resource(5.0)
	check("full resource pulses once", full_pulses[0] == 1, "%d" % full_pulses[0])
	check("resource-full pulse draws", strip._full_flash > 0.0)
	var ready_slots: Array[int] = []
	combat.ability_ready.connect(func(slot: int) -> void: ready_slots.append(slot))
	combat.cooldowns[0] = 0.05
	await frames(8)
	check("an ability coming off cooldown reports ready", ready_slots.has(0), str(ready_slots))
	await frames(30)


func test_cue_bus() -> void:
	print("[cue bus]")
	var cues := main.get_node_or_null("Cues") as CueBus
	check("cue bus is wired into the scene", cues != null)
	if cues == null:
		return
	check("Combat audio bus exists", AudioServer.get_bus_index(CueBus.BUS_NAME) >= 0,
		"index=%d" % AudioServer.get_bus_index(CueBus.BUS_NAME))
	check("every cue has a placeholder", cues.silent_cue_count() == CueBus.CUES.size(),
		"%d" % cues.silent_cue_count())
	var on_bus: bool = true
	for cue: String in CueBus.CUES:
		var cue_player: AudioStreamPlayer = cues.player_for(cue)
		on_bus = on_bus and cue_player != null and cue_player.bus == CueBus.BUS_NAME
	check("placeholders sit on the Combat bus", on_bus)
	check("a silent placeholder is a no-op", not cues.play_cue("cast_start"))
	check("an unknown cue is a no-op", not cues.play_cue("nope"))


func test_caster_opens_cast() -> void:
	print("[caster cast]")
	# Keep the dummy (which telegraphs swings of its own) out of the way.
	dummy.global_position = Vector2(680, 768)
	caster.aggressive = true
	caster.global_position = Vector2(560, 768)
	caster.velocity = Vector2.ZERO
	caster._attack_wait = 0.0
	await settle_player(Vector2(440, 768), 4)
	var opened := false
	for i in 120:
		await get_tree().physics_frame
		if caster.is_casting():
			opened = true
			break
	check("acolyte opens a visible cast", opened,
		"progress=%.2f" % caster.cast_progress())
	var interrupted: bool = caster.interrupt_cast()
	check("interrupt cancels the cast", interrupted and caster.last_cast_interrupted)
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


func test_hud_redraw_budget() -> void:
	print("[hud redraw budget]")
	var draws: int = 0
	var counter := func() -> void: draws += 1
	hud.draw.connect(counter)
	for i in 60:
		await get_tree().physics_frame
	hud.draw.disconnect(counter)
	check("the console does not redraw every frame", draws <= 15,
		"%d redraws in 60 frames" % draws)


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
	Settings.set_value("perf_overlay", false)
	await frames(2)
	check("perf overlay starts hidden", not overlay.visible)

	var settings_button := hud.get_node("SettingsButton") as Button
	settings_button.pressed.emit()
	await frames(2)
	check("settings button opens the settings panel", settings.is_open())

	var toggle := settings.get_node("Scroll/Rows/row_perf_overlay/opt_perf_overlay") as CheckButton
	check("perf toggle starts off", toggle != null and not toggle.button_pressed)
	toggle.button_pressed = true
	await frames(2)
	check("perf toggle shows the overlay", overlay.visible and bool(Settings.value("perf_overlay")))
	check("overlay reports FPS", overlay._fps_label.text.contains("FPS"),
		overlay._fps_label.text)
	check("overlay reports frame time", overlay._ms_label.text.contains("ms"),
		overlay._ms_label.text)
	check("overlay reports draw calls", overlay._draw_label.text.contains("draw calls"),
		overlay._draw_label.text)
	check("frame time is measured", overlay.frame_ms > 0.0, "%.2f" % overlay.frame_ms)
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	check("draw calls come from the render monitor",
		overlay.draw_calls >= 0 and absi(overlay.draw_calls - draw_calls) <= 4,
		"%d vs %d" % [overlay.draw_calls, draw_calls])

	toggle.button_pressed = false
	await frames(2)
	check("perf toggle hides the overlay",
		not overlay.visible and not bool(Settings.value("perf_overlay")))

	(settings.get_node("CloseButton") as Button).pressed.emit()
	await frames(2)
	check("settings closes from its X", not settings.is_open())
	check("settings button label resets", settings_button.text == "SETTINGS",
		settings_button.text)


## T25: one table drives the panel, the save file and the systems.
func test_settings_foundation() -> void:
	print("[settings foundation]")
	for section: String in Settings.SECTIONS:
		var found := false
		for option: Dictionary in Settings.definitions():
			if option["section"] == section:
				found = true
		check("settings has a %s section" % section, found)
	var ids: Dictionary = {}
	for option: Dictionary in Settings.definitions():
		ids[str(option["id"])] = true
	check("optional settings are defined",
		ids.has("run_speed") and ids.has("pad_size") and ids.has("pad_opacity")
		and ids.has("pad_side") and ids.has("jump_button") and ids.has("haptics")
		and ids.has("damage_number_density") and ids.has("fps_cap")
		and ids.has("effects_quality") and ids.has("particle_cap")
		and ids.has("perf_overlay"))

	Settings.reset_defaults()
	check("run speed default is 288", is_equal_approx(float(Settings.value("run_speed")), 288.0),
		str(Settings.value("run_speed")))
	Settings.set_value("run_speed", 999.0)
	check("a range setting clamps to its maximum",
		is_equal_approx(float(Settings.value("run_speed")), 384.0),
		str(Settings.value("run_speed")))
	check("a setting reaches its consumer", is_equal_approx(player._current_run_speed(), 384.0),
		"%.0f" % player._current_run_speed())

	var seen := [false]
	var watcher := func(id: String, _value: Variant) -> void:
		if id == "fps_cap":
			seen[0] = true
	var callable := Callable(watcher)
	Settings.changed.connect(callable)
	Settings.set_value("fps_cap", 30)
	Settings.changed.disconnect(callable)
	check("changing a setting emits changed", seen[0])
	check("fps cap reaches the engine", Engine.max_fps == 30, str(Engine.max_fps))
	Settings.set_value("fps_cap", 60)

	check("settings save to disk", FileAccess.file_exists(Settings.SAVE_PATH))

	# The pad lays out from its settings and the jump button follows.
	var original_side: Variant = Settings.value("pad_side")
	Settings.set_value("pad_side", "right")
	await frames(2)
	check("pad moves to the right side",
		hud.pad.position.x + hud.pad.size.x > 700.0,
		str(hud.pad.position))
	check("jump button moves left with the pad",
		hud.jump_button.position.x < 260.0, str(hud.jump_button.position))
	Settings.set_value("pad_side", original_side)
	Settings.set_value("pad_size", 0.70)
	await frames(2)
	check("pad size setting resizes the pad",
		is_equal_approx(hud.pad.size.x, MovementPad.base_size().x * 0.70),
		str(hud.pad.size))
	Settings.set_value("pad_size", 1.0)
	Settings.set_value("jump_button", false)
	await frames(2)
	check("jump button setting hides the button", not hud.jump_button.visible)
	Settings.set_value("jump_button", true)
	Settings.reset_defaults()
	await frames(2)

	# Damage-number density gates the popup, not the damage.
	Settings.set_value("damage_number_density", "low")
	check("low density keeps crits", DamageNumber.density_allows(40, true)
		and not DamageNumber.density_allows(40, false))
	Settings.set_value("damage_number_density", "high")
	check("high density keeps every hit", DamageNumber.density_allows(1, false))
	Settings.reset_defaults()
	check("reset restores the defaults",
		is_equal_approx(float(Settings.value("run_speed")), 288.0))


## T26: sliders move live values, nothing saves, copy/paste round-trips through
## a preview, and the quick actions touch real systems.
func test_tuning_panel() -> void:
	print("[tuning panel]")
	var panel := hud.tuning
	check("tuning panel exists", panel != null)
	check("tuning is bound to the running scene",
		Tuning.player == player and Tuning.combat == player.combat
		and Tuning.spawner != null)
	check("groups cover movement, combat, enemies and performance",
		Tuning.groups().has("Movement") and Tuning.groups().has("Combat")
		and Tuning.groups().has("Enemies") and Tuning.groups().has("Performance"))
	check("first entries are registered",
		not Tuning.entry("run_speed").is_empty()
		and not Tuning.entry("jump_speed").is_empty()
		and not Tuning.entry("gravity").is_empty()
		and not Tuning.entry("jump_cut_min").is_empty()
		and not Tuning.entry("pad_size").is_empty()
		and not Tuning.entry("enemy_move_speed").is_empty()
		and not Tuning.entry("enemy_reaction").is_empty())

	var speed_before: float = player.move_speed
	Tuning.set_value("run_speed", 400.0)
	check("run speed changes the live hero", is_equal_approx(player.move_speed, 400.0),
		"%.0f" % player.move_speed)
	Tuning.set_value("gravity", 2400.0)
	check("gravity changes the live hero", is_equal_approx(player.gravity, 2400.0))
	Tuning.set_value("jump_cut_min", 0.80)
	check("jump cut floor changes the live hero",
		is_equal_approx(player.jump_cut_min_height, 0.80))
	var pad_before: float = float(Settings.value("pad_size"))
	Tuning.set_value("pad_size", 1.2)
	await frames(2)
	check("pad size changes the live pad",
		is_equal_approx(hud.pad.size.x, MovementPad.base_size().x * 1.2),
		str(hud.pad.size))

	# Copy: only changed values, as JSON.
	var copied: String = panel.copy_changes()
	var parsed: Variant = JSON.parse_string(copied)
	check("copy exports JSON", typeof(parsed) == TYPE_DICTIONARY, copied)
	check("copy holds only the changed values",
		(parsed as Dictionary).has("run_speed") and not (parsed as Dictionary).has("enemies")
		and not (parsed as Dictionary).has("enemy_move_speed"),
		copied)

	# Paste: preview first, apply only what is known and in range.
	var report: Dictionary = Tuning.preview_paste(
		'{"run_speed": 250, "gravity": 99999, "nope": 3, "jump_speed": "fast"}')
	check("paste lists the changes", (report["changes"] as Array).size() == 2,
		str(report["changes"]))
	check("paste clamps to the range",
		is_equal_approx(float(report["data"]["gravity"]), 3400.0),
		str(report["data"].get("gravity")))
	check("paste lists unknown and bad values as skipped",
		(report["skipped"] as Array).has("nope") and (report["skipped"] as Array).has("jump_speed"),
		str(report["skipped"]))
	var applied: int = Tuning.apply_paste(report["data"])
	check("paste applies the changes", applied == 2)
	check("pasted numbers are live",
		is_equal_approx(player.move_speed, 250.0) and is_equal_approx(player.gravity, 3400.0),
		"%.0f %.0f" % [player.move_speed, player.gravity])

	check("bad paste text changes nothing",
		Tuning.apply_paste(Tuning.preview_paste("not json")["data"]) == 0)

	Tuning.reset_all()
	check("reset restores the run's opening values",
		is_equal_approx(player.move_speed, speed_before)
		and is_equal_approx(player.gravity, 1900.0)
		and is_equal_approx(float(Settings.value("pad_size")), pad_before),
		"%.0f %.0f" % [player.move_speed, player.gravity])

	# Quick actions.
	var hp_before: float = player.combat.hp
	player.combat.hurt(25.0, "Physical")
	var hp_after: float = player.combat.hp
	check("damage lands before god mode", hp_after < hp_before,
		"%.0f -> %.0f" % [hp_before, hp_after])
	panel.toggle_god()
	check("god mode turns on", player.combat.god_mode)
	player.combat.hurt(25.0, "Physical")
	check("god mode ignores damage", is_equal_approx(player.combat.hp, hp_after),
		"%.0f vs %.0f" % [player.combat.hp, hp_after])
	panel.toggle_god()
	check("god mode turns off", not player.combat.god_mode)
	player.combat.hp = hp_before

	var alive_before: int = Tuning.spawner.alive_count()
	var moved: bool = panel_teleport_and_spawn(panel)
	await frames(2)
	check("spawn enemy places one", Tuning.spawner.alive_count() > alive_before,
		"%d -> %d" % [alive_before, Tuning.spawner.alive_count()])
	check("teleport moves the hero to a marker", moved)

	# The panel is hidden until the Developer setting is on.
	Settings.set_value("tuning_panel", false)
	await frames(2)
	check("tuning panel is off by default in the panel",
		not panel.is_open() and not hud.get_node("TuningButton").visible)
	Settings.set_value("tuning_panel", true)
	await frames(2)
	check("developer setting shows the TUNE button",
		hud.get_node("TuningButton").visible and panel.is_open())
	check("the panel builds a row per entry",
		panel.rows.size() == Tuning.entries.size(),
		"%d vs %d" % [panel.rows.size(), Tuning.entries.size()])
	var slider := panel.get_node("Scroll/Rows/row_run_speed/opt_run_speed") as HSlider
	slider.value = 320.0
	check("moving a slider changes the live hero",
		is_equal_approx(player.move_speed, 320.0), "%.0f" % player.move_speed)
	Settings.set_value("tuning_panel", false)
	await frames(2)
	check("closing the panel hides the TUNE button",
		not panel.is_open() and not hud.get_node("TuningButton").visible)

	Tuning.reset_all()
	await frames(2)


func panel_teleport_and_spawn(panel: TuningPanel) -> bool:
	var marker: SpawnMarker = Tuning.spawner.markers[0]
	panel.teleport()
	var near: bool = player.global_position.distance_to(
		marker.global_position + Vector2(0, -8)) < 4.0
	panel.spawn_enemy()
	return near
