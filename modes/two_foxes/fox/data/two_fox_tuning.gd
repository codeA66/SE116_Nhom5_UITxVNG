class_name TwoFoxTuning
extends Resource
## Thông số riêng của chế độ hai cáo (phần chạy cơ bản nằm ở MovementStats).

@export_group("Roll")
@export var roll_speed: float = 12.0
@export var roll_time: float = 0.28
@export var roll_cooldown: float = 0.45
## Phần tốc độ giữ lại khi lăn xong
@export_range(0.0, 1.0) var roll_exit_ratio: float = 0.5

@export_group("Swing")
## Rời mép với tốc độ ngang sợi dây từ mức này trở lên thì đu, chậm hơn thì treo
@export var swing_min_speed: float = 2.5
## Đu luôn nhanh ít nhất bấy nhiêu: đã vào được cú đu thì phải bay tới nơi, không lơ lửng giữa chừng
@export var swing_launch_speed: float = 8.0
@export var swing_max_speed: float = 11.0
## Giữ hướng theo chiều đu thì nhanh thêm, ngược chiều thì chậm lại (m/s²)
@export var swing_steer_accel: float = 7.0
@export var swing_drag: float = 1.2
@export var swing_max_time: float = 2.4
## Độ cao vồng lên giữa cú đu
@export var swing_hop: float = 0.7
## Dây dài ra tới hết cỡ với tốc độ này lúc đu
@export var swing_extend_speed: float = 5.0
## Bị bạn thổi gió lúc đang đu: phần lực gió thành tốc độ đu
@export var swing_gust_gain: float = 0.45

@export_group("Hang")
## Treo thấp hơn mặt sàn bấy nhiêu
@export var hang_depth: float = 1.35
## Bạn ghì bấy lâu thì kéo lên xong
@export var hoist_time: float = 0.8
@export var climb_time: float = 0.22

@export_group("Stun")
@export var stun_time: float = 0.65
@export var stun_brake: float = 14.0
## Vừa bị húc xong thì không bị húc tiếp trong bấy lâu
@export var stun_grace: float = 0.8

@export_group("Strike")
## Đòn chém nối nhau theo vòng
@export var strikes: Array[AttackData] = []
@export var strike_reach: float = 2.4
## Tự nghiêng đòn về mục tiêu gần nhất trong tầm và góc này
@export var aim_assist_range: float = 3.4
@export_range(0.0, 180.0) var aim_assist_angle: float = 65.0

@export_group("Whirl")
## Chạy vòng quanh bạn: bắt đầu, tăng dần, tối đa (m/s)
@export var whirl_start_speed: float = 6.0
@export var whirl_max_speed: float = 16.0
@export var whirl_accel: float = 6.0
@export var whirl_brake: float = 14.0
## Vòng chạy rộng bằng mấy phần độ dài dây
@export_range(0.3, 1.0) var whirl_radius_ratio: float = 0.9

@export_group("Toss")
@export var toss_gravity: float = 22.0
## Giữ phím đi lúc đang bay thì lái được một chút (m/s²)
@export var toss_steer: float = 5.0
@export var toss_spin_time: float = 0.8

@export_group("Mishap")
@export var squash_time: float = 1.5
@export var skid_brake: float = 3.0
@export var throw_time: float = 0.28
