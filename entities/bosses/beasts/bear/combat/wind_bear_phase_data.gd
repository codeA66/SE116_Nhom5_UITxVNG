class_name WindBearPhaseData
extends Resource
## Cấu hình thông số từng pha chiến đấu của Vân Hùng Linh Thủ (Fujinclaw).
## Toàn bộ ngưỡng máu, danh sách chiêu, nâng cấp đòn và lực gầm đẩy lùi chỉnh trực tiếp trong .tres.

@export_group("Ngưỡng pha & Danh sách chiêu")
@export_range(1, 5, 1) var phase_number: int = 1
@export var enter_hp_threshold: int = 3600
## Chỉ các chiêu trong danh sách này mới được AI chọn trong pha hiện tại.
@export var allowed_skill_ids: Array[StringName] = []
## Chiêu ưu tiên tung ngay sau khi gầm chuyển pha (để trống = chọn ngẫu nhiên hợp lệ).
@export var opener_skill_id: StringName = &""

@export_group("Chưởng gió móng vuốt (GaleSwipe)")
@export_range(1, 8, 1) var gale_swipe_count: int = 2
@export_range(2.0, 10.0, 0.1) var gale_wave_width: float = 4.0
@export_range(6.0, 30.0, 0.5) var gale_wave_range: float = 14.5

@export_group("Nhảy mây giáng thế (CloudSlam)")
@export_range(1, 6, 1) var cloud_slam_leaps: int = 1
@export_range(0.25, 1.5, 0.05) var cloud_slam_chain_anticipation: float = 0.52

@export_group("Gầm bão Fujin (FujinRoar)")
@export var fujin_roar_full_arena: bool = false
@export_range(3.0, 20.0, 0.5) var fujin_roar_wave_speed: float = 10.5
@export var fujin_roar_wait_for_wall: bool = false
@export_range(0.0, 2.0, 0.05) var fujin_roar_wall_pause: float = 0.35

@export_group("Gầm chuyển pha (không zoom, đẩy lùi xa)")
@export_range(5.0, 45.0, 0.5) var roar_push_speed: float = 24.0
@export_range(4.0, 40.0, 0.5) var roar_push_radius: float = 28.0
@export_range(0.0, 1.5, 0.05) var phase_fujin_glow: float = 0.0
