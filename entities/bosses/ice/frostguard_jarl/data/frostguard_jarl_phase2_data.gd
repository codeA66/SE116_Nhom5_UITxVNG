class_name FrostguardJarlPhase2Data
extends Resource
## Toàn bộ thông số cân bằng thanh máu Phase 2, cutscene biến hình Simulation/Flexing + camera xoay 360°
## và hiệu ứng chớp nổ băng đổi giáp tức thì kèm sóng âm uy lực của Frostguard Jarl.

@export_group("Phase 2 Health")
## Thanh máu riêng của Phase 2 sau khi cạn thanh máu Phase 1 và hoàn tất chớp nổ biến hình giáp băng.
@export_range(1, 50000, 1) var phase2_max_health: int = 6000

@export_group("Phase 2 Transform Cutscene")
## Tốc độ phát clip Simulation/Flexing (gốc 4.30s) trong lúc camera xoay 360 độ quanh gấu.
@export_range(0.3, 2.0, 0.05) var flex_anim_speed: float = 1.0
## Mốc giây trong clip Simulation/Flexing đúng đỉnh gồng cơ Most-Muscular để kích chớp nổ đổi 100% giáp băng tức thì (s).
@export_range(0.4, 3.8, 0.02) var transform_burst_clip_time: float = 2.50
## Thời gian giữ dáng cuối sau khi hoàn tất xoay 360 độ để khoe giáp băng trước khi trả camera Player (s).
@export_range(0.1, 2.5, 0.05) var hero_hold_duration: float = 0.65
## Thời gian khựng hình cực ngắn (micro-hitstop) đúng khoảnh khắc chớp nổ băng đổi giáp (s, 0 = tắt).
@export_range(0.0, 0.16, 0.01) var burst_hitstop_duration: float = 0.05
## Cường độ rung màn hình khi chớp nổ băng & sóng âm bùng phát (0..1).
@export_range(0.0, 1.0, 0.02) var burst_screen_shake: float = 0.92
## Độ giật mở góc nhìn camera (độ FOV) khi sóng âm đẩy ngược ống kính ở khoảnh khắc nổ băng.
@export_range(0.0, 14.0, 0.25) var burst_fov_kick_deg: float = 7.5

@export_group("Phase 2 Orbit Camera")
## Thời gian lướt từ camera Player vào góc cận gấu ở đầu cutscene (s).
@export_range(0.15, 2.0, 0.05) var approach_duration: float = 0.85
## Thời gian lướt êm trả camera về góc nhìn Player sau khi biến hình xong (s).
@export_range(0.15, 2.0, 0.05) var return_duration: float = 0.85
## Tổng góc camera xoay vòng quanh Jarl trong lúc gấu gồng cơ (mặc định tròn 360 độ).
@export_range(90.0, 720.0, 5.0) var orbit_degrees: float = 360.0
## Khoảng cách camera cận lúc gấu nâng tay tụ khí lạnh trước khi nổ băng (m).
@export_range(3.5, 12.0, 0.1) var closeup_distance: float = 6.2
## Khoảng cách camera khi kéo lùi sau chớp nổ để xoay ngắm trọn giáp băng, sừng & vòng hào quang (m).
@export_range(4.5, 16.0, 0.1) var orbit_distance: float = 8.4
## Khoảng lùi cộng thêm khi camera lia vòng qua phía sau lưng (180 độ) để thấy trọn sống lưng tinh thể & vòng hào quang (m).
@export_range(0.0, 6.0, 0.1) var orbit_rear_extra_distance: float = 1.6
## Độ cao camera ở góc cận ban đầu (m).
@export_range(0.8, 5.0, 0.05) var closeup_height: float = 2.25
## Độ cao camera khi xoay qua mặt trước (m).
@export_range(1.0, 6.0, 0.05) var orbit_height_front: float = 2.55
## Độ cao camera khi xoay vòng sau lưng (m).
@export_range(1.2, 7.0, 0.05) var orbit_height_rear: float = 2.95
## Độ cao tâm nhìn trên thân Jarl (m).
@export_range(1.0, 4.0, 0.05) var look_height: float = 2.30
## FOV góc cận tụ lực (độ).
@export_range(26.0, 65.0, 0.5) var closeup_fov: float = 42.0
## FOV góc xoay 360 độ sau chớp nổ (độ).
@export_range(30.0, 72.0, 0.5) var orbit_fov: float = 48.0
## Tỷ lệ dải đen điện ảnh trên/dưới màn hình (0 = tắt).
@export_range(0.0, 0.16, 0.005) var letterbox_ratio: float = 0.09

@export_group("Phase 2 Flash Burst & Sonic Wave")
## Bán kính sóng âm băng tỏa sát mặt sân đấu trường ở khoảnh khắc nổ biến hình (m).
@export_range(6.0, 40.0, 0.5) var sonic_wave_radius: float = 22.0
## Bán kính quả cầu áp suất sóng âm/băng bùng nở từ ngực gấu (m).
@export_range(4.0, 30.0, 0.5) var sonic_dome_radius: float = 15.5
## Thời gian sóng âm và quả cầu băng lan tỏa hết bán kính (s).
@export_range(0.25, 2.0, 0.02) var sonic_wave_duration: float = 0.72
## Số mảnh vỏ thép cũ & tinh thể băng văng tỏa lúc đổi giáp tức thì.
@export_range(8, 80, 2) var burst_shard_count: int = 44
## Số hạt sao băng 4 cánh lấp lánh tung ra quanh thân gấu ở pha nổ.
@export_range(8, 72, 2) var burst_sparkle_count: int = 36
## Tốc độ xoay chậm huyền ảo của vòng hào quang băng sau lưng gấu ở Phase 2 (độ/s).
@export_range(-180.0, 180.0, 2.0) var halo_spin_speed_deg: float = 28.0
## Cường độ hạt lấp lánh trên toàn bộ lớp giáp băng 100% ở Phase 2.
@export_range(0.2, 3.5, 0.05) var ice_armor_sparkle_strength: float = 1.85
## Độ phát sáng tự nhiên của lớp giáp băng 100% ở Phase 2.
@export_range(0.1, 2.0, 0.02) var ice_armor_emission_strength: float = 0.68

