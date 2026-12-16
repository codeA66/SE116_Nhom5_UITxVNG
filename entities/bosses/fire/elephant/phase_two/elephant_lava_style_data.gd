class_name ElephantLavaStyleData
extends Resource
## Dữ liệu cân bằng cho dung nham của Voi Chiến theo từng phase (vũng, vệt, đốt, tia phun và màu sắc).

@export_group("Surface & Patches")
@export_range(0.4, 6.0, 0.05) var pool_radius: float = 1.575
@export_range(0.4, 5.0, 0.05) var trail_radius: float = 1.125
@export_range(0.3, 4.0, 0.02) var trail_spacing: float = 0.94
@export_range(1.0, 60.0, 0.5) var pool_lifetime: float = 15.0
@export_range(1.0, 60.0, 0.5) var trail_lifetime: float = 15.0
@export var rain_pools_persist_until_next_rain: bool = true

@export_group("Hazard & Burn")
## Hệ số tốc độ di chuyển của player khi giẫm lên dung nham (nhỏ = chậm nhiều hơn).
@export_range(0.1, 1.0, 0.02) var ground_slow: float = 0.5
## Thời gian đứng tích tụ trên dung nham trước khi gây sát thương cháy.
@export_range(0.1, 10.0, 0.05) var burn_interval: float = 1.0
@export_range(1, 1000, 1) var burn_damage: int = 100

@export_group("Eruption & Jets")
## Số tia dung nham bắn lên từ mỗi vũng / vệt khi kích hoạt hoặc tự phun.
@export_range(1, 16, 1) var eruption_count: int = 3
## Cho phép các vệt chạy để lại (trail) cũng phun tia giống vũng mưa.
@export var trail_can_erupt: bool = false
## Chu kỳ tự phun tia của mỗi vũng/vệt (giây; 0 = tắt tự phun, chỉ phun khi bị kích hoạt).
@export_range(0.0, 20.0, 0.1) var auto_erupt_interval: float = 0.0
## Độ lệch ngẫu nhiên lần phun đầu tiên để 24 vũng không nổ cùng 1 frame (giây).
@export_range(0.0, 10.0, 0.1) var auto_erupt_stagger_max: float = 0.0
## Trần số tia bay cùng lúc trên sân để bảo vệ hiệu năng WebGL2 / mobile.
@export_range(6, 120, 1) var max_active_drops: int = 72
@export_range(0.25, 3.0, 0.05) var drop_radius: float = 0.65
@export_range(1, 1000, 1) var drop_damage: int = 100
@export_range(0.2, 4.0, 0.05) var rain_warning: float = 1.05
@export var eruption_distance: Vector2 = Vector2(2.85, 5.25)
@export_range(0.6, 8.0, 0.05) var eruption_height: float = 2.5
@export_range(0.2, 3.0, 0.02) var eruption_flight_time: float = 0.86
@export_range(0.0, 0.4, 0.01) var eruption_stagger: float = 0.09

@export_group("Wave")
@export_range(1.0, 36.0, 0.1) var wave_speed: float = 4.6
@export_range(0.0, 24.0, 0.2) var wave_acceleration: float = 0.0
@export_range(4.0, 32.0, 0.2) var wave_range: float = 13.0
@export_range(0.4, 4.0, 0.05) var wave_width: float = 1.28
@export_range(15.0, 85.0, 1.0) var wave_half_angle_degrees: float = 46.0
@export_range(0.4, 2.5, 0.05) var wave_height_scale: float = 1.0
@export_range(0.5, 2.0, 0.05) var wave_second_speed_mult: float = 1.0
@export_range(0.5, 2.0, 0.05) var wave_second_angle_mult: float = 1.0
@export_range(0.5, 2.5, 0.05) var wave_growth_scale: float = 1.0
@export_range(0.5, 2.0, 0.05) var wave_sweep_windup_mult: float = 1.0
@export_range(0.2, 4.0, 0.05) var wave_start_radius: float = 1.0
@export_range(1, 1000, 1) var wave_damage: int = 100
## Khoảng dừng giữa sóng 1 và sóng 2 trong đòn quật vòi (giây; 0 = nối liền như Phase 1).
@export_range(0.0, 2.5, 0.02) var wave_between_delay: float = 0.0

@export_group("Visuals")
## 0 = đá basalt nứt kiểu Phase 1; 1 = dung nham lỏng sôi vàng-cam kiểu Phase 2.
@export_range(0.0, 1.0, 0.05) var molten_mode: float = 0.0
@export var crust_color: Color = Color(0.32, 0.125, 0.085, 1.0)
@export var lava_base_color: Color = Color(1.0, 0.24, 0.018, 1.0)
@export var lava_mid_color: Color = Color(1.0, 0.55, 0.08, 1.0)
@export var lava_core_color: Color = Color(1.0, 0.86, 0.35, 1.0)
@export_range(0.1, 4.0, 0.05) var flow_speed: float = 0.75
@export_range(0.0, 2.0, 0.05) var bubble_intensity: float = 0.0
@export_range(0.5, 3.0, 0.05) var tail_width_scale: float = 1.0
@export_range(0.5, 3.0, 0.05) var splash_height_scale: float = 1.0
