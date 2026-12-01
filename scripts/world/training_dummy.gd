class_name TrainingDummy
extends Node2D
## Chamber-1 sparring dummy: takes damage from the player, swings back on a
## telegraphed cast the Warrior can interrupt. Respawns itself when destroyed.

@export var max_hp: float = 600.0
@export var armor: float = 30.0
@export var attack_range: float = 120.0
@export var cast_time: float = 1.3
@export var attack_cooldown: float = 4.0
@export var damage_min: float = 9.0
@export var damage_max: float = 14.0

var hp: float = 600.0
var dead: bool = false
var cast_total: float = 0.0

var _cast_left: float = 0.0
var _attack_wait: float = 2.5
var _flash: float = 0.0
var _dead_wait: float = 0.0
var _player: Node2D
var _effects: Node


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_effects = get_tree().get_first_node_in_group("effects")
	if _effects == null:
		_effects = get_parent()


func is_alive() -> bool:
	return not dead


func is_casting() -> bool:
	return _cast_left > 0.0


func cast_progress() -> float:
	if cast_total <= 0.0:
		return 0.0
	return clampf(1.0 - _cast_left / cast_total, 0.0, 1.0)


func interrupt_cast() -> bool:
	if _cast_left <= 0.0:
		return false
	_cast_left = 0.0
	cast_total = 0.0
	_attack_wait = 1.2
	_spawn_text("INTERRUPTED", UITokens.GUARD)
	queue_redraw()
	return true


func take_damage(amount: float, school: String, crit: bool, _source: Node = null) -> float:
	if dead:
		return 0.0
	var dealt: float = CombatMath.armor_mitigation(amount, armor)
	hp = maxf(0.0, hp - dealt)
	_flash = 1.0
	var color: Color = UITokens.school_color(school)
	CombatMath.pop_damage(_effects, global_position + Vector2(randf_range(-10, 10), -70),
		dealt, UITokens.CRIT if crit else color, crit)
	queue_redraw()
	if hp <= 0.0:
		dead = true
		_dead_wait = 2.0
		_cast_left = 0.0
	return dealt


func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.5)
	if dead:
		_dead_wait -= delta
		if _dead_wait <= 0.0:
			dead = false
			hp = max_hp
			_attack_wait = 2.0
		queue_redraw()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _cast_left > 0.0:
		_cast_left -= delta
		if _cast_left <= 0.0:
			_cast_left = 0.0
			_resolve_swing()
		queue_redraw()
		return
	_attack_wait -= delta
	if _attack_wait <= 0.0 and _in_range():
		cast_total = cast_time
		_cast_left = cast_time
		_attack_wait = attack_cooldown
	queue_redraw()


func _in_range() -> bool:
	return _player != null and is_instance_valid(_player) \
		and _player.global_position.distance_to(global_position) <= attack_range


func _resolve_swing() -> void:
	if _player != null and is_instance_valid(_player) and _in_range():
		if _player.has_method("receive_damage"):
			_player.call("receive_damage", randf_range(damage_min, damage_max), "Physical")
	cast_total = 0.0


func _spawn_text(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	label.add_theme_color_override("font_color", color)
	label.position = global_position + Vector2(-60, -100)
	label.size = Vector2(120, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_parent().add_child(label)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0, -36), 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(label.queue_free)


func _draw() -> void:
	var body_color: Color = Color(0.33, 0.30, 0.26).lerp(Color(0.85, 0.55, 0.35), _flash * 0.7)
	# Base, post and straw target rings.
	draw_rect(Rect2(-38, -6, 76, 12), Color(0.20, 0.19, 0.18))
	draw_rect(Rect2(-7, -78, 14, 74), Color(0.26, 0.23, 0.20))
	draw_circle(Vector2(0, -58), 30, body_color)
	draw_circle(Vector2(0, -58), 21, Color(0.72, 0.60, 0.44))
	draw_circle(Vector2(0, -58), 12, Color(0.55, 0.30, 0.24))
	draw_circle(Vector2(0, -58), 4, Color(0.88, 0.78, 0.55))
	draw_line(Vector2(-28, -84), Vector2(28, -34), Color(0.20, 0.18, 0.15, 0.6), 3.0)
	# Name + health bar.
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-70, -116), "TRAINING DUMMY", HORIZONTAL_ALIGNMENT_CENTER,
		140, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
	var bar := Rect2(-52, -108, 104, 7)
	draw_rect(bar, UITokens.HEALTH_MISS)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp / max_hp, 0.0, 1.0), bar.size.y)),
		UITokens.HEALTH)
	draw_rect(bar, UITokens.BORDER, false, 1.0)
	if dead:
		draw_string(font, Vector2(-40, -134), "DOWN", HORIZONTAL_ALIGNMENT_CENTER,
			80, UITokens.FONT_SMALL, UITokens.TEXT_DIM)
	if _cast_left > 0.0:
		var cast_bar := Rect2(-52, -136, 104, 6)
		draw_rect(cast_bar, Color(0.12, 0.10, 0.10))
		draw_rect(Rect2(cast_bar.position, Vector2(cast_bar.size.x * cast_progress(), cast_bar.size.y)),
			UITokens.DANGER)
		draw_rect(cast_bar, UITokens.BORDER, false, 1.0)
		draw_string(font, Vector2(-52, -142), "CRUSHING BLOW", HORIZONTAL_ALIGNMENT_LEFT,
			140, UITokens.FONT_MICRO, UITokens.DANGER)
