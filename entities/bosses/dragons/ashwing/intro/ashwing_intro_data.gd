class_name AshwingIntroData
extends Resource
## Thông số cấu hình màn xuất hiện cinematic của Rồng Ashwing (độ cao bay, nhịp camera, gầm & rung).

@export_group("Timing (Seconds)")
@export var extra_sky_height: float = 6.8
@export var look_up_duration: float = 3.20
@export var landing_speed_scale: float = 0.85
@export var descent_duration: float = 3.76
@export var pre_roar_pause: float = 0.20
@export var roar_duration: float = 2.00
@export var post_roar_pause: float = 0.10
@export var return_duration: float = 1.15

@export_group("Camera Framing")
@export var lookup_cam_back: float = 2.60
@export var lookup_cam_height: float = 0.85
@export var lookup_target_height: float = 7.4
@export var lookup_fov: float = 74.0
@export var headon_cam_distance: float = 10.6
@export var headon_cam_height: float = 3.55
@export var headon_look_height: float = 2.85
@export var headon_fov: float = 42.0
@export var roar_fov_push: float = 38.5
@export_range(0.0, 0.25, 0.01) var letterbox_ratio: float = 0.07

@export_group("Roar Impact")
@export var roar_wave_delay: float = 0.42
@export_range(0.0, 1.0, 0.01) var roar_shake_trauma: float = 0.28
