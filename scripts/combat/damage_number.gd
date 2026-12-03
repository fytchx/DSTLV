class_name DamageNumber
extends Node2D
## Floating combat text: arcs up on a random velocity, pops on crits, fades out.
##
## A real projectile arc (gravity, not a tween) so stacked numbers of a cleave
## fan out instead of rising as one column. Crits start oversized and gold and
## settle back to normal size as they slow at the apex.

const GRAVITY := 1100.0
const LIFETIME := 0.78
const CRIT_POP := 1.5

var amount: int = 0
var label_text: String = ""
var tint: Color = Color.WHITE
var crit: bool = false
var velocity: Vector2 = Vector2.ZERO

var _label: Label
var _age: float = 0.0


func _ready() -> void:
	_label = Label.new()
	_label.text = label_text if not label_text.is_empty() else str(amount)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size",
		UITokens.FONT_TITLE if crit else UITokens.FONT_BODY)
	_label.add_theme_color_override("font_color", tint)
	_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.95))
	_label.add_theme_constant_override("outline_size", 6 if crit else 4)
	_label.size = Vector2(120, 30)
	_label.position = Vector2(-60, -15)
	add_child(_label)
	z_index = 40
	if velocity == Vector2.ZERO:
		velocity = Vector2(randf_range(-55.0, 55.0), randf_range(-280.0, -220.0))
	if crit:
		scale = Vector2(CRIT_POP, CRIT_POP)


func _process(delta: float) -> void:
	_age += delta
	velocity.y += GRAVITY * delta
	position += velocity * delta
	if crit:
		var settle: float = clampf(_age / 0.16, 0.0, 1.0)
		scale = Vector2.ONE * lerpf(CRIT_POP, 1.0, settle)
	modulate.a = 1.0 - smoothstep(0.55, 1.0, clampf(_age / LIFETIME, 0.0, 1.0))
	if _age >= LIFETIME:
		queue_free()

## Damage-number density setting: low shows crits only, normal hides chip
## damage under 3, high shows every hit.
static func density_allows(amount: int, crit: bool) -> bool:
	match str(Settings.value("damage_number_density")):
		"low":
			return crit
		"high":
			return true
		_:
			return crit or amount >= 3
