class_name SettingsOverlay
extends Control
## Test-build settings panel. One row for now: the performance overlay.
##
## Like the bag, it opens over the middle band, leaves the console tappable and
## reads its state from this panel only; the HUD connects the toggle to the
## overlay itself.

signal perf_overlay_toggled(enabled: bool)

const PANEL_SIZE := Vector2(600, 300)

var perf_enabled: bool = false

var _perf_button: Button
var _close: Button


func _ready() -> void:
	size = PANEL_SIZE
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func is_open() -> bool:
	return visible


func set_open(open: bool) -> void:
	visible = open


func toggle() -> void:
	set_open(not visible)


func set_perf_enabled(enabled: bool) -> void:
	perf_enabled = enabled
	_refresh_perf_button()
	perf_overlay_toggled.emit(perf_enabled)


func _build() -> void:
	_close = Button.new()
	_close.name = "CloseButton"
	_close.text = "X"
	_close.position = Vector2(536, 10)
	_close.size = Vector2(48, 44)
	_close.focus_mode = Control.FOCUS_NONE
	_close.add_theme_font_size_override("font_size", UITokens.FONT_BODY)
	_close.add_theme_color_override("font_color", UITokens.TEXT)
	_close.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	_close.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER))
	_close.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT))
	_close.pressed.connect(func() -> void: set_open(false))
	add_child(_close)

	_perf_button = Button.new()
	_perf_button.name = "PerfToggle"
	_perf_button.position = Vector2(24, 92)
	_perf_button.size = Vector2(400, 56)
	_perf_button.focus_mode = Control.FOCUS_NONE
	_perf_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_perf_button.add_theme_font_size_override("font_size", UITokens.FONT_BODY)
	_perf_button.add_theme_color_override("font_color", UITokens.TEXT)
	_perf_button.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	_perf_button.add_theme_color_override("font_pressed_color", UITokens.ACCENT)
	_perf_button.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER, UITokens.RADIUS_SM, 1))
	_perf_button.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT_DIM, UITokens.RADIUS_SM, 1))
	_perf_button.add_theme_stylebox_override("pressed",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT, UITokens.RADIUS_SM, 1))
	_perf_button.pressed.connect(_on_perf_pressed)
	add_child(_perf_button)
	_refresh_perf_button()


func _on_perf_pressed() -> void:
	set_perf_enabled(not perf_enabled)


func _refresh_perf_button() -> void:
	_perf_button.text = "  PERFORMANCE OVERLAY: %s" % ("ON" if perf_enabled else "OFF")


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_style_box(UITokens.panel_style(Color(0.055, 0.06, 0.08, 1.0),
		UITokens.ACCENT, UITokens.RADIUS_LG, 3), Rect2(Vector2.ZERO, PANEL_SIZE))
	draw_string(font, Vector2(24, 44), "SETTINGS",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_TITLE, UITokens.TEXT)
	draw_string(font, Vector2(24, 196), "Shows FPS, frame time and draw calls in the",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_SMALL, UITokens.TEXT_MUTED)
	draw_string(font, Vector2(24, 216), "top-right corner. Leave it off for play.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_SMALL, UITokens.TEXT_MUTED)
