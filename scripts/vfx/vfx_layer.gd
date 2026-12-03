class_name VfxLayer
extends Node2D
## Small prewarmed pool of the three VFX templates. Player and enemies only
## ask for a burst by kind; no node is created at hit time.

const IMPACT_SCENE := preload("res://scenes/vfx/impact.tscn")
const SLASH_SCENE := preload("res://scenes/vfx/slash.tscn")
const CAST_SCENE := preload("res://scenes/vfx/cast_flash.tscn")

const POOL_SIZES := {"impact": 8, "slash": 6, "cast": 4}

const SCHOOL_COLORS := {
	"physical": Color(1.0, 0.86, 0.70),
	"fire": Color(1.0, 0.48, 0.20),
	"frost": Color(0.45, 0.80, 1.0),
	"holy": Color(1.0, 0.94, 0.62),
}

var _pools: Dictionary = {}


func _ready() -> void:
	add_to_group("vfx_layer")
	Settings.changed.connect(_on_setting_changed)
	_build_pool("impact", IMPACT_SCENE)
	_build_pool("slash", SLASH_SCENE)
	_build_pool("cast", CAST_SCENE)


func _on_setting_changed(id: String, _value: Variant) -> void:
	if id == "particle_cap":
		_resize_pool("impact", IMPACT_SCENE)
		_resize_pool("slash", SLASH_SCENE)
		_resize_pool("cast", CAST_SCENE)


## The particle cap is the total budget across all kinds, split by share.
func _pool_size_for(kind: String) -> int:
	var shares := {"impact": 0.5, "slash": 0.3, "cast": 0.2}
	var cap: int = int(Settings.value("particle_cap"))
	return maxi(1, int(round(cap * float(shares.get(kind, 0.25)))))


func _resize_pool(kind: String, scene: PackedScene) -> void:
	var pool: Array = _pools.get(kind, [])
	var target: int = _pool_size_for(kind)
	while pool.size() > target:
		var node: Node2D = pool.pop_back()
		node.queue_free()
	while pool.size() < target:
		var node: Node2D = scene.instantiate()
		node.visible = false
		add_child(node)
		pool.append(node)
	_pools[kind] = pool


func _build_pool(kind: String, scene: PackedScene) -> void:
	var pool: Array[Node2D] = []
	for i in _pool_size_for(kind):
		var node: Node2D = scene.instantiate()
		node.visible = false
		add_child(node)
		pool.append(node)
	_pools[kind] = pool


## Fire a pooled effect. Unknown kinds are ignored rather than crashing combat.
func play(kind: String, position: Vector2, tint: Color, facing: int = 1) -> void:
	var pool: Array = _pools.get(kind, [])
	if pool.is_empty():
		return
	if str(Settings.value("effects_quality")) == "low" and kind != "impact":
		return
	if live_count() >= int(Settings.value("particle_cap")):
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


func pool_size(kind: String) -> int:
	return (_pools.get(kind, []) as Array).size()


## Effects playing right now across every kind, which the overlay reports.
func live_count() -> int:
	var count: int = 0
	for kind: String in _pools:
		count += active_count(kind)
	return count
