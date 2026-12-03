class_name DashTrail
extends MeshInstance3D
## Vệt sáng dọc đường vừa lao, mờ dần rồi tự tắt. Một bản cho mỗi quái, bật lại mỗi lần lao (không tạo node mới).

@export var width: float = 0.5
## Độ cao vệt so với chân (m): ngang tầm kiếm
@export var height: float = 1.0
@export var fade_time: float = 0.35
@export_range(0.0, 1.0) var start_alpha: float = 0.8

var _material: StandardMaterial3D
var _age: float = 0.0


func _ready() -> void:
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = (material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	material_override = _material
	set_process(false)


func show_trail(from: Vector3, to: Vector3) -> void:
	var path: Vector3 = to - from
	path.y = 0.0
	if path.length_squared() < 0.0001:
		return
	var shape: Basis = Basis.looking_at(path.normalized(), Vector3.UP, true) * Basis.from_scale(Vector3(width, 1.0, path.length()))
	global_transform = Transform3D(shape, from + path * 0.5 + Vector3.UP * height)
	_age = 0.0
	_material.albedo_color.a = start_alpha
	visible = true
	set_process(true)


func is_shown() -> bool:
	return visible


func _process(delta: float) -> void:
	_age += delta
	var left: float = 1.0 - _age / maxf(fade_time, 0.01)
	if left <= 0.0:
		visible = false
		set_process(false)
		return
	_material.albedo_color.a = start_alpha * left
