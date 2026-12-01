class_name Projectile
extends Node2D
## Flat 2D spell/arrow tracer: travels, damages the first enemy it meets.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 760.0
var damage: float = 0.0
var crit: bool = false
var school: String = "Fire"
var color: Color = Color(0.95, 0.48, 0.18)
var radius: float = 7.0
var lifetime: float = 2.0
var source_combat: Node = null
## Hostile bolts fly from an enemy: they hit the player instead of the monsters.
var hostile: bool = false
var _age: float = 0.0


func _ready() -> void:
	z_index = 30
	queue_redraw()


func _physics_process(delta: float) -> void:
	_age += delta
	global_position += direction * speed * delta
	if hostile:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and (player.global_position + Vector2(0, -40)).distance_to(
				global_position) <= radius + 26.0:
			if player.has_method("receive_damage"):
				player.call("receive_damage", damage, school)
			queue_free()
			return
		if _age >= lifetime:
			queue_free()
		return
	for node: Node in CombatMath.enemies():
		var body := node as Node2D
		if body == null:
			continue
		if body.global_position.distance_to(global_position) <= radius + 18.0:
			var dealt: Variant = body.call("take_damage", damage, school, crit, self)
			if source_combat != null and is_instance_valid(source_combat):
				source_combat.call("on_damage_dealt", float(dealt) if dealt != null else damage)
			queue_free()
			return
	if _age >= lifetime:
		queue_free()


func _draw() -> void:
	var tail: Vector2 = -direction * 26.0
	draw_line(tail, Vector2.ZERO, Color(color, 0.35), radius * 1.6, true)
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.55, Color(1, 1, 1, 0.85))