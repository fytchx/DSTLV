class_name TuningPanel
extends Control
## Live tuning panel (T26). Developer tool, off by default.
##
## Every slider is wired to a value on a live object through Tuning, so a drag
## changes the running game with no restart. Nothing here is written to a file:
## the panel is for finding numbers, and Copy / Paste is how they leave the
## phone. Pasting never applies blind: the panel lists every change first.

const PANEL_SIZE := Vector2(680, 1100)
const ROW_HEIGHT := 44.0
const LABEL_WIDTH := 250.0
const SLIDER_WIDTH := 250.0
const VALUE_WIDTH := 96.0

var rows: Dictionary = {}
var state_label: Label
var god_button: Button
var paste_dialog: ConfirmationDialog
## Last preview from a paste, so Apply knows exactly what it is applying.
var pending_paste: Dictionary = {}

var _rows_box: VBoxContainer
var _scroll: ScrollContainer
var _toast: Label
var _toast_left: float = 0.0


func _ready() -> void:
	size = PANEL_SIZE
	position = Vector2((720.0 - PANEL_SIZE.x) * 0.5, 40)
	visible = bool(Settings.value("tuning_panel"))
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 70
	_build()
	Tuning.changed.connect(_on_tuning_changed)
	Tuning.entries_changed.connect(_rebuild_rows)
	_rebuild_rows()


func is_open() -> bool:
	return visible


func set_open(open: bool) -> void:
	visible = open
	Settings.set_value("tuning_panel", open)


func toggle() -> void:
	set_open(not visible)


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0 and _toast != null:
			_toast.text = ""


# --- Construction -----------------------------------------------------------

func _build() -> void:
	var close := _flat_button("X", Vector2(PANEL_SIZE.x - 60, 10), Vector2(48, 44))
	close.name = "CloseButton"
	close.pressed.connect(func() -> void: set_open(false))
	add_child(close)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.position = Vector2(16, 64)
	_scroll.size = Vector2(PANEL_SIZE.x - 32, PANEL_SIZE.y - 210)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.name = "Rows"
	_rows_box.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, 0)
	_rows_box.add_theme_constant_override("separation", 2)
	_scroll.add_child(_rows_box)

	var bar := HBoxContainer.new()
	bar.name = "Actions"
	bar.position = Vector2(16, PANEL_SIZE.y - 136)
	bar.size = Vector2(PANEL_SIZE.x - 32, 44)
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)

	var copy := _flat_button("COPY", Vector2.ZERO, Vector2(120, 44))
	copy.name = "CopyButton"
	copy.pressed.connect(copy_changes)
	bar.add_child(copy)

	var paste := _flat_button("PASTE", Vector2.ZERO, Vector2(120, 44))
	paste.name = "PasteButton"
	paste.pressed.connect(paste_from_clipboard)
	bar.add_child(paste)

	var reset := _flat_button("RESET ALL", Vector2.ZERO, Vector2(150, 44))
	reset.name = "ResetButton"
	reset.pressed.connect(reset_all)
	bar.add_child(reset)

	paste_dialog = ConfirmationDialog.new()
	paste_dialog.name = "PasteDialog"
	paste_dialog.title = "Apply tuning?"
	paste_dialog.ok_button_text = "Apply"
	paste_dialog.cancel_button_text = "Cancel"
	paste_dialog.confirmed.connect(apply_pending_paste)
	add_child(paste_dialog)

	var quick := HBoxContainer.new()
	quick.name = "Quick"
	quick.position = Vector2(16, PANEL_SIZE.y - 84)
	quick.size = Vector2(PANEL_SIZE.x - 32, 44)
	quick.add_theme_constant_override("separation", 8)
	add_child(quick)

	var spawn := _flat_button("SPAWN ENEMY", Vector2.ZERO, Vector2(170, 44))
	spawn.name = "SpawnButton"
	spawn.pressed.connect(spawn_enemy)
	quick.add_child(spawn)

	var teleport_button := _flat_button("TELEPORT", Vector2.ZERO, Vector2(130, 44))
	teleport_button.name = "TeleportButton"
	teleport_button.pressed.connect(teleport)
	quick.add_child(teleport_button)

	god_button = _flat_button("GOD: OFF", Vector2.ZERO, Vector2(120, 44))
	god_button.name = "GodButton"
	god_button.pressed.connect(toggle_god)
	quick.add_child(god_button)

	state_label = Label.new()
	state_label.name = "StateLabel"
	state_label.position = Vector2(16, PANEL_SIZE.y - 34)
	state_label.size = Vector2(PANEL_SIZE.x - 32, 24)
	state_label.add_theme_font_size_override("font_size", UITokens.FONT_MICRO)
	state_label.add_theme_color_override("font_color", UITokens.TEXT_MUTED)
	add_child(state_label)

	_toast = Label.new()
	_toast.name = "Toast"
	_toast.position = Vector2(16, PANEL_SIZE.y - 208)
	_toast.size = Vector2(PANEL_SIZE.x - 32, 24)
	_toast.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	_toast.add_theme_color_override("font_color", UITokens.READY)
	add_child(_toast)

	_refresh_state()


func _rebuild_rows() -> void:
	if _rows_box == null:
		return
	for child: Node in _rows_box.get_children():
		child.queue_free()
	rows.clear()
	for group: String in Tuning.groups():
		var heading := Label.new()
		heading.text = group.to_upper()
		heading.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, 32)
		heading.add_theme_font_size_override("font_size", UITokens.FONT_MICRO)
		heading.add_theme_color_override("font_color", UITokens.ACCENT)
		_rows_box.add_child(heading)
		for item: Dictionary in Tuning.entries:
			if item["group"] == group:
				_add_row(item)


