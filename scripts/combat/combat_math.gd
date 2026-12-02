class_name CombatMath
extends RefCounted
## Pure combat maths + targeting helpers. No node state lives here.

const TILE := 64.0
const CRIT_MULTIPLIER := 1.6


static func roll(min_damage: float, max_damage: float) -> float:
	if max_damage <= min_damage:
		return min_damage
	return randf_range(min_damage, max_damage)


## Primary stat adds 1% damage per point, matching the pocket-MMO curve.
static func scale_by_primary(base_damage: float, primary: float) -> float:
	return base_damage * (1.0 + primary / 100.0)


static func armor_mitigation(amount: float, armor: float) -> float:
	return amount * (100.0 / (100.0 + maxf(armor, 0.0)))


static func roll_hit(min_damage: float, max_damage: float, stats: StatBlock,
		flat_crit_bonus: float = 0.0) -> Dictionary:
	var amount: float = roll(min_damage, max_damage)
	amount = scale_by_primary(amount, stats.primary_value() if stats else 0.0)
	var crit_chance: float = (stats.crit_chance if stats else 0.0) + flat_crit_bonus
	var crit: bool = randf() < clampf(crit_chance, 0.0, 1.0)
	if crit:
		amount *= CRIT_MULTIPLIER
	return {"amount": amount, "crit": crit}


static func enemies() -> Array[Node]:
	var found: Array[Node] = []
	for node: Node in Engine.get_main_loop().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and _alive(node):
			found.append(node)
	return found


static func _alive(node: Node) -> bool:
	if node.has_method("is_alive"):
		return bool(node.call("is_alive"))
	return true


const TARGET_SCREEN_INSET := 40.0


## World rect of the camera view, or an empty rect when no camera is active.
static func camera_view_rect() -> Rect2:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return Rect2()
	var viewport: Viewport = tree.root.get_viewport()
	var camera: Camera2D = viewport.get_camera_2d()
	if camera == null or not camera.is_current():
		return Rect2()
	var half: Vector2 = viewport.get_visible_rect().size * 0.5 / camera.zoom
	var center: Vector2 = camera.get_screen_center_position()
	return Rect2(center - half, half * 2.0)


## Target rule: single-target picks must be on screen, inside a small inset so
## nothing is targeted while clipped by a screen edge. Area effects ignore this.
static func is_on_screen(node: Node2D) -> bool:
	var view: Rect2 = camera_view_rect()
	if view.size == Vector2.ZERO:
		return true
	return view.grow(-TARGET_SCREEN_INSET).has_point(node.global_position)


## Nearest living on-screen enemy. facing == 0 means "any direction"; 1 / -1
## restrict to the side the character faces (manual-facing mode).
static func nearest_enemy(from: Vector2, max_distance: float, facing: int = 0) -> Node2D:
	var best: Node2D = null
	var best_distance: float = INF
	for node: Node in enemies():
		var body := node as Node2D
		if body == null or not is_on_screen(body):
			continue
		var offset: Vector2 = body.global_position - from
		if facing != 0 and signf(offset.x) != float(facing) and absf(offset.x) > 24.0:
			continue
		var distance: float = offset.length()
		if distance <= max_distance and distance < best_distance:
			best = body
			best_distance = distance
	return best


static func enemies_in_radius(from: Vector2, radius: float, facing: int = 0,
		arc_half_angle: float = PI) -> Array[Node]:
	var hit: Array[Node] = []
	for node: Node in enemies():
		var body := node as Node2D
		if body == null:
			continue
		var offset: Vector2 = body.global_position - from
		if offset.length() > radius:
			continue
		if facing != 0 and arc_half_angle < PI:
			var forward := Vector2(float(facing), 0.0)
			if absf(offset.normalized().angle_to(forward)) > arc_half_angle:
				continue
		hit.append(node)
	return hit


static var _damage_spawn_count: int = 0


## Low density shows every second number; normal and high show them all.
static func _damage_numbers_allowed() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null("Settings") if tree != null else null
	if settings == null:
		return true
	var values: Dictionary = settings.get("values")
	if str(values.get("damage_number_density", "normal")) != "low":
		return true
	_damage_spawn_count += 1
	return _damage_spawn_count % 2 == 0


static func pop_damage(parent: Node, world_position: Vector2, amount: float,
		color: Color, crit: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if not _damage_numbers_allowed():
		return
	var number := DamageNumber.new()
	number.amount = int(round(amount))
	number.tint = color
	number.crit = crit
	parent.add_child(number)
	number.global_position = world_position
