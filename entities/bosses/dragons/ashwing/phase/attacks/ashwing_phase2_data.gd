class_name AshwingPhase2Data
extends Resource
## Thông số toàn bộ chiêu thức nâng cấp Phase 2 của Rồng Gió Ashwing — chỉnh trực tiếp trên Inspector không cần sửa code.

@export_group("Health & Death")
## Máu tối đa khi bước vào Phase 2.
@export_range(1, 50000, 1) var phase2_max_health: int = 6000
## Thời điểm trong clip roar (giây) để đóng băng tư thế đang gầm và bắt đầu hóa đá.
@export_range(0.2, 1.8, 0.05) var p2_death_roar_freeze_time: float = 1.00
## Thời gian hiệu ứng hóa đá lan từ dưới chân lên toàn cơ thể (giây).
@export_range(0.5, 6.0, 0.1) var p2_death_petrify_duration: float = 2.6
## Thời gian giữ góc quay ngắm tượng đá sau khi hóa đá hoàn tất (giây).
@export_range(0.2, 3.0, 0.1) var p2_death_camera_hold: float = 0.85
## Thời gian trượt trả camera về Player khi kết thúc hiệu ứng chết (giây).
@export_range(0.2, 2.0, 0.05) var p2_death_camera_return: float = 0.75
## Khoảng cách camera lùi về phía trước mặt rồng khi quay cảnh hóa đá (m).
@export_range(8.0, 24.0, 0.2) var p2_death_camera_distance: float = 13.8
## Độ lệch ngang camera để lấy trọn sải cánh & đuôi rồng khi gầm hóa đá (m).
@export_range(-12.0, 12.0, 0.2) var p2_death_camera_side: float = 6.0
## Độ cao camera nhìn xuống toàn cảnh rồng hóa đá (m).
@export_range(2.0, 14.0, 0.2) var p2_death_camera_height: float = 5.6
## Mức zoom nhẹ FOV khi đóng băng hóa đá (độ; càng nhỏ góc nhìn càng rộng).
@export_range(0.0, 12.0, 0.5) var p2_death_camera_fov_drop: float = 2.0

@export_group("P2-1 - 4 Merging Tornadoes & 8 Blades")
## Tổng số lốc xoáy triệu hồi ban đầu (có 1 lốc đặt ngay chân Player).
@export_range(2, 8, 2) var p2_tornado_count: int = 4
@export var p2_tornado_track_player_feet: bool = true
@export_range(0.1, 2.0, 0.05) var p2_tornado_warning_time: float = 0.45
## Hệ số kích thước lốc con ban đầu so với Phase 1 (1.2x).
@export_range(0.8, 2.5, 0.05) var p2_tornado_tier1_scale: float = 1.2
## Hệ số phóng to khi ghép đôi thành 2 lốc lớn (1.2x lần 1 => 1.44x so với Phase 1).
@export_range(1.0, 2.0, 0.05) var p2_tornado_tier2_scale_mult: float = 1.2
## Hệ số phóng to khi hợp nhất thành 1 lốc đỉnh (1.2x lần 2 => 1.728x so với Phase 1).
@export_range(1.0, 2.0, 0.05) var p2_tornado_tier3_scale_mult: float = 1.2
@export_range(0.1, 8.0, 0.1) var p2_tornado_stage1_duration: float = 4.0
@export_range(0.1, 6.0, 0.1) var p2_tornado_stage2_duration: float = 2.0
@export_range(0.1, 6.0, 0.1) var p2_tornado_stage3_duration: float = 2.0
## Thời gian 2 lốc trượt lại điểm giữa để hợp thể (s).
@export_range(0.1, 2.5, 0.05) var p2_tornado_merge_duration: float = 0.85
@export_range(0.2, 6.0, 0.1) var p2_tornado_stage1_speed: float = 2.1
@export_range(0.2, 6.0, 0.1) var p2_tornado_stage2_speed: float = 1.6
@export_range(1.5, 10.0, 0.1) var p2_tornado_stage1_pull_radius: float = 3.2
@export_range(0.0, 8.0, 0.1) var p2_tornado_stage1_pull_speed: float = 2.4
@export_range(2.0, 12.0, 0.1) var p2_tornado_stage2_pull_radius: float = 4.5
@export_range(0.0, 10.0, 0.1) var p2_tornado_stage2_pull_speed: float = 3.4
@export_range(2.5, 14.0, 0.1) var p2_tornado_stage3_pull_radius: float = 6.2
@export_range(0.0, 12.0, 0.1) var p2_tornado_stage3_pull_speed: float = 4.4
@export_range(1, 500, 1) var p2_tornado_damage: int = 100
@export_range(0.2, 2.0, 0.05) var p2_tornado_contact_tick: float = 0.65
@export_range(0, 12, 1) var p2_tornado_blade_count: int = 0
## Tốc độ bắn 8 lưỡi gió (> tốc độ chạy 6.0 m/s của Player để buộc né/dash).
@export_range(7.0, 32.0, 0.5) var p2_tornado_blade_speed: float = 16.5
@export_range(1, 500, 1) var p2_tornado_blade_damage: int = 100
@export_range(0.5, 2.0, 0.05) var p2_tornado_blade_scale: float = 1.05

