class_name GreyboxPlayer
extends CharacterBody2D
## Direct-control platformer body: the eight-way pad or keyboard for movement,
## gravity + jump (pad up, JUMP button or Space), and one-way platform
## drop-through (pad down or S/Down).
##
## The pad is digital, so movement starts and stops at full speed. A jump is
## full height; letting go of it early trims the rise but never below 60% of a
## full jump. Combat lives in the sibling `Combat` node; this script owns
## movement only.

## Cells are pressed for one physics frame, so a press just before landing
## still fires: the buffer and coyote window are both 0.10 s.
const JUMP_BUFFER_TIME := 0.10
const COYOTE_TIME := 0.10
const DROP_THROUGH_TIME := 0.20
const DROP_NUDGE := 2.0
## Digital input: full speed in about three frames, and a hard stop on release.
const PAD_ACCEL := 6000.0
const PAD_FRICTION := 6000.0

const KEYBOARD_ACCEL := 4000.0
const KEYBOARD_FRICTION := 4000.0

@export var pad_path: NodePath
@export var jump_button_path: NodePath

@export_group("Feel")
## Run speed. Seeded from Settings at ready; the tuning panel moves the live
## value, so a slider drag is felt straight away and never saved.
@export var move_speed: float = 288.0
@export var gravity: float = 1900.0
@export var jump_velocity: float = -740.0
## Smallest share of a full jump a released jump may keep (0.60 = 60%).
@export var jump_cut_min_height: float = 0.60

var facing: int = 1
var movement_locked: bool = false
var drop_through_active: bool = false
var dash_left: float = 0.0
var dash_speed: float = 0.0

var _pad: MovementPad
var _jump_button: Button
var _jump_pressed: bool = false
var _button_held: bool = false
var _drop_timer: float = 0.0
var _drop_latch: bool = false
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _jumping: bool = false

@onready var rig: ProceduralAnimator = $Rig
@onready var combat: PlayerCombat = $Combat
@onready var inventory: Inventory = get_node_or_null("Inventory") as Inventory


func _ready() -> void:
	add_to_group("player")
	move_speed = float(Settings.value("run_speed"))
	Settings.changed.connect(_on_setting_changed)
	_pad = get_node_or_null(pad_path) as MovementPad
	_jump_button = get_node_or_null(jump_button_path) as Button
	_wire_button()
	combat.setup(self, rig)
	if inventory != null:
		inventory.setup(combat)


## The HUD lives in a sibling CanvasLayer, so it hands the controls over once
## the whole scene is ready instead of relying on a cross-tree NodePath.
func bind_controls(pad: MovementPad, jump: Button) -> void:
	_pad = pad
	_jump_button = jump
	_wire_button()


func _wire_button() -> void:
	if _jump_button == null:
		return
	if not _jump_button.button_down.is_connected(_on_jump_button_down):
		_jump_button.button_down.connect(_on_jump_button_down)
	if not _jump_button.button_up.is_connected(_on_jump_button_up):
		_jump_button.button_up.connect(_on_jump_button_up)


func request_jump() -> void:
	_jump_pressed = true


## The JUMP button is a held input like the pad's up cell.
func press_jump() -> void:
	_on_jump_button_down()


func release_jump() -> void:
	_on_jump_button_up()


func _on_jump_button_down() -> void:
	_button_held = true
	_jump_pressed = true


func _on_jump_button_up() -> void:
	_button_held = false


## Current horizontal intent: the pad's full-speed axis, else keyboard.
func pad_axis() -> int:
	if _pad != null and _pad.axis != 0:
		return _pad.axis
	return 0


func _movement_input() -> float:
	var axis: int = pad_axis()
	if axis != 0:
		return float(axis)
	return Input.get_action_strength("move_right") - Input.get_action_strength("move_left")


func _jump_held() -> bool:
	return ((_pad != null and _pad.jump_held) or _button_held
		or Input.is_action_pressed("jump"))


func _physics_process(delta: float) -> void:
	if dash_left > 0.0:
		dash_left -= delta
		velocity.x = facing * dash_speed
		velocity.y = 0.0
		move_and_slide()
		return

	var input: float = _movement_input()
	var on_floor: bool = is_on_floor()
	var digital: bool = pad_axis() != 0
	var accel: float = PAD_ACCEL if digital else KEYBOARD_ACCEL
	var friction: float = PAD_FRICTION if digital else KEYBOARD_FRICTION

	if movement_locked:
		velocity.x = move_toward(velocity.x, 0.0, friction * 1.6 * delta)
	elif absf(input) > 0.01:
		velocity.x = move_toward(velocity.x, input * _current_run_speed(), accel * delta)
		facing = 1 if input > 0.0 else -1
	elif on_floor:
		velocity.x = move_toward(velocity.x, 0.0, PAD_FRICTION * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, KEYBOARD_FRICTION * 0.25 * delta)

	_update_facing_visual()

	if not on_floor:
		velocity.y += gravity * delta

	_tick_coyote(on_floor, delta)
	_read_jump_input(delta)
	_try_jump()
	_cut_jump()

	if _wants_drop() and on_floor and not drop_through_active:
		start_drop_through()

	_tick_drop_through(delta)
	move_and_slide()


func _current_run_speed() -> float:
	return move_speed


func _on_setting_changed(id: String, changed_value: Variant) -> void:
	if id == "run_speed":
		move_speed = float(changed_value)


func _tick_coyote(on_floor: bool, delta: float) -> void:
	if on_floor and velocity.y >= 0.0:
		_coyote = COYOTE_TIME
		_jumping = false
	else:
		_coyote = maxf(0.0, _coyote - delta)


## Everything that can start a jump feeds the buffer, so a press in the last
## 0.10 s of a fall still jumps the moment the feet touch down.
func _read_jump_input(delta: float) -> void:
	var pressed: bool = _jump_pressed or Input.is_action_just_pressed("jump")
	if _pad != null:
		pressed = pressed or _pad.jump_pressed
		_pad.consume_jump()
	_jump_pressed = false
	if pressed:
		_jump_buffer = JUMP_BUFFER_TIME
	_jump_buffer = maxf(0.0, _jump_buffer - delta)


func _try_jump() -> void:
	if _jump_buffer <= 0.0 or _coyote <= 0.0:
		return
	velocity.y = jump_velocity
	_jump_buffer = 0.0
	_coyote = 0.0
	_jumping = true


## Letting go of a held jump while still rising trims it to the 60% floor.
## The button and the pad feed the same "held", so releasing one while the
## other is down cuts nothing.
func _cut_jump() -> void:
	if not _jumping or _jump_held():
		return
	if velocity.y >= 0.0:
		_jumping = false
		return
	var floor_speed: float = absf(jump_velocity) * sqrt(jump_cut_min_height)
	if velocity.y < -floor_speed:
		velocity.y = -floor_speed


## Down cell or S/Down, edge-triggered.
func _wants_drop() -> bool:
	var down: bool = Input.is_action_pressed("move_down")
	if _pad != null:
		down = down or _pad.drop_pressed
		_pad.consume_drop()
	if down:
		if not _drop_latch:
			_drop_latch = true
			return true
	else:
		_drop_latch = false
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
