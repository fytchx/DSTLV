class_name ProceduralAnimator
extends Skeleton2D
## Code-driven animation for the greybox mannequin.
##
## No AnimationPlayer: every pose is a rotation offset applied to the bone rig
## each frame, which keeps the states cheap to blend and easy to test. Melee
## arcs and recoil use Tweens on top of the blended pose so they stay snappy
## and scale with effective attacks per second.

const HIP_REST := Vector2(0, -26)
const GEAR_SETS_PATH := "res://data/gear_sets.json"
const GEAR_TIERS_PATH := "res://data/gear_tiers.json"
var SWORD_POLYGON := PackedVector2Array([
	Vector2(-9, -2), Vector2(9, -2), Vector2(9, 3), Vector2(3, 3),
	Vector2(2, 34), Vector2(0, 40), Vector2(-2, 34), Vector2(-3, 3), Vector2(-9, 3),
])
var STAFF_POLYGON := PackedVector2Array([
	Vector2(-3, 22), Vector2(3, 22), Vector2(3, -26), Vector2(8, -34),
	Vector2(3, -46), Vector2(-3, -46), Vector2(-8, -34), Vector2(-3, -26),
])

## Shared motion templates. Abilities name one in data/specs.json and only pick
## its speed and colour; nothing here is per-spell animation. "impact" is the
## fraction of the duration where the strike lands, so a slam can land late and
## a quick slash early with the same code.
const TEMPLATES: Dictionary = {
	"slash_quick": {"duration": 0.26, "impact": 0.45, "from": 1.05, "peak": -2.05, "follow": 0.90},
	"slash_wide": {"duration": 0.34, "impact": 0.50, "from": 1.45, "peak": -2.55, "follow": 1.20},
	"slam_overhead": {"duration": 0.40, "impact": 0.58, "from": -2.30, "peak": 0.55, "follow": -0.25},
	"cast_point": {"duration": 0.28, "impact": 0.35, "from": -0.40, "peak": -1.35, "follow": -0.55},
	"cast_raise": {"duration": 0.30, "impact": 0.40, "from": -0.30, "peak": -2.45, "follow": -2.20},
	"dash": {"duration": 0.24, "impact": 0.30, "from": -0.10, "peak": -1.60, "follow": -1.05},
}

@export var player_path: NodePath = ^".."

var _player: CharacterBody2D
var _hip: Bone2D
var _torso: Bone2D
var _head: Bone2D
var _arm_l: Bone2D
var _arm_r: Bone2D
var _leg_l: Bone2D
var _leg_r: Bone2D
var _main_hand: Polygon2D
var _off_hand: Polygon2D
var _torso_mesh: Polygon2D
var _hip_plate: Polygon2D

# Cosmetic class-spec armour: 4 slots drawn over the mannequin, plus the tier
# tint/glow that reads T1 iron -> T2 runed -> T3 heroic on either spec.
var _helm_sprite: Sprite2D
var _chest_sprite: Sprite2D
var _cloak_sprite: Sprite2D
var _boot_l: Sprite2D
var _boot_r: Sprite2D
var _gear_sets: Dictionary = {}
var _gear_tiers: Dictionary = {}
var _gear_tint: Color = Color.WHITE
var _gear_glow: float = 0.0
var _weapon_tint: Color = Color.WHITE
var _weapon_glow_l: Polygon2D
var _weapon_glow_r: Polygon2D
var _spec_id: String = "guardian"
var _gear_tier: int = 1

var _idle_time: float = 0.0
var _stride: float = 0.0
var _run_blend: float = 0.0
var _air_blend: float = 0.0
var _guard_blend: float = 0.0
var _cast_blend: float = 0.0
var _swing_blend: float = 0.0
var _swing_angle: float = 0.0
var _shoot_blend: float = 0.0
var _hurt: float = 0.0
var _max_speed: float = 320.0

var _swing_tween: Tween
var _shoot_tween: Tween
var _ability_tween: Tween

## Priority layer: an ability's template owns the arms until it finishes, so a
## weapon auto-attack landing mid-swing cannot overwrite it.
var _ability_active: bool = false
var _ability_anim: String = ""
var _cast_template: String = "cast_raise"
## Weapon rest pose, from the spec's weapon in data/specs.json.
var _rest_angle: float = 0.0
var _two_handed: bool = false

