class_name ShieldTrooperData
extends Resource

@export var wake_range: float = 6.5
@export var edge_look: float = 1.0
@export var fall_depth: float = 1.2
@export var shield_knockback: float = 3.0

@export_group("Charge")
@export var charge_range: float = 5.0
@export var windup_time: float = 0.65
@export var charge_speed: float = 9.5
@export var charge_time: float = 0.62
@export var charge_cooldown: float = 1.6
@export var recover_time: float = 0.75
@export var hit_radius: float = 1.15
@export var hit_push: float = 11.0

@export_group("Flipped")
## Dây lia nhanh từ mức này (m/s, tính tương đối) thì ngã sấp
@export var trip_speed: float = 2.6
## Trượt chậm nhất / nhanh nhất khi bị hất
@export var slide_speed: Vector2 = Vector2(6.0, 11.0)
@export var slide_friction: float = 7.0
@export var flipped_time: float = 3.2
## Nằm sấp trên khiên: nâng lên cho khiên vừa chạm đất, lùi lại cho thân nằm giữa vùng trúng đòn
@export var flipped_offset: Vector3 = Vector3(0.0, 0.37, -0.65)
@export var flipped_wind_multiplier: float = 1.5
@export var shield_wind_multiplier: float = 0.25
