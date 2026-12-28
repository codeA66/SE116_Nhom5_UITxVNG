class_name SoulLook
extends Resource
## Dáng của một linh hồn khu Lửa. Thêm dáng mới = thêm một file .tres, không sửa code.

@export var body: Mesh
@export_range(0.2, 3.0, 0.01) var body_scale: float = 1.15
## Chỗ mồi lửa bay vào (toạ độ của linh hồn, chưa nhân cỡ)
@export var heart: Vector3 = Vector3(0.0, 0.95, 0.4)
## Chỗ tay cầm búa hoặc nâng đèn (toạ độ của linh hồn, chưa nhân cỡ)
@export var grip: Vector3 = Vector3(0.5, 0.8, 0.4)


func dress(soul: SmithSoul) -> void:
	soul.mesh = body
	soul.heart_offset = heart
	soul.scale = Vector3.ONE * body_scale