# Test/debug facing of the current animation state.
var cast_active: bool = false
var guard_active: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody2D
	_hip = $Hip_Bone
	_torso = $Hip_Bone/Torso_Bone
	_head = $Hip_Bone/Torso_Bone/Head_Bone
	_arm_l = $Hip_Bone/Torso_Bone/Arm_L_Bone
	_arm_r = $Hip_Bone/Torso_Bone/Arm_R_Bone
	_leg_l = $Hip_Bone/Leg_L_Bone
	_leg_r = $Hip_Bone/Leg_R_Bone
	_main_hand = $Hip_Bone/Torso_Bone/Arm_R_Bone/MainHandSocket/MainHand_Sprite
	_off_hand = $Hip_Bone/Torso_Bone/Arm_L_Bone/OffHandSocket/OffHand_Sprite
	_torso_mesh = $Hip_Bone/Torso_Bone/Torso_Mesh
	_hip_plate = $Hip_Bone/Hip_Plate
	_helm_sprite = get_node_or_null("Hip_Bone/Torso_Bone/Head_Bone/HelmSocket/Helm_Sprite")
	_chest_sprite = get_node_or_null("Hip_Bone/Torso_Bone/ChestSocket/Chest_Sprite")
	_cloak_sprite = get_node_or_null("Hip_Bone/Torso_Bone/CloakSocket/Cloak_Sprite")
	_boot_l = get_node_or_null("Hip_Bone/Leg_L_Bone/Boot_L")
	_boot_r = get_node_or_null("Hip_Bone/Leg_R_Bone/Boot_R")
	_load_gear_data()
	if _player != null and _player.get("move_speed") != null:
		_max_speed = float(_player.get("move_speed"))
	set_loadout("guardian")


## Bone list used by tests / the equipment overlay to find sockets.
func sockets() -> Dictionary:
	return {
		"helm": get_node_or_null("Hip_Bone/Torso_Bone/Head_Bone/HelmSocket"),
		"chest": get_node_or_null("Hip_Bone/Torso_Bone/ChestSocket"),
		"cloak": get_node_or_null("Hip_Bone/Torso_Bone/CloakSocket"),
		"legs": get_node_or_null("Hip_Bone/LegsSocket"),
		"main_hand": get_node_or_null("Hip_Bone/Torso_Bone/Arm_R_Bone/MainHandSocket"),
		"off_hand": get_node_or_null("Hip_Bone/Torso_Bone/Arm_L_Bone/OffHandSocket"),
	}


func bones() -> Array[Bone2D]:
	return [_hip, _torso, _head, _arm_l, _arm_r, _leg_l, _leg_r]


func set_loadout(spec_id: String) -> void:
	if _main_hand == null or _off_hand == null:
		return
	if spec_id == "fire":
		_main_hand.polygon = STAFF_POLYGON
		_main_hand.color = Color(0.42, 0.31, 0.22)
		_off_hand.visible = false
		_torso_mesh.color = Color(0.36, 0.25, 0.30)
		_hip_plate.color = Color(0.28, 0.20, 0.24)
	else:
		_main_hand.polygon = SWORD_POLYGON
		_main_hand.color = Color(0.66, 0.68, 0.74)
		_off_hand.polygon = PackedVector2Array([
			Vector2(-13, -6), Vector2(3, -6), Vector2(7, 4),
			Vector2(3, 20), Vector2(-13, 20), Vector2(-17, 6),
		])
		_off_hand.color = Color(0.46, 0.44, 0.42)
		_off_hand.visible = true
		_torso_mesh.color = Color(0.36, 0.29, 0.27)
		_hip_plate.color = Color(0.24, 0.24, 0.27)
	equip_spec_set(spec_id)


# --- Class-spec armour -------------------------------------------------------

