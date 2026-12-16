class_name ElephantTripleStompData
extends Resource
## Dữ liệu cân bằng cho chiêu giẫm 3 lần liên hoàn của Voi Chiến Phase 2.
## Nhịp 1 bình thường -> Nhịp 2 chuẩn bị nhanh, giậm nhanh -> Nhịp 3 giơ chân chậm tích lực, giậm cực mạnh gần hết phòng.

@export_group("Clip Landmarks")
@export_range(0.0, 2.0, 0.01) var windup_start_frame: float = 0.72
@export_range(0.0, 2.0, 0.01) var windup_end_frame: float = 1.18
@export_range(0.1, 2.5, 0.01) var impact_frame: float = 1.33
@export_range(0.05, 1.0, 0.01) var active_duration: float = 0.22

@export_group("Stomp 1 — Normal")
@export_range(1.0, 24.0, 0.1) var stomp_1_radius: float = 5.2
@export_range(1, 1000, 1) var stomp_1_damage: int = 100
@export_range(0.0, 1.0, 0.01) var stomp_1_start_frame: float = 0.0
@export_range(0.0, 0.5, 0.01) var stomp_1_blend: float = 0.20
@export_range(0.1, 5.0, 0.05) var stomp_1_raise_speed: float = 1.0
@export_range(0.1, 5.0, 0.05) var stomp_1_hold_speed: float = 0.65
@export_range(0.1, 6.0, 0.05) var stomp_1_slam_speed: float = 1.15
@export_range(0.1, 5.0, 0.05) var stomp_1_recovery_speed: float = 1.15
@export_range(1.33, 2.5, 0.01) var stomp_1_end_frame: float = 1.54
@export var stomp_1_trigger_pools: bool = false
@export_range(0.5, 2.5, 0.05) var stomp_1_vfx_intensity: float = 1.0
@export_range(0.0, 1.5, 0.02) var stomp_1_screen_shake: float = 0.22

@export_group("Stomp 2 — Fast")
@export_range(1.0, 24.0, 0.1) var stomp_2_radius: float = 8.4
@export_range(1, 1000, 1) var stomp_2_damage: int = 100
@export_range(0.0, 1.0, 0.01) var stomp_2_start_frame: float = 0.14
@export_range(0.0, 0.5, 0.01) var stomp_2_blend: float = 0.12
@export_range(0.1, 5.0, 0.05) var stomp_2_raise_speed: float = 1.65
@export_range(0.1, 5.0, 0.05) var stomp_2_hold_speed: float = 1.45
@export_range(0.1, 6.0, 0.05) var stomp_2_slam_speed: float = 1.85
@export_range(0.1, 5.0, 0.05) var stomp_2_recovery_speed: float = 1.20
@export_range(1.33, 2.5, 0.01) var stomp_2_end_frame: float = 1.52
@export var stomp_2_trigger_pools: bool = false
@export_range(0.5, 2.5, 0.05) var stomp_2_vfx_intensity: float = 1.30
@export_range(0.0, 1.5, 0.02) var stomp_2_screen_shake: float = 0.34

@export_group("Stomp 3 — Heavy Mega")
@export_range(1.0, 24.0, 0.1) var stomp_3_radius: float = 12.8
@export_range(1, 1000, 1) var stomp_3_damage: int = 100
@export_range(0.0, 1.0, 0.01) var stomp_3_start_frame: float = 0.10
@export_range(0.0, 0.5, 0.01) var stomp_3_blend: float = 0.16
@export_range(0.1, 5.0, 0.05) var stomp_3_raise_speed: float = 0.48
@export_range(0.1, 5.0, 0.05) var stomp_3_hold_speed: float = 0.46
@export_range(0.1, 6.0, 0.05) var stomp_3_slam_speed: float = 2.60
@export_range(0.1, 5.0, 0.05) var stomp_3_recovery_speed: float = 0.75
@export_range(1.33, 2.5, 0.01) var stomp_3_end_frame: float = 1.71
@export var stomp_3_trigger_pools: bool = true
@export_range(0.5, 2.5, 0.05) var stomp_3_vfx_intensity: float = 1.80
@export_range(0.0, 1.5, 0.02) var stomp_3_screen_shake: float = 0.62


## Trả về từ điển thông số cho nhịp step_index (0..2); chỉ gọi lúc bắt đầu nhịp, không gọi mỗi frame.
func get_step(step_index: int) -> Dictionary:
	match clampi(step_index, 0, 2):
		0:
			return {
				&"radius": stomp_1_radius,
				&"damage": stomp_1_damage,
				&"start_frame": stomp_1_start_frame,
				&"blend": stomp_1_blend,
				&"raise_speed": maxf(stomp_1_raise_speed, 0.05),
				&"hold_speed": maxf(stomp_1_hold_speed, 0.05),
				&"slam_speed": maxf(stomp_1_slam_speed, 0.05),
				&"recovery_speed": maxf(stomp_1_recovery_speed, 0.05),
				&"end_frame": stomp_1_end_frame,
				&"trigger_pools": stomp_1_trigger_pools,
				&"vfx_intensity": stomp_1_vfx_intensity,
				&"screen_shake": stomp_1_screen_shake,
			}
		1:
			return {
				&"radius": stomp_2_radius,
				&"damage": stomp_2_damage,
				&"start_frame": stomp_2_start_frame,
				&"blend": stomp_2_blend,
				&"raise_speed": maxf(stomp_2_raise_speed, 0.05),
				&"hold_speed": maxf(stomp_2_hold_speed, 0.05),
				&"slam_speed": maxf(stomp_2_slam_speed, 0.05),
				&"recovery_speed": maxf(stomp_2_recovery_speed, 0.05),
				&"end_frame": stomp_2_end_frame,
				&"trigger_pools": stomp_2_trigger_pools,
				&"vfx_intensity": stomp_2_vfx_intensity,
				&"screen_shake": stomp_2_screen_shake,
			}
		_:
			return {
				&"radius": stomp_3_radius,
				&"damage": stomp_3_damage,
				&"start_frame": stomp_3_start_frame,
				&"blend": stomp_3_blend,
				&"raise_speed": maxf(stomp_3_raise_speed, 0.05),
				&"hold_speed": maxf(stomp_3_hold_speed, 0.05),
				&"slam_speed": maxf(stomp_3_slam_speed, 0.05),
				&"recovery_speed": maxf(stomp_3_recovery_speed, 0.05),
				&"end_frame": stomp_3_end_frame,
				&"trigger_pools": stomp_3_trigger_pools,
				&"vfx_intensity": stomp_3_vfx_intensity,
				&"screen_shake": stomp_3_screen_shake,
			}


## Thời gian chuẩn bị từ start_frame tới impact_frame theo đúng tốc độ từng đoạn của nhịp step_index.
func get_anticipation_duration(step_index: int) -> float:
	var step := get_step(step_index)
	var start := clampf(float(step[&"start_frame"]), 0.0, impact_frame)
	var w_start := clampf(windup_start_frame, start, impact_frame)
	var w_end := clampf(windup_end_frame, w_start, impact_frame)
	var t_raise := (w_start - start) / float(step[&"raise_speed"])
	var t_hold := (w_end - w_start) / float(step[&"hold_speed"])
	var t_slam := (impact_frame - w_end) / float(step[&"slam_speed"])
	return maxf(0.05, t_raise + t_hold + t_slam)