@export_group("P2-2 - 3-Burst Tracking Beam & 10 Ribbon Orbs")
## Hệ số phình to của beam Phase 2 so với beam Phase 1.
@export_range(1.0, 2.0, 0.05) var p2_beam_radius_mult: float = 1.15
@export_range(0.8, 2.5, 0.05) var p2_beam_height_scale: float = 1.25
## Tổng số đợt bắn beam trong một lần dùng chiêu (chỉ đợt cuối tách 10 orb).
@export_range(1, 5, 1) var p2_beam_burst_count: int = 3
## Thời gian giữ tia của các đợt bắn đầu trước khi bắn đợt cuối (s).
@export_range(0.3, 4.0, 0.1) var p2_beam_early_hold_duration: float = 1.5
## Thời gian giữ tia của đợt bắn cuối trước khi tách 10 ribbon orbs (s).
@export_range(0.4, 5.0, 0.1) var p2_beam_hold_duration: float = 2.0
## Tốc độ animation windup của đợt 2 và đợt 3 (nhanh hơn đợt đầu).
@export_range(0.4, 3.0, 0.05) var p2_beam_followup_anticipation_speed: float = 1.35
## Khoảng trễ khóa mục tiêu ở đợt 2 và đợt 3 (s).
@export_range(0.05, 0.8, 0.02) var p2_beam_followup_lock_hold: float = 0.16
@export_range(1, 500, 1) var p2_beam_damage: int = 100
@export_range(4, 12, 1) var p2_split_orb_count: int = 10
@export_range(0.0, 2.0, 0.05) var p2_split_orb_wave_delay: float = 0.40
## Tốc độ bay của orb Phase 2 (nhanh hơn 1.0 m/s so với mức 8.0 ở .tres Phase 1).
@export_range(4.0, 22.0, 0.5) var p2_split_orb_speed: float = 9.0
@export_range(0.5, 12.0, 0.1) var p2_split_orb_duration: float = 7.5
@export_range(0.02, 1.0, 0.02) var p2_split_orb_retarget_interval: float = 0.10
@export_range(40.0, 360.0, 5.0) var p2_split_orb_turn_rate_deg: float = 120.0
@export_range(1, 500, 1) var p2_split_orb_damage: int = 100
## Bán kính vụ nổ nhỏ khi orb Phase 2 hết thời gian tồn tại (m).
@export_range(0.0, 4.5, 0.1) var p2_split_orb_expire_blast_radius: float = 1.8
@export_range(0, 500, 1) var p2_split_orb_expire_damage: int = 100

