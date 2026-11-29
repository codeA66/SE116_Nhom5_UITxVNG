class_name AshwingCycloneData
extends Resource
## Cấu hình timing, màu sắc, cường độ ánh sáng và quỹ đạo camera 360° cho chuyển pha Cyclone Surge.

@export_group("Timeline")
## Thời điểm khe xoáy ngực bắt đầu sáng lên (s) trong clip attack_4.
@export_range(0.0, 2.0, 0.05) var charge_start: float = 0.06
## Thời điểm ngực bùng nổ sóng xung kích và khởi phát làn sóng bò khắp thân (s).
@export_range(0.2, 3.0, 0.05) var burst_time: float = 1.28
## Tổng thời gian làn sóng năng lượng bò từ ngực qua cổ, cánh, chân tới hết đuôi (s).
@export_range(0.5, 4.0, 0.05) var crawl_duration: float = 2.45
## Thời gian nán lại giữ dáng Hero sau khi clip chuyển pha kết thúc trước lúc trả camera (s).
@export_range(0.0, 2.0, 0.05) var hero_hold_time: float = 0.35
## Bán kính tối đa từ ngực để đảm bảo phủ kín tận chóp cánh và Đuôi Tam Kích (m).
@export_range(8.0, 22.0, 0.5) var max_reveal_radius: float = 14.5
## Tiến độ bò (0..1) mà tại đó Đuôi Tam Kích 3D và Vòng Xoáy Đuôi bắt đầu bung nở.
@export_range(0.4, 0.95, 0.02) var tail_bloom_progress: float = 0.68

@export_group("Visuals")
@export var cyan_rim_color: Color = Color(0.282, 0.949, 0.902, 1.0)
@export var cyan_core_color: Color = Color(0.88, 1.0, 0.99, 1.0)
## Cường độ viền phát sáng Fresnel bao phủ quanh rồng ở Phase 2.
@export_range(0.2, 3.0, 0.05) var body_rim_strength: float = 1.38
## Độ phủ sáng Gale Cyan lên toàn bộ thân và màng cánh rồng ở Phase 2.
@export_range(0.0, 1.2, 0.05) var body_cyan_sheen: float = 0.34
## Cường độ đèn hắt khi ngực bùng nổ và khi duy trì Phase 2.
@export_range(0.0, 12.0, 0.2) var burst_light_energy: float = 6.5
@export_range(0.0, 6.0, 0.1) var idle_light_energy: float = 2.2

@export_group("Camera 360")
## Thời gian trượt từ camera Player tới góc cận ngực lúc nạp năng lượng (s).
@export_range(0.2, 1.5, 0.05) var approach_time: float = 0.85
## Thời gian giật lùi ra xa ngay khoảnh khắc ngực nổ (s).
@export_range(0.15, 1.2, 0.05) var pullback_duration: float = 0.52
## Thời gian trượt trả camera về Player khi xong cutscene (s).
@export_range(0.2, 1.8, 0.05) var return_time: float = 0.82
## Tổng góc xoay quanh rồng (360° = trọn một vòng).
@export_range(90.0, 540.0, 15.0) var orbit_degrees: float = 360.0
## Góc khởi điểm chéo trước ngực (độ).
@export_range(-90.0, 90.0, 1.0) var start_angle_deg: float = 24.0
## Khoảng cách & cao độ camera ở góc cận ngực và góc xoay 360°.
@export_range(4.0, 14.0, 0.2) var closeup_distance: float = 7.8
@export_range(1.5, 7.0, 0.1) var closeup_height: float = 2.9
@export_range(7.0, 20.0, 0.2) var orbit_distance: float = 11.4
@export_range(2.0, 9.0, 0.1) var orbit_height_front: float = 4.6
@export_range(2.0, 9.0, 0.1) var orbit_height_rear: float = 3.5
## FOV cận ngực, lúc nổ bung rộng và lúc chốt dáng Hero.
@export_range(25.0, 75.0, 1.0) var closeup_fov: float = 40.0
@export_range(30.0, 80.0, 1.0) var burst_fov: float = 52.0
@export_range(25.0, 70.0, 1.0) var hero_fov: float = 42.0
@export_range(0.0, 0.2, 0.005) var letterbox_ratio: float = 0.08
@export_range(0.0, 1.0, 0.05) var burst_shake_trauma: float = 0.62
