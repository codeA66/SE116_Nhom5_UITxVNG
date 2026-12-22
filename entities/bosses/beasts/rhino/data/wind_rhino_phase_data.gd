class_name WindRhinoPhaseData
extends Resource
## Cấu hình thông số từng pha chiến đấu của Phong Tê Cổ Đại (Zephyhorn).
## Mọi chỉ số thời gian, tốc độ, phá/tua cột và bảng màu VFX đều chỉnh trực tiếp trong Inspector (.tres).

@export_group("Ngưỡng pha")
@export_range(1, 5, 1) var phase_number: int = 1
## Kích hoạt pha này khi máu hiện tại của boss <= ngưỡng này.
@export var enter_hp_threshold: int = 3000

@export_group("Nhịp đòn húc & Stun")
@export_range(0.2, 2.5, 0.02) var anticipation_time: float = 1.0
@export_range(0.0, 0.5, 0.01) var anticipation_reduction_per_charge: float = 0.1
@export_range(0.15, 2.0, 0.02) var anticipation_min_time: float = 0.6
@export_range(5.0, 36.0, 0.5) var move_speed: float = 17.0
@export_range(0.0, 3.0, 0.05) var wall_hit_extra_wait: float = 0.5
@export_range(0.5, 2.5, 0.05) var stun_anim_speed: float = 1.0
@export_range(0.2, 6.0, 0.05) var rest_walk_duration: float = 2.0

@export_group("Cơ chế cột đấu trường")
@export var can_break_pillars: bool = false
@export var rewind_pillars_on_enter: bool = false
@export_range(0.3, 2.5, 0.05) var rewind_duration: float = 0.85

@export_group("Gầm chuyển pha (đẩy lùi xa)")
@export_range(5.0, 45.0, 0.5) var roar_push_speed: float = 24.0
@export_range(4.0, 40.0, 0.5) var roar_push_radius: float = 26.0
@export_range(0.0, 1.5, 0.05) var roar_windup_delay: float = 0.20

@export_group("Bảng màu VFX & Cơ thể")
@export var telegraph_primary: Color = Color(0.12, 0.92, 0.92, 1.0)
@export var telegraph_secondary: Color = Color(0.88, 1.0, 0.99, 1.0)
@export var vfx_primary: Color = Color(0.14, 0.94, 0.96, 1.0)
@export var vfx_core: Color = Color(0.96, 1.0, 1.0, 1.0)
@export var body_glow_color: Color = Color(0.16, 0.96, 0.94, 1.0)
@export var pennant_base_color: Color = Color(0.84, 0.99, 0.98, 1.0)
@export var pennant_glow_color: Color = Color(0.18, 0.92, 0.90, 1.0)
