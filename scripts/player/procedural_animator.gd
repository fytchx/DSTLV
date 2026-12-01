class_name ProceduralAnimator
extends Skeleton2D
## Code-driven animation for the greybox mannequin.
##
## No AnimationPlayer: every pose is a rotation offset applied to the bone rig
## each frame, which keeps the states cheap to blend and easy to test. Melee
## arcs and recoil use Tweens on top of the blended pose so they stay snappy
## and scale with effective attacks per second.

const HIP_REST := Vector2(0, -26)
var SWORD_POLYGON := PackedVector2Array([
	Vector2(-9, -2), Vector2(9, -2), Vector2(9, 3), Vector2(3, 3),
	Vector2(2, 34), Vector2(0, 40), Vector2(-2, 34), Vector2(-3, 3), Vector2(-9, 3),
])
var STAFF_POLYGON := PackedVector2Array([
	Vector2(-3, 22), Vector2(3, 22), Vector2(3, -26), Vector2(8, -34),
	Vector2(3, -46), Vector2(-3, -46), Vector2(-8, -34), Vector2(-3, -26),
])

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
	if _player != null and _player.get("move_speed") != null:
		_max_speed = float(_player.get("move_speed"))
	set_loadout("guardian")


## Bone list used by tests / the equipment overlay to find sockets.
func sockets() -> Dictionary:
	return {
		"helm": get_node_or_null("Hip_Bone/Torso_Bone/Head_Bone/HelmSocket"),
		"chest": get_node_or_null("Hip_Bone/Torso_Bone/ChestSocket"),
		"cloak": get_node_or_null("Hip_Bone/Torso_Bone/CloakSocket"),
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


## Snappy swing arc on Arm_R. Duration follows effective APS: a 2.0 APS weapon
## reaches the end of its arc in ~0.18 s, a slow 1.0 APS swing in ~0.27 s.
func play_melee_swing(effective_aps: float) -> void:
	var duration: float = clampf(0.36 / maxf(effective_aps, 0.4), 0.12, 0.48)
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	_swing_blend = 1.0
	_swing_angle = 1.05
	_swing_tween = create_tween()
	_swing_tween.tween_method(_set_swing_angle, 1.05, -2.05, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_method(_set_swing_angle, -2.05, 0.9, duration * 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swing_tween.tween_callback(func() -> void: _swing_blend = 0.0)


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


func start_cast() -> void:
	cast_active = true


func set_cast_progress(progress: float) -> void:
	_cast_blend = clampf(progress / 0.25, 0.0, 1.0)


func release_cast() -> void:
	cast_active = false
	_shoot_blend = 1.0
	var tween := create_tween()
	tween.tween_method(_set_cast_blend, _cast_blend, 0.0, UITokens.MOTION_MED) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(_set_shoot_blend, 1.0, 0.0, UITokens.MOTION_MED)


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

	var fall: float = clampf(_player.velocity.y / 700.0, -1.0, 1.0)
	var leg_l_run: float = sin(_stride) * 0.72 * _run_blend
	var leg_r_run: float = -sin(_stride) * 0.72 * _run_blend
	_leg_l.rotation = lerpf(leg_l_run, -0.62 + fall * 0.18, _air_blend)
	_leg_r.rotation = lerpf(leg_r_run, 0.78 - fall * 0.20, _air_blend)

	var arm_l_base: float = lerpf(-sin(_stride) * 0.55 * _run_blend, -0.95, _air_blend)
	_arm_l.rotation = lerpf(arm_l_base, -2.15, _guard_blend)

	var arm_r_base: float = lerpf(sin(_stride) * 0.5 * _run_blend, -0.75, _air_blend)
	_arm_r.rotation = lerpf(arm_r_base, _swing_angle, _swing_blend * 0.9)
	_arm_r.rotation = lerpf(_arm_r.rotation, -2.45, _cast_blend * 0.9)
	_arm_r.rotation -= _shoot_blend * 0.9

	# Guard / cast / swing read clearly even while running: torso faces forward.
	if _guard_blend > 0.01:
		_torso.rotation -= 0.10 * _guard_blend
	if _cast_blend > 0.01:
		_torso.rotation += 0.06 * _cast_blend
