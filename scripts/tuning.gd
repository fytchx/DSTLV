extends Node
## Live tuning registry (T26). Every entry points at a real value on a live
## object, so moving a slider changes the running game and never writes a file.
##
## Entries are registered by `bind()` from the scene that owns the objects.
## `default` is whatever the value was when the entry was registered, which is
## what "Reset all" and the copy/paste diff compare against.

signal changed(id: String)
signal entries_changed

const GROUPS: Array[String] = ["Movement", "Combat", "Enemies", "Performance"]

const BASIC_ENEMY := "res://scenes/enemies/melee_chaser.tscn"

var entries: Array[Dictionary] = []
var player: GreyboxPlayer
var combat: PlayerCombat
var spawner: EnemySpawner

var _defaults: Dictionary = {}
var _marker_index: int = 0
var _spawn_is_ledge: bool = false


func clear() -> void:
	entries.clear()
	_defaults.clear()


## Register every entry against the live scene. Called once from main.
func bind(owner: GreyboxPlayer, spawn_positions: EnemySpawner) -> void:
	clear()
	player = owner
	combat = owner.combat
	spawner = spawn_positions

	_add("run_speed", "Run speed", "Movement", 120.0, 600.0, 4.0,
		func() -> float: return player.move_speed,
		func(v: float) -> void: player.move_speed = v)
	_add("jump_speed", "Jump speed", "Movement", -1200.0, -300.0, 10.0,
		func() -> float: return player.jump_velocity,
		func(v: float) -> void: player.jump_velocity = v)
	_add("gravity", "Gravity", "Movement", 800.0, 3400.0, 25.0,
		func() -> float: return player.gravity,
		func(v: float) -> void: player.gravity = v)
	_add("jump_cut_min", "Jump cut floor", "Movement", 0.0, 1.0, 0.02,
		func() -> float: return player.jump_cut_min_height,
		func(v: float) -> void: player.jump_cut_min_height = v, "pct")
	_add("pad_size", "Pad size", "Movement", 0.70, 1.40, 0.05,
		func() -> float: return float(Settings.value("pad_size")),
		func(v: float) -> void: Settings.set_runtime("pad_size", v), "pct")

	_add("enemy_move_speed", "Enemy move speed", "Enemies", 40.0, 320.0, 4.0,
		func() -> float: return _enemy_speed(),
		func(v: float) -> void: _set_enemy_speed(v))
	_add("enemy_reaction", "Reaction time", "Enemies", 0.0, 1.5, 0.05,
		func() -> float: return _enemy_reaction(),
		func(v: float) -> void: _set_enemy_reaction(v), "sec")

	if spawner != null:
		_add("max_alive", "Max live enemies", "Performance", 1.0, 30.0, 1.0,
			func() -> float: return float(spawner.max_alive),
			func(v: float) -> void: spawner.max_alive = int(v))

	if combat != null and combat.spec != null:
		_register_abilities(combat.spec)
		combat.spec_changed.connect(_on_spec_changed)
	entries_changed.emit()


func _on_spec_changed(spec: SpecDefinition) -> void:
	for i in range(entries.size() - 1, -1, -1):
		if str(entries[i]["group"]) == "Combat":
			entries.remove_at(i)
	_register_abilities(spec)
	entries_changed.emit()


## Cooldown and cost for each ability of the current spec, looked up in the
## catalog on every read so a spec switch never leaves a stale resource.
func _register_abilities(spec: SpecDefinition) -> void:
	for index in spec.abilities.size():
		var ability: Ability = spec.abilities[index]
		var spec_id: String = spec.id
		_add("cd_%s" % ability.id, "%s cooldown" % ability.display_name, "Combat",
			0.0, 30.0, 0.1,
			func() -> float: return _ability(spec_id, index).cooldown,
			func(v: float) -> void: _ability(spec_id, index).cooldown = v, "sec")
		_add("cost_%s" % ability.id, "%s cost" % ability.display_name, "Combat",
			0.0, 100.0, 1.0,
			func() -> float: return _ability(spec_id, index).cost,
			func(v: float) -> void: _ability(spec_id, index).cost = v)


func _ability(spec_id: String, index: int) -> Ability:
	var spec: SpecDefinition = SpecCatalog.get_spec(spec_id)
	if spec == null or index >= spec.abilities.size():
		return null
	return spec.abilities[index]


func _enemies() -> Array[Node]:
	var list: Array[Node] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase and (node as EnemyBase).is_alive():
			list.append(node)
	return list


func _enemy_speed() -> float:
	var list: Array[Node] = _enemies()
	return (list[0] as EnemyBase).move_speed if not list.is_empty() else 118.0


func _set_enemy_speed(speed: float) -> void:
	for node: Node in _enemies():
		(node as EnemyBase).move_speed = speed