@export_group("Phase 2 Cutscene Polish")
## Mức dìm sáng hậu cảnh & đấu trường trong nhịp nén lực trước cú nổ (0 = tắt).
@export_range(0.0, 0.75, 0.02) var charge_dim_strength: float = 0.36
## Cường độ viền tối lạnh (vignette) ép sát khung hình trước khoảnh khắc chớp nổ (0 = tắt).
@export_range(0.0, 1.0, 0.02) var charge_vignette_strength: float = 0.55
## Độ chớp sáng toàn màn hình cực ngắn (~0.12s) đúng lúc chớp nổ đổi giáp (0 = tắt).
@export_range(0.0, 1.0, 0.02) var burst_flash_alpha: float = 0.56
## Khoảng thời gian 2 vệt sao mắt vàng hổ phách lóe trước mốc nổ 2.50s (s, 0 = tắt).
@export_range(0.0, 0.5, 0.01) var eye_flare_lead_time: float = 0.14
## Số mảnh vỏ giáp thép Phase 1 vỡ văng ra lẫn với tinh thể băng ở khoảnh khắc nổ.
@export_range(0, 60, 2) var steel_debris_count: int = 24

@export_group("Phase 2 Arena & Presence")
## Thời gian đấu trường chuyển sang bão tuyết & cực quang lam cobalt sau cú nổ (s).
@export_range(0.05, 4.0, 0.05) var arena_frost_transition_sec: float = 0.95
## Thời gian đấu trường dịu êm trở lại khí quyển Phase 1 khi Boss chết hoặc reset (s).
@export_range(0.05, 4.0, 0.05) var arena_calm_restore_sec: float = 1.60
## Mật độ hạt bão tuyết xéo thổi qua đấu trường ở Phase 2 (0 = tắt).
@export_range(0, 240, 4) var blizzard_particle_count: int = 120
## Bán kính vòng cổ tự băng mờ trượt dưới chân Jarl ở Phase 2 (m).
@export_range(0.8, 6.0, 0.05) var ground_aura_radius: float = 2.45
## Quãng di chuyển để thả 1 vệt bước chân đóng băng trong Phase 2 (m).
@export_range(0.4, 4.0, 0.05) var footstep_trail_spacing: float = 1.35
## Thời gian tồn tại của mỗi vệt bước chân băng trước khi tan (s).
@export_range(0.2, 3.5, 0.05) var footstep_trail_lifetime: float = 1.15
## Hệ số tăng tốc xoay vòng hào quang khi Jarl gồng / ra chiêu ở Phase 2.
@export_range(1.0, 8.0, 0.1) var reactive_halo_boost_mult: float = 3.6

@export_group("Phase 2 Rest & Blink Dodge")
## Thời gian nghỉ di chuyển áp sát Player giữa các đòn tấn công ở Phase 2 (s).
@export_range(0.5, 8.0, 0.1) var rest_duration: float = 3.0
## Tốc độ di chuyển áp sát Player trong pha nghỉ Phase 2 (m/s).
@export_range(2.0, 14.0, 0.2) var rest_run_speed: float = 5.4
## Khoảng cách dừng trước mặt Player trong pha nghỉ Phase 2 (m).
@export_range(1.5, 8.0, 0.1) var rest_stop_distance: float = 3.4
## Tốc độ xoay người theo Player trong pha nghỉ Phase 2 (rad/s).
@export_range(1.0, 14.0, 0.2) var rest_turn_speed: float = 5.6
## Tỉ lệ chủ động dùng Dodge_Left/Dodge_Right né mũi tên đang bay tới trong pha nghỉ Phase 2 (0..1; mặc định 40%).
@export_range(0.0, 1.0, 0.05) var arrow_dodge_chance: float = 0.40
## Bán kính phát hiện mũi tên đang lao tới để bật né kịp thời trước khi chạm người (m).
@export_range(2.0, 16.0, 0.25) var arrow_detect_radius: float = 6.5
## Nửa bề rộng hành lang đe dọa quanh thân gấu để xác định mũi tên đang nhắm trúng gấu (m).
@export_range(0.6, 4.0, 0.05) var arrow_threat_half_width: float = 1.65
## Tổng sát thương đánh thường / chiêu thức trong 3s nghỉ đủ kích hoạt Dodge_Backwards (mặc định vừa đủ 3).
@export_range(1, 3000, 1) var damage_dodge_threshold: int = 300
## Quãng trượt ngang khi dùng Dodge_Left / Dodge_Right (m).
@export_range(1.0, 8.0, 0.1) var dodge_side_distance: float = 3.3
## Quãng trượt lùi khi dùng Dodge_Backwards (m).
@export_range(1.0, 9.0, 0.1) var dodge_back_distance: float = 4.2
## Thời lượng pha bước né (Dodge_Left / Dodge_Right / Dodge_Backwards) trước khi bắt đầu tan vỡ băng (s).
@export_range(0.18, 0.9, 0.02) var dodge_step_duration: float = 0.36
## Thời gian quét cắt tan băng từ đỉnh sừng xuống bàn chân (s).
@export_range(0.14, 0.9, 0.02) var dissolve_duration: float = 0.40
## Thời gian tàng hình chờ trước khi mở ấn cổ tự ở vị trí mới (s).
@export_range(0.05, 1.0, 0.02) var vanish_pause_duration: float = 0.22
## Thời gian mở Ấn cổ tự Bắc Âu 8 cánh báo hiệu trước khi thân gấu bắt đầu tái kết tinh (s).
@export_range(0.05, 0.8, 0.02) var seal_telegraph_duration: float = 0.20
## Thời gian thân gấu tái kết tinh ngược từ ấn cổ tự lên đỉnh sừng (s).
@export_range(0.14, 0.9, 0.02) var reform_duration: float = 0.40
## Bán kính vòng tròn tối thiểu quanh Player khi chọn điểm xuất hiện tái kết tinh (m).
@export_range(3.0, 18.0, 0.25) var blink_circle_radius_min: float = 6.8
## Bán kính vòng tròn tối đa quanh Player khi chọn điểm xuất hiện tái kết tinh (m).
@export_range(3.5, 22.0, 0.25) var blink_circle_radius_max: float = 9.4
## Bán kính Ấn cổ tự 8 cánh tại điểm xuất hiện (m).
@export_range(1.5, 6.0, 0.1) var blink_seal_radius: float = 3.25
## Thời gian tồn tại của dư ảnh pha lê băng (Frozen Crystal Afterimage) lúc né (s).
@export_range(0.12, 1.2, 0.02) var afterimage_fade_duration: float = 0.44
## Tổng số mảnh băng sapphire văng ra trải đều 5 tầng từ đầu tới chân lúc tan vỡ.
@export_range(10, 90, 2) var dissolve_shard_count: int = 40
## Số mảnh băng xoáy hút tụ vào thân gấu trong pha tái kết tinh.
@export_range(8, 42, 2) var reform_shard_count: int = 22
## Cường độ rung màn hình nhẹ khi Jarl chốt khối tái kết tinh (0..0.6).
@export_range(0.0, 0.6, 0.02) var reform_screen_shake: float = 0.18

