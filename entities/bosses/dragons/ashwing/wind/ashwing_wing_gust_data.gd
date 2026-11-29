class_name AshwingWingGustData
extends Resource
## Cấu hình lực đẩy gió hướng tâm ra ngoài và khoảng thời gian hiệu lực khi Rồng Ashwing hạ/cất cánh.

@export_group("Wind Push")
@export var radius: float = 7.5
@export var height: float = 4.0
@export var landing_push_speed: float = 11.0
@export var takeoff_push_speed: float = 11.5
@export var push_accel: float = 44.0
@export_range(0.1, 1.0, 0.05) var edge_falloff_min: float = 0.45

@export_group("Clip Windows (Seconds)")
@export var landing_window: Vector2 = Vector2(0.85, 2.45)
@export var takeoff_window: Vector2 = Vector2(0.30, 1.85)
