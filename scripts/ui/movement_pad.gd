class_name MovementPad
extends Control
## Eight-way digital movement pad (T32). Replaces the analog joystick.
##
## The thumb lands anywhere on the pad, which is split into a 3x3 grid: the
## eight outer cells are the directions, the small middle cell is neutral.
## Sliding the thumb from cell to cell changes direction with no lift, so
## left-right strafing while jumping is one continuous touch.

signal region_changed(region: Vector2i)

const NEUTRAL := Vector2i(1, 1)

## Cell the thumb is in right now: x 0..2 (left..right), y 0..2 (up..down).
var region: Vector2i = NEUTRAL
## Horizontal intent: -1, 0 or +1, always full speed.
var axis: int = 0
## Up cell held: keeps the jump at full height until let go.
var jump_held: bool = false
## One-frame edge from the up cell, consumed by the player's jump buffer.
var jump_pressed: bool = false
## One-frame edge from the down cell, consumed by the player's drop-through.
var drop_pressed: bool = false

## Cells the thumb drifted into without leaving the pad count as the nearest
## one; outside the rect the pad is released.
var _touch_index: int = -1
var _pressed: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Settings.changed.connect(_on_setting_changed)
	_on_setting_changed("", null)


func _on_setting_changed(id: String, _value: Variant) -> void:
	if id.is_empty() or id == "pad_opacity":
		queue_redraw()


func pad_opacity() -> float:
	return float(Settings.value("pad_opacity"))


## Base pad square before the pad_size setting; the HUD places it.
static func base_size() -> Vector2:
	return Vector2(260, 260)


## Touch intent into movement intent. Tests and the touch handler both call
## this, so a test drives exactly what a thumb drives.
func set_region(cell: Vector2i) -> void:
	cell = Vector2i(clampi(cell.x, 0, 2), clampi(cell.y, 0, 2))
	if cell == region:
		return
	var was_up: bool = region.y == 0
	region = cell
	axis = cell.x - 1
	jump_held = cell.y == 0
	if cell.y == 0 and not was_up:
		jump_pressed = true
	if cell.y == 2:
		drop_pressed = true
	_haptic_tick()
	queue_redraw()
	region_changed.emit(region)


## Lifting the thumb: no direction, no held jump.
func release() -> void:
	var was_held: bool = jump_held
	_pressed = false
	_touch_index = -1
	region = NEUTRAL
	axis = 0
	jump_held = false
	drop_pressed = false
	if was_held:
		queue_redraw()
		region_changed.emit(region)


## Player calls this after consuming the edge.
func consume_drop() -> void:
	drop_pressed = false


func consume_jump() -> void:
	jump_pressed = false


func _haptic_tick() -> void:
	if bool(Settings.value("haptics")):
		Input.vibrate_handheld(10)


# --- Touch ------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not _pressed:
			_touch_index = touch.index
			_pressed = true
			set_region(_cell_at(touch.position))
		elif not touch.pressed and touch.index == _touch_index:
			release()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _pressed and drag.index == _touch_index:
			if Rect2(Vector2.ZERO, size).has_point(drag.position):
				set_region(_cell_at(drag.position))
			else:
				release()
			accept_event()
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT:
			if click.pressed:
				_pressed = true
				set_region(_cell_at(click.position))
			else:
				release()
			accept_event()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _pressed:
			if Rect2(Vector2.ZERO, size).has_point(motion.position):
				set_region(_cell_at(motion.position))
			else:
				release()


## Position inside the pad to the 3x3 cell it falls in.
func _cell_at(local_position: Vector2) -> Vector2i:
	if size.x <= 0.0 or size.y <= 0.0:
		return NEUTRAL
	var cell := Vector2i(
		clampi(int(local_position.x / (size.x / 3.0)), 0, 2),
		clampi(int(local_position.y / (size.y / 3.0)), 0, 2))
	return cell


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var alpha: float = pad_opacity()
	draw_rect(rect, Color(0.04, 0.05, 0.07, 0.35 * alpha))
	var band := Color(0.62, 0.68, 0.82, 0.22 * alpha)
	var cell_size := size / 3.0
	if region != NEUTRAL:
		draw_rect(Rect2(Vector2(region) * cell_size, cell_size),
			Color(UITokens.ACCENT.r, UITokens.ACCENT.g, UITokens.ACCENT.b, 0.30 * alpha))
	for i in range(1, 3):
		draw_line(Vector2(cell_size.x * i, 0), Vector2(cell_size.x * i, size.y), band, 2.0)
		draw_line(Vector2(0, cell_size.y * i), Vector2(size.x, cell_size.y * i), band, 2.0)
	var font: Font = ThemeDB.fallback_font
	var arrows: Array[String] = ["↖", "↑", "↗", "←", "", "→", "↙", "↓", "↘"]
	var tint := Color(0.80, 0.84, 0.92, 0.55 * alpha)
	for index in 9:
		if arrows[index].is_empty():
			continue
		var cell := Vector2i(index % 3, index / 3)
		var center := Vector2(cell) * cell_size + cell_size * 0.5
		var text_size := font.get_string_size(arrows[index], HORIZONTAL_ALIGNMENT_LEFT,
			-1, UITokens.FONT_TITLE)
		draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.35),
			arrows[index], HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_TITLE, tint)