@export_group("Phase 2 Giant Arc Slash (1H)")
## Bán kính vòng tròn tối thiểu quanh Player khi dịch chuyển vào đòn 1H Đại Kiếm Chém Ngang (đủ khoảng trống cho pha lướt áp sát, m).
@export_range(3.0, 16.0, 0.2) var arc_blink_radius_min: float = 8.0
## Bán kính vòng tròn tối đa quanh Player khi dịch chuyển vào đòn 1H Đại Kiếm Chém Ngang (m).
@export_range(3.5, 18.0, 0.2) var arc_blink_radius_max: float = 10.4
## 3 bậc phóng to chiều dài lưỡi kiếm ứng với 3 lần nháy sáng tụ lực (cán cầm luôn giữ 1.0x vừa tay gấu).
@export var arc_stage_scales: Vector3 = Vector3(1.55, 2.38, 3.45)
## Khoảng thời gian giữa mỗi đợt nháy sáng tăng kích thước lưỡi kiếm (s).
@export_range(0.18, 1.2, 0.02) var arc_stage_interval: float = 0.44
## Thời gian giữ im hoàn toàn sau khi thanh kiếm đạt kích thước tối đa trước khi bắt đầu lướt (s).
@export_range(0.1, 1.5, 0.05) var arc_max_size_hold: float = 0.50
## Khoảng cách gấu phanh dừng ngay trước mặt Player sau cú lướt (m). Để 0 = tự căn chuẩn vào vùng chém ngọt theo arc_inner_radius..arc_outer_radius.
@export_range(0.0, 12.0, 0.1) var arc_dash_stop_distance: float = 0.0
## Quãng lướt tối đa gấu có thể lướt tiến hoặc lướt lùi theo vị trí hiện tại của Player sau khi charge xong (0 sát thương lúc lướt, m).
@export_range(2.0, 32.0, 0.25) var arc_dash_max_distance: float = 20.0
## Thời gian cú lướt áp sát để lại dư ảnh pha lê băng (s).
@export_range(0.10, 0.65, 0.02) var arc_dash_duration: float = 0.24
## Số lượng tượng dư ảnh pha lê băng thả lại dọc đường lướt áp sát.
@export_range(1, 6, 1) var arc_dash_afterimage_count: int = 3
## Thời gian kiếm hút cuộn toàn bộ năng lượng vào lõi trong ngay sau khi phanh dừng rồi vung chém ngay (s).
@export_range(0.08, 0.65, 0.02) var arc_condense_duration: float = 0.24
## Thời gian pha quét chính cực nhanh đi hết toàn vòng cung (không dừng khựng, s).
@export_range(0.08, 0.45, 0.01) var arc_fast_sweep_duration: float = 0.18
## Góc bắt đầu đưa dao ngang sang bên phải thân gấu / trái màn hình (độ).
@export_range(-140.0, -30.0, 2.0) var arc_start_angle_deg: float = -96.0
## Góc kết thúc sau cú chém vòng cung sang bên trái thân gấu / phải màn hình (độ).
@export_range(30.0, 140.0, 2.0) var arc_end_angle_deg: float = 96.0
## Thời gian giữ nguyên dáng cuối animation trước khi thanh đại đao vỡ tan băng không gây sát thương (s).
@export_range(0.1, 1.5, 0.05) var arc_end_hold_duration: float = 0.50
## Tốc độ xoay thân bám theo vị trí Player trong lúc dao đang tăng kích thước (rad/s).
@export_range(1.0, 14.0, 0.2) var arc_turn_speed: float = 6.2
## Bán kính mép trong của vùng chém vòng cung & after-slash (m).
@export_range(0.8, 5.0, 0.1) var arc_inner_radius: float = 2.0
## Bán kính mép ngoài của vùng chém vòng cung & after-slash (m).
@export_range(4.0, 14.0, 0.1) var arc_outer_radius: float = 8.1
## Bề rộng rãnh khe nứt cong trên mặt sàn dọc theo quỹ đạo lưỡi dao (m).
@export_range(1.4, 6.0, 0.1) var arc_rift_width: float = 3.2
## Sát thương đòn quét melee của đại đao.
@export_range(1, 2000, 1) var arc_slash_damage: int = 200
## Lực đẩy lùi khi trúng đòn quét melee của đại đao.
@export_range(0.0, 25.0, 0.5) var arc_slash_knockback: float = 11.5
## Độ trễ ngắn trước khi làn sóng mũi băng bắt đầu mọc tuần tự từ Trái -> Phải (s).
@export_range(0.02, 0.8, 0.02) var arc_spike_delay: float = 0.12
## Thời gian sóng mũi băng lan hết vòng cung từ Trái -> Phải (dùng chung cho cả sóng mọc & sóng biến mất, s).
@export_range(0.15, 1.4, 0.02) var arc_spike_erupt_wave_duration: float = 0.44
## Thời gian mỗi cụm mũi băng đứng trên rãnh trước khi vỡ tan tuần tự từ Trái -> Phải (s).
@export_range(0.18, 1.6, 0.02) var arc_spike_hold_duration: float = 0.58
## Chiều cao tối thiểu của mũi băng mọc dọc rãnh cong (m).
@export_range(0.8, 4.5, 0.05) var arc_spike_height_min: float = 1.85
## Chiều cao tối đa của mũi băng mọc dọc rãnh cong (m).
@export_range(1.0, 5.5, 0.05) var arc_spike_height_max: float = 3.25
## Sát thương khi trúng sóng mũi băng mọc lên dọc rãnh cong.
@export_range(1, 2000, 1) var arc_spike_damage: int = 100
## Lực đẩy lùi khi trúng sóng mũi băng.
@export_range(0.0, 20.0, 0.5) var arc_spike_knockback: float = 9.0
## Cường độ rung màn hình lúc vung chém đại đao cực nhanh (0..1).
@export_range(0.0, 1.0, 0.02) var arc_slash_screen_shake: float = 0.48
## Tổng số mảnh băng bung ra trong vụ nổ vỡ đại đao quy mô lớn cuối chiêu (thuần hình ảnh, 0 sát thương).
@export_range(12, 96, 2) var arc_shatter_shard_count: int = 44

