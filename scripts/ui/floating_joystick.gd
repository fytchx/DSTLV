class_name FloatingJoystick
extends Control
## Greybox floating 360° movement joystick.
##
## The base snaps to wherever the thumb first lands inside this Control's rect,
## and the drag keeps tracking even when the thumb leaves that rect.
## `output` is a normalized Vector2 (-1..1 on each axis, length <= 1).
## Buttons that must not start a drag belong to the `joystick_blockers` group.

signal joystick_changed(output: Vector2)

@export var base_radius: float = 112.0
@export var knob_radius: float = 46.0
@export var max_offset: float = 96.0
@export_range(0.0, 0.9, 0.01) var deadzone: float = 0.12

@export_group("Greybox colours")
@export var base_color: Color = Color(0.18, 0.19, 0.24, 0.55)
@export var ring_color: Color = Color(0.45, 0.48, 0.55, 0.8)
@export var knob_color: Color = Color(0.62, 0.66, 0.74, 0.85)

var output: Vector2 = Vector2.ZERO
var is_active: bool = false

var _pointer_id: int = -1
var _base_center: Vector2 = Vector2.ZERO
var _knob_center: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob_center = size * 0.5
	_base_center = _knob_center
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not is_active and get_global_rect().has_point(event.position):
			_begin(event.index, event.position)
		elif not event.pressed and event.index == _pointer_id:
			_end()
	elif event is InputEventScreenDrag and event.index == _pointer_id:
		_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not is_active and get_global_rect().has_point(event.position):
			_begin(0, event.position)
		elif not event.pressed and _pointer_id == 0:
			_end()
	elif event is InputEventMouseMotion and _pointer_id == 0 and is_active:
		_drag(event.position)


func _begin(id: int, global_pos: Vector2) -> void:
	if _is_blocked(global_pos):
		return
	is_active = true
	_pointer_id = id
	_base_center = global_pos - global_position
	_knob_center = _base_center
	_emit(Vector2.ZERO)
	queue_redraw()


func _drag(global_pos: Vector2) -> void:
	# Tracked in global space so the thumb keeps control outside this Control.
	var offset: Vector2 = (global_pos - global_position) - _base_center
	if offset.length() > max_offset:
		offset = offset.normalized() * max_offset
	_knob_center = _base_center + offset
	var raw: Vector2 = offset / max_offset
	_emit(_apply_deadzone(raw))
	queue_redraw()


func _end() -> void:
	is_active = false
	_pointer_id = -1
	_knob_center = size * 0.5
	_base_center = _knob_center
	_emit(Vector2.ZERO)
	queue_redraw()


func _apply_deadzone(raw: Vector2) -> Vector2:
	var length: float = raw.length()
	if length <= deadzone:
		return Vector2.ZERO
	var scaled: float = (length - deadzone) / (1.0 - deadzone)
	return raw / length * minf(scaled, 1.0)


func _is_blocked(global_pos: Vector2) -> bool:
	for node: Node in get_tree().get_nodes_in_group("joystick_blockers"):
		var control: Control = node as Control
		if control and control.is_visible_in_tree() and control.get_global_rect().has_point(global_pos):
			return true
	return false


func _emit(value: Vector2) -> void:
	output = value
	joystick_changed.emit(output)


func _draw() -> void:
	var center: Vector2 = _base_center if is_active else size * 0.5
	draw_circle(center, base_radius, base_color)
	draw_arc(center, base_radius, 0.0, TAU, 64, ring_color, 2.0, true)
	draw_arc(center, max_offset, 0.0, TAU, 64, Color(ring_color, 0.35), 1.0, true)
	draw_circle(_knob_center, knob_radius, knob_color)
	draw_arc(_knob_center, knob_radius, 0.0, TAU, 48, Color(0.1, 0.1, 0.12, 0.9), 2.0, true)
