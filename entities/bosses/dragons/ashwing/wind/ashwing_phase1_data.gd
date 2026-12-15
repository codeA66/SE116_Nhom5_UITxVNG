class_name AshwingPhase1Data
extends Resource
## Thông số AI và toàn bộ 5 đòn tấn công Phase 1 của Rồng Gió Ashwing — chỉnh trực tiếp trên Inspector không cần sửa code.

@export_group("Health")
## Máu tối đa ở Phase 1 trước khi chuyển sang Phase 2 (Cyclone Surge).
@export_range(1, 50000, 1) var phase1_max_health: int = 4000

@export_group("AI & Cooldown")
## Thời gian đi bộ cực chậm tiếp cận Player sau mỗi đòn (s).
@export_range(0.2, 6.0, 0.1) var slow_walk_duration: float = 2.0
## Thời gian đứng im hoàn toàn để Player có nhịp phản công trước đòn kế (s).
@export_range(0.0, 4.0, 0.1) var idle_pause_duration: float = 1.0
## Tốc độ đi bộ chậm ở pha nghỉ 2s đầu (m/s).
@export_range(0.5, 6.0, 0.1) var slow_walk_speed: float = 2.0
## Tốc độ xoay thân mượt về hướng Player ở đầu đòn (rad/s).
@export_range(0.5, 10.0, 0.1) var turn_speed: float = 2.8
## Bán kính đấu trường dùng để rải đòn (m); code tự co lại nếu tường thực tế gần hơn.
@export_range(6.0, 25.0, 0.2) var arena_radius: float = 14.2

@export_group("Cast 1A - Sky Portal Orb Rain")
## Độ cao cổng trời nằm ngang 180° phía trên rồng (m).
@export_range(3.0, 12.0, 0.2) var portal_height: float = 6.8
## Bán kính cổng gió xoay trên không (m).
@export_range(1.0, 6.0, 0.1) var portal_radius: float = 2.6
## Tổng thời gian cổng tiếp tục bắn orb, tính cả sau khi kết thúc animation cast_1 (s).
@export_range(1.0, 12.0, 0.2) var portal_rain_duration: float = 5.0
## Khoảng trễ giữa hai quả orb liên tiếp bắn từ cổng (s).
@export_range(0.05, 0.6, 0.01) var portal_orb_interval: float = 0.15
## Thời gian bay theo quỹ đạo parabol của mỗi orb từ cổng xuống mặt đất (s).
@export_range(0.3, 2.5, 0.05) var portal_orb_flight_time: float = 0.95
## Độ vồng cao thêm ở đỉnh quỹ đạo parabol (m).
@export_range(1.0, 9.0, 0.2) var portal_orb_arc_height: float = 4.6
@export_range(1, 500, 1) var portal_orb_damage: int = 100
## Bán kính vòng cảnh báo trắng rỗng lõi và vùng nổ sát thương khi orb chạm đất (m).
@export_range(0.8, 5.0, 0.1) var portal_orb_blast_radius: float = 2.0
@export_range(0.0, 20.0, 0.5) var portal_orb_knockback: float = 7.0
## Cứ mỗi N quả orb có 1 quả đón nhẹ hướng Player đang chạy (0 = ngẫu nhiên hoàn toàn).
@export_range(0, 15, 1) var portal_lead_every_n: int = 4
@export_range(0.0, 1.5, 0.05) var portal_lead_time: float = 0.45
## Đệm tối thiểu quanh lõi hitbox rồng (nhỏ = orb rơi áp sát ngay cạnh rồng, đứng sát vẫn dính đòn).
@export_range(0.0, 1.2, 0.05) var portal_body_padding: float = 0.15

