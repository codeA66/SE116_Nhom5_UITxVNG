class_name FrostguardJarlIntroData
extends Resource
## Thông số điều chỉnh cutscene mở màn trên Ngai Băng của Frostguard Jarl (chỉnh trực tiếp trong Inspector).

@export_group("Camera Cutscene")
## Thời gian giữ góc nhìn thấp sát chân Player trước khi bắt đầu lướt dọc sàn băng (s).
@export_range(0.05, 3.0, 0.05) var camera_low_hold: float = 0.55
## Thời gian camera lướt dọc mặt sàn băng về phía chân cầu thang (s).
@export_range(0.4, 6.0, 0.05) var camera_glide_floor_duration: float = 1.95
## Thời gian camera lướt ngược lên cầu thang tới góc chính diện Ngai Băng (s).
@export_range(0.3, 5.0, 0.05) var camera_climb_stairs_duration: float = 1.35
## Thời gian giữ khung chính diện gấu đang ngồi trên Ngai trước khi gấu đứng dậy (s).
@export_range(0.1, 4.0, 0.05) var camera_throne_hold_before_stand: float = 0.85
## Thời gian camera lướt mượt trở về góc nhìn bình thường của Player sau khi gấu nhảy lên trời (s).
@export_range(0.2, 3.0, 0.05) var camera_return_duration: float = 0.90
## Độ cao camera tại góc nhìn thấp sát chân Player (m).
@export_range(0.15, 2.5, 0.05) var camera_low_height: float = 0.45
## Khoảng lùi sau lưng Player ở góc nhìn thấp ban đầu để thấy toàn thân Cáo và cả sàn băng phía trước (m).
@export_range(1.5, 8.0, 0.1) var camera_low_back_offset: float = 3.65
## Độ lệch ngang nhẹ ở góc nhìn thấp để không bị thân Cáo che thẳng giữa lối cầu thang (m).
@export_range(-3.0, 3.0, 0.05) var camera_low_side_offset: float = 0.95
## Độ cao camera khi lướt sát mặt sàn băng (m).
@export_range(0.25, 3.0, 0.05) var camera_floor_skim_height: float = 0.78
## Khoảng cách chính diện trước Ngai Băng khi quay toàn cảnh Jarl ngồi & bật nhảy (m).
@export_range(3.5, 14.0, 0.1) var camera_throne_front_distance: float = 8.8
## Độ cao camera so với chân Ngai (ThroneSeat.y) ở góc chính diện Ngai Băng (m).
@export_range(0.5, 5.0, 0.05) var camera_throne_front_height: float = 2.15
## Độ cao điểm nhìn trên thân Jarl so với chân Ngai (m).
@export_range(0.5, 4.5, 0.05) var camera_throne_look_height: float = 2.15
## Trường nhìn (FOV) lúc quay cutscene điện ảnh (độ).
@export_range(24.0, 68.0, 0.5) var camera_fov_cinematic: float = 44.0
## Tỉ lệ dải đen điện ảnh trên/dưới màn hình (0 = tắt).
@export_range(0.0, 0.18, 0.005) var letterbox_ratio: float = 0.09

@export_group("Throne Rise & Sky Leap")
## Tốc độ phát clip Throne_Stand_Up (< 1.0 = đứng lên chậm rãi nặng ký hơn).
@export_range(0.3, 2.0, 0.05) var stand_up_speed: float = 0.90
## Thời gian dừng ngắn sau khi đứng hẳn trên bệ Ngai trước khi cúi gập gối lấy đà nhảy (s).
@export_range(0.0, 1.5, 0.05) var stand_to_coil_pause: float = 0.22
## Tốc độ phát clip Throne_Leap_Launch (cúi gập 2 gối giơ 2 tay -> duỗi chân vung tay bật nhảy).
@export_range(0.4, 2.0, 0.05) var leap_launch_speed: float = 1.0
## Mốc giây trong clip Throne_Leap_Launch đúng khoảnh khắc gấu duỗi thẳng chân búng rời bệ Ngai (s).
@export_range(0.2, 1.4, 0.02) var leap_takeoff_clip_time: float = 0.88
## Độ cao gấu bay vút lên khỏi bệ Ngai cho tới khi mất hút khỏi khung hình (m).
@export_range(14.0, 90.0, 1.0) var leap_ascend_height: float = 46.0
## Thời gian gấu vọt lên trời tới khi biến mất trên cao (s).
@export_range(0.25, 1.8, 0.02) var leap_ascend_duration: float = 0.58
## Cường độ rung màn hình khi gấu dậm bệ Ngai bật nhảy lên trời (0..1).
@export_range(0.0, 1.0, 0.02) var leap_screen_shake: float = 0.85
## Độ nảy FOV ngắn tạo cảm giác sóng phản lực bật nhảy đánh vào ống kính (độ, đặt 0 để tắt).
@export_range(0.0, 10.0, 0.2) var leap_fov_kick_deg: float = 4.2

