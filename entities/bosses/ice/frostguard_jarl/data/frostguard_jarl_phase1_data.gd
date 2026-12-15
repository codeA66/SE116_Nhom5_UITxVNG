class_name FrostguardJarlPhase1Data
extends Resource
## Toàn bộ thông số cân bằng cho Phase 1 của Frostguard Jarl (chỉnh trực tiếp trong Inspector).

## Hai chế độ bắn của vết nứt không gian chữ X (chọn trực tiếp trong .tres để thử nghiệm).
enum XRiftFireMode {
	SINGLE_STREAM, ## Bắn liên thanh từng tia băng tốc độ nhanh liên tục hướng về Player.
	BURST_VOLLEY, ## Bắn theo đợt gồm nhiều tia băng tỏa quạt hướng về Player.
}

@export_group("Phase 1 Loop")
## Thanh máu riêng của Phase 1 (tụt về 0 sẽ kích hoạt biến hình Phase 2 và nạp thanh máu mới như Boss Rồng).
@export_range(1, 50000, 1) var phase1_max_health: int = 4000
## Thời gian chạy áp sát bằng Running_A giữa các đòn (s).
@export_range(0.1, 6.0, 0.05) var advance_duration: float = 2.0
## Tốc độ chạy áp sát ở pha nghỉ (m/s).
@export_range(0.5, 14.0, 0.1) var advance_run_speed: float = 5.5
## Khoảng cách dừng lại nếu đã đứng sát Player trong pha nghỉ (m).
@export_range(0.5, 8.0, 0.1) var advance_stop_distance: float = 3.2
## Tốc độ xoay thân mượt hướng về Player ở pha nghỉ và đầu đòn (rad/s).
@export_range(0.5, 14.0, 0.1) var turn_speed: float = 4.6
## Số đòn tấn công không phải Khiên liên tiếp trước khi chắc chắn bật Khiên Băng.
@export_range(1, 10, 1) var attacks_before_shield: int = 3

@export_group("Weapon Conjure & Shatter")
## Thời gian mảnh băng tụ vào tay và kết tinh vũ khí (s).
@export_range(0.05, 1.5, 0.02) var conjure_duration: float = 0.55
## Hệ số tốc độ kéo chậm anticipation (< 1.0 = kéo dài đọc đòn rõ như các boss khác).
@export_range(0.15, 1.5, 0.02) var windup_speed_scale: float = 0.42
## Số mảnh băng bắn văng ra khi vũ khí hoặc đòn đánh tan vỡ.
@export_range(2, 32, 1) var shatter_shard_count: int = 16
## Tốc độ văng mảnh băng vỡ (m/s).
@export_range(1.0, 18.0, 0.2) var shatter_spread_speed: float = 5.2
## Hệ số phóng to thêm cho khiên băng khi dựng che phần lớn thân gấu.
@export_range(0.8, 2.5, 0.05) var shield_visual_scale: float = 1.48

@export_group("1H Slash - Arc & Rift Eruption")
@export_range(0.15, 1.5, 0.02) var slash_windup_speed: float = 0.42
@export_range(0.5, 2.5, 0.05) var slash_strike_speed: float = 1.28
## Mốc thời gian clip Melee_1H_Slash lúc tung arc băng (s).
@export_range(0.1, 1.4, 0.02) var slash_release_time: float = 0.58
@export_range(5.0, 80.0, 0.5) var slash_speed: float = 24.0
@export_range(1.0, 10.0, 0.1) var slash_width: float = 3.6
@export_range(0.5, 5.0, 0.1) var slash_height: float = 1.8
@export_range(4.0, 60.0, 0.5) var slash_max_distance: float = 42.0
@export_range(1, 1000, 1) var slash_damage: int = 100
@export_range(0.0, 24.0, 0.5) var slash_knockback: float = 8.0
## Độ trễ sau khi arc chạm tường rồi băng nhọn mới trồi lên đồng loạt (s).
@export_range(0.05, 2.0, 0.05) var rift_eruption_delay: float = 0.5
@export_range(0.15, 2.0, 0.05) var rift_spike_duration: float = 0.55
@export_range(0.5, 4.0, 0.1) var rift_spike_height_min: float = 1.6
@export_range(1.0, 6.0, 0.1) var rift_spike_height_max: float = 3.4
@export_range(0.5, 3.0, 0.05) var rift_spike_spacing: float = 1.15
@export_range(1, 1000, 1) var rift_spike_damage: int = 100
@export_range(0.0, 24.0, 0.5) var rift_spike_knockback: float = 9.0

