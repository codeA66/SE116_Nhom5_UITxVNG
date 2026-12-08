class_name IceChargerData
extends "res://entities/enemies/_base/enemy_data.gd"
## Dữ liệu cho quái lao trượt IceCharger: húc thẳng theo đường đã khoá, đâm tường hoặc IcePillar thì bị choáng.

@export_group("Charge")
@export_range(0.05, 3.0, 0.05) var windup_time: float = 0.45
@export_range(2.0, 25.0, 0.5) var charge_speed: float = 11.5
@export_range(1.0, 25.0, 0.5) var charge_distance: float = 9.0
@export_range(2.0, 60.0, 1.0) var brake_decel: float = 18.0
@export_range(0.05, 5.0, 0.05) var crash_stun_time: float = 1.6
## Pháp tuyến có |y| nhỏ hơn mức này được tính là va vào mặt đứng (tường / cột)
@export_range(0.1, 0.9, 0.05) var crash_normal_max_y: float = 0.5

@export_group("Animations")
@export var anim_idle: StringName = &"General/Idle_A"
@export var anim_walk: StringName = &"MovementBasic/Walking_A"
@export var anim_run: StringName = &"MovementBasic/Running_A"
@export var anim_charge_windup: StringName = &"GolemActions/ChargeWindup"
@export var anim_stunned: StringName = &"GolemActions/Stunned"
@export var anim_hurt: StringName = &"General/Hit_A"
@export var anim_death: StringName = &"General/Death_A"
@export_range(0.2, 4.0, 0.05) var charge_anim_speed: float = 1.6
