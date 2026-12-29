class_name HandWave
extends Resource
## Một đợt tay trồi lên quanh người giữ lửa. Thêm đợt = thêm một file .tres vào FurnaceNight.waves.

## Mỗi phần tử là một bàn tay: hướng trồi lên quanh người giữ lửa (độ, 0 = phía +Z của cảnh, 90 = phía +X)
@export var angles: Array[float] = []
## Bán kính vòng trồi lên theo X và Z: sân chữ nhật nên hai chiều khác nhau
@export var ring: Vector2 = Vector2(7.0, 4.0)
@export_range(0.0, 5.0, 0.05, "suffix:s") var interval: float = 0.6
## Số chặng lặn xuống tiến tới trước khi chạm được đốm lửa
@export_range(0, 8) var hops: int = 2