@export_group("1H Stab - Dagger Throw & Recall")
@export_range(0.15, 1.5, 0.02) var stab_windup_speed: float = 0.40
@export_range(0.5, 2.5, 0.05) var stab_throw_speed_anim: float = 1.35
## Mốc thời gian clip Melee_1H_Stab lúc tay vừa vươn thẳng ném dao (s).
@export_range(0.1, 1.2, 0.02) var stab_release_time: float = 0.52
## Mốc giữ tay đưa về trước suốt lúc chờ kéo dao về (s).
@export_range(0.2, 1.3, 0.02) var stab_hold_pose_time: float = 0.68
@export_range(6.0, 90.0, 0.5) var dagger_speed: float = 34.0
@export_range(6.0, 100.0, 0.5) var dagger_return_speed: float = 40.0
@export_range(3.0, 60.0, 0.5) var dagger_max_distance: float = 36.0
@export_range(0.2, 3.0, 0.05) var dagger_hit_radius: float = 0.85
## Thời gian dao cắm tường và tay/dao lóe sáng trước khi bay ngược về (s).
@export_range(0.05, 2.0, 0.05) var dagger_wall_hold_time: float = 0.5
@export_range(1, 1000, 1) var dagger_damage: int = 100
@export_range(1, 1000, 1) var dagger_return_damage: int = 100
@export_range(0.0, 24.0, 0.5) var dagger_knockback: float = 7.5
## Nhịp extend giựt tay và thân trên về sau khi bắt được dao tốc độ cao (s).
@export_range(0.1, 1.0, 0.02) var stab_catch_recoil_duration: float = 0.35
@export_range(5.0, 65.0, 1.0) var stab_catch_arm_pull_deg: float = 34.0
@export_range(0.0, 35.0, 1.0) var stab_catch_torso_lean_deg: float = 16.0
## Bề rộng dải băng nhọn chéo trồi lên theo đường dao kéo về (m).
@export_range(1.2, 8.0, 0.1) var stab_return_ice_width: float = 3.2
## Chiều cao cụm băng chéo trồi theo lượt kéo dao về (m).
@export_range(1.2, 5.5, 0.1) var stab_return_spike_height_min: float = 2.0
@export_range(1.8, 6.5, 0.1) var stab_return_spike_height_max: float = 3.4
## Góc nghiêng chéo về phía gấu trùng hướng bay về của dao (độ).
@export_range(10.0, 50.0, 1.0) var stab_return_spike_tilt_deg: float = 28.0
## Khoảng cách giữa các hàng cụm băng chéo dọc đường kéo dao về (m).
@export_range(0.4, 2.5, 0.05) var stab_return_spike_spacing: float = 0.95
## Thời gian giữ toàn bộ dải băng sau khi dao bay về tới tay gấu rồi mới nổ vỡ đồng loạt & thả cáo (s).
@export_range(0.05, 2.0, 0.05) var stab_return_shatter_delay: float = 0.35

