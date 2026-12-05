class_name SnowStalkerData
extends "res://entities/enemies/_base/enemy_data.gd"
## Dữ liệu thú săn tuyết sâu SnowStalker: chạy nhanh hơn trong DeepSnow, chậm hơn ở ngoài tuyết.

@export_group("Snow")
@export_range(0.5, 3.0, 0.05) var snow_speed_mult: float = 1.35
@export_range(0.2, 2.0, 0.05) var normal_speed_mult: float = 0.85
