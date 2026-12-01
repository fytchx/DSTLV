class_name DamageZone
extends Node2D
## Ground AoE (Flamestrike): ticks damage on an interval and burns out.

var radius: float = 140.0
var duration: float = 4.0
var tick_interval: float = 1.0
var damage_min: float = 6.0
var damage_max: float = 8.0
var school: String = "Fire"
var color: Color = Color(0.95, 0.48, 0.18)

var _age: float = 0.0
var _tick: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	z_index = 5
	_tick = tick_interval * 0.5  # first tick halfway through the first interval


func _physics_process(delta: float) -> void:
	_age += delta
	_tick += delta
	_pulse = fmod(_pulse + delta * 1.6, 1.0)
	if _tick >= tick_interval:
		_tick -= tick_interval
		for node: Node in CombatMath.enemies_in_radius(global_position, radius):
			node.call("take_damage", randf_range(damage_min, damage_max), school, false, self)
	if _age >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade: float = clampf((duration - _age) / 0.4, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.14 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.75 * fade), 2.0, true)
	draw_arc(Vector2.ZERO, radius * (0.35 + 0.55 * _pulse), 0.0, TAU, 40,
		Color(color, 0.45 * fade), 2.0, true)