func _enemy_reaction() -> float:
	var list: Array[Node] = _enemies()
	return (list[0] as EnemyBase).aggro_notice if not list.is_empty() else 0.45


func _set_enemy_reaction(seconds: float) -> void:
	for node: Node in _enemies():
		(node as EnemyBase).aggro_notice = seconds


func _add(id: String, label: String, group: String, min_value: float,
		max_value: float, step: float, getter: Callable, setter: Callable,
		format: String = "number") -> void:
	var entry := {
		"id": id, "label": label, "group": group,
		"min": min_value, "max": max_value, "step": step,
		"get": getter, "set": setter, "format": format,
	}
	entries.append(entry)
	_defaults[id] = float(getter.call())


func entry(id: String) -> Dictionary:
	for item: Dictionary in entries:
		if item["id"] == id:
			return item
	return {}


func groups() -> Array[String]:
	var found: Array[String] = []
	for group: String in GROUPS:
		for item: Dictionary in entries:
			if item["group"] == group:
				found.append(group)
				break
	return found


func value(id: String) -> float:
	var item: Dictionary = entry(id)
	return float(item["get"].call()) if not item.is_empty() else 0.0


func display_value(item: Dictionary) -> String:
	var raw: float = float(item["get"].call())
	match str(item.get("format", "number")):
		"pct":
			return "%d%%" % int(round(raw * 100.0))
		"sec":
			return "%.2f s" % raw
		_:
			return "%.0f" % raw


func set_value(id: String, new_value: float) -> void:
	var item: Dictionary = entry(id)
	if item.is_empty():
		return
	var clamped: float = clampf(new_value, float(item["min"]), float(item["max"]))
	item["set"].call(clamped)
	changed.emit(id)


func default_of(id: String) -> float:
	return float(_defaults.get(id, 0.0))


func reset_all() -> void:
	for item: Dictionary in entries:
		var id: String = item["id"]
		item["set"].call(_defaults[id])
		changed.emit(id)


## Only the values that differ from their registration default, as JSON.
func export_changed() -> String:
	var out: Dictionary = {}
	for item: Dictionary in entries:
		var id: String = item["id"]
		var current: float = float(item["get"].call())
		if not is_equal_approx(current, _defaults[id]):
			out[id] = current
	return JSON.stringify(out, "  ")


## Parse a pasted JSON object and describe what it would change, without
## applying anything. Unknown ids and non-numbers are listed as skipped.
func preview_paste(text: String) -> Dictionary:
	var report := {"changes": [], "skipped": [], "data": {}}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		report["skipped"].append("not a JSON object")
		return report
	for key: String in (parsed as Dictionary).keys():
		var item: Dictionary = entry(key)
		var raw: Variant = (parsed as Dictionary)[key]
		if item.is_empty() or typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
			report["skipped"].append(key)
			continue
		var clamped: float = clampf(float(raw), float(item["min"]), float(item["max"]))
		report["data"][key] = clamped
		report["changes"].append("%s: %s -> %s" % [item["label"], display_value(item),
			_format_value(item, clamped)])
	return report


func apply_paste(changes: Dictionary) -> int:
	var applied: int = 0
	for key: String in changes.keys():
		if entry(key).is_empty():
			continue
		set_value(key, float(changes[key]))
		applied += 1
	return applied


func _format_value(item: Dictionary, raw: float) -> String:
	match str(item.get("format", "number")):
		"pct":
			return "%d%%" % int(round(raw * 100.0))
		"sec":
			return "%.2f s" % raw
		_:
			return "%.0f" % raw


# --- Quick actions ----------------------------------------------------------

## True when an enemy was placed.
func spawn_enemy() -> bool:
	if spawner == null:
		return false
	var ground: Array[SpawnMarker] = []
	for marker: SpawnMarker in spawner.markers:
		if not marker.on_ledge:
			ground.append(marker)
	if ground.is_empty():
		return false
	var marker: SpawnMarker = ground[_marker_index % ground.size()]
	_marker_index += 1
	var enemy: Node2D = spawner.spawn_at(marker, load(BASIC_ENEMY) as PackedScene)
	if enemy == null:
		return false
	# Keep a freshly spawned enemy at the tuned values.
	enemy.set("move_speed", _enemy_speed())
	enemy.set("aggro_notice", _enemy_reaction())
	return true


func toggle_god() -> bool:
	if combat == null:
		return false
	combat.god_mode = not combat.god_mode
	return combat.god_mode


func teleport_next() -> bool:
	if player == null or spawner == null or spawner.markers.is_empty():
		return false
	var markers: Array[SpawnMarker] = spawner.markers
	var marker: SpawnMarker = markers[_marker_index % markers.size()]
	_marker_index += 1
	player.global_position = marker.global_position + Vector2(0, -8)
	player.velocity = Vector2.ZERO
	return true
