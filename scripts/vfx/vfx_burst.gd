class_name VfxBurst
extends Node2D
## One pooled impact ring: a shader-driven shockwave that fades out.
## The VfxLayer reuses these instead of spawning a node per hit.

@export var lifetime: float = 0.28
@export var size: float = 120.0

var _time: float = 0.0
var _material: ShaderMaterial
var _mesh: MeshInstance2D
var active: bool = false


func _ready() -> void:
	_mesh = get_node_or_null("Mesh") as MeshInstance2D
	if _mesh != null:
		_material = _mesh.material as ShaderMaterial
		if _material != null:
			_material = _material.duplicate()
			_mesh.material = _material
	visible = false


func play(position: Vector2, tint: Color) -> void:
	global_position = position
	_time = 0.0
	active = true
	visible = true
	if _material != null:
		_material.set_shader_parameter("tint", tint)
		_material.set_shader_parameter("progress", 0.0)
	scale = Vector2.ONE * (size / 120.0)
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	var progress: float = clampf(_time / lifetime, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("progress", progress)
	scale = Vector2.ONE * (size / 120.0) * (1.0 + progress * 0.35)
	if progress >= 1.0:
		active = false
		visible = false