@export_group("2H Attack - Diagonal Slash & Ground Cleave")
@export_range(0.15, 1.5, 0.02) var axe_attack_windup_speed: float = 0.38
@export_range(0.5, 2.5, 0.05) var axe_attack_strike_speed: float = 1.25
@export_range(0.1, 1.2, 0.02) var axe_attack_release_time: float = 0.56
## Mốc giữ rìu cắm thấp ở cuối đoạn chém xuống (s).
@export_range(0.3, 1.3, 0.02) var axe_attack_hold_pose_time: float = 0.90
## Tốc độ phát đoạn thu rìu đứng dậy mượt cuối clip Melee_2H_Attack sau khi chém trời kết thúc.
@export_range(0.4, 3.0, 0.05) var axe_attack_recover_speed: float = 1.25
@export_range(5.0, 80.0, 0.5) var axe_wave_speed: float = 26.0
@export_range(1.0, 8.0, 0.1) var axe_wave_width: float = 2.6
@export_range(1.5, 8.0, 0.1) var axe_wave_height: float = 4.2
@export_range(0.0, 60.0, 1.0) var axe_wave_tilt_deg: float = 28.0
@export_range(4.0, 60.0, 0.5) var axe_wave_max_distance: float = 42.0
@export_range(1, 1000, 1) var axe_wave_damage: int = 100
@export_range(0.0, 24.0, 0.5) var axe_wave_knockback: float = 9.5
## Giữ tương thích resource cũ (.tres); không còn chờ sóng bay chạm tường ở bản chém trời trực tiếp.
@export_range(0.05, 2.0, 0.05) var cleave_delay_after_wall: float = 0.5
## Thời gian hiện vệt cảnh báo tối thiểu trước khi kích hoạt chém kéo (s).
@export_range(0.1, 2.0, 0.05) var cleave_warning_duration: float = 0.6
## Bám nhẹ theo vị trí Player trong khoảng thời gian đầu rồi khóa vị trí + lóe sáng rìu (s).
@export_range(0.0, 0.8, 0.02) var cleave_track_duration: float = 0.25
## Khoảng trễ sau khi khóa vệt & rìu lóe sáng cho tới lúc lưỡi chém trên trời giáng xuống (s).
@export_range(0.05, 1.5, 0.02) var cleave_glow_to_strike_delay: float = 0.30
@export_range(3.0, 22.0, 0.5) var cleave_length: float = 11.5
@export_range(1.0, 6.0, 0.1) var cleave_width: float = 2.6
@export_range(0.08, 1.0, 0.02) var cleave_sweep_duration: float = 0.30
@export_range(1, 1000, 1) var cleave_damage: int = 200
@export_range(0.0, 24.0, 0.5) var cleave_knockback: float = 11.0
## Cường độ rung màn hình khi vệt chém trời giáng xuống (0..1).
@export_range(0.0, 1.0, 0.02) var cleave_screen_shake: float = 0.72
## Thời gian khựng hình cực ngắn đúng khoảnh khắc lưỡi chém trời chạm đất (s).
@export_range(0.0, 0.2, 0.01) var cleave_hitstop_duration: float = 0.04
## Góc nghiêng lưỡi chém khổng lồ giáng từ trên trời xuống (độ).
@export_range(5.0, 45.0, 1.0) var cleave_sky_slant_deg: float = 24.0
## Chiều cao cột/lưỡi chém đổ từ trên trời xuống mặt sân (m).
@export_range(8.0, 32.0, 0.5) var cleave_sky_height: float = 22.0

