extends Node
## Data-driven test-build settings, saved between sessions.
##
## One entry in OPTIONS is all a new option needs: the settings panel renders
## it, stores it in user://settings.cfg and emits `changed`. Systems listen for
## the ids they own instead of reading the file themselves.

signal changed(id: String, value: Variant)

const SAVE_PATH := "user://settings.cfg"
const SAVE_SECTION := "settings"

const SECTIONS: Array[String] = ["Controls", "Interface", "Performance", "Developer"]

const OPTIONS: Array[Dictionary] = [
	# Controls
	{"id": "joystick_radius", "section": "Controls", "label": "Joystick radius",
		"type": "range", "min": 64.0, "max": 160.0, "step": 4.0, "default": 96.0,
		"format": "px"},
	{"id": "joystick_deadzone", "section": "Controls", "label": "Joystick deadzone",
		"type": "range", "min": 0.0, "max": 0.40, "step": 0.01, "default": 0.12,
		"format": "pct"},
	{"id": "joystick_size", "section": "Controls", "label": "Joystick size",
		"type": "range", "min": 0.70, "max": 1.40, "step": 0.05, "default": 1.0,
		"format": "pct"},
	{"id": "joystick_opacity", "section": "Controls", "label": "Joystick opacity",
		"type": "range", "min": 0.20, "max": 1.0, "step": 0.05, "default": 0.75,
		"format": "pct"},
	{"id": "jump_button", "section": "Controls", "label": "Jump button",
		"type": "toggle", "default": false},
	{"id": "haptics", "section": "Controls", "label": "Haptics",
		"type": "toggle", "default": true},
	{"id": "mirrored_layout", "section": "Controls", "label": "Mirrored layout",
		"type": "toggle", "default": false},
	# Interface
	{"id": "ui_scale", "section": "Interface", "label": "UI scale",
		"type": "range", "min": 0.85, "max": 1.20, "step": 0.05, "default": 1.0,
		"format": "pct"},
	{"id": "damage_number_density", "section": "Interface", "label": "Damage numbers",
		"type": "choice", "choices": ["Low", "Normal", "High"],
		"values": ["low", "normal", "high"], "default": "normal"},
	# Performance
	{"id": "fps_cap", "section": "Performance", "label": "FPS cap",
		"type": "choice", "choices": ["30", "60"], "values": [30, 60], "default": 60},
	{"id": "effects_quality", "section": "Performance", "label": "Effects quality",
		"type": "choice", "choices": ["Low", "Normal", "High"],
		"values": ["low", "normal", "high"], "default": "normal"},
	{"id": "particle_cap", "section": "Performance", "label": "Particle cap",
		"type": "choice", "choices": ["32", "64", "128"], "values": [32, 64, 128],
		"default": 64},
	# Developer
	{"id": "perf_overlay", "section": "Developer", "label": "Performance overlay",
		"type": "toggle", "default": false},
]

var values: Dictionary = {}


func _ready() -> void:
	load_values()
	apply_all()


func definitions() -> Array[Dictionary]:
	return OPTIONS


func definition(id: String) -> Dictionary:
	for option: Dictionary in OPTIONS:
		if option["id"] == id:
			return option
	return {}


func value(id: String) -> Variant:
	return values.get(id, definition(id).get("default"))


func set_value(id: String, new_value: Variant) -> void:
	var option: Dictionary = definition(id)
	if option.is_empty():
		return
	var stored: Variant = _coerce(option, new_value)
	if values.get(id) == stored:
		return
	values[id] = stored
	save_values()
	_apply(id, stored)
	changed.emit(id, stored)


func reset_defaults() -> void:
	for option: Dictionary in OPTIONS:
		set_value(str(option["id"]), option["default"])


func load_values() -> void:
	values.clear()
	for option: Dictionary in OPTIONS:
		values[str(option["id"])] = option["default"]
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	for option: Dictionary in OPTIONS:
		var id: String = option["id"]
		if config.has_section_key(SAVE_SECTION, id):
			values[id] = _coerce(option, config.get_value(SAVE_SECTION, id))


func save_values() -> void:
	var config := ConfigFile.new()
	for option: Dictionary in OPTIONS:
		var id: String = option["id"]
		config.set_value(SAVE_SECTION, id, values[id])
	config.save(SAVE_PATH)


func apply_all() -> void:
	for option: Dictionary in OPTIONS:
		var id: String = option["id"]
		_apply(id, values[id])


func _apply(id: String, new_value: Variant) -> void:
	match id:
		"fps_cap":
			Engine.max_fps = int(new_value)
		_:
			pass


func _coerce(option: Dictionary, raw: Variant) -> Variant:
	match str(option["type"]):
		"range":
			return clampf(float(raw), float(option["min"]), float(option["max"]))
		"toggle":
			return bool(raw)
		"choice":
			var choices: Array = option["values"]
			if choices.has(raw):
				return raw
			return option["default"]
	return raw


## Display text for a value, used by the panel rows.
func display_value(option: Dictionary) -> String:
	var raw: Variant = value(str(option["id"]))
	match str(option["type"]):
		"range":
			match str(option.get("format", "pct")):
				"px":
					return "%d px" % int(round(float(raw)))
				_:
					return "%d%%" % int(round(float(raw) * 100.0))
		"toggle":
			return "On" if bool(raw) else "Off"
		"choice":
			var choices: Array = option["values"]
			var index: int = choices.find(raw)
			return str((option["choices"] as Array)[maxi(index, 0)])
	return str(raw)
