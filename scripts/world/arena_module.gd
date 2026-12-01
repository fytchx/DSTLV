class_name ArenaModule
extends Area2D
## One reusable piece of a dungeon room: a platform, a chamber floor or a
## hazard. Scenes in scenes/world/ drop these in and set `kind`; the module
## owns its collision layer and shape so room building stays data-free.

enum Kind { FLOOR, PLATFORM, ONE_WAY, HAZARD }

const LAYER_WORLD := 1
const LAYER_ONE_WAY := 8
const LAYER_HAZARD := 16

@export var kind: Kind = Kind.PLATFORM
## Size of the piece in pixels (the module draws and collides to this).
@export var size: Vector2 = Vector2(220, 12)
## Damage per second a HAZARD applies to anything standing in it.
@export var hazard_dps: float = 6.0

var _hazard_clock: float = 0.0


func _ready() -> void:
	add_to_group("arena_modules")
	match kind:
		Kind.FLOOR, Kind.PLATFORM:
			collision_layer = LAYER_WORLD
		Kind.ONE_WAY:
			collision_layer = LAYER_ONE_WAY
			add_to_group("one_way_platforms")
		Kind.HAZARD:
			collision_layer = LAYER_HAZARD
			monitoring = true
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	add_child(shape)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if kind != Kind.HAZARD:
		return
	_hazard_clock += delta
	if _hazard_clock < 1.0:
		return
	_hazard_clock = 0.0
	for body: Node2D in get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(hazard_dps, "", false)
		elif body.has_method("receive_damage"):
			body.receive_damage(hazard_dps, "")


func _draw() -> void:
	var half: Vector2 = size * 0.5
	var rect := Rect2(-half, size)
	match kind:
		Kind.FLOOR:
			draw_rect(rect, Color(0.14, 0.15, 0.19))
			draw_rect(Rect2(-half.x, -half.y, size.x, 2), Color(0.26, 0.27, 0.33))
		Kind.PLATFORM, Kind.ONE_WAY:
			draw_rect(rect, Color(0.17, 0.18, 0.23))
			draw_rect(Rect2(-half.x, -half.y, size.x, 2), Color(0.30, 0.31, 0.38))
		Kind.HAZARD:
			draw_rect(rect, Color(0.35, 0.10, 0.07, 0.55))
			draw_rect(Rect2(-half.x, -half.y, size.x, 2), Color(0.85, 0.35, 0.15))