@export_group("Phase 2 Dual Dash X-Rift")
## Bán kính vòng tròn tối thiểu quanh Player khi dịch chuyển vào đòn Song Dao Lướt Chém Chữ X (m).
@export_range(3.0, 16.0, 0.2) var dual_dash_blink_radius_min: float = 7.4
## Bán kính vòng tròn tối đa quanh Player khi dịch chuyển vào đòn Song Dao Lướt Chém Chữ X (m).
@export_range(3.5, 18.0, 0.2) var dual_dash_blink_radius_max: float = 10.2
## Thời gian gồng chéo song dao & hiện đường cảnh báo thẳng trên sàn trước khi phóng lao (s).
@export_range(0.25, 1.5, 0.02) var dual_dash_windup_duration: float = 0.56
## Tỉ lệ phần đầu pha windup đường cảnh báo còn bám theo Player trước khi khóa cứng hướng lao (0.1..0.9).
@export_range(0.10, 0.90, 0.05) var dual_dash_track_ratio: float = 0.55
## Thời gian tụ năng lượng vào song đao và bừng sáng báo né ở cuối pha windup ngay trước khi bật lướt (s).
@export_range(0.08, 0.60, 0.02) var dual_dash_condense_duration: float = 0.20
## Quãng lao chuẩn xuyên qua vị trí Player kiểu anime cross-dash (tự kéo thêm vượt sau lưng Player nếu đứng xa, m).
@export_range(4.0, 24.0, 0.25) var dual_dash_distance: float = 12.2
## Giới hạn quãng lao tối đa xuyên đấu trường trong pha lướt chém chữ X (m).
@export_range(6.0, 30.0, 0.5) var dual_dash_max_distance: float = 18.0
## Thời lượng cơ sở của cú lao xuyên qua người Player (tự co giãn nhẹ theo quãng đường thực tế, s).
@export_range(0.10, 0.60, 0.02) var dual_dash_duration: float = 0.24
## Bề rộng đường cảnh báo & hitbox chém song dao chữ X dọc đường lao (m).
@export_range(1.4, 6.0, 0.1) var dual_dash_width: float = 2.9
## Sát thương khi trúng đòn lao chém song dao chữ X (mỗi mục tiêu trúng tối đa 1 lần).
@export_range(1, 2000, 1) var dual_dash_damage: int = 200
## Lực đẩy lùi khi trúng đòn lao chém song dao chữ X.
@export_range(0.0, 25.0, 0.5) var dual_dash_knockback: float = 10.5
## Số lượng tượng Dư Ảnh Pha Lê Băng thả dọc đường lao (tối đa 3 theo pool).
@export_range(1, 3, 1) var dual_dash_afterimage_count: int = 3
## Thời gian gấu dừng giữ dáng mở rộng 2 tay chữ X cuối đường lao trước khi 2 dao lóe sáng kích X-Rift (s).
@export_range(0.10, 1.20, 0.02) var dual_dash_end_hold: float = 0.40
## Thời gian đầu cảnh báo chữ X trực tiếp bám sát vị trí Player (s).
@export_range(0.05, 0.80, 0.02) var dual_xrift_warn_track: float = 0.20
## Thời gian khóa cứng vị trí chữ X báo sắp rạch bùng (mặc định 0.20 + 0.30 = 0.50s, s).
@export_range(0.10, 1.00, 0.02) var dual_xrift_warn_lock: float = 0.30
## Bán kính vùng sát thương ngay khoảnh khắc chữ X rạch bùng mở vết nứt trực tiếp tại chỗ Player (m).
@export_range(1.0, 8.0, 0.1) var dual_xrift_rip_radius: float = 2.85
## Sát thương ngay khoảnh khắc chữ X rạch bùng mở vết nứt.
@export_range(1, 2000, 1) var dual_xrift_rip_damage: int = 200
## Lực đẩy khi trúng nhát rạch bùng mở vết nứt chữ X.
@export_range(0.0, 25.0, 0.5) var dual_xrift_rip_knockback: float = 10.0
## Kích thước cực đại của Vết Nứt Chữ X Phase 2 (mở rộng tối đa tới 8.0x).
@export_range(1.5, 8.0, 0.1) var dual_xrift_scale: float = 3.85
## Độ cao tâm Vết Nứt Chữ X Cực Đại lơ lửng trên mặt sàn (m).
@export_range(1.0, 5.0, 0.05) var dual_xrift_hover_height: float = 2.35
## Thời gian X-Rift Cực Đại đứng yên mang vòng hào quang cổ tự mini xoay khóa theo Player (KHÔNG bắn đạn, s).
@export_range(0.5, 8.0, 0.1) var dual_xrift_hover_duration: float = 3.0
## Tốc độ phóng tên lửa của X-Rift Cực Đại sau nhịp xoay 360 độ & lùi lấy đà (m/s).
@export_range(10.0, 70.0, 1.0) var dual_xrift_dash_speed: float = 36.0
## Bán kính hitbox đường bay của X-Rift Cực Đại (m).
@export_range(0.8, 7.0, 0.1) var dual_xrift_dash_hit_radius: float = 2.6
## Sát thương khi bị X-Rift Cực Đại đâm trúng trên đường bay.
@export_range(1, 2000, 1) var dual_xrift_dash_damage: int = 200
## Bán kính vụ nổ băng AOE cực lớn khi X-Rift Cực Đại đập vào tường (m).
@export_range(2.0, 14.0, 0.2) var dual_xrift_explosion_radius: float = 7.2
## Sát thương vụ nổ tường AOE của X-Rift Cực Đại.
@export_range(1, 2000, 1) var dual_xrift_explosion_damage: int = 200
## Cường độ rung màn hình lúc lao chém chữ X & bùng nổ chém chữ X (0..1).
@export_range(0.0, 1.0, 0.02) var dual_dash_screen_shake: float = 0.42
## Thời gian khựng hình cực ngắn đúng khoảnh khắc dấu X bùng nổ chém không gian (s).
@export_range(0.0, 0.15, 0.005) var dual_xrift_detonation_hitstop: float = 0.045
## Thời gian dư âm vết rạch chữ X & rãnh vực băng trên sàn khép tan mượt sau khi bùng nổ (0 sát thương, s).
@export_range(0.20, 1.80, 0.04) var dual_xrift_aftermath_duration: float = 0.72

