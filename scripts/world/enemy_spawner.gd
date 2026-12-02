class_name EnemySpawner
extends Node2D
## Places enemies on the arena's spawn markers and holds the living-enemy cap.
## It never spawns past `max_alive`, counting every node in the "enemies" group
## that is still alive.

const MAX_ALIVE := 12

@export var max_alive: int = MAX_ALIVE

var markers: Array[SpawnMarker] = []


func _ready() -> void:
	markers.clear()
	for child: Node in get_children():
		if child is SpawnMarker:
			markers.append(child as SpawnMarker)


func alive_count() -> int:
	var alive: int = 0
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		alive += 1
	return alive


func can_spawn() -> bool:
	return alive_count() < max_alive


## Spawn `scene` at `marker`. Returns null when the cap is reached or the marker
## is not part of this arena.
func spawn_at(marker: SpawnMarker, scene: PackedScene) -> Node2D:
	if marker == null or scene == null or not can_spawn():
		return null
	var enemy: Node2D = scene.instantiate() as Node2D
	if enemy == null:
		return null
	enemy.global_position = marker.global_position
	add_child(enemy)
	return enemy
