class_name VfxLayer
extends Node2D
## Small prewarmed pool of the three VFX templates. Player and enemies only
## ask for a burst by kind; no node is created at hit time.
##
## Two settings drive the size and number of these effects:
## `particle_cap` sets how many effect nodes exist and how many may play at
## once, `effects_quality` decides which kinds are drawn at all.

const IMPACT_SCENE := preload("res://scenes/vfx/impact.tscn")
const SLASH_SCENE := preload("res://scenes/vfx/slash.tscn")
const CAST_SCENE := preload("res://scenes/vfx/cast_flash.tscn")

const SCHOOL_COLORS := {
	"physical": Color(1.0, 0.86, 0.70),
	"fire": Color(1.0, 0.48, 0.20),
	"frost": Color(0.45, 0.80, 1.0),
	"holy": Color(1.0, 0.94, 0.62),
}

## Kinds each effects-quality level draws. Low keeps only the hit spark so a
## busy fight still reads, without the swing arcs and cast flashes.
const KINDS_BY_QUALITY := {
	"low": ["impact"],
	"normal": ["impact", "slash", "cast"],
	"high": ["impact", "slash", "cast"],
}

var _pools: Dictionary = {}
var _quality: String = "normal"
var _cap: int = 64


func _ready() -> void:
	add_to_group("vfx_layer")
	_read_settings()
	_rebuild()
	if has_node("/root/Settings"):
		Settings.changed.connect(_on_setting_changed)


func _read_settings() -> void:
	if has_node("/root/Settings"):
		_quality = str(Settings.value("effects_quality"))
		_cap = int(Settings.value("particle_cap"))


func _on_setting_changed(id: String, _value: Variant) -> void:
	if id == "effects_quality" or id == "particle_cap":
		_read_settings()
		_rebuild()


## Per-kind pool size for the current cap, so the node count the overlay shows
## follows the setting: 32 -> 4 each, 64 -> 8 each, 128 -> 16 each.
func _pool_size_for_cap() -> int:
	return clampi(_cap / 8, 2, 16)


func _rebuild() -> void:
	for kind: String in _pools:
		for node: Node2D in _pools[kind]:
			node.queue_free()
	_pools.clear()
	_build_pool("impact", IMPACT_SCENE)
	_build_pool("slash", SLASH_SCENE)
	_build_pool("cast", CAST_SCENE)


func _build_pool(kind: String, scene: PackedScene) -> void:
	var pool: Array[Node2D] = []
	for i in _pool_size_for_cap():
		var node: Node2D = scene.instantiate()
		node.visible = false
		add_child(node)
		pool.append(node)
	_pools[kind] = pool


## Fire a pooled effect. Unknown kinds, kinds the quality level skips, and any
## effect past the particle cap are dropped rather than crashing combat.
func play(kind: String, position: Vector2, tint: Color, facing: int = 1) -> void:
	if not (KINDS_BY_QUALITY.get(_quality, ["impact"]) as Array).has(kind):
		return
	if live_count() >= _cap:
		return
	var pool: Array = _pools.get(kind, [])
	if pool.is_empty():
		return
	var chosen: Node2D = null
	for node: Node2D in pool:
		if not bool(node.get("active")):
			chosen = node
			break
	if chosen == null:
		chosen = pool[0]
	if kind == "slash":
		chosen.call("play", position, tint, facing)
	else:
		chosen.call("play", position, tint)


func school_color(school: String) -> Color:
	return SCHOOL_COLORS.get(school, SCHOOL_COLORS["physical"])


func active_count(kind: String) -> int:
	var count: int = 0
	for node: Node2D in _pools.get(kind, []):
		if bool(node.get("active")):
			count += 1
	return count


## Effects playing right now across every kind, which the overlay reports.
func live_count() -> int:
	var count: int = 0
	for kind: String in _pools:
		count += active_count(kind)
	return count


func pool_size(kind: String) -> int:
	return (_pools.get(kind, []) as Array).size()


func quality() -> String:
	return _quality


func cap() -> int:
	return _cap