@export_group("Phase 2 Dash Sky Cleave (2H)")
## Bán kính vòng tròn tối thiểu quanh Player khi dịch chuyển vào đòn 2H Lướt Bổ Rìu Trời Giáng (m).
@export_range(3.0, 16.0, 0.2) var dash_cleave_blink_radius_min: float = 7.4
## Bán kính vòng tròn tối đa quanh Player khi dịch chuyển vào đòn 2H Lướt Bổ Rìu Trời Giáng (m).
@export_range(3.5, 18.0, 0.2) var dash_cleave_blink_radius_max: float = 10.4
## Thời gian gồng rìu (lâu hơn +0.4s) để rìu nháy phóng to 1 nhịp & tụ năng lượng Lam Cobalt trước khi lao (s).
@export_range(0.40, 2.20, 0.02) var dash_cleave_windup_duration: float = 0.96
## Tỉ lệ phần đầu pha gồng đường cảnh báo lao còn bám theo Player trước khi khóa hướng (0.15..0.90).
@export_range(0.15, 0.90, 0.05) var dash_cleave_track_ratio: float = 0.56
## Thời gian tụ năng lượng vào đầu rìu và bừng sáng báo né ở cuối pha windup ngay trước khi bật lướt bổ (s).
@export_range(0.08, 0.60, 0.02) var dash_cleave_condense_duration: float = 0.20
## Hệ số phóng to nhẹ 1 nhịp duy nhất của rìu băng 2H trong pha gồng (mặc định ~1.22x).
@export_range(1.0, 2.2, 0.02) var dash_cleave_axe_scale: float = 1.22
## Quãng lao chuẩn xuyên qua sau lưng Player trong lúc bổ rìu chéo xuống (m).
@export_range(4.0, 24.0, 0.25) var dash_cleave_dash_distance: float = 12.2
## Quãng lao tối đa xuyên đấu trường của pha lướt bổ rìu (m).
@export_range(6.0, 30.0, 0.5) var dash_cleave_max_distance: float = 18.0
## Thời lượng cơ sở của cú lao bổ rìu chéo (tự co giãn mượt theo quãng lao thực tế, s).
@export_range(0.10, 0.60, 0.02) var dash_cleave_dash_duration: float = 0.25
## Bề rộng đường cảnh báo & hitbox lao bổ rìu chéo xuống (m).
@export_range(1.5, 6.5, 0.1) var dash_cleave_dash_width: float = 3.2
## Sát thương khi trúng pha lao bổ rìu chéo xuống (mỗi mục tiêu tối đa 1 hit).
@export_range(1, 2000, 1) var dash_cleave_dash_damage: int = 200
## Lực hất ngang khi trúng đường lao bổ rìu.
@export_range(0.0, 25.0, 0.5) var dash_cleave_dash_knockback: float = 11.0
## Số tượng Dư Ảnh Pha Lê Băng thả dọc đường lao bổ rìu (tối đa 3 theo pool).
@export_range(1, 3, 1) var dash_cleave_afterimage_count: int = 3
## Thời gian gấu dừng giữ dáng cắm rìu cuối đường lao trước khi lóe rìu + ấn cổ tự 8 cánh gọi Chém Trời Giáng (s).
@export_range(0.12, 1.40, 0.02) var dash_cleave_end_hold: float = 0.50
## Chiều dài dải Chém Trời Giáng Mở Rộng Phase 2 (dài hơn hẳn 11.5m của Phase 1, m).
@export_range(8.0, 38.0, 0.5) var dash_cleave_sky_length: float = 22.0
## Bề rộng dải cảnh báo & lưỡi Chém Trời Giáng Mở Rộng Phase 2 (m).
@export_range(1.5, 7.5, 0.1) var dash_cleave_sky_width: float = 3.4
## Thời gian đầu dải Chém Trời Giáng vừa bám vị trí vừa xoay nhẹ theo góc Player (s).
@export_range(0.05, 1.00, 0.02) var dash_cleave_sky_track_duration: float = 0.34
## Góc xoay bám tối đa (± độ) của dải Chém Trời Giáng theo góc di chuyển Player trước khi khóa cứng.
@export_range(0.0, 75.0, 1.0) var dash_cleave_sky_track_max_deg: float = 30.0
## Thời gian giữ khóa sau khi rìu lóe sáng + ấn cổ tự 8 cánh trước khi lưỡi chém trời giáng xuống (s).
@export_range(0.08, 1.20, 0.02) var dash_cleave_sky_lock_delay: float = 0.30
## Thời gian lưỡi Chém Trời Giáng quét dọc hết chiều dài mở rộng (s).
@export_range(0.10, 1.00, 0.02) var dash_cleave_sky_sweep_duration: float = 0.34
## Sát thương khi trúng lưỡi Chém Trời Giáng Mở Rộng Phase 2.
@export_range(1, 2000, 1) var dash_cleave_sky_damage: int = 200
## Lực đẩy lùi khi trúng Chém Trời Giáng Mở Rộng.
@export_range(0.0, 28.0, 0.5) var dash_cleave_sky_knockback: float = 12.5
## Cường độ rung màn hình lúc lao bổ rìu & lưỡi chém trời chạm sàn (0..1).
@export_range(0.0, 1.0, 0.02) var dash_cleave_screen_shake: float = 0.80

