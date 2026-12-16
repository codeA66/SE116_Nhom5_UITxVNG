class_name ElephantDashSlashData
extends Resource
## Cấu hình riêng cho chiêu Lướt nhanh · Tụ lực vòi · Quật after-slash dung nham 4 lần của Voi Chiến Phase 2.

@export_group("Combo")
@export_range(1, 8, 1) var slash_count: int = 4
@export_range(0.02, 0.6, 0.01) var between_slash_pause: float = 0.14
@export_range(0.05, 1.0, 0.02) var end_recovery_time: float = 0.34

@export_group("Dash")
@export_range(6.0, 34.0, 0.5) var dash_speed: float = 16.5
@export_range(15.0, 120.0, 1.0) var dash_accel: float = 58.0
@export_range(15.0, 120.0, 1.0) var dash_brake_decel: float = 42.0
@export_range(0.25, 2.0, 0.02) var max_dash_time: float = 0.72
@export_range(0.04, 0.5, 0.01) var min_dash_time: float = 0.14
@export_range(2.0, 8.0, 0.1) var slash_trigger_distance: float = 4.3
@export_range(0.8, 3.0, 0.05) var dash_anim_speed: float = 1.65
## Bật để lại vệt dung nham vàng-cam trên đường lướt; tắt nếu muốn arena sạch hơn.
@export var leave_lava_trail: bool = true
@export_range(0.35, 3.0, 0.05) var trail_spacing: float = 0.90

@export_group("Trunk Charge & Glint")
@export_range(0.14, 1.0, 0.01) var charge_hold_duration: float = 0.36
@export_range(0.05, 0.4, 0.01) var glint_lead_time: float = 0.13
@export_range(0.0, 2.0, 0.01) var even_hold_frame: float = 0.62
@export_range(0.0, 2.0, 0.01) var odd_hold_frame: float = 1.02
@export_range(0.1, 2.08, 0.01) var even_whip_end_frame: float = 0.94
@export_range(0.1, 2.08, 0.01) var odd_whip_end_frame: float = 1.35
@export_range(0.8, 3.5, 0.05) var slash_anim_speed: float = 1.85

@export_group("After-Slash Hitbox & VFX")
@export_range(1, 1000, 1) var slash_damage: int = 100
@export_range(0.0, 20.0, 0.5) var slash_knockback: float = 8.0
@export_range(2.5, 10.0, 0.1) var slash_reach: float = 5.4
@export_range(90.0, 220.0, 5.0) var slash_arc_degrees: float = 165.0
@export_range(0.0, 25.0, 1.0) var slash_tilt_degrees: float = 11.0
@export var slash_hitbox_size: Vector3 = Vector3(6.4, 2.3, 4.9)
@export var slash_hitbox_offset: Vector3 = Vector3(0.0, 1.15, 2.85)
@export_range(0.06, 0.4, 0.01) var slash_active_duration: float = 0.16
@export_range(0.15, 1.0, 0.02) var after_slash_duration: float = 0.42
@export_range(0.0, 1.0, 0.02) var screen_shake: float = 0.28

@export_group("Trunk Energy & Telegraph")
@export_range(0.0, 1.2, 0.02) var initial_charge_duration: float = 0.45
@export_range(0.0, 0.6, 0.01) var followup_implode_duration: float = 0.18
@export_range(0.15, 0.65, 0.02) var implode_snap_fraction: float = 0.38
@export_range(1.5, 6.5, 0.1) var glint_scale: float = 3.8
@export_range(0.5, 4.0, 0.1) var pre_whip_flash_boost: float = 1.85
@export var show_ground_telegraph: bool = true
@export_range(0.15, 1.0, 0.05) var ground_telegraph_opacity: float = 0.78
