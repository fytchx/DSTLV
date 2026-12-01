extends Node
## Global impact feel: the time-scale hit stop and the camera-shake bus.
##
## Autoloaded as `CombatFeedback` so any combat site (weapon swings, abilities,
## projectiles, damage intake) can freeze the frame for a few real-time frames
## without owning a timer. The stop timer ignores time_scale on purpose: at
## 0.05x a normal timer would take twenty times as long to end the stop.

signal shake_requested(strength: float, duration: float)

const HIT_STOP_SCALE := 0.05
const HIT_STOP_CRIT := 0.04
const HIT_STOP_HEAVY := 0.06

var hit_stops: int = 0
var shakes: int = 0

var _restore_token: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	# Never leak a slowed clock into the next scene or into the test harness.
	Engine.time_scale = 1.0


## Freeze the frame briefly. Overlapping calls extend the stop instead of
## fighting over the restore: only the newest token is allowed to reset the clock.
func hit_stop(duration: float = HIT_STOP_CRIT) -> void:
	if not is_inside_tree():
		return
	hit_stops += 1
	_restore_token += 1
	var token: int = _restore_token
	Engine.time_scale = HIT_STOP_SCALE
	# process_always, process_in_physics=false, ignore_time_scale=true.
	await get_tree().create_timer(maxf(duration, 0.01), true, false, true).timeout
	if token == _restore_token:
		Engine.time_scale = 1.0


func is_hit_stop_active() -> bool:
	return not is_equal_approx(Engine.time_scale, 1.0)


func shake(strength: float, duration: float = 0.18) -> void:
	shakes += 1
	shake_requested.emit(clampf(strength, 0.0, 1.0), maxf(duration, 0.05))


## The one call combat sites use: a crit or a heavy blow both freezes and jolts.
func impact(strength: float, duration: float = 0.18, heavy: bool = false) -> void:
	shake(strength, duration)
	hit_stop(HIT_STOP_HEAVY if heavy else HIT_STOP_CRIT)