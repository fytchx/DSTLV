class_name DamageNumber
extends Node2D
## Floating combat text: rises, drifts with the hit direction and fades out.

var amount: int = 0
var tint: Color = Color.WHITE
var crit: bool = false

var _label: Label


func _ready() -> void:
	_label = Label.new()
	_label.text = str(amount)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", UITokens.FONT_TITLE if crit else UITokens.FONT_BODY)
	_label.add_theme_color_override("font_color", tint)
	_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.95))
	_label.add_theme_constant_override("outline_size", 6 if crit else 4)
	_label.size = Vector2(120, 30)
	_label.position = Vector2(-60, -15)
	add_child(_label)
	z_index = 40
	# Deferred: CombatMath sets global_position right after add_child, and the
	# rise tween must start from that position, not from the node origin.
	call_deferred("_animate")


func _animate() -> void:
	var rise: float = -46.0 if crit else -34.0
	var drift: float = randf_range(-18.0, 18.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position",
		position + Vector2(drift, rise), UITokens.MOTION_SLOW + 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, UITokens.MOTION_SLOW + 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if crit:
		scale = Vector2(1.25, 1.25)
		tween.tween_property(self, "scale", Vector2.ONE, UITokens.MOTION_MED) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(queue_free)
