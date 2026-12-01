class_name LootPickup
extends Node2D
## A physical drop in the arena: bounces out of the corpse, magnetizes toward a
## nearby player and hands its gold or item to the inventory on contact.

signal collected(pickup: LootPickup)

const GRAVITY := 1500.0
const MAGNET_RANGE := 112.0
const PICKUP_RANGE := 26.0
const LIFETIME := 30.0
const MAGNET_SPEED := 640.0

var item: LootItem
var gold: int = 0
var velocity: Vector2 = Vector2.ZERO
var magnetized: bool = false
var rest_y: float = 0.0

var _age: float = 0.0
var _player: Node2D
var _rest_locked: bool = false


static func for_gold(amount: int) -> LootPickup:
	var pickup := LootPickup.new()
	pickup.gold = amount
	return pickup


static func for_item(loot: LootItem) -> LootPickup:
	var pickup := LootPickup.new()
	pickup.item = loot
	return pickup


func _ready() -> void:
	add_to_group("loot")
	z_index = 22
	velocity = Vector2(randf_range(-95.0, 95.0), randf_range(-310.0, -210.0))
	_player = get_tree().get_first_node_in_group("player") as Node2D
	# rest_y is captured on the first physics tick, not here: the spawner places
	# the drop with `position` right after add_child, so _ready still sees (0,0).


func _physics_process(delta: float) -> void:
	_age += delta
	if not _rest_locked:
		rest_y = global_position.y
		_rest_locked = true
	if _age > LIFETIME:
		queue_free()
		return
	if _player == null or not is_instance_valid(_player):
		return
	var to_player: Vector2 = _player.global_position - global_position
	if magnetized or (_age > 0.25 and to_player.length() < MAGNET_RANGE):
		magnetized = true
		var pull: Vector2 = to_player.normalized() * MAGNET_SPEED
		velocity = velocity.lerp(pull, clampf(delta * 9.0, 0.0, 1.0))
		global_position += velocity * delta
		if to_player.length() <= PICKUP_RANGE:
			_collect()
		return
	velocity.y += GRAVITY * delta
	global_position += velocity * delta
	if global_position.y >= rest_y:
		global_position.y = rest_y
		velocity.y = -velocity.y * 0.42
		velocity.x *= 0.62
		if absf(velocity.y) < 45.0:
			velocity = Vector2.ZERO


func _collect() -> void:
	var inventory: Inventory = _player.get("inventory") as Inventory
	if item != null:
		if inventory != null:
			inventory.add_item(item)
		_pop_text("+ " + item.display_name, item.rarity_color())
	elif gold > 0:
		if inventory != null:
			inventory.add_gold(gold)
		_pop_text("+%d GOLD" % gold, UITokens.ACCENT)
	collected.emit(self)
	queue_free()


func _pop_text(text: String, tint: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var number := DamageNumber.new()
	number.label_text = text
	number.tint = tint
	parent.add_child(number)
	number.global_position = global_position + Vector2(0, -18)


func _draw() -> void:
	if item == null:
		draw_circle(Vector2.ZERO, 13.0, Color(0.95, 0.72, 0.30, 0.16))
		draw_circle(Vector2.ZERO, 9.0, Color(0.94, 0.71, 0.28, 1.0))
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, Color(0.55, 0.37, 0.12, 1.0), 2.0)
		draw_circle(Vector2(-3.0, -3.0), 2.4, Color(1.0, 0.92, 0.70, 0.9))
		return
	var tint: Color = item.rarity_color()
	draw_circle(Vector2.ZERO, 14.0, Color(tint.r, tint.g, tint.b, 0.14))
	var box := Rect2(-11.0, -11.0, 22.0, 22.0)
	draw_rect(box, Color(0.13, 0.14, 0.17, 1.0))
	draw_rect(box, tint, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-7.0, 6.0),
		item.slot_label().substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)