@export_group("Sky Wait & Crater Landing")
## Thời gian chờ sau khi camera trả về Player rồi mới hiện vòng cảnh báo xanh băng lớn (s).
@export_range(0.1, 6.0, 0.05) var sky_wait_duration: float = 2.0
## Thời gian vòng cảnh báo xanh băng sáng & tụ đầy trước khi gấu lao từ trên trời đập xuống (s).
@export_range(0.25, 3.0, 0.05) var landing_warning_duration: float = 0.95
## Độ cao gấu xuất hiện trên trời trước khi lao thẳng xuống tâm vòng cảnh báo (m).
@export_range(12.0, 75.0, 1.0) var landing_fall_height: float = 34.0
## Thời gian rơi từ trên trời xuống chạm mặt băng (s) — ngắn để tạo cảm giác thiên thạch đập mạnh.
@export_range(0.12, 1.2, 0.02) var landing_fall_duration: float = 0.32
## Khoảng cách đặt tâm vòng cảnh báo trước mặt Player về hướng giữa sân (m) — cố tình không trúng nếu đứng yên.
@export_range(2.0, 32.0, 0.5) var landing_offset_ahead: float = 8.5
## Bán kính vòng cảnh báo xanh băng lớn trên sàn (m).
@export_range(1.5, 16.0, 0.25) var landing_warning_radius: float = 5.5
## Bán kính sóng xung kích hất văng Player nếu đứng gần tâm đáp đất (0 sát thương) (m).
@export_range(1.5, 18.0, 0.25) var landing_knockback_radius: float = 6.2
## Vận tốc đẩy văng ngang của sóng đáp đất (m/s, 0 sát thương).
@export_range(4.0, 50.0, 0.5) var landing_knockback_speed: float = 22.0
## Lực hất nảy lên nhẹ kèm theo cú văng để cảm giác va đập mạnh nhưng vẫn 0 sát thương (m/s).
@export_range(0.0, 12.0, 0.2) var landing_knockback_upward: float = 4.2
## Biên kẹp ngang an toàn trong đấu trường 36x38 để vòng cảnh báo không bao giờ rơi ngoài tường (m).
@export_range(6.0, 17.0, 0.25) var landing_arena_half_x: float = 14.5
## Biên kẹp dọc an toàn trong đấu trường 36x38 (m).
@export_range(6.0, 18.0, 0.25) var landing_arena_half_z: float = 15.5
## Thời gian giữ pose khuỵu gối giơ 2 tay sau khi đập xuống mặt băng rồi mới đứng dậy vào trận (s).
@export_range(0.2, 3.0, 0.05) var impact_crouch_hold_duration: float = 0.95
## Tốc độ phát clip Sky_Impact_StandUp khi đứng dậy bước vào bossfight.
@export_range(0.4, 2.0, 0.05) var impact_stand_speed: float = 1.0
## Cường độ rung màn hình khi gấu đập xuống mặt sàn băng (0..1).
@export_range(0.0, 1.0, 0.02) var impact_screen_shake: float = 0.85
## Thời gian khựng hình cực ngắn (hitstop) đúng khung gấu đập chân xuống mặt băng (s, đặt 0 để tắt).
@export_range(0.0, 0.2, 0.01) var impact_hitstop_duration: float = 0.04
