class_name AimShape
extends Resource
## Hình chỉ báo ngắm cảm ứng vẽ dưới chân cáo (kiểu Liên Quân): mỗi kỹ năng tự trả hình đúng vùng trúng của nó
## (SkillData.get_aim_shape), nút không gắn kỹ năng thì đặt sẵn trong TouchButtonData.aim_shape.
## Thêm kiểu hình mới = thêm lớp con ghi đè write(), không sửa AimIndicator.
## Mọi kích thước tính bằng mét, quanh chân cáo (mặt phẳng ngang).

## Tầm ngắm (m): bán kính vòng tầm và độ xa tối đa của điểm kéo. 0 = dùng aim_range của nút
@export_range(0.0, 60.0, 0.1) var aim_range: float = 0.0
## Có vẽ vòng tầm quanh cáo không
@export var show_range: bool = true
## Màu chính của hình (kỹ năng lấy theo accent_color của nó)
@export var tint: Color = Color(0.98, 0.9, 0.72, 1.0)


## Kéo để chọn điểm (true) hay chỉ chọn hướng (false)
func uses_point() -> bool:
	return false


## Ghi uniform hình vào material. point: điểm đích so với chân cáo; direction: hướng ngang đã chuẩn hoá;
## range_radius: tầm đang dùng. Trả về bán kính (m) mặt phẳng cần phủ để không cắt mất hình
func write(material: ShaderMaterial, _point: Vector2, _direction: Vector2, range_radius: float) -> float:
	material.set_shader_parameter(&"range_radius", range_radius if show_range else 0.0)
	material.set_shader_parameter(&"band_length", 0.0)
	material.set_shader_parameter(&"disc_radius", 0.0)
	return range_radius if show_range else 0.0
