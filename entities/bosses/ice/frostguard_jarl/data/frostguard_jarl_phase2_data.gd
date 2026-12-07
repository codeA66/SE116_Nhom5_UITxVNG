class_name FrostguardJarlPhase2Data
extends Resource
## Toàn bộ thông số cân bằng thanh máu Phase 2, cutscene biến hình Simulation/Flexing + camera xoay 360°
## và hiệu ứng chớp nổ băng đổi giáp tức thì kèm sóng âm uy lực của Frostguard Jarl.

@export_group("Phase 2 Health")
## Thanh máu riêng của Phase 2 sau khi cạn thanh máu Phase 1 và hoàn tất chớp nổ biến hình giáp băng.
@export_range(1, 500, 1) var phase2_max_health: int = 60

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
@export_range(1, 30, 1) var damage_dodge_threshold: int = 3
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