@export_group("2H Slam - Homing Frost Fissure & Impale")
@export_range(0.15, 1.5, 0.02) var slam_windup_speed: float = 0.42
@export_range(0.5, 2.5, 0.05) var slam_strike_speed: float = 1.25
## Mốc rìu bổ xuống chạm sàn trong Melee_2H_Slam (s).
@export_range(0.3, 2.5, 0.02) var slam_impact_time: float = 1.00
## Mốc giữ rìu cắm đất truyền năng lượng (s).
@export_range(0.4, 2.7, 0.02) var slam_hold_pose_time: float = 1.25
## Tốc độ phát đoạn đứng dậy mượt cuối clip Melee_2H_Slam (1.67s -> 2.83s) sau khi vệt nứt 4s kết thúc.
@export_range(0.4, 3.0, 0.05) var slam_recover_speed: float = 1.65
@export_range(0.3, 8.0, 0.1) var fissure_duration: float = 4.0
@export_range(1.5, 18.0, 0.1) var fissure_speed: float = 9.0
@export_range(30.0, 360.0, 5.0) var fissure_turn_rate_deg: float = 175.0
@export_range(0.6, 4.0, 0.05) var fissure_width: float = 1.65
@export_range(0.05, 0.5, 0.01) var fissure_spike_interval: float = 0.10
## Chiều cao cột băng mọc ở đuôi (cao hơn Player) làm vật cản không gây sát thương.
@export_range(1.2, 6.0, 0.1) var fissure_pillar_height: float = 3.2
@export_range(0.3, 2.0, 0.05) var fissure_pillar_radius: float = 0.72
@export_range(1, 1000, 1) var fissure_damage: int = 100
@export_range(1.0, 5.0, 0.1) var impale_lift_height: float = 2.6
@export_range(0.05, 0.6, 0.02) var impale_lift_time: float = 0.16
## Độ trễ trước khi toàn bộ băng đồng loạt tan vỡ và thả Player xuống đất sau khi bị đâm xuyên (s).
@export_range(0.05, 1.0, 0.02) var impale_shatter_delay: float = 0.2
## Cường độ rung màn hình khi bổ rìu chạm đất và khi đâm xuyên trúng Player (0..1).
@export_range(0.0, 1.0, 0.02) var slam_screen_shake: float = 0.56
## Thời gian khựng hình cực ngắn khi ngọn băng đâm xuyên trúng Player (s).
@export_range(0.0, 0.2, 0.01) var impale_hitstop_duration: float = 0.04

@export_group("Melee Block - Ice Aegis Stance")
@export_range(0.2, 1.5, 0.05) var block_windup_speed: float = 0.55
## Mốc giây trong clip Melee_Block (dài 1.067s) lúc tay trái đã dựng khiên chắn ngang ngực -> kích hoạt chặn ngay.
@export_range(0.05, 1.0, 0.02) var block_guard_active_clip_time: float = 0.32
@export_range(2.0, 20.0, 0.5) var block_duration: float = 12.0
@export_range(2.0, 20.0, 0.5) var block_reblock_duration: float = 10.0
## Nếu sau khoảng thời gian này không bị tấn công thì chủ động tung đòn Húc Khiên (hoặc Melee_Block_Attack nếu tắt húc).
@export_range(0.5, 8.0, 0.1) var block_idle_attack_interval: float = 3.0
## Bật Húc Khiên làm đòn chủ động khi không bị tấn công (10 tia chỉ bắn khi bị đánh vào khiên).
@export var block_idle_uses_charge: bool = true
## Thời gian trễ sau khi Player đánh trúng khiên (Melee_Block_Hit + khiên sáng lấp lánh) trước khi bắn 10 tia băng (s).
@export_range(0.04, 2.0, 0.02) var block_counter_volley_delay: float = 0.45
## Giữ tương thích resource cũ (.tres); thời gian lóe sáng tối thiểu trên khiên.
@export_range(0.05, 1.0, 0.02) var block_counter_flare_time: float = 0.2
## Mốc giây trong clip Melee_Block_Attack (dài 1.033s) đúng lúc đẩy khiên ra trước để bắn 10 tia băng.
@export_range(0.1, 1.0, 0.02) var block_attack_release_time: float = 0.48
## Thời gian nghỉ tối thiểu giữa 2 lần bắn 10 tia phản công để chống spam (s).
@export_range(0.2, 4.0, 0.05) var block_counter_cooldown: float = 1.1
@export_range(2.0, 32.0, 0.5) var block_melee_knockback: float = 16.0
@export_range(1, 24, 1) var block_shard_count: int = 10
@export_range(20.0, 180.0, 2.0) var block_shard_fan_angle_deg: float = 115.0
@export_range(6.0, 50.0, 0.5) var block_shard_speed: float = 22.0
@export_range(8.0, 50.0, 0.5) var block_shard_range: float = 34.0
@export_range(0.15, 1.5, 0.02) var block_shard_radius: float = 0.48
@export_range(1, 1000, 1) var block_shard_damage: int = 100
@export_range(0.0, 20.0, 0.5) var block_shard_knockback: float = 7.0
## Đứng im hở thân sau khi bị Lửa phá lần 1 (s).
@export_range(0.4, 5.0, 0.1) var block_fire_stagger_duration: float = 2.0
## Choáng ngắn + vỡ khiên khi bị Lửa phá lần 2 trước khi sang đòn kế (s).
@export_range(0.2, 4.0, 0.1) var block_second_break_stun_duration: float = 1.2

