extends Node2D
## Greybox arena floor: 64px tile grid inside the top 65% combat viewport,
## with a visible ground band so the 65/35 split reads at a glance.

@export var view_size: Vector2 = Vector2(720, 832)
@export var tile_size: float = 64.0
@export var ground_height: float = 64.0

const BG_COLOR := Color(0.09, 0.09, 0.11)
const GRID_COLOR := Color(0.16, 0.17, 0.2)
const GROUND_COLOR := Color(0.2, 0.19, 0.22)
const DIVIDER_COLOR := Color(0.85, 0.6, 0.28)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), BG_COLOR)

	var x: float = 0.0
	while x <= view_size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, view_size.y), GRID_COLOR, 1.0)
		x += tile_size
	var y: float = 0.0
	while y <= view_size.y:
		draw_line(Vector2(0.0, y), Vector2(view_size.x, y), GRID_COLOR, 1.0)
		y += tile_size

	var ground_top: float = view_size.y - ground_height
	draw_rect(Rect2(0.0, ground_top, view_size.x, ground_height), GROUND_COLOR)
	draw_line(Vector2(0.0, ground_top), Vector2(view_size.x, ground_top), DIVIDER_COLOR, 2.0)
