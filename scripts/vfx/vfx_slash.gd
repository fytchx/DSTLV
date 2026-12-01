class_name VfxSlash
extends Node2D
## Melee swing arc: a short additive crescent that follows the weapon hand.

@export var lifetime: float = 0.2
@export var radius: float = 46.0
@export var arc_width: float = 2.3

var _time: float = 0.0
var _tint: Color = Color.WHITE
var active: bool = false


func _ready() -> void:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	self.material = material
	visible = false


func play(position: Vector2, tint: Color, facing: int) -> void:
	global_position = position
	_time = 0.0
	active = true
	visible = true
	_tint = tint
	scale = Vector2(float(facing), 1.0) * 0.7
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	var t: float = clampf(_time / lifetime, 0.0, 1.0)
	scale = Vector2(signf(scale.x), 1.0) * (0.7 + t * 0.6)
	queue_redraw()
	if t >= 1.0:
		active = false
		visible = false


func _draw() -> void:
	var t: float = clampf(_time / lifetime, 0.0, 1.0)
	var color := Color(_tint.r, _tint.g, _tint.b, (1.0 - t) * 0.9)
	draw_arc(Vector2.ZERO, radius, -arc_width * 0.5, arc_width * 0.5, 18, color,
		5.0 * (1.0 - t) + 1.0, true)
