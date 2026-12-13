class_name BossDamageCrackPhaseStyle
extends Resource
## Cấu hình tông màu, độ dày và nhịp cảnh báo vết nứt cho một phase của boss.

@export var crack_color: Color = Color(1.0, 0.35, 0.1, 1.0)
@export var crack_core_color: Color = Color(1.0, 0.94, 0.82, 1.0)
@export_range(0.5, 6.0, 0.1) var glow_strength: float = 2.4
@export_range(0.4, 16.0, 0.1) var crack_scale: float = 2.8
@export_range(0.01, 0.25, 0.005) var crack_width: float = 0.075
@export_range(0.0, 0.6, 0.02) var start_loss_ratio: float = 0.15
@export_range(0.05, 0.5, 0.02) var critical_hp_ratio: float = 0.25
@export_range(0.5, 14.0, 0.2) var pulse_speed: float = 5.5
@export_range(0.0, 1.0, 0.05) var pulse_strength: float = 0.45
@export_range(0.0, 1.0, 0.05) var scorch_darkness: float = 0.58
