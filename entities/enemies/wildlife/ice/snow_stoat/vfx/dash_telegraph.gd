class_name DashTelegraph
extends MeshInstance3D
## Đường sáng mảnh trên mặt đất báo hướng lao. Mờ khi quái còn bám hướng, sáng rõ khi đã chốt để player kịp né ngang.
## Mesh là PlaneMesh 1x1: kéo dài theo trục Z bằng scale nên không tạo mesh mới mỗi frame.

@export var width: float = 0.16
## Nhấc khỏi mặt đất (m) để không nhấp nháy z-fighting với sàn
@export var height_offset: float = 0.03
@export_range(0.0, 1.0) var tracking_alpha: float = 0.35
@export_range(0.0, 1.0) var locked_alpha: float = 0.95

var _material: StandardMaterial3D
var _direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mỗi quái một bản material (tạo một lần) vì độ sáng đổi theo từng con
	_material = (material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	material_override = _material


func show_line(origin: Vector3, direction: Vector3, length: float, locked: bool) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	_direction = direction.normalized()
	var span: float = maxf(length, 0.05)
	var shape: Basis = Basis.looking_at(_direction, Vector3.UP, true) * Basis.from_scale(Vector3(width, 1.0, span))
	global_transform = Transform3D(shape, origin + _direction * (span * 0.5) + Vector3.UP * height_offset)
	_material.albedo_color.a = locked_alpha if locked else tracking_alpha
	visible = true


func hide_line() -> void:
	visible = false


func is_shown() -> bool:
	return visible


func get_direction() -> Vector3:
	return _direction
