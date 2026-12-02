class_name GreyboxPlayer
extends CharacterBody2D
## Direct-control platformer body: floating joystick or keyboard for the
## horizontal axis, gravity + jump (button, Space, or joystick pushed up), and
## one-way platform drop-through (joystick down or S/Down).
##
## Combat lives in the sibling `Combat` node; this script owns movement only.

## Joystick must cross these thresholds for the vertical gestures to fire.
const JOY_JUMP_THRESHOLD := -0.60
const JOY_DROP_THRESHOLD := 0.65
const DROP_THROUGH_TIME := 0.20
const DROP_NUDGE := 2.0

@export var joystick_path: NodePath
@export var jump_button_path: NodePath

@export_group("Feel")
@export var move_speed: float = 320.0
@export var ground_acceleration: float = 2400.0
@export var air_acceleration: float = 1400.0
@export var ground_friction: float = 3000.0
@export var gravity: float = 1900.0
@export var jump_velocity: float = -740.0

var facing: int = 1
var movement_locked: bool = false
var drop_through_active: bool = false
var dash_left: float = 0.0
var dash_speed: float = 0.0

var _joystick: FloatingJoystick
var _jump_button: Button
var _jump_pressed: bool = false
var _drop_timer: float = 0.0
var _joy_jump_latch: bool = false
var _joy_drop_latch: bool = false

@onready var rig: ProceduralAnimator = $Rig
@onready var combat: PlayerCombat = $Combat
@onready var inventory: Inventory = get_node_or_null("Inventory") as Inventory


func _ready() -> void:
	add_to_group("player")
	_joystick = get_node_or_null(joystick_path) as FloatingJoystick
	_jump_button = get_node_or_null(jump_button_path) as Button
	if _jump_button:
		_jump_button.pressed.connect(_on_jump_button_pressed)
	combat.setup(self, rig)
	if inventory != null:
		inventory.setup(combat)


## The HUD lives in a sibling CanvasLayer, so it hands the controls over once
## the whole scene is ready instead of relying on a cross-tree NodePath.
func bind_controls(joystick: FloatingJoystick, jump: Button) -> void:
	_joystick = joystick
	_jump_button = jump
	if _jump_button and not _jump_button.pressed.is_connected(_on_jump_button_pressed):
		_jump_button.pressed.connect(_on_jump_button_pressed)


func request_jump() -> void:
	_jump_pressed = true


func _on_jump_button_pressed() -> void:
	_jump_pressed = true


## Raw joystick vector (zero when the thumb is not on the pad).
func joystick_output() -> Vector2:
	if _joystick == null:
		return Vector2.ZERO
	return _joystick.output


func _physics_process(delta: float) -> void:
	if dash_left > 0.0:
		dash_left -= delta
		velocity.x = facing * dash_speed
		velocity.y = 0.0
		move_and_slide()
		return

	var input: Vector2 = _movement_input()
	var joy: Vector2 = joystick_output()
	var on_floor: bool = is_on_floor()
	var accel: float = ground_acceleration if on_floor else air_acceleration

	if movement_locked:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * 1.6 * delta)
	elif absf(input.x) > 0.01:
		velocity.x = move_toward(velocity.x, input.x * move_speed, accel * delta)
		facing = 1 if input.x > 0.0 else -1
	elif on_floor:
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)

	_update_facing_visual()

	if not on_floor:
		velocity.y += gravity * delta

	if _wants_jump(joy) and on_floor:
		velocity.y = jump_velocity

	if _wants_drop(joy) and on_floor and not drop_through_active:
		start_drop_through()

	_tick_drop_through(delta)
	move_and_slide()


## Vertical joystick gesture: pushed up past -0.60 while grounded.
func _wants_jump(joy: Vector2) -> bool:
	var jump: bool = false
	if joy.y <= JOY_JUMP_THRESHOLD and is_on_floor():
		if not _joy_jump_latch:
			_joy_jump_latch = true
			jump = true
	elif joy.y > -0.30:
		_joy_jump_latch = false
	if _consume_jump():
		jump = true
	return jump


## Vertical joystick gesture: pushed down past 0.65 while grounded, or S/Down.
func _wants_drop(joy: Vector2) -> bool:
	var pressed: bool = Input.is_action_pressed("move_down")
	if joy.y >= JOY_DROP_THRESHOLD or pressed:
		if not _joy_drop_latch:
			_joy_drop_latch = true
			return true
	elif joy.y < 0.35 and not pressed:
		_joy_drop_latch = false
	return false


## Drop through the one-way platform layer for 0.20 s. Falling uses the same
## gravity path, so the character keeps its horizontal momentum.
func start_drop_through() -> void:
	set_collision_mask_value(4, false)
	drop_through_active = true
	_drop_timer = DROP_THROUGH_TIME
	position.y += DROP_NUDGE
	velocity.y = maxf(velocity.y, 40.0)


func _tick_drop_through(delta: float) -> void:
	if not drop_through_active:
		return
	_drop_timer -= delta
	if _drop_timer <= 0.0:
		drop_through_active = false
		set_collision_mask_value(4, true)


func _update_facing_visual() -> void:
	if rig == null:
		return
	var target_scale: float = 1.0 if facing == 1 else -1.0
	if is_equal_approx(rig.scale.x, target_scale):
		return
	rig.scale.x = target_scale


func _movement_input() -> Vector2:
	if _joystick and _joystick.output != Vector2.ZERO:
		return _joystick.output
	var keyboard: Vector2 = Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	return keyboard.limit_length(1.0)


func _consume_jump() -> bool:
	var requested: bool = _jump_pressed or Input.is_action_just_pressed("jump")
	_jump_pressed = false
	return requested


## Called by the training dummy or any future enemy.
func receive_damage(amount: float, school: String) -> void:
	combat.hurt(amount, school)


## Charge / mobility impulse: overrides input for its duration.
func apply_dash(direction: int, speed: float, duration: float) -> void:
	facing = direction
	dash_left = duration
	dash_speed = speed
	velocity = Vector2(direction * speed, 0.0)


func is_casting() -> bool:
	return combat.is_casting() if combat else false
