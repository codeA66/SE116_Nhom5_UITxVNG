class_name RopeSettings
extends Resource
## Cảm giác của sợi dây. Kéo mạnh hay nhẹ, dài hay ngắn đều chỉnh ở đây.

@export var length: float = 6.0

@export_group("Pull")
## Dây dãn thêm 1 m thì kéo với tốc độ này (m/s), chia cho hai bên. Lớn = dây cứng, nhỏ = dây thun
@export var stiffness: float = 11.0
@export var max_pull_speed: float = 14.0
## Một bạn đang treo mà mình không ghì: bị lôi ra mép với tốc độ này
@export var hang_drag_speed: float = 2.6

@export_group("Sweep")
## Dây phải căng tới tỉ lệ này của độ dài mới quét được
@export_range(0.0, 1.0) var sweep_min_tension: float = 0.5
## Dây lia nhanh từ mức này (m/s) mới tính là quét ngã, chậm hơn chỉ đẩy
@export var trip_speed: float = 2.4
@export var thickness: float = 0.12

@export_group("Ledge")
## Đáp / leo được khi mặt đất lệch không quá mức này so với chỗ bạn đứng
@export var ground_tolerance: float = 0.8
@export var climb_inset: float = 0.9
