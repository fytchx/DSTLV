class_name PerfOverlay
extends Control
## Live performance readout: FPS, smoothed frame time, draw calls, live
## effects and total scene nodes.
##
## Off by default. Toggled from the settings panel; the numbers are read-only
## and never drive any gameplay code, so the overlay can be left on safely.

const RECT := Rect2(548, 96, 156, 96)

var fps: int = 0
var frame_ms: float = 0.0
var draw_calls: int = 0
var live_effects: int = 0
var nodes: int = 0

var _fps_label: Label
var _ms_label: Label
var _draw_label: Label
var _fx_label: Label


func _ready() -> void:
	position = RECT.position
	size = RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_labels()
	set_process(true)


func _build_labels() -> void:
	_fps_label = _make_label(Vector2(10, 22), UITokens.FONT_SMALL, UITokens.TEXT)
	_ms_label = _make_label(Vector2(10, 40), UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
	_draw_label = _make_label(Vector2(10, 56), UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
	_fx_label = _make_label(Vector2(10, 72), UITokens.FONT_MICRO, UITokens.TEXT_MUTED)


func _make_label(at: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(RECT.size.x - 20.0, 18)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _process(delta: float) -> void:
	if not visible:
		return
	fps = Engine.get_frames_per_second()
	frame_ms = lerpf(frame_ms, delta * 1000.0, 0.1)
	draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_fps_label.text = "%d FPS" % fps
	_ms_label.text = "%.1f ms" % frame_ms
	_draw_label.text = "%d draw calls" % draw_calls
	live_effects = _count_effects()
	nodes = get_tree().get_node_count()
	_fx_label.text = "%d fx / %d nodes" % [live_effects, nodes]


func _count_effects() -> int:
	var total: int = 0
	for layer: Node in get_tree().get_nodes_in_group("vfx_layer"):
		if layer.has_method("live_count"):
			total += int(layer.call("live_count"))
	return total


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.045, 0.06, 0.82))
	draw_rect(Rect2(Vector2.ZERO, size), UITokens.BORDER, false, 1.0)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(10, 14), "PERFORMANCE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_MICRO, UITokens.ACCENT)
