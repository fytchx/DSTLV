class_name BattleHUD
extends Control
## The 35% action console plus the top vitals strip.
##
## Owns layout only: every value comes from PlayerCombat and every colour from
## UITokens, so the HUD never becomes a second source of truth.

const CONSOLE_TOP := 832.0
const PAD_MARGIN := Vector2(16, 16)
const JUMP_RECT := Rect2(300, 1150, 96, 96)
const JUMP_RECT_MIRRORED := Rect2(216, 1150, 96, 96)
const HOTBAR_ORIGIN := Vector2(404, 940)
const SPEC_BUTTON_RECT := Rect2(16, 840, 176, 64)
const AUTO_BUTTON_RECT := Rect2(200, 840, 112, 64)
const PASSIVES_BUTTON_RECT := Rect2(320, 840, 112, 64)
const BAG_BUTTON_RECT := Rect2(440, 840, 140, 64)
const SETTINGS_BUTTON_RECT := Rect2(588, 840, 116, 64)
const TUNING_BUTTON_RECT := Rect2(460, 840, 116, 64)
const TOAST_RECT := Rect2(120, 556, 480, 44)
const PASSIVES_PANEL_RECT := Rect2(60, 250, 600, 500)
const BAG_PANEL_POS := Vector2(12, 500)

var player: GreyboxPlayer
var combat: PlayerCombat
var hotbar: StaircaseHotbar
var pad: MovementPad
var jump_button: Button
var bag: BagOverlay
var settings: SettingsOverlay
var tuning: TuningPanel
var _tuning_button: Button
var perf_overlay: PerfOverlay

var _spec_button: Button
var _auto_button: Button
var _passives_button: Button
var _bag_button: Button
var _settings_button: Button
var _passives_label: Label
var _passives_panel: Panel
var _toast: Label
var _toast_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_console()
	_build_vitals_labels()
	queue_redraw()


func bind(target: GreyboxPlayer) -> void:
	player = target
	combat = target.combat
	hotbar.set_combat(combat)
	hotbar.slot_pressed.connect(_on_slot_pressed)
	combat.spec_changed.connect(_on_spec_changed)
	combat.ability_failed.connect(_on_ability_failed)
	target.bind_controls(pad, jump_button)
	if bag != null and target.inventory != null:
		bag.bind(target.inventory, combat)
	_on_spec_changed(combat.spec)
	_refresh_passives()


# --- Construction -----------------------------------------------------------

func _build_console() -> void:
	pad = MovementPad.new()
	pad.name = "MovementPad"
	pad.add_to_group("joystick_blockers")
	add_child(pad)
	layout_pad()

	hotbar = preload("res://scenes/ui/staircase_hotbar.tscn").instantiate() as StaircaseHotbar
	hotbar.position = HOTBAR_ORIGIN
	add_child(hotbar)

	jump_button = _make_button("JUMP", JUMP_RECT, 20)
	jump_button.name = "JumpButton"
	jump_button.add_to_group("joystick_blockers")

	_spec_button = _make_button("GUARDIAN", SPEC_BUTTON_RECT, 20)
	_spec_button.name = "SpecButton"
	_spec_button.pressed.connect(_on_spec_pressed)

	_auto_button = _make_button("AUTO: TARGET", AUTO_BUTTON_RECT, 13)
	_auto_button.name = "AutoTargetButton"
	_auto_button.pressed.connect(_on_auto_target_pressed)

	_passives_button = _make_button("PASSIVES", PASSIVES_BUTTON_RECT, 13)
	_passives_button.name = "PassivesButton"
	_passives_button.pressed.connect(_on_passives_pressed)

	_bag_button = _make_button("BAG / STATS", BAG_BUTTON_RECT, 13)
	_bag_button.name = "BagButton"
	_bag_button.pressed.connect(_on_bag_pressed)

	_settings_button = _make_button("SETTINGS", SETTINGS_BUTTON_RECT, 13)
	_settings_button.name = "SettingsButton"
	_settings_button.pressed.connect(_on_settings_pressed)

	_tuning_button = _make_button("TUNE", TUNING_BUTTON_RECT, 13)
	_tuning_button.name = "TuningButton"
	_tuning_button.pressed.connect(_on_tuning_pressed)

	_toast = _make_label("", TOAST_RECT, UITokens.FONT_BODY, UITokens.ACCENT)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0

	_passives_panel = Panel.new()
	_passives_panel.name = "PassivesPanel"
	_passives_panel.position = PASSIVES_PANEL_RECT.position
	_passives_panel.size = PASSIVES_PANEL_RECT.size
	_passives_panel.add_theme_stylebox_override("panel",
		UITokens.panel_style(Color(0.06, 0.065, 0.085, 0.97), UITokens.ACCENT, UITokens.RADIUS_LG, 3))
	_passives_panel.visible = false
	add_child(_passives_panel)

	_passives_label = _make_label("", Rect2(24, 20, 552, 430), UITokens.FONT_SMALL, UITokens.TEXT)
	_passives_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passives_label.reparent(_passives_panel)
	_passives_label.position = Vector2(24, 20)

	bag = BagOverlay.new()
	bag.name = "BagOverlay"
	bag.position = BAG_PANEL_POS
	bag.z_index = 50
	add_child(bag)

	perf_overlay = PerfOverlay.new()
	perf_overlay.name = "PerfOverlay"
	perf_overlay.z_index = 55
	add_child(perf_overlay)

	settings = SettingsOverlay.new()
	settings.name = "SettingsOverlay"
	settings.position = Vector2(60, 300)
	settings.z_index = 60
	settings.visibility_changed.connect(_on_settings_visibility_changed)
	add_child(settings)

	Settings.changed.connect(_on_setting_changed)
	_on_setting_changed("perf_overlay", Settings.value("perf_overlay"))

	tuning = TuningPanel.new()
	tuning.name = "TuningPanel"
	tuning.visibility_changed.connect(_on_tuning_visibility_changed)
	add_child(tuning)
	_tuning_button.visible = bool(Settings.value("tuning_panel"))
	tuning.set_open(bool(Settings.value("tuning_panel")))


