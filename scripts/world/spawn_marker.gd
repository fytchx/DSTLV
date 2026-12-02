class_name SpawnMarker
extends Node2D
## One enemy spawn point in the arena. The marker itself draws nothing in
## combat; it only marks where an enemy stands and whether that spot is a ledge,
## so the spawner can keep to the arena's ground/ledge mix.

## Scene the spawner instantiates here. Empty until a roster task fills it in.
@export var enemy_scene: PackedScene
## True for the three perch markers, false for the five ground markers.
@export var on_ledge: bool = false
## Marks the spot in the editor and in debug builds.
@export var show_marker: bool = false


func _draw() -> void:
	if not show_marker:
		return
	var tint := Color(0.55, 0.75, 0.95, 0.5) if on_ledge else Color(0.95, 0.75, 0.45, 0.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -10), Vector2(8, 0), Vector2(0, 10), Vector2(-8, 0)
	]), tint)