@export_group("Phase 2 Blink Dagger Chaos (1H)")
## Bán kính vòng tròn tối thiểu quanh Player khi dịch chuyển mở màn đòn 1H Ném Dao Hỗn Loạn x5 (m).
@export_range(3.0, 16.0, 0.2) var swap_blink_radius_min: float = 7.4
## Bán kính vòng tròn tối đa quanh Player khi dịch chuyển mở màn đòn 1H Ném Dao Hỗn Loạn x5 (m).
@export_range(3.5, 18.0, 0.2) var swap_blink_radius_max: float = 10.6
## Số lần lặp liên tục chuỗi Hoán đổi <-> Chém 1H Arc <-> Dao lơ lửng phóng lệch pha (mặc định 5).
@export_range(1, 10, 1) var swap_repeat_count: int = 5
## Tốc độ pha vung tay ném dao mở đầu (CombatMelee/Melee_1H_Stab).
@export_range(0.25, 2.0, 0.02) var swap_initial_windup_speed: float = 0.56
## Thời gian gấu đứng Idle_A chờ sau khi cú ném dao mở đầu găm vào tường trước nhịp đổi chỗ #1 (s).
@export_range(0.10, 2.0, 0.05) var swap_initial_wall_wait: float = 0.65
## Thời gian hiện tia băng Lam Cobalt nối Gấu <-> Dao báo hiệu vị trí sắp hoán đổi (0 sát thương, s).
@export_range(0.08, 0.80, 0.02) var swap_telegraph_time: float = 0.22
## Độ trễ từ khoảnh khắc hoán đổi tới lúc gấu tung sóng chém 1H Arc ngang (s).
@export_range(0.08, 0.80, 0.02) var swap_slash_delay: float = 0.23
## Độ trễ từ khoảnh khắc hoán đổi tới lúc dao lơ lửng tại vị trí cũ của gấu phóng hướng Player (mặc định lệch sau sóng chém 0.35s, s).
@export_range(0.16, 1.40, 0.02) var swap_dagger_launch_delay: float = 0.58
## Khoảng nghỉ ngắn giữa các nhịp hoán đổi sau khi dao vừa găm tường (s).
@export_range(0.06, 1.0, 0.02) var swap_cycle_gap: float = 0.20
## Tốc độ bay của dao băng Phase 2 trong chuỗi ném hỗn loạn (m/s).
@export_range(12.0, 95.0, 1.0) var swap_dagger_speed: float = 38.0
## Tầm bay tối đa của dao băng nếu không chạm vách tường (m).
@export_range(6.0, 65.0, 0.5) var swap_dagger_max_distance: float = 42.0
## Bán kính hitbox dao bay xuyên Player (m).
@export_range(0.3, 3.0, 0.05) var swap_dagger_hit_radius: float = 0.90
## Sát thương khi trúng dao băng bay xuyên qua.
@export_range(1, 2000, 1) var swap_dagger_damage: int = 100
## Lực đẩy khi trúng dao băng bay.
@export_range(0.0, 24.0, 0.5) var swap_dagger_knockback: float = 8.0
## Bán kính cụm mũi băng mọc ra gây sát thương tại điểm dao găm vào tường (m).
@export_range(0.6, 5.0, 0.1) var swap_wall_spike_radius: float = 1.95
## Sát thương cụm mũi băng tại điểm dao găm tường.
@export_range(1, 2000, 1) var swap_wall_spike_damage: int = 100
## Tốc độ bay của sóng chém ngang 1H Arc (không tạo rift sàn, m/s).
@export_range(10.0, 80.0, 1.0) var swap_arc_speed: float = 28.0
## Bề rộng sóng chém ngang 1H Arc (m).
@export_range(1.6, 10.0, 0.1) var swap_arc_width: float = 4.2
## Tầm bay tối đa của sóng chém ngang 1H Arc (m).
@export_range(6.0, 65.0, 0.5) var swap_arc_max_distance: float = 42.0
## Sát thương sóng chém ngang 1H Arc.
@export_range(1, 2000, 1) var swap_arc_damage: int = 100
## Lực đẩy lùi khi trúng sóng chém ngang 1H Arc.
@export_range(0.0, 24.0, 0.5) var swap_arc_knockback: float = 8.5
## Cường độ rung màn hình nhẹ mỗi nhịp hoán đổi & chém sóng (0..1).
@export_range(0.0, 1.0, 0.02) var swap_screen_shake: float = 0.34

