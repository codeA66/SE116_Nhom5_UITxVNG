class_name AimIndicator
extends MeshInstance3D
## Chỉ báo ngắm cảm ứng dưới chân cáo (vòng tầm, vạch, đích). Tạo một lần, chỉ cập nhật trong lúc đang ngắm,
## không đổ bóng. Đứng ngoài cây transform của cha (top_level) để không xoay theo model.

const SHADER: Shader = preload("res://entities/player/aim/aim_indicator.gdshader")
## Mặt phẳng rộng hơn vòng tầm (bán kính 1) để vòng đích nằm sát mép tầm không bị cắt
const PLANE_EXTENT: float = 1.25

## Nâng khỏi mặt đất (m) để không nhấp nháy với sàn
@export_range(0.0, 0.5, 0.01) var lift: float = 0.06
## Bán kính vòng đích (m)
@export_range(0.1, 4.0, 0.05) var target_radius: float = 0.7

var _material: ShaderMaterial


func _init() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * PLANE_EXTENT * 2.0
	mesh = plane
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	top_level = true
	visible = false


## Vẽ chỉ báo: origin là chân cáo, point là điểm đích (cùng độ cao), aim_range là bán kính vòng tầm
func show_aim(origin: Vector3, point: Vector3, aim_range: float, cancelling: bool) -> void:
	var span := maxf(aim_range, 0.01)
	global_transform = Transform3D(Basis.from_scale(Vector3(span, 1.0, span)), origin + Vector3.UP * lift)
	var local := point - origin
	_material.set_shader_parameter(&"target", Vector2(local.x, local.z) / span)
	_material.set_shader_parameter(&"target_radius", target_radius / span)
	_material.set_shader_parameter(&"cancel", 1.0 if cancelling else 0.0)
	visible = true


func hide_aim() -> void:
	visible = false