@export_group("Melee Block - Shield Charge")
## Thời gian gấu giữ khiên ra trước hiện đường cảnh báo mũi tên trước khi lao thẳng (s).
@export_range(0.2, 2.5, 0.05) var shield_charge_warning_duration: float = 0.78
## Bám nhẹ theo hướng Player trong khoảng thời gian đầu rồi khóa cứng hướng lao (s).
@export_range(0.0, 1.0, 0.02) var shield_charge_track_duration: float = 0.24
## Tốc độ xoay bám nhẹ hướng Player trước khi khóa đường cảnh báo (rad/s).
@export_range(0.5, 14.0, 0.2) var shield_charge_track_turn_speed: float = 3.8
## Tốc độ lao thẳng của gấu khi Húc Khiên (m/s).
@export_range(8.0, 55.0, 0.5) var shield_charge_speed: float = 28.0
## Bề rộng đường cảnh báo mũi tên & vùng va chạm khiên khi lao (m).
@export_range(1.2, 6.0, 0.1) var shield_charge_width: float = 2.8
## Quãng đường tối đa phòng sân không có tường bao quanh (trên arena 36x38 luôn chạm tường trước mức này).
@export_range(8.0, 90.0, 1.0) var shield_charge_max_distance: float = 58.0
@export_range(1, 1000, 1) var shield_charge_damage: int = 100
@export_range(2.0, 36.0, 0.5) var shield_charge_knockback: float = 18.0
## Tốc độ bật lùi nhẹ khi húc chạm tường trong khi vẫn giữ khiên (m/s).
@export_range(1.0, 16.0, 0.2) var shield_charge_wall_bounce_speed: float = 5.5
## Thời gian bật lùi ngắn khi chạm tường trước khi lập tức xoay về Player giữ khiên như cũ (s).
@export_range(0.08, 0.8, 0.02) var shield_charge_wall_bounce_duration: float = 0.24
@export_range(0.0, 1.0, 0.02) var shield_charge_screen_shake: float = 0.45

