class_name FrostCasterData
extends "res://entities/enemies/_base/enemy_data.gd"
## Dữ liệu pháp sư băng FrostCaster: tầm đứng giữ khoảng cách, thời gian niệm, kiểm tra đường ngắm và đạn băng.

@export_group("Caster")
@export var bolt: Resource
@export_range(0.5, 15.0, 0.5) var preferred_min_range: float = 4.5
@export_range(0.05, 3.0, 0.05) var cast_time: float = 0.55
@export_range(0.05, 2.0, 0.05) var recover_time: float = 0.35
@export_range(0.02, 1.0, 0.02) var los_check_interval: float = 0.15
@export_range(0.3, 2.0, 0.1) var muzzle_height: float = 1.0
@export_range(0.3, 2.0, 0.1) var target_height: float = 0.9
@export_flags_3d_physics var los_mask: int = 1