@export_group("P2-3 - Sky Portal 1.2x, Hex Prison & Sky Pillar")
## Hệ số phóng to bán kính cảnh báo & nổ orb cổng trời Phase 2 (1.2x).
@export_range(1.0, 2.0, 0.05) var p2_portal_radius_mult: float = 1.2
@export_range(0.5, 12.0, 0.2) var p2_portal_rain_duration: float = 5.0
@export_range(0.05, 0.6, 0.01) var p2_portal_orb_interval: float = 0.15
@export_range(0.2, 2.5, 0.05) var p2_portal_orb_flight_time: float = 0.90
@export_range(1, 500, 1) var p2_portal_orb_damage: int = 100
## Số orb ngẫu nhiên sống sót sau khi rơi đất để tạo lồng giam lục giác đều.
@export_range(3, 6, 1) var p2_prison_orb_count: int = 6
@export_range(0.15, 2.0, 0.05) var p2_prison_approach_duration: float = 0.45
@export_range(2.0, 7.0, 0.1) var p2_prison_orbit_radius: float = 3.8
@export_range(0.3, 3.0, 0.05) var p2_prison_orbit_duration: float = 1.05
@export_range(2.0, 7.5, 0.1) var p2_prison_hex_radius: float = 3.8
## Thời gian nối các vách lục giác (Player vẫn thoát được trong lúc này trước khi khóa).
@export_range(0.2, 2.5, 0.05) var p2_prison_link_build_duration: float = 0.85
## Độ trễ từ lúc rồng gầm + hiện Magic Circles tới khi cột beam khổng lồ phóng ra (s).
@export_range(0.2, 3.0, 0.05) var p2_prison_pillar_delay: float = 1.0
@export_range(0.1, 0.6, 0.02) var p2_prison_pillar_pilot_lead: float = 0.25
@export_range(1.5, 6.5, 0.1) var p2_prison_pillar_radius: float = 3.55
@export_range(8.0, 40.0, 0.5) var p2_prison_pillar_height: float = 24.0
@export_range(0.2, 2.0, 0.05) var p2_prison_pillar_active_duration: float = 0.65
@export_range(0.15, 1.5, 0.05) var p2_prison_pillar_shrink_duration: float = 0.45
@export_range(1, 500, 1) var p2_prison_pillar_damage: int = 100

@export_group("P2-4 - Bouncing Wing Laser (3 Wall Hits)")
## Tổng số lần tia laser gió chạm tường (3 lần chạm tường -> 2 lần nảy nhắm lại Player).
@export_range(1, 5, 1) var p2_tri_laser_wall_hits: int = 3
## Số vệt gió bung ra ở lần chạm tường cuối cùng (0 = đã tắt).
@export_range(0, 7, 1) var p2_tri_laser_final_blade_count: int = 0
## Nhịp chớp tụ sáng tại tường trước khi bật hướng thẳng tới vị trí hiện tại của Player (s).
@export_range(0.0, 0.5, 0.02) var p2_tri_laser_bounce_pause: float = 0.12
@export_range(12.0, 65.0, 1.0) var p2_tri_laser_speed: float = 34.0
@export_range(0.18, 1.0, 0.02) var p2_tri_laser_radius: float = 0.34
@export_range(4.0, 18.0, 0.5) var p2_tri_laser_length: float = 11.2
@export_range(1, 500, 1) var p2_tri_laser_damage: int = 100
@export_range(2.0, 9.0, 0.2) var p2_tri_laser_wall_blast_radius: float = 4.6
@export_range(1, 500, 1) var p2_tri_laser_wall_blast_damage: int = 100
@export_range(8.0, 45.0, 1.0) var p2_tri_laser_rebound_spread_deg: float = 22.0