@export_group("Cast 1B - 15 Tornado Eruptions")
@export_range(1, 20, 1) var tornado_count: int = 15
## Luôn đảm bảo 1 trong các lốc xoáy mọc ngay dưới chân Player.
@export var tornado_track_player_feet: bool = true
## Thời gian từ lúc hiện vòng cảnh báo đến khi cột lốc xoáy trồi lên (s).
@export_range(0.1, 2.0, 0.05) var tornado_warning_time: float = 0.40
## Độ lệch nhịp giữa từng cột lốc lúc trồi lên để nhìn sinh động (s).
@export_range(0.0, 0.25, 0.01) var tornado_stagger: float = 0.05
## Thời gian cột lốc tồn tại và tiếp tục gây sát thương nếu chạm (s).
@export_range(0.5, 6.0, 0.1) var tornado_duration: float = 2.0
@export_range(0.6, 4.0, 0.05) var tornado_radius: float = 1.38
@export_range(2.5, 12.0, 0.2) var tornado_height: float = 6.6
@export_range(1.5, 8.0, 0.2) var tornado_min_spacing: float = 2.95
@export_range(1, 500, 1) var tornado_damage: int = 100
@export_range(0.2, 2.0, 0.05) var tornado_contact_tick: float = 0.65
@export_range(0.0, 5.0, 0.1) var tornado_pull_radius: float = 2.6
@export_range(0.0, 8.0, 0.2) var tornado_pull_speed: float = 2.2

@export_group("Bite - Spiral Charge & Wind Cone")
## Tốc độ animation ở pha ngẩng đầu chuẩn bị (< 1.0 để kéo dài anticipation).
@export_range(0.15, 1.5, 0.02) var bite_anticipation_speed: float = 0.38
## Nhịp dừng trên đỉnh trước khi ngoạm xuống đất (s).
@export_range(0.0, 1.0, 0.02) var bite_peak_hold: float = 0.20
## Tốc độ pha ngoạm mạnh xuống mặt đất.
@export_range(0.5, 3.0, 0.05) var bite_snap_speed: float = 1.45
## Bán kính cố định của quả cầu gió nhỏ xoáy vào trong trước miệng (không phình to).
@export_range(0.2, 1.2, 0.02) var bite_charge_orb_radius: float = 0.48
@export_range(0.0, 15.0, 0.5) var bite_charge_pull_radius: float = 8.5
@export_range(0.0, 6.0, 0.2) var bite_charge_pull_speed: float = 1.6
## Tổng góc mở của sóng gió hình nón phía trước mặt (độ).
@export_range(20.0, 140.0, 2.0) var bite_cone_angle_deg: float = 60.0
## Trần tầm tối đa (sóng thực tế lan rộng tới tận tường đấu trường).
@export_range(8.0, 55.0, 0.5) var bite_cone_range: float = 42.0
## Tốc độ lan của vành sóng gió nón (m/s).
@export_range(6.0, 40.0, 0.5) var bite_cone_wave_speed: float = 21.0
@export_range(0.8, 5.0, 0.1) var bite_cone_band_thickness: float = 2.2
@export_range(1, 500, 1) var bite_cone_damage: int = 100
@export_range(0.0, 20.0, 0.5) var bite_cone_knockback: float = 9.0
## Thời gian vết gió hằn trên sàn tồn tại và làm chậm Player (s).
@export_range(0.5, 6.0, 0.1) var bite_cone_scar_duration: float = 2.4
## Hệ số tốc độ di chuyển còn lại của Player khi giẫm lên vết gió trên sàn (1.0 = không làm chậm).
@export_range(0.35, 1.0, 0.02) var bite_cone_scar_slow_factor: float = 0.68

