class_name IceBoltData
extends Resource
## Dữ liệu đạn băng của FrostCaster và mảng băng trơn tạm sinh ra khi va chạm.

@export_range(1.0, 30.0, 0.5) var speed: float = 11.0
@export_range(2.0, 40.0, 0.5) var max_range: float = 14.0
@export_range(1, 1000) var damage: int = 100
@export_range(0.0, 20.0, 0.5) var knockback: float = 4.0
@export_range(0.1, 2.0, 0.05) var hit_radius: float = 0.35
@export var patch_size: Vector3 = Vector3(3.5, 2.0, 3.5)
@export_range(0.1, 20.0, 0.1) var patch_duration: float = 4.0