@export_group("P2-5 - Wind Mist & 4 Spirit Weapons")
@export_range(3.0, 12.0, 0.2) var p2_spirit_hover_height: float = 5.8
## Khoảng lùi ra phía sau lan can Bắc ngoài vòng tường đá khi bay phà sương gió (m).
@export_range(0.5, 6.0, 0.2) var p2_spirit_north_offset: float = 2.2
@export_range(0.2, 3.0, 0.05) var p2_spirit_fly_duration: float = 1.05
## Khoảng cách giữa các lần mở vòng cảnh báo trồi lên từng thần khí (s).
@export_range(0.2, 4.0, 0.1) var p2_spirit_spawn_interval: float = 2.0
## Thời gian từ lúc hiện vòng cảnh báo khoét lỗ sương đến khi thần khí trồi lên (s).
@export_range(0.1, 1.5, 0.05) var p2_spirit_warning_time: float = 0.5
@export_range(1.0, 4.5, 0.1) var p2_spirit_emerge_radius: float = 2.2
@export_range(1, 500, 1) var p2_spirit_emerge_damage: int = 100
## Độ lệch giữa các lượt trong một đợt (s).
@export_range(0.15, 2.5, 0.05) var p2_spirit_skill_interval: float = 1.0
@export_range(1, 12, 1) var p2_spirit_round_count: int = 7
@export_range(0.5, 3.0, 0.05) var p2_spirit_weapon_scale: float = 2.0
@export_range(0.15, 1.5, 0.05) var p2_spirit_dissolve_time: float = 0.85
@export_range(0.04, 0.50, 0.01) var p2_spirit_impact_hold: float = 0.17
@export_range(0.10, 1.40, 0.01) var p2_spirit_axe_windup: float = 0.68
@export_range(0.04, 0.35, 0.01) var p2_spirit_axe_strike: float = 0.11
@export_range(0.10, 0.95, 0.01) var p2_spirit_axe_recover: float = 0.52
@export_range(2.5, 9.0, 0.25) var p2_spirit_axe_arc_height: float = 5.0
@export_range(7.0, 30.0, 0.5) var p2_spirit_axe_wave_speed: float = 16.0
@export_range(0.10, 1.40, 0.01) var p2_spirit_sword_windup: float = 0.58
@export_range(0.04, 0.35, 0.01) var p2_spirit_sword_strike: float = 0.11
@export_range(0.10, 0.95, 0.01) var p2_spirit_sword_recover: float = 0.48
@export_range(3.5, 16.0, 0.5) var p2_spirit_sword_arc_width: float = 8.0
@export_range(7.0, 30.0, 0.5) var p2_spirit_sword_wave_speed: float = 16.5
@export_range(0.10, 0.85, 0.01) var p2_spirit_sword_ascend: float = 0.40
@export_range(0.15, 1.50, 0.01) var p2_spirit_sword_warning: float = 0.60
@export_range(0.04, 0.40, 0.01) var p2_spirit_sword_dive: float = 0.15
@export_range(0.10, 0.85, 0.01) var p2_spirit_sword_pull: float = 0.30
@export_range(0.10, 0.85, 0.01) var p2_spirit_sword_reascend: float = 0.35
@export_range(1.2, 5.0, 0.1) var p2_spirit_sword_plunge_radius: float = 2.4
@export_range(0.10, 1.40, 0.01) var p2_spirit_spear_windup: float = 0.60
@export_range(0.10, 0.95, 0.01) var p2_spirit_spear_return: float = 0.55
@export_range(0.6, 4.0, 0.1) var p2_spirit_spear_wall_margin: float = 1.8
@export_range(10.0, 45.0, 0.5) var p2_spirit_spear_speed: float = 24.0
@export_range(1.5, 6.0, 0.1) var p2_spirit_spear_wall_blast_radius: float = 3.2
@export_range(0.10, 1.40, 0.01) var p2_spirit_bow_draw: float = 0.68
@export_range(0.04, 0.35, 0.01) var p2_spirit_bow_release: float = 0.10
@export_range(0.10, 0.95, 0.01) var p2_spirit_bow_recover: float = 0.45
@export_range(0.6, 3.0, 0.05) var p2_spirit_arrow_scale: float = 1.45
@export_range(8.0, 40.0, 0.5) var p2_spirit_arrow_speed: float = 21.0
@export_range(1, 500, 1) var p2_spirit_weapon_damage: int = 100
## Thời điểm khóa hướng track theo Player trong pha windup (0.0 = khóa từ đầu, 0.6 = bám tới 60% windup, 1.0 = bám tới sát lúc bắn).
@export_range(0.0, 1.0, 0.05) var p2_spirit_track_lock_ratio: float = 0.60
## Tốc độ xoay/di chuyển điểm nhắm của thần khí khi đang track Player (rad/s).
@export_range(1.0, 25.0, 0.5) var p2_spirit_track_turn_speed: float = 9.0

