class_name ShakeCamera
extends Camera2D
## Procedural screen shake on the main arena camera.
##
## Listens to CombatFeedback's shake bus instead of every combat site holding a
## camera reference. Amplitude decays quadratically so the first frame of a hit
## snaps and the tail settles back to exactly zero.

@export var max_offset: Vector2 = Vector2(13.0, 9.0)
@export var max_roll: float = 0.028

@export_group("Arena follow")
## Node followed horizontally. It only needs a global_position and an optional
## `facing`.
@export var target_path: NodePath
## Pixels the view leans toward the hero's facing direction.
@export var look_ahead: float = 64.0
## Higher is snappier; 8 is a soft mobile follow.
@export var follow_speed: float = 8.0
@export var arena_width: float = 1536.0
## Half the camera view in pixels, used to stop at the arena walls.
@export var view_half_width: float = 360.0

var last_strength: float = 0.0
var focus_x: float = 360.0

var target: Node2D
var _amplitude: float = 0.0
var _span: float = 0.0
var _left: float = 0.0


func _ready() -> void:
	if CombatFeedback != null:
		CombatFeedback.shake_requested.connect(shake)
	target = get_node_or_null(target_path) as Node2D
	focus_x = position.x
	reset()


func shake(strength: float, duration: float) -> void:
	last_strength = strength
	if strength <= 0.0:
		return
	# A stronger shake restarts the envelope; a weaker one only tops it up.
	if strength >= _amplitude or _left <= 0.0:
		_amplitude = strength
		_span = duration
		_left = duration
	else:
		_left = maxf(_left, duration * 0.5)


func reset() -> void:
	_amplitude = 0.0
	_span = 0.0
	_left = 0.0
	offset = Vector2.ZERO
	rotation = 0.0


func is_shaking() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	_follow(delta)
	_tick_shake(delta)


## Walk the view toward the hero with a little look-ahead, then clamp it between
## the arena walls. Vertical position never changes: the arena is one screen tall.
func _follow(delta: float) -> void:
	if target != null and is_instance_valid(target):
		var desired: float = target.global_position.x
		if "facing" in target:
			desired += float(target.facing) * look_ahead
		var weight: float = 1.0 - exp(-follow_speed * delta)
		focus_x = lerpf(focus_x, desired, weight)
	position.x = clampf(focus_x, view_half_width, arena_width - view_half_width)


func _tick_shake(delta: float) -> void:
	if _left <= 0.0:
		if offset != Vector2.ZERO or not is_zero_approx(rotation):
			offset = Vector2.ZERO
			rotation = 0.0
		return
	_left = maxf(0.0, _left - delta)
	var falloff: float = _left / maxf(_span, 0.001)
	var weight: float = _amplitude * falloff * falloff
	var direction: Vector2 = Vector2(randf_range(-1.0, 1.0), randf_range(-0.7, 0.7))
	offset = direction * max_offset * weight
	rotation = randf_range(-max_roll, max_roll) * weight