## Pad size, opacity, side and the jump button follow their settings live.
func layout_pad() -> void:
	if pad == null:
		return
	var pad_size: Vector2 = MovementPad.base_size() * float(Settings.value("pad_size"))
	pad.size = pad_size
	var right_side: bool = str(Settings.value("pad_side")) == "right"
	pad.position = Vector2(720.0 - pad_size.x - PAD_MARGIN.x, 1280.0 - pad_size.y - PAD_MARGIN.y) \
		if right_side else Vector2(PAD_MARGIN.x, 1280.0 - pad_size.y - PAD_MARGIN.y)
	pad.queue_redraw()
	if jump_button != null:
		var rect: Rect2 = JUMP_RECT if not right_side else JUMP_RECT_MIRRORED
		jump_button.position = rect.position
		jump_button.size = rect.size
		jump_button.visible = bool(Settings.value("jump_button"))


func _on_setting_changed(id: String, changed_value: Variant) -> void:
	match id:
		"pad_size", "pad_side", "jump_button":
			layout_pad()
		"perf_overlay":
			if perf_overlay != null:
				perf_overlay.visible = bool(changed_value)
		"tuning_panel":
			if _tuning_button != null:
				_tuning_button.visible = bool(changed_value)
			if tuning != null and tuning.is_open() != bool(changed_value):
				tuning.set_open(bool(changed_value))
		_:
			pass


func _on_tuning_pressed() -> void:
	if tuning != null:
		tuning.toggle()


func _on_tuning_visibility_changed() -> void:
	if _tuning_button != null:
		_tuning_button.text = "TUNE" if not tuning.is_open() else "TUNE ON"


func _build_vitals_labels() -> void:
	var hint := _make_label("PAD: SLIDE TO STRAFE  ·  UP TO JUMP  ·  DOWN TO DROP", Rect2(16, 908, 560, 20),
		UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
	hint.name = "ControlHint"


func _make_button(text: String, rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", UITokens.TEXT)
	button.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	button.add_theme_color_override("font_pressed_color", UITokens.ACCENT)
	button.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER))
	button.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_RAISED.lightened(0.08), UITokens.ACCENT_DIM))
	button.add_theme_stylebox_override("pressed",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT))
	button.add_theme_stylebox_override("disabled",
		UITokens.panel_style(UITokens.SURFACE, UITokens.BORDER))
	add_child(button)
	return button