@export_group("P2-6 - Tail 360 & Rasenshuriken Dome")
@export_range(15.0, 360.0, 5.0) var p2_tail_joint_max_turn_deg: float = 70.0
@export_range(0.0, 0.25, 0.01) var p2_tail_joint_lag: float = 0.05
@export_range(0.25, 0.95, 0.02) var p2_tail_arc_height: float = 0.56
@export_range(2.0, 35.0, 1.0) var p2_tail_aim_tolerance_deg: float = 10.0
@export_range(0.3, 6.0, 0.1) var p2_tail_aim_wait_max: float = 2.5
@export_range(0.0, 3.0, 0.05) var p2_tail_hold_after_last: float = 0.8
@export_range(0.2, 4.0, 0.05) var p2_tail_return_duration: float = 1.6
@export_range(0.1, 2.0, 0.05) var p2_tail_auto_hold_after: float = 0.45
@export_range(0.1, 2.0, 0.05) var p2_tail_charge_duration: float = 0.65
@export_range(0.15, 3.0, 0.05) var p2_tail_warning_duration: float = 1.0
@export_range(0.3, 6.0, 0.1) var p2_tail_dome_duration: float = 3.0
@export_range(2.0, 8.0, 0.1) var p2_tail_dome_radius: float = 4.6
@export_range(1, 500, 1) var p2_tail_dome_damage: int = 100
@export_range(0.2, 2.0, 0.05) var p2_tail_dome_hit_tick: float = 0.55
@export_range(4.0, 22.0, 0.5) var p2_tail_dome_knockback: float = 13.0
@export_range(1, 6, 1) var p2_tail_first_cast_shots: int = 4
@export_range(0.3, 6.0, 0.1) var p2_tail_first_cast_interval: float = 3.0
@export_range(0.5, 20.0, 0.5) var p2_tail_auto_interval: float = 10.0
## Thời gian nhịp giựt lùi của đuôi sau khi bắn phát Rasenshuriken (s).
@export_range(0.1, 1.0, 0.02) var p2_tail_recoil_duration: float = 0.34
## Góc bẻ ngửa về sau ở chóp đuôi lúc giựt lùi (độ).
@export_range(5.0, 50.0, 1.0) var p2_tail_recoil_angle_deg: float = 24.0
## Độ dịch lùi thân trên đuôi ngược hướng bắn lúc giựt lùi (m).
@export_range(0.1, 2.0, 0.05) var p2_tail_recoil_pullback: float = 0.65
## Góc nón phía trước mặt để cổ & đầu rồng hơi xoay theo Player khi ngắm bằng đuôi (độ).
@export_range(15.0, 120.0, 5.0) var p2_tail_head_track_cone_deg: float = 75.0
## Góc xoay cổ/đầu tối đa về phía Player (độ).
@export_range(0.0, 50.0, 1.0) var p2_tail_head_max_yaw_deg: float = 28.0

@export_group("Phase 2 AI Pacing")
@export_range(0.2, 5.0, 0.1) var p2_slow_walk_duration: float = 1.5
@export_range(0.0, 3.0, 0.1) var p2_idle_pause_duration: float = 0.75
@export_range(0.5, 6.0, 0.1) var p2_slow_walk_speed: float = 2.3