@export_group("Phase 2 Glacial Seal")
## Thời gian 8 khối cube băng trong suốt lấp lánh xoay bám cứng quanh Player trước khi dừng lóe sáng (s).
@export_range(0.20, 6.0, 0.05) var seal_orbit_duration: float = 2.0
## Thời gian các khối cube dừng hẳn, lóe sáng & nảy nhẹ cảnh báo sắp kẹp phong ấn (s).
@export_range(0.10, 2.0, 0.02) var seal_pause_duration: float = 0.50
## Cửa sổ lùi nhẹ lấy đà và MỞ KHÓA bám vị trí — Player có thể Dash né thoát đúng nhịp này (s).
@export_range(0.08, 1.0, 0.02) var seal_pullback_duration: float = 0.22
## Thời gian các khối cube lao vụt từ điểm lùi vào tâm hợp nhất đóng băng (s).
@export_range(0.06, 0.45, 0.01) var seal_snap_duration: float = 0.14
## Bán kính bắt phong ấn tại tâm lúc 8 khối cube lao khép lại (m).
@export_range(0.8, 6.0, 0.1) var seal_capture_radius: float = 2.35
## Số lần nhấn chuột trái cần thiết để đập vỡ Khối Băng Phong Ấn khi không dùng khắc hệ Lửa.
@export_range(1, 30, 1) var seal_break_clicks: int = 10
## Thời gian Pháp Trận 3 tầng mở trên đỉnh đầu & Đại Kiếm Băng từ từ lộ mũi trồi xuống trước cú giáng (s).
@export_range(0.40, 8.0, 0.05) var seal_sword_emerge_duration: float = 3.20
## Độ cao của Pháp Trận 3 tầng trên không & mốc mũi Đại Kiếm bắt đầu lộ ra rơi xuống (m).
@export_range(3.5, 24.0, 0.2) var seal_sword_drop_height: float = 8.4
## Kích thước Đại Kiếm Trời Giáng theo 3 trục (X, Z: bề rộng & độ dày bản kiếm; Y: chiều dài lưỡi kiếm).
@export var seal_sword_scale: Vector3 = Vector3(3.75, 5.15, 3.75)
## Thời gian cú cắm phập cuối cùng của Đại Kiếm từ đỉnh pháp trận xuống mặt đất (s).
@export_range(0.08, 0.65, 0.01) var seal_sword_plunge_duration: float = 0.22
## Bán kính sát thương đơn điểm & vụ nổ băng khi mũi Đại Kiếm Trời Giáng cắm xuống sàn (m).
@export_range(1.0, 8.0, 0.1) var seal_sword_impact_radius: float = 3.10
## Sát thương khi bị Đại Kiếm Trời Giáng cắm trúng (theo chuẩn HurtboxComponent Player = 1 máu).
@export_range(1, 2000, 1) var seal_sword_damage: int = 100
## Lực hất văng khi trúng cú cắm Đại Kiếm Trời Giáng.
@export_range(0.0, 28.0, 0.5) var seal_sword_knockback: float = 13.5
## Thời gian khựng hình HitStop khoảnh khắc Đại Kiếm cắm xuống mặt đất (s).
@export_range(0.0, 0.16, 0.005) var seal_sword_hitstop: float = 0.055
## Cường độ rung màn hình khi Đại Kiếm cắm xuống mặt đất (0..1).
@export_range(0.0, 1.0, 0.02) var seal_sword_screen_shake: float = 0.88
## Thời gian Đại Kiếm cắm lưu lại trên mặt đất rồi tan biến bằng pha lê trước khi Gấu tái kết tinh (s).
@export_range(0.20, 2.5, 0.05) var seal_sword_linger_duration: float = 0.85
## Bán kính vòng tròn tối thiểu quanh Player khi Gấu tái kết tinh sau chiêu Phong Ấn Băng (m).
@export_range(3.0, 16.0, 0.2) var seal_reform_radius_min: float = 7.4
## Bán kính vòng tròn tối đa quanh Player khi Gấu tái kết tinh sau chiêu Phong Ấn Băng (m).
@export_range(3.5, 18.0, 0.2) var seal_reform_radius_max: float = 10.2

