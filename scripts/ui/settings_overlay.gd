class_name SettingsOverlay
extends Control
## Settings panel rendered from Settings.OPTIONS: every row is built from its
## definition, so a new option needs one line in scripts/settings.gd.
##
## The panel only edits values; systems react through Settings.changed.

const PANEL_SIZE := Vector2(600, 640)
const ROW_HEIGHT := 48.0
const LABEL_WIDTH := 290.0

var rows: Dictionary = {}

var _rows_box: VBoxContainer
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


func refresh() -> void:
	for id: String in rows.keys():
		_sync_row(id)


func _build() -> void:
	_close = Button.new()
	_close.name = "CloseButton"
	_close.text = "X"
	_close.position = Vector2(PANEL_SIZE.x - 64, 8)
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

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = Vector2(16, 56)
	scroll.size = Vector2(PANEL_SIZE.x - 32, PANEL_SIZE.y - 72)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.name = "Rows"
	_rows_box.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, 0)
	_rows_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_rows_box)

	for section: String in Settings.SECTIONS:
		_add_section(section)


func _add_section(section: String) -> void:
	var heading := Label.new()
	heading.text = section.to_upper()
	heading.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, 30)
	heading.add_theme_font_size_override("font_size", UITokens.FONT_MICRO)
	heading.add_theme_color_override("font_color", UITokens.ACCENT)
	_rows_box.add_child(heading)
	for option: Dictionary in Settings.definitions():
		if option["section"] == section:
			_add_row(option)


func _add_row(option: Dictionary) -> void:
	var id: String = option["id"]
	var row := HBoxContainer.new()
	row.name = "row_%s" % id
	row.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, ROW_HEIGHT)
	row.add_theme_constant_override("separation", 10)
	_rows_box.add_child(row)

	var label := Label.new()
	label.text = str(option["label"])
	label.custom_minimum_size = Vector2(LABEL_WIDTH, ROW_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UITokens.FONT_BODY)
	label.add_theme_color_override("font_color", UITokens.TEXT)
	row.add_child(label)

	match str(option["type"]):
		"range":
			_add_range(row, option)
		"toggle":
			_add_toggle(row, option)
		"choice":
			_add_choice(row, option)
	rows[id] = row


func _add_range(row: HBoxContainer, option: Dictionary) -> void:
	var id: String = option["id"]
	var slider := HSlider.new()
	slider.name = "opt_%s" % id
	slider.min_value = float(option["min"])
	slider.max_value = float(option["max"])
	slider.step = float(option["step"])
	slider.value = float(Settings.value(id))
	slider.custom_minimum_size = Vector2(170, ROW_HEIGHT)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v: float) -> void:
		Settings.set_value(id, v)
		_sync_row(id))
	row.add_child(slider)

	var value_label := Label.new()
	value_label.name = "value_%s" % id
	value_label.custom_minimum_size = Vector2(64, ROW_HEIGHT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	value_label.add_theme_color_override("font_color", UITokens.TEXT_MUTED)
	value_label.text = Settings.display_value(option)
	row.add_child(value_label)


func _add_toggle(row: HBoxContainer, option: Dictionary) -> void:
	var id: String = option["id"]
	var check := CheckButton.new()
	check.name = "opt_%s" % id
	check.button_pressed = bool(Settings.value(id))
	check.custom_minimum_size = Vector2(120, ROW_HEIGHT)
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(on: bool) -> void: Settings.set_value(id, on))
	row.add_child(check)


func _add_choice(row: HBoxContainer, option: Dictionary) -> void:
	var id: String = option["id"]
	var button := Button.new()
	button.name = "opt_%s" % id
	button.text = Settings.display_value(option)
	button.custom_minimum_size = Vector2(170, ROW_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	button.add_theme_color_override("font_color", UITokens.TEXT)
	button.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	button.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER, UITokens.RADIUS_SM, 1))
	button.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT_DIM, UITokens.RADIUS_SM, 1))
	button.pressed.connect(func() -> void:
		var choices: Array = option["values"]
		var next_index: int = (choices.find(Settings.value(id)) + 1) % choices.size()
		Settings.set_value(id, choices[next_index])
		_sync_row(id))
	row.add_child(button)


func _sync_row(id: String) -> void:
	var option: Dictionary = Settings.definition(id)
	var row: HBoxContainer = rows.get(id)
	if row == null or option.is_empty():
		return
	match str(option["type"]):
		"range":
			var slider := row.get_node("opt_%s" % id) as HSlider
			slider.set_value_no_signal(float(Settings.value(id)))
			(row.get_node("value_%s" % id) as Label).text = Settings.display_value(option)
		"choice":
			(row.get_node("opt_%s" % id) as Button).text = Settings.display_value(option)
		"toggle":
			(row.get_node("opt_%s" % id) as CheckButton).set_pressed_no_signal(
				bool(Settings.value(id)))


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_style_box(UITokens.panel_style(Color(0.055, 0.06, 0.08, 1.0),
		UITokens.ACCENT, UITokens.RADIUS_LG, 3), Rect2(Vector2.ZERO, PANEL_SIZE))
	draw_string(font, Vector2(24, 40), "SETTINGS",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_TITLE, UITokens.TEXT)