func _make_label(text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: Key = (event as InputEventKey).keycode
	if key >= KEY_1 and key <= KEY_6:
		_on_slot_pressed(int(key - KEY_1))
	elif key == KEY_Q:
		_on_spec_pressed()
	elif key == KEY_T:
		_on_auto_target_pressed()
	elif key == KEY_P:
		_on_passives_pressed()
	elif key == KEY_B:
		_on_bag_pressed()
	elif key == KEY_O:
		_on_settings_pressed()
	elif key == KEY_K and _tuning_button.visible:
		_on_tuning_pressed()
	elif key == KEY_ESCAPE and tuning != null and tuning.is_open():
		tuning.set_open(false)
	elif key == KEY_ESCAPE and settings != null and settings.is_open():
		settings.set_open(false)
	elif key == KEY_ESCAPE and bag != null and bag.is_open():
		_on_bag_pressed()


func _on_slot_pressed(index: int) -> void:
	if combat == null:
		return
	if not combat.try_activate(index):
		hotbar.flash_slot(index)


func _on_spec_pressed() -> void:
	if combat == null:
		return
	combat.cycle_spec()
	_reset_buttons()


func _on_auto_target_pressed() -> void:
	if combat == null:
		return
	var enabled: bool = combat.toggle_auto_target()
	_auto_button.text = "AUTO: TARGET" if enabled else "AUTO: FACING"


func _on_passives_pressed() -> void:
	_passives_panel.visible = not _passives_panel.visible
	if _passives_panel.visible:
		if bag != null:
			bag.set_open(false)
			_bag_button.text = "BAG / STATS"
		if settings != null:
			settings.set_open(false)
	_refresh_passives()


func _on_bag_pressed() -> void:
	if bag == null:
		return
	bag.toggle()
	if bag.is_open():
		_passives_panel.visible = false
		if settings != null:
			settings.set_open(false)
		_bag_button.text = "CLOSE BAG"
	else:
		_bag_button.text = "BAG / STATS"


func _on_settings_pressed() -> void:
	if settings == null:
		return
	settings.toggle()
	if settings.is_open():
		_passives_panel.visible = false
		if bag != null:
			bag.set_open(false)
			_bag_button.text = "BAG / STATS"
		_settings_button.text = "CLOSE"
	else:
		_settings_button.text = "SETTINGS"


func _on_settings_visibility_changed() -> void:
	_settings_button.text = "CLOSE" if settings.is_open() else "SETTINGS"


func _reset_buttons() -> void:
	_auto_button.text = "AUTO: TARGET" if combat.auto_target else "AUTO: FACING"
	_passives_panel.visible = false
	if bag != null:
		bag.set_open(false)
		_bag_button.text = "BAG / STATS"


func _on_spec_changed(spec: SpecDefinition) -> void:
	if spec == null:
		return
	_spec_button.text = spec.display_name.to_upper()
	_spec_button.add_theme_color_override("font_color", UITokens.ACCENT)
	_refresh_passives()


func _on_ability_failed(reason: String) -> void:
	var messages := {
		"resource": "Not enough %s" % combat.resource_kind().capitalize(),
		"cooldown": "Ability not ready",
		"gcd": "Global cooldown",
		"busy": "Already casting",
		"no_target": "No target",
		"no_charge": "No charges",
	}
	show_toast(str(messages.get(reason, "Cannot use that")))


func show_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 1.2
	_toast.modulate.a = 1.0


func _refresh_passives() -> void:
	if combat == null or combat.spec == null:
		return
	var lines: PackedStringArray = []
	lines.append("%s · %s" % [combat.spec.display_name.to_upper(),
		combat.spec.role.to_upper()])
	lines.append(combat.spec.blurb)
	lines.append("")
	lines.append("PASSIVES")
	var passives: Array = combat.spec.passives
	if passives.is_empty():
		lines.append("  None yet")
	for entry: Variant in passives:
		lines.append("  · %s" % str(entry))
	lines.append("")
	lines.append("ACTIVE EFFECTS")
	var active: Array[String] = combat.buffs()
	if active.is_empty():
		lines.append("  None")
	for id: String in active:
		lines.append("  · %s" % id.replace("_", " ").capitalize())
	if combat.absorb_remaining() > 0.0:
		lines.append("  · Arcane Barrier: %d absorb left" % int(combat.absorb_remaining()))
	_passives_label.text = "\n".join(lines)


# --- Frame ------------------------------------------------------------------

var _draw_signature: String = ""


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			create_tween().tween_property(_toast, "modulate:a", 0.0, UITokens.MOTION_MED)
	if bag != null and bag.is_open():
		bag.queue_redraw()
	# A full console redraw shapes a dozen strings, so it only runs when one of
	# the values it draws actually changed.
	var signature: String = _signature()
	if signature == _draw_signature:
		return
	_draw_signature = signature
	queue_redraw()
	if _passives_panel.visible:
		_refresh_passives()


## Everything `_draw` reads, as one comparable string.
func _signature() -> String:
	if combat == null:
		return "unbound"
	var parts: PackedStringArray = [
		str(int(ceil(combat.hp))), str(int(combat.max_hp())),
		str(int(combat.resource_value)), str(int(combat.resource_max())),
		combat.resource_kind(),
		str(combat.spec.id if combat.spec != null else ""), str(combat.charges),
		str(combat.is_casting()), "%.3f" % combat.cast_progress(),
		combat.cast_ability_name(), str(combat.is_dead()),
		str(int(combat.absorb_remaining())), ",".join(combat.buffs()),
	]
	var weapon: WeaponAutoAttack = combat.weapon
	if weapon != null:
		parts.append("%s|%s|%.2f" % [weapon.weapon_name, str(weapon.is_ranged), weapon.aps])
	return "|".join(parts)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	# Console plate + top bevel.
	draw_rect(Rect2(0, CONSOLE_TOP, 720, 1280 - CONSOLE_TOP), UITokens.SURFACE)
	draw_rect(Rect2(0, CONSOLE_TOP, 720, 2), UITokens.BORDER_STRONG)
	draw_rect(Rect2(0, CONSOLE_TOP + 2, 720, 1), Color(0, 0, 0, 0.5))
	if combat == null:
		return

	var max_hp: float = combat.max_hp()
	_bar(Rect2(16, 16, 340, 26), combat.hp / maxf(max_hp, 1.0), UITokens.HEALTH,
		UITokens.HEALTH_MISS, "%d / %d" % [int(ceil(combat.hp)), int(max_hp)])

	var resource_color: Color = UITokens.RAGE if combat.resource_kind() == "rage" else UITokens.MANA
	_bar(Rect2(16, 48, 340, 20), combat.resource_value / maxf(combat.resource_max(), 1.0),
		resource_color, UITokens.SURFACE, "%d %s" % [int(combat.resource_value),
		combat.resource_kind().capitalize()])

	if combat.spec != null and combat.spec.id == "fire":
		for i in PlayerCombat.CHARGES_MAX:
			var pip := Rect2(16 + i * 26, 70, 20, 6)
			draw_rect(pip, UITokens.SURFACE_RAISED)
			if i < combat.charges:
				draw_rect(pip, UITokens.FIRE)
			draw_rect(pip, UITokens.BORDER, false, 1.0)
		draw_string(font, Vector2(16 + PlayerCombat.CHARGES_MAX * 26 + 6, 77),
			"HEATING UP", HORIZONTAL_ALIGNMENT_LEFT, 120, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)

	# The cast bar lives on the hero (CharacterStrip), not up here.

	# Weapon readout, top right: makes the movement rule visible to the player.
	var weapon: WeaponAutoAttack = combat.weapon
	if weapon != null:
		draw_string(font, Vector2(380, 34), weapon.weapon_name.to_upper(),
			HORIZONTAL_ALIGNMENT_RIGHT, 324, UITokens.FONT_SMALL, UITokens.TEXT_MUTED)
		var mode: String = "RANGED · STAND TO FIRE" if weapon.is_ranged else "MELEE · SWINGS WHILE MOVING"
		draw_string(font, Vector2(380, 56), "%s · %.1f APS" % [mode, weapon.aps],
			HORIZONTAL_ALIGNMENT_RIGHT, 324, UITokens.FONT_MICRO, UITokens.TEXT_DIM)

	var buff_ids: Array[String] = combat.buffs()
	for i in buff_ids.size():
		var chip := Rect2(16 + i * 96, 82, 90, 18)
		draw_rect(chip, UITokens.SURFACE_RAISED)
		draw_rect(chip, UITokens.ACCENT_DIM, false, 1.0)
		draw_string(font, Vector2(chip.position.x + 6, chip.position.y + 13),
			buff_ids[i].replace("_", " ").to_upper(),
			HORIZONTAL_ALIGNMENT_LEFT, 84, UITokens.FONT_MICRO, UITokens.ACCENT)

	if combat.absorb_remaining() > 0.0:
		draw_string(font, Vector2(360, 78), "BARRIER %d" % int(combat.absorb_remaining()),
			HORIZONTAL_ALIGNMENT_RIGHT, 344, UITokens.FONT_MICRO, UITokens.SHIELD)

	if combat.is_dead():
		draw_rect(Rect2(0, 0, 720, 1280), Color(0.05, 0.02, 0.03, 0.55))
		draw_string(font, Vector2(0, 400), "FALLEN", HORIZONTAL_ALIGNMENT_CENTER, 720,
			UITokens.FONT_DISPLAY, UITokens.HEALTH)
		draw_string(font, Vector2(0, 436), "Returning to the chamber entrance…",
			HORIZONTAL_ALIGNMENT_CENTER, 720, UITokens.FONT_SMALL, UITokens.TEXT_MUTED)


func _bar(rect: Rect2, fraction: float, fill: Color, empty: Color, caption: String) -> void:
	var font: Font = ThemeDB.fallback_font
	draw_rect(rect, empty)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(fraction, 0.0, 1.0), rect.size.y)),
		fill)
	draw_rect(rect, UITokens.BORDER, false, 1.0)
	draw_string(font, Vector2(rect.position.x + 8, rect.position.y + rect.size.y - 7),
		caption, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 16, UITokens.FONT_SMALL, UITokens.TEXT)
