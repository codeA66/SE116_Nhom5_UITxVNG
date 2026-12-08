class_name WindBeastSkill
extends EnemySkillData
## Dữ liệu chiêu thức đầy đủ cho các Mini-Boss Gió (Tê Giác & Gấu) — toàn bộ thời gian anticipation, tốc độ,
## sát thương, tầm đánh và tham số VFX đều chỉnh trực tiếp được trong Inspector (.tres).

@export_group("Hiển thị Menu O")
@export var title: String = "Chiêu thức gió"

@export_group("Anticipation & Nhịp đòn")
## Thời gian gồng báo trước (hiện vùng cảnh báo dưới đất + sáng bộ phận gió trên người boss).
@export_range(0.15, 2.5, 0.05) var anticipation_time: float = 0.75
## Tỷ lệ thời gian đầu anticipation boss vẫn xoay bám hướng player; phần còn lại khóa cứng hướng để người chơi né công bằng.
@export_range(0.0, 1.0, 0.05) var track_ratio: float = 0.6
## Thời gian thi triển chính (lao / bung sóng / nhảy).
@export_range(0.1, 3.0, 0.05) var active_time: float = 0.75
## Thời gian hồi chiêu đứng yên sau đòn để tạo cửa sổ phản công rõ ràng.
@export_range(0.1, 2.5, 0.05) var recover_time: float = 0.55
## Thời gian choáng thưởng cho người chơi khi boss đâm tường hoặc hở sườn sau đại chiêu.
@export_range(0.2, 4.0, 0.1) var stun_duration: float = 1.75
## Giảm thời gian gồng cảnh báo sau mỗi lần dùng đòn (giây). 0 = không giảm.
@export_range(0.0, 1.0, 0.05) var anticipation_reduction_per_charge: float = 0.0
## Ngưỡng thời gian gồng cảnh báo tối thiểu sau khi đã giảm hết mức (giây).
@export_range(0.15, 2.0, 0.05) var anticipation_min_time: float = 0.6
## Vận tốc bật lùi nhẹ khi húc trúng tường / vật cản (m/s).
@export_range(0.0, 18.0, 0.2) var wall_bounce_speed: float = 6.8
## Thời gian chờ thêm sau khi chạy xong animation Get_Hit khi đập tường (giây).
@export_range(0.0, 3.0, 0.05) var wall_hit_extra_wait: float = 0.5
## Thời gian gồng báo trước cho các đòn bồi tiếp theo (như lần cào 2). 0 = không chờ.
@export_range(0.0, 2.0, 0.05) var followup_anticipation_time: float = 0.0
@export var anticipation_animation: StringName = &""
@export var recover_animation: StringName = &""

@export_group("Chuyển động & Vùng đánh")
@export_range(0.0, 32.0, 0.5) var move_speed: float = 15.0
@export_range(0.0, 30.0, 0.5) var move_distance: float = 12.0
@export_range(0.0, 8.0, 0.1) var leap_height: float = 3.0
@export_range(1.0, 16.0, 0.25) var area_radius: float = 5.5
@export_range(0.8, 8.0, 0.1) var lane_width: float = 2.8
@export_range(20.0, 360.0, 5.0) var arc_degrees: float = 105.0
@export_range(0.0, 25.0, 0.5) var push_force: float = 10.0

@export_group("Sóng gió & VFX")
@export_range(0, 12, 1) var wave_count: int = 1
@export_range(0.0, 1.5, 0.05) var wave_interval: float = 0.24
@export_range(2.0, 36.0, 0.5) var wave_speed: float = 16.0
@export_range(0.6, 8.0, 0.1) var wave_width: float = 3.2
@export_range(2.0, 30.0, 0.5) var wave_range: float = 14.0
@export_range(0.4, 3.0, 0.05) var wave_height: float = 1.15
@export_range(0.3, 3.0, 0.05) var ring_thickness: float = 0.95
@export_range(0.0, 1.0, 0.02) var camera_trauma: float = 0.26
@export var vfx_color_primary: Color = Color(0.14, 0.94, 0.90, 1.0)
@export var vfx_color_secondary: Color = Color(0.88, 1.0, 0.98, 1.0)
