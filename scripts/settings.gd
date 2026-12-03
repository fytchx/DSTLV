extends Node
## Data-driven test-build settings, saved between sessions.
##
## One entry in OPTIONS is all a new option needs: the settings panel renders
## it, stores it in user://settings.cfg and emits `changed`. Systems listen for
## the ids they own instead of reading the file themselves.
##
## A row with no reader is a lie, so every option here has a consumer.

signal changed(id: String, value: Variant)

const SAVE_PATH := "user://settings.cfg"
const SAVE_SECTION := "settings"

const SECTIONS: Array[String] = ["Controls", "Interface", "Performance", "Developer"]

const OPTIONS: Array[Dictionary] = [
	# Controls
	{"id": "run_speed", "section": "Controls", "label": "Run speed",
		"type": "range", "min": 224.0, "max": 384.0, "step": 8.0, "default": 288.0,
		"format": "px"},
	{"id": "pad_size", "section": "Controls", "label": "Pad size",
		"type": "range", "min": 0.70, "max": 1.40, "step": 0.05, "default": 1.0,
		"format": "pct"},
	{"id": "pad_opacity", "section": "Controls", "label": "Pad opacity",
		"type": "range", "min": 0.20, "max": 1.0, "step": 0.05, "default": 0.75,
		"format": "pct"},
	{"id": "pad_side", "section": "Controls", "label": "Pad side",
		"type": "choice", "choices": ["Left", "Right"],
		"values": ["left", "right"], "default": "left"},
	{"id": "jump_button", "section": "Controls", "label": "Jump button",
		"type": "toggle", "default": true},
	{"id": "haptics", "section": "Controls", "label": "Haptics",
		"type": "toggle", "default": true},
	# Interface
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
	{"id": "tuning_panel", "section": "Developer", "label": "Tuning panel",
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


## Change a value for this session only: no save. The tuning panel uses this so
## experimenting never overwrites the saved settings.
func set_runtime(id: String, new_value: Variant) -> void:
	var option: Dictionary = definition(id)
	if option.is_empty():
		return
	var stored: Variant = _coerce(option, new_value)
	if values.get(id) == stored:
		return
	values[id] = stored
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


## Only settings that live in the engine globally are applied here; the rest
## are read by their owner on `changed`.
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
