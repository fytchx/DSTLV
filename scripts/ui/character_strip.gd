class_name CharacterStrip
extends Node2D
## Cast bar, ramp pips and state cues drawn on the hero (UI.md, "strip").
##
## Sits under the player so it follows every hop and Charge. The bar lives just
## below the waistline (the hip rests at y = -26, the feet at y = 0), so it is
## readable at hero size and never covers the feet. Every value comes from
## PlayerCombat; this node only draws and never owns combat state.

const BAR_W: float = 54.0
const BAR_H: float = 4.0
const BAR_Y: float = -20.0
const PIP_Y: float = -14.0
const PIP_H: float = 3.0
const PIP_GAP: float = 2.0
const PIP_MAX_W: float = 9.0
const FLASH_TIME: float = 0.35
const PULSE_TIME: float = 0.5

var combat: PlayerCombat
var cues: CueBus

# Cast bar state.
var cast_visible: bool = false
var cast_value: float = 0.0
var cast_name: String = ""

# Ramp-up strip: pips win when a spec supplies them, otherwise a thin meter.
var pips_left: int = 0
var pips_max: int = 0
var meter_value: float = 0.0
var meter_max: float = 0.0
var meter_color: Color = UITokens.ACCENT

var _ready_flash: float = 0.0
var _full_flash: float = 0.0


func _ready() -> void:
	z_index = 6
	set_process(true)


func bind(combat_node: PlayerCombat, cue_node: CueBus = null) -> void:
	combat = combat_node
	cues = cue_node
	combat.cast_started.connect(_on_cast_started)
	combat.cast_progress_changed.connect(_on_cast_progress)
	combat.cast_ended.connect(_on_cast_ended)
	combat.ability_ready.connect(_on_ability_ready)
	combat.resource_full.connect(_on_resource_full)
	queue_redraw()


## Pips for a class ramp (Omens, Heating Up): filled out of `total`.
func set_pips(filled: int, total: int) -> void:
	pips_left = clampi(filled, 0, total)
	pips_max = maxi(total, 0)
	queue_redraw()


## A continuous ramp when the class wants a meter instead of pips.
func set_meter(value: float, total: float, color: Color = UITokens.ACCENT) -> void:
	meter_value = clampf(value, 0.0, total)
	meter_max = maxf(total, 0.0)
	meter_color = color
	queue_redraw()


func flash_ready() -> void:
	_ready_flash = FLASH_TIME
	queue_redraw()


func pulse_full() -> void:
	_full_flash = PULSE_TIME
	queue_redraw()


func _process(delta: float) -> void:
	if _ready_flash > 0.0:
		_ready_flash = maxf(0.0, _ready_flash - delta)
		queue_redraw()
	if _full_flash > 0.0:
		_full_flash = maxf(0.0, _full_flash - delta)
		queue_redraw()


func _on_cast_started(ability_name: String, _total: float) -> void:
	cast_visible = true
	cast_name = ability_name
	cast_value = 0.0
	if cues != null:
		cues.play_cue("cast_start")
	queue_redraw()


func _on_cast_progress(progress: float) -> void:
	cast_value = clampf(progress, 0.0, 1.0)
	queue_redraw()


func _on_cast_ended() -> void:
	cast_visible = false
	cast_value = 0.0
	queue_redraw()


func _on_ability_ready(slot: int) -> void:
	if combat != null and combat.ability_at(slot) == null:
		return
	flash_ready()
	if cues != null:
		cues.play_cue("ability_ready")


func _on_resource_full() -> void:
	pulse_full()
	if cues != null:
		cues.play_cue("resource_full")


func has_ramp() -> bool:
	return pips_max > 0 or meter_max > 0.0


func _draw() -> void:
	if cast_visible:
		_draw_cast()
	if pips_max > 0:
		_draw_pips()
	elif meter_max > 0.0:
		_draw_meter()
	if _ready_flash > 0.0:
		_draw_ready_flash()
	if _full_flash > 0.0:
		_draw_full_pulse()


func _draw_cast() -> void:
	var rect := Rect2(-BAR_W * 0.5, BAR_Y, BAR_W, BAR_H)
	draw_rect(rect, Color(UITokens.BG, 0.72))
	draw_rect(Rect2(rect.position, Vector2(BAR_W * cast_value, BAR_H)),
		Color(UITokens.ACCENT, 0.92))
	draw_rect(rect, Color(UITokens.ACCENT_DIM, 0.85), false, 1.0)


func _draw_pips() -> void:
	var pip_w: float = minf(PIP_MAX_W, (BAR_W - PIP_GAP * float(pips_max - 1)) / float(pips_max))
	var total_w: float = pip_w * float(pips_max) + PIP_GAP * float(pips_max - 1)
	var x0: float = -total_w * 0.5
	for i in pips_max:
		var pip := Rect2(x0 + float(i) * (pip_w + PIP_GAP), PIP_Y, pip_w, PIP_H)
		draw_rect(pip, Color(UITokens.BG, 0.7))
		if i < pips_left:
			draw_rect(pip, meter_color)


func _draw_meter() -> void:
	var rect := Rect2(-BAR_W * 0.5, PIP_Y, BAR_W, PIP_H)
	draw_rect(rect, Color(UITokens.BG, 0.7))
	draw_rect(Rect2(rect.position, Vector2(BAR_W * (meter_value / meter_max), PIP_H)),
		meter_color)


func _draw_ready_flash() -> void:
	var alpha: float = _ready_flash / FLASH_TIME
	var rect := Rect2(-BAR_W * 0.5 - 1.0, BAR_Y - 2.0, BAR_W + 2.0, BAR_H + 4.0)
	draw_rect(rect, Color(UITokens.READY, 0.55 * alpha), false, 1.5)


func _draw_full_pulse() -> void:
	var alpha: float = _full_flash / PULSE_TIME
	var grow: float = (1.0 - alpha) * 4.0
	draw_arc(Vector2(0, BAR_Y + BAR_H * 0.5), 26.0 + grow, 0.0, TAU, 28,
		Color(UITokens.ACCENT, 0.5 * alpha), 1.6)