func _add_row(item: Dictionary) -> void:
	var id: String = item["id"]
	var row := HBoxContainer.new()
	row.name = "row_%s" % id
	row.custom_minimum_size = Vector2(PANEL_SIZE.x - 60, ROW_HEIGHT)
	row.add_theme_constant_override("separation", 8)
	_rows_box.add_child(row)

	var label := Label.new()
	label.text = str(item["label"])
	label.custom_minimum_size = Vector2(LABEL_WIDTH, ROW_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	label.add_theme_color_override("font_color", UITokens.TEXT)
	row.add_child(label)

	var slider := HSlider.new()
	slider.name = "opt_%s" % id
	slider.min_value = float(item["min"])
	slider.max_value = float(item["max"])
	slider.step = float(item["step"])
	slider.value = Tuning.value(id)
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, ROW_HEIGHT)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v: float) -> void: Tuning.set_value(id, v))
	row.add_child(slider)

	var value_label := Label.new()
	value_label.name = "value_%s" % id
	value_label.text = Tuning.display_value(item)
	value_label.custom_minimum_size = Vector2(VALUE_WIDTH, ROW_HEIGHT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	value_label.add_theme_color_override("font_color", UITokens.TEXT_MUTED)
	row.add_child(value_label)
	rows[id] = row


func _flat_button(text_value: String, at: Vector2, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = at
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	button.add_theme_color_override("font_color", UITokens.TEXT)
	button.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	button.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER, UITokens.RADIUS_SM, 1))
	button.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT, UITokens.RADIUS_SM, 1))
	return button


# --- Live values ------------------------------------------------------------

func _on_tuning_changed(id: String) -> void:
	var row: HBoxContainer = rows.get(id)
	if row == null:
		return
	var item: Dictionary = Tuning.entry(id)
	if item.is_empty():
		return
	var slider := row.get_node_or_null("opt_%s" % id) as HSlider
	if slider != null and not is_equal_approx(slider.value, Tuning.value(id)):
		slider.set_value_no_signal(Tuning.value(id))
	var value_label := row.get_node_or_null("value_%s" % id) as Label
	if value_label != null:
		value_label.text = Tuning.display_value(item)
		value_label.add_theme_color_override("font_color",
			UITokens.ACCENT if not is_equal_approx(Tuning.value(id),
				Tuning.default_of(id)) else UITokens.TEXT_MUTED)
	_refresh_state()


func _refresh_state() -> void:
	var changed: int = 0
	for item: Dictionary in Tuning.entries:
		if not is_equal_approx(Tuning.value(str(item["id"])), Tuning.default_of(str(item["id"]))):
			changed += 1
	if state_label != null:
		state_label.text = "%d of %d tuned this session" % [changed, Tuning.entries.size()]
	if god_button != null:
		var god: bool = Tuning.combat != null and Tuning.combat.god_mode
		god_button.text = "GOD: ON" if god else "GOD: OFF"
		god_button.add_theme_color_override("font_color",
			UITokens.DANGER if god else UITokens.TEXT)


# --- Copy / paste / reset ---------------------------------------------------

func copy_changes() -> String:
	var text: String = Tuning.export_changed()
	DisplayServer.clipboard_set(text)
	var changed: int = Tuning.preview_paste(text)["changes"].size()
	_show_toast("Copied %d changed values as JSON." % changed)
	return text


## Read the clipboard and show a confirmation listing every change. Nothing is
## applied until the confirmation is accepted.
func paste_from_clipboard() -> void:
	var report: Dictionary = Tuning.preview_paste(DisplayServer.clipboard_get())
	pending_paste = report["data"]
	if report["changes"].is_empty():
		_show_toast("Nothing to apply; skipped: %s" % ", ".join(report["skipped"]))
		return
	var lines: PackedStringArray = report["changes"]
	if not (report["skipped"] as Array).is_empty():
		lines.append("skipped: %s" % ", ".join(report["skipped"]))
	paste_dialog.dialog_text = "\n".join(lines)
	paste_dialog.popup_centered(Vector2i(520, 420))


func apply_pending_paste() -> int:
	var applied: int = Tuning.apply_paste(pending_paste)
	pending_paste = {}
	_show_toast("Applied %d values." % applied)
	return applied


func reset_all() -> void:
	Tuning.reset_all()
	_show_toast("Reset to the values the run started with.")


# --- Quick actions ----------------------------------------------------------

func spawn_enemy() -> void:
	_show_toast("Spawned an enemy." if Tuning.spawn_enemy() else "No free spawn marker.")


func teleport() -> void:
	_show_toast("Moved to the next marker." if Tuning.teleport_next()
		else "No spawn markers.")


func toggle_god() -> void:
	var on: bool = Tuning.toggle_god()
	_show_toast("Damage ignored." if on else "Damage back on.")
	_refresh_state()


func _show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast_left = 3.0


func _draw() -> void:
	draw_style_box(UITokens.panel_style(Color(0.055, 0.06, 0.08, 0.97),
		UITokens.ACCENT, UITokens.RADIUS_LG, 3), Rect2(Vector2.ZERO, PANEL_SIZE))
	draw_string(ThemeDB.fallback_font, Vector2(24, 40), "TUNING · LIVE, NOT SAVED",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_TITLE, UITokens.TEXT)
