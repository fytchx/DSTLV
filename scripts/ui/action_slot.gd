class_name ActionSlot
extends Control
## One staircase button: ability name, key hint, cooldown sweep and GCD tick.
##
## Hand-drawn instead of a themed Button so the cooldown veil always sits
## between the plate and the label, in a predictable order.

signal pressed(slot_index: int)

const KEY_LABELS: Array[String] = ["1", "2", "3", "4", "5", "6"]

var slot_index: int = 0
var ability: Ability
var cooldown_remaining: float = 0.0
var cooldown_total: float = 0.0
var gcd_remaining: float = 0.0
var dimmed: bool = false
## Charge pool (Charge): pips along the bottom edge; 0 max means a plain cooldown.
var charges_left: int = 0
var charges_max: int = 0

var _hovered: bool = false
var _held: bool = false
var _flash: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func setup(index: int, source: Ability) -> void:
	slot_index = index
	ability = source
	tooltip_text = source.display_name if source else ""
	queue_redraw()


func set_cooldown(remaining: float, total: float, gcd: float = 0.0) -> void:
	cooldown_remaining = maxf(remaining, 0.0)
	cooldown_total = maxf(total, 0.0)
	gcd_remaining = maxf(gcd, 0.0)
	queue_redraw()


func set_gcd(remaining: float) -> void:
	gcd_remaining = maxf(remaining, 0.0)
	queue_redraw()


func set_dimmed(value: bool) -> void:
	if dimmed == value:
		return
	dimmed = value
	queue_redraw()


func set_charges(left: int, maximum: int) -> void:
	if charges_left == left and charges_max == maximum:
		return
	charges_left = left
	charges_max = maximum
	queue_redraw()


func flash() -> void:
	_flash = 1.0
	var tween := create_tween()
	tween.tween_method(_set_flash, 1.0, 0.0, UITokens.MOTION_MED)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _process(delta: float) -> void:
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
		queue_redraw()
	if gcd_remaining > 0.0:
		gcd_remaining = maxf(0.0, gcd_remaining - delta)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = true
			pressed.emit(slot_index)
			accept_event()
		else:
			_held = false
		queue_redraw()
	elif event is InputEventScreenTouch and event.pressed:
		pressed.emit(slot_index)
		accept_event()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var ready_to_use: bool = cooldown_remaining <= 0.001 and not dimmed
	var radius: int = UITokens.RADIUS_LG

	var fill: Color = UITokens.SURFACE_RAISED
	if _held:
		fill = UITokens.SURFACE_PRESSED
	elif _hovered:
		fill = UITokens.SURFACE_RAISED.lightened(0.08)
	if not ready_to_use:
		fill = fill.darkened(0.25)

	var plate := UITokens.panel_style(fill, UITokens.BORDER, radius, 2)
	draw_style_box(plate, rect)

	# Ember edge that only lights up when the ability is actually castable.
	var edge: Color = UITokens.ACCENT if ready_to_use else UITokens.BORDER
	if ready_to_use or has_focus():
		draw_rect(Rect2(0, 0, size.x, 3), edge, true)
	if has_focus():
		draw_style_box(UITokens.panel_style(Color.TRANSPARENT, UITokens.ACCENT, radius, 2),
			rect.grow(1.0))

	var font: Font = ThemeDB.fallback_font
	var center: Vector2 = size * 0.5

	if ability != null:
		var icon_color: Color = UITokens.school_color(ability.school)
		draw_circle(Vector2(center.x, center.y - 10), 13.0, Color(icon_color, 0.22))
		draw_arc(Vector2(center.x, center.y - 10), 13.0, 0.0, TAU, 24, icon_color, 2.0, true)

	# Cooldown veil: a pie that drains clockwise from 12 o'clock, clipped to the
	# plate so it can never spill onto a neighbouring slot.
	if cooldown_total > 0.0 and cooldown_remaining > 0.0:
		var fraction: float = clampf(cooldown_remaining / cooldown_total, 0.0, 1.0)
		var pie := PackedVector2Array()
		pie.append(center)
		var steps: int = 28
		for i in steps + 1:
			var angle: float = -PI * 0.5 + TAU * fraction * (float(i) / float(steps))
			pie.append(center + Vector2(cos(angle), sin(angle)) * size.y * 0.78)
		var plate_rect := PackedVector2Array([
			Vector2(4, 4), Vector2(size.x - 4, 4), Vector2(size.x - 4, size.y - 4),
			Vector2(4, size.y - 4),
		])
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(pie, plate_rect):
			draw_colored_polygon(piece, UITokens.COOLDOWN_VEIL)
		var seconds: String = "%.1f" % cooldown_remaining if cooldown_remaining < 10.0 \
			else str(int(ceil(cooldown_remaining)))
		draw_string(font, Vector2(0, center.y + 10), seconds,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, UITokens.FONT_BODY, UITokens.TEXT)
	elif gcd_remaining > 0.0:
		var width: float = size.x * clampf(gcd_remaining / 1.5, 0.0, 1.0)
		draw_rect(Rect2(0, size.y - 4, width, 4), Color(UITokens.ACCENT, 0.55), true)

	if ability != null:
		draw_string(font, Vector2(0, size.y - 14), ability.short_name,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, UITokens.FONT_MICRO,
			UITokens.TEXT if ready_to_use else UITokens.TEXT_MUTED)

	# Charge pips: filled for a charge in hand, hollow for one recharging.
	if charges_max > 0:
		var gap: float = 7.0
		var start_x: float = size.x * 0.5 - (charges_max - 1) * gap * 0.5
		for i in charges_max:
			var pip := Vector2(start_x + i * gap, size.y - 26.0)
			if i < charges_left:
				draw_circle(pip, 2.6, UITokens.ACCENT)
			else:
				draw_arc(pip, 2.6, 0.0, TAU, 10, UITokens.TEXT_MUTED, 1.2, true)

	# Slot number, top-left, always legible.
	draw_circle(Vector2(18, 18), 11.0, Color(0.04, 0.04, 0.06, 0.85))
	draw_string(font, Vector2(7, 23), KEY_LABELS[clampi(slot_index, 0, 5)],
		HORIZONTAL_ALIGNMENT_LEFT, 24, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)

	if dimmed:
		draw_style_box(UITokens.panel_style(Color(0.03, 0.03, 0.05, 0.45), Color.TRANSPARENT,
			radius, 0), rect)
	if _flash > 0.01:
		draw_style_box(UITokens.panel_style(Color(UITokens.ACCENT, 0.35 * _flash),
			UITokens.ACCENT, radius, 3), rect)
