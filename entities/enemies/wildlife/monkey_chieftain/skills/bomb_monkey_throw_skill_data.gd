class_name BombMonkeyThrowSkillData
extends EnemySkillData
## Dữ liệu cân bằng cho đòn triệu hồi và ném 1 tay khỉ bom chuối cảm tử (không thể đẩy bằng gió).

@export_group("Bomb Monkey Throw")
@export_range(0.0, 2.0, 0.02) var summon_time: float = 0.10
@export_range(0.2, 2.0, 0.02) var indicator_lead_time: float = 0.85
@export_range(0.3, 2.5, 0.02) var release_time: float = 1.22
@export_range(1.0, 8.0, 0.1) var explosion_radius: float = 3.2
@export_range(2.0, 14.0, 0.2) var arc_height: float = 6.2
@export_range(0.3, 2.5, 0.05) var flight_time: float = 0.95
@export_range(0.0, 0.8, 0.05) var aim_lead_time: float = 0.22
@export_range(1.0, 15.0, 0.5) var windup_track_speed: float = 5.5
@export_range(0.0, 30.0, 0.5) var knockback_impulse: float = 14.0
