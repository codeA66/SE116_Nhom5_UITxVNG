class_name AoeCircleIndicator
extends Node3D
## Vòng tròn chỉ thị vùng cảnh báo sát thương AOE trên mặt đất dùng shader gọn nhẹ + ShaderWarmup.

const SHADER: Shader = preload("res://assets/shaders/combat/aoe_circle_indicator.gdshader")

@export var fill_color: Color = Color(1.0, 0.16, 0.08, 0.36)
@export var border_color: Color = Color(1.0, 0.42, 0.12, 0.92)

var _target_radius: float = 3.5
var _duration: float = 1.0
var _timer: float = 0.0
var _mat: ShaderMaterial

@onready var _disc: MeshInstance3D = get_node_or_null("Disc") as MeshInstance3D


func _ready() -> void:
	top_level = true
	visible = false
	set_physics_process(false)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"fill_color", fill_color)
	_mat.set_shader_parameter(&"border_color", border_color)
	_mat.set_shader_parameter(&"progress", 0.0)
	_mat.set_shader_parameter(&"time_sec", 0.0)
	_mat.set_shader_parameter(&"urgent_flash", 0.0)
	if _disc != null:
		_disc.material_override = _mat
	add_to_group(ShaderWarmup.SOURCE_GROUP)


func get_shader_warmup_sources() -> Array:
	return [_mat] if _mat != null else []


func show_indicator(target_pos: Vector3, radius: float, duration: float) -> void:
	_target_radius = maxf(radius, 0.001)
	_duration = maxf(duration, 0.01)
	_timer = 0.0
	global_position = target_pos + Vector3.UP * 0.03
	if _disc != null:
		_disc.scale = Vector3(_target_radius, _target_radius, 1.0)
	if _mat != null:
		_mat.set_shader_parameter(&"fill_color", fill_color)
		_mat.set_shader_parameter(&"border_color", border_color)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"time_sec", 0.0)
		_mat.set_shader_parameter(&"urgent_flash", 0.0)
	visible = true
	set_physics_process(true)


func update_target(target_pos: Vector3) -> void:
	global_position = target_pos + Vector3.UP * 0.03


func hide_indicator() -> void:
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_timer += delta
	var progress := clampf(_timer / _duration, 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter(&"progress", progress)
		_mat.set_shader_parameter(&"time_sec", _timer)
		_mat.set_shader_parameter(&"urgent_flash", smoothstep(0.78, 0.98, progress))
