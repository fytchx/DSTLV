class_name FloatingJoystick
extends Control
## Greybox floating 360° movement joystick.
##
## The base snaps to wherever the thumb first lands inside this Control's rect,
## and the drag keeps tracking even when the thumb leaves that rect.
## `output` is a normalized Vector2 (-1..1 on each axis, length <= 1).
## Buttons that must not start a drag belong to the `joystick_blockers` group.

signal joystick_changed(output: Vector2)

@export var base_radius: float = 96.0
@export var knob_radius: float = 40.0
## The knob travels 85% of the base radius, per the UI spec.
@export var max_offset: float = 82.0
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
var _opacity: float = 0.75


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_settings()
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_knob_center = size * 0.5
	_base_center = _knob_center
	queue_redraw()


## Radius, size, opacity, deadzone and haptics all come from Settings.
func apply_settings() -> void:
	var scale: float = float(Settings.value("joystick_size"))
	base_radius = float(Settings.value("joystick_radius")) * scale
	max_offset = base_radius * 0.85
	knob_radius = 40.0 * scale
	deadzone = float(Settings.value("joystick_deadzone"))
	_opacity = float(Settings.value("joystick_opacity"))
	queue_redraw()


func _on_setting_changed(id: String, _value: Variant) -> void:
	match id:
		"joystick_radius", "joystick_size", "joystick_deadzone", "joystick_opacity", "haptics":
			apply_settings()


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
	var local: Vector2 = global_pos - global_position
	var offset: Vector2 = local - _base_center
	var length: float = offset.length()
	if length > max_offset:
		# Past the base edge the base rides with the thumb, so full tilt stays
		# reachable without lifting the finger.
		var direction: Vector2 = offset / length
		_base_center = local - direction * max_offset
		_base_center.x = clampf(_base_center.x, base_radius * 0.55, size.x - base_radius * 0.55)
		_base_center.y = clampf(_base_center.y, base_radius * 0.55, size.y - base_radius * 0.55)
		offset = direction * max_offset
	_knob_center = _base_center + offset
	var raw: Vector2 = offset / max_offset
	var new_output: Vector2 = _apply_deadzone(raw)
	_emit(new_output)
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
	var base_tint := Color(base_color, base_color.a * _opacity)
	var ring_tint := Color(ring_color, ring_color.a * _opacity)
	var knob_tint := Color(knob_color, knob_color.a * _opacity)
	draw_circle(center, base_radius, base_tint)
	draw_arc(center, base_radius, 0.0, TAU, 64, ring_tint, 2.0, true)
	draw_arc(center, max_offset, 0.0, TAU, 64, Color(ring_tint, ring_tint.a * 0.45), 1.0, true)
	draw_circle(_knob_center, knob_radius, knob_tint)
	draw_arc(_knob_center, knob_radius, 0.0, TAU, 48, Color(0.1, 0.1, 0.12, 0.9 * _opacity), 2.0, true)
