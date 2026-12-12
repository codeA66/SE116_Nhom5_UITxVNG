class_name AimIndicator
extends MeshInstance3D
## Chỉ báo ngắm cảm ứng dưới chân cáo, kiểu Liên Quân: vòng tầm + hình đúng vùng trúng của chiêu (AimShape).
## Tạo một lần, chỉ cập nhật trong lúc đang ngắm, không đổ bóng. Đứng ngoài cây transform của cha (top_level)
## để không xoay theo model.

const SHADER: Shader = preload("res://entities/player/aim/aim_indicator.gdshader")
## Lề thêm quanh hình (m) để viền và vạch sáng không bị mép mặt phẳng cắt
const EDGE_MARGIN: float = 0.6

## Nâng khỏi mặt đất (m) để không nhấp nháy với sàn
@export_range(0.0, 0.5, 0.01) var lift: float = 0.06

var _material: ShaderMaterial


func _init() -> void:
	var plane := PlaneMesh.new()
	# Mặt phẳng 2x2 phóng theo bán kính cần phủ; shader tính bằng mét nên không phụ thuộc UV
	plane.size = Vector2(2.0, 2.0)
	mesh = plane
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	top_level = true
	visible = false


## Vẽ hình: origin là chân cáo, point là điểm đích (cùng độ cao, INF nếu chiêu chỉ chọn hướng),
## direction là hướng ngang đang ngắm, aim_range là tầm đang dùng
func show_aim(shape: AimShape, origin: Vector3, point: Vector3, direction: Vector3, aim_range: float,
		cancelling: bool) -> void:
	var dir := Vector2(direction.x, direction.z)
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	var local := Vector2(point.x - origin.x, point.z - origin.z) if point.is_finite() else Vector2.ZERO
	var extent := maxf(shape.write(_material, local, dir, aim_range), 0.5) + EDGE_MARGIN
	global_transform = Transform3D(Basis.from_scale(Vector3(extent, 1.0, extent)), origin + Vector3.UP * lift)
	_material.set_shader_parameter(&"extent", extent)
	_material.set_shader_parameter(&"tint", shape.tint)
	_material.set_shader_parameter(&"cancel", 1.0 if cancelling else 0.0)
	visible = true


func hide_aim() -> void:
	visible = false