@export_group("Attack 4 - Wind Beam & 8 Split Orbs")
## Tốc độ pha ngẩng đầu chậm khi ngắm theo Player (< 1.0, không sửa clip attack_4 gốc của Phase 2).
@export_range(0.2, 1.5, 0.02) var beam_anticipation_speed: float = 0.60
## Khoảng trễ sau khi khóa mục tiêu rồi mới bắn beam thẳng (s).
@export_range(0.05, 1.0, 0.02) var beam_lock_hold: float = 0.30
## Thời gian giữ tia beam khổng lồ chạm tường trước khi tách thành 8 cục đuổi (s).
@export_range(0.4, 5.0, 0.1) var beam_hold_duration: float = 2.0
## Tốc độ vươn dài của beam từ miệng tới tường đối diện (m/s).
@export_range(20.0, 160.0, 2.0) var beam_speed: float = 92.0
## Độ dày/bán kính ngang beam khổng lồ chạm tường.
@export_range(0.4, 3.5, 0.05) var beam_radius: float = 1.75
## Hệ số chiều cao dọc của beam để dù căn giữa miệng rồng vẫn quét trúng Player đứng dưới đất.
@export_range(0.8, 2.2, 0.05) var beam_height_scale: float = 1.25
@export_range(2.0, 24.0, 0.2) var beam_length: float = 6.5
@export_range(8.0, 55.0, 0.5) var beam_max_distance: float = 44.0
@export_range(1, 500, 1) var beam_damage: int = 100
@export_range(2, 12, 1) var split_orb_count: int = 8
## Khoảng trễ giữa đợt 4 orb đầu và đợt 4 orb sau bung ra từ tường (s).
@export_range(0.0, 2.0, 0.05) var split_orb_wave_delay: float = 0.45
## Tốc độ bay của các cục gió trắng tách ra từ tường (m/s).
@export_range(3.0, 20.0, 0.5) var split_orb_speed: float = 7.5
@export_range(0.5, 10.0, 0.1) var split_orb_duration: float = 6.0
## Chu kỳ cập nhật vị trí mới của Player để orb đổi hướng đuổi (s).
@export_range(0.02, 1.0, 0.02) var split_orb_retarget_interval: float = 0.10
@export_range(40.0, 360.0, 5.0) var split_orb_turn_rate_deg: float = 105.0
## Biên độ lượn xoáy ngang lớn để 4 orb bay vòng cong rõ rệt.
@export_range(0.0, 6.0, 0.05) var split_orb_spiral_amp: float = 3.25
@export_range(1.0, 12.0, 0.2) var split_orb_spiral_freq: float = 4.2
@export_range(0.15, 1.2, 0.02) var split_orb_radius: float = 0.28
@export_range(1, 500, 1) var split_orb_damage: int = 100

@export_group("Attack 3 - Edge Retreat & Wing Wind Bolt")
## Bán kính mục tiêu từ tâm sân rồng sẽ lùi ra trước khi quét cánh bắn tia gió (m).
@export_range(5.0, 14.0, 0.2) var wing_retreat_target_radius: float = 9.8
@export_range(2.0, 10.0, 0.2) var wing_retreat_speed: float = 5.2
@export_range(0.5, 5.0, 0.1) var wing_retreat_timeout: float = 2.4
## Tốc độ kéo cánh về sau nạp gió trắng (< 1.0 để kéo dài anticipation).
@export_range(0.2, 1.5, 0.02) var wing_charge_speed: float = 0.56
@export_range(0.5, 2.5, 0.05) var wing_thrust_speed: float = 1.25
## Tốc độ tia laser gió mảnh bắn ra từ cánh về phía trước (m/s).
@export_range(10.0, 65.0, 1.0) var wing_bolt_speed: float = 32.0
@export_range(0.2, 1.5, 0.02) var wing_bolt_radius: float = 0.36
@export_range(4.0, 18.0, 0.5) var wing_bolt_length: float = 10.5
@export_range(1, 500, 1) var wing_bolt_damage: int = 100
## Bán kính vụ nổ gió lớn khi tia chạm tường lan can (m).
@export_range(2.0, 10.0, 0.2) var wing_wall_blast_radius: float = 5.0
@export_range(1, 500, 1) var wing_wall_blast_damage: int = 100
@export_range(0.0, 22.0, 0.5) var wing_wall_blast_knockback: float = 11.0
## Số lưỡi gió lớn lướt mặt đất dội ngược từ tâm vụ nổ tường (0 = đã tắt).
@export_range(0, 7, 1) var wing_rebound_blade_count: int = 0
@export_range(10.0, 60.0, 2.0) var wing_rebound_spread_deg: float = 28.0
@export_range(6.0, 30.0, 0.5) var wing_rebound_speed: float = 15.5
@export_range(8.0, 55.0, 0.5) var wing_rebound_range: float = 44.0
@export_range(1, 500, 1) var wing_rebound_damage: int = 100