func _load_gear_data() -> void:
	_gear_sets = _read_json(GEAR_SETS_PATH)
	_gear_tiers = _read_json(GEAR_TIERS_PATH)
	_ensure_glow(_helm_sprite)
	_ensure_glow(_chest_sprite)
	_ensure_glow(_cloak_sprite)
	_ensure_glow(_boot_l)
	_ensure_glow(_boot_r)
	_weapon_glow_l = _ensure_polygon_glow(_main_hand)
	_weapon_glow_r = _ensure_polygon_glow(_off_hand)
	set_gear_tier(_gear_tier)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("ProceduralAnimator: missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Swap the 4 cosmetic pieces to the given spec's art. Unknown ids are ignored.
func equip_spec_set(spec_id: String) -> void:
	if _gear_sets.is_empty():
		return
	var spec: Dictionary = _gear_sets.get(spec_id, {})
	if spec.is_empty():
		return
	_spec_id = spec_id
	var pieces: Dictionary = spec.get("pieces", {})
	_set_piece(_helm_sprite, _texture_or_null(pieces.get("helm", "")))
	_set_piece(_chest_sprite, _texture_or_null(pieces.get("chest", "")))
	_set_piece(_cloak_sprite, _texture_or_null(pieces.get("cloak", "")))
	var legs: Texture2D = _texture_or_null(pieces.get("legs", ""))
	# One legs texture, two sprites: the left boot reads its left half region.
	_set_piece(_boot_l, legs)
	_set_piece(_boot_r, legs)
	_apply_gear_tint()


func _set_piece(sprite: Sprite2D, texture: Texture2D) -> void:
	if sprite == null:
		return
	sprite.texture = texture
	sprite.visible = texture != null
	var glow: Sprite2D = sprite.get_node_or_null("Glow") as Sprite2D
	if glow != null:
		glow.texture = texture


func _texture_or_null(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _ensure_glow(sprite: Sprite2D) -> void:
	if sprite == null or sprite.get_node_or_null("Glow") != null:
		return
	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.scale = Vector2(1.12, 1.12)
	glow.region_enabled = sprite.region_enabled
	glow.region_rect = sprite.region_rect
	glow.material = _additive_material()
	glow.visible = false
	sprite.add_child(glow)


func _ensure_polygon_glow(weapon: Polygon2D) -> Polygon2D:
	if weapon == null:
		return null
	var existing: Polygon2D = weapon.get_node_or_null("Glow") as Polygon2D
	if existing != null:
		return existing
	var glow := Polygon2D.new()
	glow.name = "Glow"
	glow.polygon = weapon.polygon
	glow.color = Color(0, 0, 0, 0)
	glow.material = _additive_material()
	glow.visible = false
	weapon.add_child(glow)
	return glow


func _additive_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


## Tier look: T1 tarnished iron, T2 forged/runed, T3 heroic with rune glow.
func set_gear_tier(tier: int) -> void:
	_gear_tier = clampi(tier, 1, 3)
	var cfg: Dictionary = _gear_tiers.get(str(_gear_tier), {})
	if cfg.is_empty():
		return
	var tint: Array = cfg.get("tint", [1.0, 1.0, 1.0])
	var weapon: Array = cfg.get("weapon_tint", [1.0, 1.0, 1.0])
	_gear_tint = Color(tint[0], tint[1], tint[2])
	_weapon_tint = Color(weapon[0], weapon[1], weapon[2])
	_gear_glow = float(cfg.get("glow", 0.0))
	_apply_gear_tint()


func gear_tier() -> int:
	return _gear_tier


func gear_glow() -> float:
	return _gear_glow


func gear_spec() -> String:
	return _spec_id


func gear_piece(piece: String) -> Sprite2D:
	match piece:
		"helm": return _helm_sprite
		"chest": return _chest_sprite
		"cloak": return _cloak_sprite
		"legs": return _boot_l
	return null


func _apply_gear_tint() -> void:
	for sprite: Sprite2D in [_helm_sprite, _chest_sprite, _cloak_sprite, _boot_l, _boot_r]:
		if sprite == null:
			continue
		sprite.modulate = _gear_tint
		var glow: Sprite2D = sprite.get_node_or_null("Glow") as Sprite2D
		if glow != null:
			glow.modulate = Color(UITokens.ACCENT, clampf(_gear_glow * 0.55, 0.0, 1.0))
			glow.visible = _gear_glow > 0.01 and sprite.visible
	var glow_alpha: float = clampf(_gear_glow * 0.45, 0.0, 1.0)
	for weapon: Polygon2D in [_main_hand, _off_hand]:
		if weapon == null:
			continue
		weapon.modulate = _weapon_tint
		var glow: Polygon2D = weapon.get_node_or_null("Glow") as Polygon2D
		if glow != null:
			glow.polygon = weapon.polygon
			glow.color = Color(UITokens.ACCENT, glow_alpha)
			glow.visible = _gear_glow > 0.01 and weapon.visible


## Snappy swing arc on Arm_R for the weapon's own auto-attack swing. Duration
## follows effective APS: a 2.0 APS weapon reaches the end of its arc in ~0.18 s,
## a slow 1.0 APS swing in ~0.27 s. Ignored while an ability template plays.
func play_melee_swing(effective_aps: float) -> float:
	return play_auto_attack(effective_aps)


func play_auto_attack(effective_aps: float) -> float:
	if _ability_active:
		return 0.0
	var base: float = float(TEMPLATES["slash_quick"]["duration"])
	var duration: float = clampf(0.36 / maxf(effective_aps, 0.4), 0.12, 0.48)
	return _play_template("slash_quick", duration / base, false)


## Play one of the shared templates at `speed` (1.0 = the tuned duration).
## Returns the real duration in seconds, or 0.0 for an unknown template.
func play_template(anim_id: String, speed: float = 1.0) -> float:
	return _play_template(anim_id, 1.0 / maxf(speed, 0.2), false)


## Ability layer: owns the arms until it ends, beating the auto-attack layer.
func play_ability_anim(anim_id: String, speed: float = 1.0) -> float:
	var scale: float = 1.0 / maxf(speed, 0.2)
	return _play_template(anim_id, scale, true)


func _play_template(anim_id: String, scale: float, ability: bool) -> float:
	if not TEMPLATES.has(anim_id):
		push_warning("ProceduralAnimator: unknown animation template '%s'" % anim_id)
		return 0.0
	var cfg: Dictionary = TEMPLATES[anim_id]
	var duration: float = maxf(float(cfg["duration"]) * scale, 0.08)
	var impact: float = clampf(float(cfg["impact"]), 0.10, 0.90)
	var from: float = float(cfg["from"])
	var peak: float = float(cfg["peak"])
	var follow: float = float(cfg["follow"])

	if _ability_tween != null and _ability_tween.is_valid():
		_ability_tween.kill()
	_swing_blend = 1.0
	_swing_angle = from
	if ability:
		_ability_active = true
		_ability_anim = anim_id
	_ability_tween = create_tween()
	_ability_tween.tween_method(_set_swing_angle, from, peak, duration * impact) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ability_tween.tween_method(_set_swing_angle, peak, follow, duration * (1.0 - impact) * 0.7) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ability_tween.tween_callback(func() -> void:
		_swing_blend = 0.0
		if _ability_anim == anim_id:
			_ability_active = false)
	return duration


## Seconds from template start until the strike lands.
func impact_time(anim_id: String, speed: float = 1.0) -> float:
	if not TEMPLATES.has(anim_id):
		return 0.0
	var cfg: Dictionary = TEMPLATES[anim_id]
	return float(cfg["duration"]) * float(cfg["impact"]) / maxf(speed, 0.2)


func active_template() -> String:
	return _ability_anim if _ability_active else ""


func is_ability_animating() -> bool:
	return _ability_active


## Weapon rest pose from data: the angle the weapon arm settles at, and whether
## the off hand grips the same weapon (true) or hangs free (false).
func set_rest_pose(angle_deg: float, two_handed: bool) -> void:
	_rest_angle = deg_to_rad(angle_deg)
	_two_handed = two_handed


func rest_angle() -> float:
	return _rest_angle


func is_two_handed() -> bool:
	return _two_handed


func _set_swing_angle(value: float) -> void:
	_swing_angle = value


func play_shoot() -> void:
	if _shoot_tween != null and _shoot_tween.is_valid():
		_shoot_tween.kill()
	_shoot_tween = create_tween()
	_shoot_tween.tween_method(_set_shoot_blend, 1.0, 0.0, UITokens.MOTION_SLOW) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_shoot_blend(value: float) -> void:
	_shoot_blend = value


func start_cast(template_id: String = "cast_raise") -> void:
	cast_active = true
	_cast_template = template_id


func set_cast_progress(progress: float) -> void:
	_cast_blend = clampf(progress / 0.25, 0.0, 1.0)


func release_cast() -> void:
	cast_active = false
	if _cast_template == "slam_overhead":
		# Held overhead for the whole cast, then the strike lands on release.
		play_ability_anim("slam_overhead", 1.0)
	else:
		_shoot_blend = 1.0
	var tween := create_tween()
	tween.tween_method(_set_cast_blend, _cast_blend, 0.0, UITokens.MOTION_MED) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _cast_template != "slam_overhead":
		tween.parallel().tween_method(_set_shoot_blend, 1.0, 0.0, UITokens.MOTION_MED)
	_cast_template = "cast_raise"


func _set_cast_blend(value: float) -> void:
	_cast_blend = value


## Iron Fortress guard: shield arm comes up across the chest.
func set_guard(active: bool) -> void:
	if active and not guard_active:
		create_tween().tween_method(_set_guard_blend, _guard_blend, 1.0,
			UITokens.MOTION_FAST).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif not active and guard_active:
		create_tween().tween_method(_set_guard_blend, _guard_blend, 0.0,
			UITokens.MOTION_MED).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	guard_active = active


func _set_guard_blend(value: float) -> void:
	_guard_blend = value


func play_hurt() -> void:
	_hurt = 1.0


func _process(delta: float) -> void:
	if _player == null:
		return
	var on_floor: bool = _player.is_on_floor()
	var speed: float = absf(_player.velocity.x)
	var speed_ratio: float = clampf(speed / maxf(_max_speed, 1.0), 0.0, 1.0)

	_run_blend = move_toward(_run_blend, speed_ratio if on_floor else 0.0, delta * 6.0)
	_air_blend = move_toward(_air_blend, 0.0 if on_floor else 1.0, delta * 9.0)
	_idle_time += delta
	_hurt = maxf(0.0, _hurt - delta * 3.2)
	if on_floor:
		_stride += delta * lerpf(6.5, 15.0, speed_ratio)

	var breathe: float = sin(_idle_time * 1.7) * 0.035 * (1.0 - _run_blend)
	var bob: float = sin(_idle_time * 1.7) * 0.7 * (1.0 - _run_blend) \
		- absf(sin(_stride)) * 2.4 * _run_blend
	_hip.position = HIP_REST + Vector2(0, bob)
	_hip.rotation = -_hurt * 0.10

	_torso.rotation = -0.11 * _run_blend + breathe + _hurt * 0.30
	_head.rotation = -_torso.rotation * 0.55 + sin(_idle_time * 1.1) * 0.02
	# Head leads the run: a small forward tilt that reads as intent.
	var facing: float = float(_player.get("facing")) if _player.get("facing") != null else 1.0
	_head.rotation -= 0.07 * _run_blend * facing

	var fall: float = clampf(_player.velocity.y / 700.0, -1.0, 1.0)
	var leg_l_run: float = sin(_stride) * 0.72 * _run_blend
	var leg_r_run: float = -sin(_stride) * 0.72 * _run_blend
	_leg_l.rotation = lerpf(leg_l_run, -0.62 + fall * 0.18, _air_blend)
	_leg_r.rotation = lerpf(leg_r_run, 0.78 - fall * 0.20, _air_blend)

	# Boots are children of the leg bones; a light counter-rotation keeps the
	# greaves reading as rigid plates instead of following the whole shin.
	if _boot_l != null:
		_boot_l.rotation = -_leg_l.rotation * 0.35
	if _boot_r != null:
		_boot_r.rotation = -_leg_r.rotation * 0.35

	# Cloak hangs behind the torso and lags the body: still when idle, streaming
	# back with speed, snapping on landing.
	if _cloak_sprite != null:
		var drag: float = clampf(_player.velocity.x / maxf(_max_speed, 1.0), -1.0, 1.0)
		_cloak_sprite.rotation = -0.10 * _run_blend - drag * 0.18 \
			+ sin(_idle_time * 1.9) * 0.04 * (1.0 - _run_blend) \
			+ _air_blend * 0.22 + _hurt * 0.10

	var arm_l_base: float = lerpf(-sin(_stride) * 0.55 * _run_blend, -0.95, _air_blend)
	_arm_l.rotation = lerpf(arm_l_base, -2.15, _guard_blend)

	var arm_r_base: float = lerpf(sin(_stride) * 0.5 * _run_blend, -0.75, _air_blend)
	arm_r_base += _rest_angle
	_arm_r.rotation = lerpf(arm_r_base, _swing_angle, _swing_blend * 0.9)
	_arm_r.rotation = lerpf(_arm_r.rotation, -2.45, _cast_blend * 0.9)
	if _two_handed and _swing_blend < 0.5:
		# A two-handed grip: the off hand follows the weapon arm.
		_arm_l.rotation = lerpf(_arm_l.rotation, _arm_r.rotation * 0.55 - 0.10, 0.75)
	_arm_r.rotation -= _shoot_blend * 0.9

	# Guard / cast / swing read clearly even while running: torso faces forward.
	if _guard_blend > 0.01:
		_torso.rotation -= 0.10 * _guard_blend
	if _cast_blend > 0.01:
		_torso.rotation += 0.06 * _cast_blend