@export_group("Phase 2 Giant Slam (2H)")
## Bán kính vòng tròn tối thiểu quanh Player khi dịch chuyển vào đòn 2H Đại Rìu Chẻ Đôi Mặt Đất (m).
@export_range(3.0, 18.0, 0.2) var slam_blink_radius_min: float = 8.0
## Bán kính vòng tròn tối đa quanh Player khi dịch chuyển vào đòn 2H Đại Rìu Chẻ Đôi Mặt Đất (m).
@export_range(3.5, 22.0, 0.2) var slam_blink_radius_max: float = 11.2
## 3 bậc phóng to Đại Rìu Băng 2H ứng với 3 đợt nháy sáng tụ lực.
@export var slam_stage_scales: Vector3 = Vector3(1.50, 2.30, 3.30)
## Khoảng thời gian giữa mỗi bậc phóng to Đại Rìu (s).
@export_range(0.14, 1.20, 0.02) var slam_stage_interval: float = 0.44
## Thời gian giữ im Đại Rìu ở kích thước cực đại trước khi khóa hướng & tụ sáng bổ xuống (s).
@export_range(0.10, 1.50, 0.05) var slam_max_hold: float = 0.50
## Thời gian tụ năng lượng & bừng sáng đầu Đại Rìu ngay trước khi giáng dọc xuống sàn (s).
@export_range(0.08, 0.65, 0.02) var slam_condense_duration: float = 0.22
## Thời lượng pha bổ dọc Đại Rìu cực nhanh từ đỉnh đầu xuống chạm mặt đất (s).
@export_range(0.08, 0.45, 0.01) var slam_strike_duration: float = 0.16
## Tốc độ xoay thân bám theo Player trong lúc gồng 3 bậc & giữ Max Size (rad/s).
@export_range(1.0, 14.0, 0.2) var slam_turn_speed: float = 6.0
## Chiều dài tối đa của khe vực băng chính chẻ đôi mặt đất (tự dừng sát tường arena, m).
@export_range(6.0, 42.0, 0.5) var slam_split_length: float = 26.0
## Bề rộng khe vực băng chính chẻ đôi mặt đất & hitbox đường thẳng (m).
@export_range(1.6, 8.5, 0.1) var slam_split_width: float = 4.2
## Sát thương khi trúng đường bổ Đại Rìu & khe vực chính chẻ đôi mặt đất.
@export_range(1, 2000, 1) var slam_split_damage: int = 100
## Lực hất văng ngang khi trúng đường bổ chẻ đôi mặt đất.
@export_range(0.0, 28.0, 0.5) var slam_split_knockback: float = 13.5
## Thời gian khựng hình HitStop đúng khoảnh khắc Đại Rìu chẻ toạc mặt sàn (s).
@export_range(0.0, 0.16, 0.005) var slam_hitstop_duration: float = 0.055
## Cường độ rung màn hình khi Đại Rìu giáng xuống chẻ đôi mặt đất (0..1).
@export_range(0.0, 1.0, 0.02) var slam_screen_shake: float = 0.90
## Thời gian gấu giữ dáng cắm Đại Rìu trên sàn trước khi nổ vỡ đại rìu & đứng dậy (s).
@export_range(0.20, 2.50, 0.05) var slam_end_hold: float = 0.78
## Số vệt nứt băng đuổi (đã tắt về 0 — đòn Đại Rìu chỉ giữ rãnh nứt chính & băng trồi trực tiếp từ rãnh).
@export_range(0, 12, 1) var slam_fissure_count: int = 0
## Khoảng thời gian giữa mỗi lần phóng vệt nứt luân phiên Trái / Phải (mặc định 0.50s).
@export_range(0.10, 1.50, 0.02) var slam_fissure_spawn_interval: float = 0.50
## Chu kỳ rời rạc để mỗi vệt nứt bẻ hướng về Player 1 lần (mặc định 1.00s, giữa các nhịp chạy ngoằn ngoèo ngẫu nhiên).
@export_range(0.25, 3.00, 0.05) var slam_fissure_reaim_interval: float = 1.00
## Thời gian chạy đuổi của mỗi vệt nứt băng trước khi vỡ tan (s).
@export_range(0.60, 8.00, 0.1) var slam_fissure_duration: float = 3.20
## Tốc độ lao ngoằn ngoèo của từng vệt nứt băng đuổi (m/s).
@export_range(3.0, 22.0, 0.2) var slam_fissure_speed: float = 9.2
## Bề rộng rãnh & hitbox đầu mũi của từng vệt nứt băng đuổi (m).
@export_range(0.8, 4.5, 0.1) var slam_fissure_width: float = 1.95
## Sát thương khi bị 1 vệt nứt băng đuổi đâm xuyên Impaled.
@export_range(1, 2000, 1) var slam_fissure_damage: int = 100
## Chiều cao nhấc Player lên ngọn băng khi bị 1 vệt nứt đâm xuyên (m).
@export_range(1.0, 5.0, 0.1) var slam_impale_lift_height: float = 2.65
## Thời gian mọc ngọn băng nhấc Player lên đỉnh (s).
@export_range(0.05, 0.50, 0.01) var slam_impale_lift_time: float = 0.14
## Thời gian giữ ngọn băng trước khi nổ vỡ thả Player sau khi 1 vệt đã đâm xuyên (s).
@export_range(0.15, 2.50, 0.05) var slam_impale_shatter_delay: float = 0.65


## Tính khoảng cách phanh dừng chuẩn tầm chém ngọt (tôn trọng giá trị tay > 0, hoặc tự căn vào dải quét & khe gai băng khi để 0).
func get_effective_arc_dash_stop_distance() -> float:
	if arc_dash_stop_distance > 0.05:
		return arc_dash_stop_distance
	var r_in := maxf(arc_inner_radius, 0.9)
	var r_out := maxf(arc_outer_radius, r_in + 2.0)
	return clampf(lerpf(r_in, r_out, 0.28), 2.8, maxf(r_out - 2.0, 3.0))
