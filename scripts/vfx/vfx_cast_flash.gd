class_name VfxCastFlash
extends Node2D
## Cast start burst: two expanding rings plus a bright core, additive.

@export var lifetime: float = 0.35

var _time: float = 0.0
var _tint: Color = Color.WHITE
var active: bool = false


func _ready() -> void:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	self.material = material
	visible = false


func play(position: Vector2, tint: Color) -> void:
	global_position = position
	_time = 0.0
	active = true
	visible = true
	_tint = tint
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	if _time >= lifetime:
		active = false
		visible = false
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_time / lifetime, 0.0, 1.0)
	var fade: float = 1.0 - t
	for i in 2:
		var radius: float = 8.0 + t * (44.0 + float(i) * 22.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 26,
			Color(_tint.r, _tint.g, _tint.b, fade * (0.7 - float(i) * 0.2)), 3.0, true)
	draw_circle(Vector2.ZERO, 6.0 * fade + 2.0,
		Color(_tint.r, _tint.g, _tint.b, fade * 0.8))