@export_group("Dual Daggers - Glacial X-Rift")
## Tốc độ phát đoạn đưa 2 dao găm bắt chéo lên ngực trước khi rạch vết nứt chữ X (BearActions/Claw_Windup).
@export_range(0.2, 1.8, 0.02) var xr_windup_speed: float = 0.72
## Tốc độ phát đoạn rạch bung 2 tay và thu về sau khi mở vết nứt chữ X.
@export_range(0.5, 2.5, 0.05) var xr_strike_speed: float = 1.35
## Mốc giây trong clip BearActions/Claw_Windup (dài 1.533s) đúng lúc 2 tay rạch chéo bung ra tạo vết nứt (s).
@export_range(0.2, 1.35, 0.02) var xr_release_time: float = 0.96
## Khoảng cách mở vết nứt phía trước ngực gấu (m).
@export_range(1.2, 6.0, 0.1) var xr_spawn_forward_offset: float = 2.6
## Độ cao lơ lửng của tâm vết nứt chữ X trên mặt sàn (m).
@export_range(1.0, 4.5, 0.05) var xr_hover_height: float = 2.15
## Hệ số kích thước mặt vết nứt không gian chữ X.
@export_range(0.8, 4.0, 0.05) var xr_rift_scale: float = 1.95
## Độ trễ sau khi rạch xong rồi vết nứt mới hoạt động độc lập và bắt đầu bắn (s).
@export_range(0.05, 1.5, 0.02) var xr_activation_delay: float = 0.20
## Thời gian vết nứt tự tồn tại và bắn tia băng liên tục về phía Player (s).
@export_range(0.5, 15.0, 0.1) var xr_barrage_duration: float = 5.0
## Chọn 1 trong 2 chế độ bắn của vết nứt: SINGLE_STREAM (liên thanh từng tia) hoặc BURST_VOLLEY (đợt nhiều tia quạt).
@export var xr_fire_mode: XRiftFireMode = XRiftFireMode.SINGLE_STREAM
## Khoảng nghỉ giữa 2 tia băng ở chế độ SINGLE_STREAM (s).
@export_range(0.08, 1.5, 0.02) var xr_stream_interval: float = 0.24
## Khoảng nghỉ giữa 2 đợt quạt ở chế độ BURST_VOLLEY (s).
@export_range(0.2, 2.5, 0.02) var xr_volley_interval: float = 0.72
## Số tia băng mỗi đợt ở chế độ BURST_VOLLEY.
@export_range(1, 9, 1) var xr_volley_count: int = 3
## Góc tỏa quạt của đợt bắn ở chế độ BURST_VOLLEY (độ).
@export_range(0.0, 120.0, 1.0) var xr_volley_spread_deg: float = 22.0
## Tốc độ bay của các tia băng bắn ra từ vết nứt (m/s).
@export_range(8.0, 70.0, 0.5) var xr_bolt_speed: float = 28.0
## Tầm bay tối đa của tia băng (m).
@export_range(8.0, 80.0, 1.0) var xr_bolt_range: float = 44.0
## Bán kính va chạm của mỗi tia băng (m).
@export_range(0.18, 1.4, 0.02) var xr_bolt_radius: float = 0.45
@export_range(1, 1000, 1) var xr_bolt_damage: int = 100
@export_range(0.0, 20.0, 0.5) var xr_bolt_knockback: float = 6.5
## Thời gian vết nứt xoay tròn 1 vòng 360 độ về mặt visual sau khi hết thời gian bắn (s).
@export_range(0.15, 2.0, 0.02) var xr_spin_duration: float = 0.55
## Thời gian lùi nhẹ về sau lấy đà & khóa hướng Player trước khi phóng thẳng (s).
@export_range(0.08, 1.2, 0.02) var xr_pullback_duration: float = 0.26
## Quãng đường lùi về sau lấy đà (m).
@export_range(0.0, 6.0, 0.1) var xr_pullback_distance: float = 1.85
## Tốc độ lao thẳng của vết nứt về phía Player & tường arena (m/s).
@export_range(12.0, 95.0, 1.0) var xr_dash_speed: float = 44.0
## Quãng bay tối đa nếu sân không có tường chắn (m).
@export_range(10.0, 100.0, 1.0) var xr_dash_max_distance: float = 56.0
## Bán kính va chạm trực diện trên đường lao tốc độ cao (m).
@export_range(0.5, 4.0, 0.05) var xr_dash_hit_radius: float = 1.45
@export_range(1, 1000, 1) var xr_dash_damage: int = 200
@export_range(0.0, 32.0, 0.5) var xr_dash_knockback: float = 14.0
## Bán kính vụ nổ băng AOE lớn khi vết nứt đập vào tường (m).
@export_range(1.5, 16.0, 0.25) var xr_explosion_aoe_radius: float = 6.2
@export_range(1, 1000, 1) var xr_explosion_damage: int = 200
@export_range(0.0, 36.0, 0.5) var xr_explosion_knockback: float = 18.0
## Cường độ rung màn hình khi vết nứt đập tường nổ lớn (0..1).
@export_range(0.0, 1.0, 0.02) var xr_explosion_screen_shake: float = 0.78
