class_name AimShapeBand
extends AimShape
## Dải bắn thẳng theo hướng kéo (Thổi gió, Phun lửa, Lốc xoáy): thân dải + mũi tên hoặc vòng nổ ở cuối.

## Dải bắt đầu cách chân cáo bấy nhiêu mét (Lốc xoáy hiện ra trước mặt)
@export_range(0.0, 20.0, 0.05) var start: float = 0.0
@export_range(0.1, 60.0, 0.05) var length: float = 5.0
## Bề ngang ở đầu gần / đầu xa (bằng nhau = hình chữ nhật, khác nhau = hình thang)
@export_range(0.05, 20.0, 0.05) var width_start: float = 2.0
@export_range(0.05, 20.0, 0.05) var width_end: float = 2.0
## Vẽ mũi tên ở cuối dải (nằm trong length, không dài thêm)
@export var arrow: bool = true
## Vòng nổ ở cuối dải (m); 0 = không có
@export_range(0.0, 20.0, 0.05) var end_radius: float = 0.0


func write(material: ShaderMaterial, point: Vector2, direction: Vector2, range_radius: float) -> float:
	var extent := super(material, point, direction, range_radius)
	_write_band(material, Vector2.ZERO, direction)
	var tip := start + length
	if end_radius > 0.0:
		material.set_shader_parameter(&"disc_center", direction * tip)
		material.set_shader_parameter(&"disc_radius", end_radius)
	return maxf(extent, maxf(tip + maxf(width_start, width_end), tip + end_radius))


func _write_band(material: ShaderMaterial, origin: Vector2, direction: Vector2) -> void:
	material.set_shader_parameter(&"band_origin", origin)
	material.set_shader_parameter(&"band_dir", direction)
	material.set_shader_parameter(&"band_start", start)
	material.set_shader_parameter(&"band_length", length)
	material.set_shader_parameter(&"band_w0", width_start)
	material.set_shader_parameter(&"band_w1", width_end)
	material.set_shader_parameter(&"arrow", 1.0 if arrow else 0.0)
