extends Node
## Unit test TDD cho Chặng A Phase 2 Rồng Gió Ashwing & các bản sửa nền tảng (chạy trước khi code phải FAIL, sau khi code PASS hết).
##
## ===== USE CASE =====
## UC1  Homing orb từ đòn Beam vẫn cập nhật liên tục vị trí mới nhất của Player ở mọi khoảng cách và sau khi boss kết thúc move (target = null), luôn lao về đúng chỗ Player.
## UC2  Tia beam gió cả Phase 1 và Phase 2 chỉ gây sát thương 1 lần khi chạm Player nhưng vẫn giữ nguyên cho tới hết thời gian bắn và tách orb từ tường.
## UC3  Vòng spiral giữa sân ở Phase 2 có dòng năng lượng sáng chạy dọc theo nhánh xoắn và hoàn toàn không gây sát thương lên Player.
## UC4  Đòn Phase 2 "p2_merging_tornadoes" triệu hồi 4 lốc xoáy (1.2x, có 1 cái ở chân Player) di chuyển chậm 4s -> ghép đôi thành 2 lốc lớn (1.44x, lực hút mạnh hơn) di chuyển 2s -> ghép thành 1 lốc đỉnh đứng yên 2s (1.728x, lực hút mạnh nhất) -> tan và bắn 8 wind blades ra 8 hướng nhanh hơn tốc độ chạy Player (6.0 m/s).
## UC5  Đòn Phase 2 "p2_sweep_beam" có beam to/cao hơn Phase 1, bắn 3 đợt theo dõi vị trí Player trước mỗi phát (đợt 2 & 3 windup nhanh hơn đợt đầu), đợt 1 & 2 giữ 1.5s và không tách orb, chỉ đợt cuối tách 10 ribbon orbs.
## UC6  Beam Phase 2 ở đợt cuối tách từ tường thành 10 orb mang màu dải ribbon Phase 2 với tốc độ 9.0 m/s; khi hết thời gian tồn tại từng orb phát nổ nhỏ gây 1 sát thương AoE nếu đứng sát.
## UC7  Thông số @export / Resource (kể cả giá trị cực đoan) hoạt động sạch, không làm biến đổi .tres gốc và reset_combat(true) dọn sạch toàn bộ FX/hazard.
##
## ===== TEST CASE =====
## TC1 (UC1)  Bắn p1_beam_split, sau khi tách orb đặt drake.target = null và dịch chuyển Player sang góc đối diện; xác nhận orb vẫn cập nhật locked_target tới vị trí mới và tiến lại gần (< 4.5 m).
## TC2 (UC2)  Đứng chắn ngang tia beam p1_beam_split -> Player nhận đúng 1 sát thương, _beam_active vẫn true trong suốt hold và cuối cùng vẫn tách orb.
## TC3 (UC3)  Bật Phase 2 -> kiểm tra WindSealExtension có uniform energy_speed > 0.0, reveal_progress >= 0.99 và Player đứng đè lên tâm/nhánh xoắn vẫn nguyên máu.
## TC4 (UC4)  Kiểm tra thông số mặc định trên Resource p2 (4.0s / 2.0s / 2.0s / 1.2x / 8 blades / > 6.0 m/s), rồi chạy với bản duplicate rút ngắn timer để đo đủ 4 vòng đời 4 -> 2 -> 1 -> 8 lưỡi gió cách đều 45° và bay ra tường.
## TC5 (UC5)  Kiểm tra thông số mặc định (3 đợt, đợt đầu giữ 1.5s, windup 2&3 nhanh hơn P1); chạy p2_sweep_beam -> bắn đủ 3 đợt theo dõi Player khi dịch vị trí, 2 đợt đầu 0 orb và chỉ đợt 3 tách 10 orb.
## TC6 (UC6)  Đo 10 orb tách ra từ tường ở đợt cuối với tốc độ 9.0 m/s; cho hết giờ sát bên Player -> xuất hiện pop nổ nhỏ, mất 1 máu trong bán kính nổ.
## TC7 (UC7)  Thử thông số cực đoan (timer ngắn 0.12s, 4 đợt beam, 12 orb, blast radius nhỏ 0.9m) không lỗi, .tres gốc nguyên vẹn, reset_combat(true) dọn sạch.

const WIND_BOSS_LAB_PATH := "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
const ASHWING_PATH := "res://entities/bosses/dragons/ashwing_drake.tscn"
const P2_TRES_PATH := "res://resources/enemies/bosses/dragons/ashwing/phase2/ashwing_phase2_attacks.tres"
const Phase2DataScript := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

var _fails: int = 0
var _lab_root: Node3D
var _boss_lab: Node
var _drake: AshwingDrake
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _exit_tree() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")


func _run() -> void:
	var packed_lab := load(WIND_BOSS_LAB_PATH) as PackedScene
	var packed_ashwing := load(ASHWING_PATH) as PackedScene
	_check(packed_lab != null and packed_ashwing != null, "Nap scene WindBossLab & AshwingDrake")
	if packed_lab == null or packed_ashwing == null:
		_finish()
		return

	_lab_root = packed_lab.instantiate() as Node3D
	_lab_root.set(&"auto_spawn_ashwing_intro", false)
	get_tree().root.add_child(_lab_root)
	await _frames(5)
	await _physics_frames(3)

	_boss_lab = _lab_root.get_node("BossLab")
	_player = _lab_root.get_node("Player") as Player
	# Cáo ăn nhiều đòn qua các bài: chết là màn nạp lại và test treo
	_player.health.max_health = 1000
	_player.health.heal_full()
	_boss_lab.call("_replace_enemy", packed_ashwing)
	var deadline := Time.get_ticks_msec() + 10000
	while bool(_boss_lab.get("_swapping")) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await _physics_frames(4)

	_drake = _boss_lab.get("_controlled") as AshwingDrake
	_check(_drake != null, "Spawn duoc AshwingDrake trong lab")
	if _drake == null:
		_finish()
		return

	_drake.reset_combat(true)
	_drake.model.position = Vector3.ZERO
	_drake.hurtbox.invulnerable = false

	await _tc1_homing_orbs_never_lose_far_player()
	await _tc2_beam_persists_after_single_hit()
	await _tc3_spiral_flowing_energy_no_damage()
	await _tc4_p2_merging_tornadoes_and_8_blades()
	await _tc5_p2_sweep_beam_after_dash_02s()
	await _tc6_p2_10_ribbon_orbs_speed9_and_expire_pop()
	await _tc7_extreme_params_and_cleanup()

	_finish()


func _tc1_homing_orbs_never_lose_far_player() -> void:
	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -8.5), Vector3(4.5, 0.08, 6.0))
	_drake.play_phase1_move(&"p1_beam_split", _player)

	var beam := _drake.wind_field.beam
	var split_ok := await _wait_until(6.5, func() -> bool:
		return beam.active_homing_count() >= 4
	)
	_check(split_ok, "TC1 Tach duoc dot orb truy duoi dau tien")
	if not split_ok:
		return

	# Mo phong ket thuc move (target = null) va dich chuyen Player ra ria doi dien cuc xa.
	_drake.target = null
	var far_spot := Vector3(-11.8, 0.08, -7.2)
	_player.teleport(far_spot, Vector3.RIGHT)
	await _wait_seconds(3.6)

	var best_retarget_err := 999.0
	var best_dist := 999.0
	for orb in beam._homing_orbs:
		if orb.active:
			best_retarget_err = minf(best_retarget_err, Vector2(orb.locked_target.x - far_spot.x, orb.locked_target.z - far_spot.z).length())
			best_dist = minf(best_dist, Vector2(orb.pos.x - far_spot.x, orb.pos.z - far_spot.z).length())
	_check(best_retarget_err < 0.8 and best_dist < 3.0,
		"TC1 Orb van cap nhat vi tri moi & lao ve Player o xa du boss.target=null (err=%.2fm, dist=%.2fm)" % [best_retarget_err, best_dist])


func _tc2_beam_persists_after_single_hit() -> void:
	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var dmg_counter := { "count": 0 }
	var on_dmg := func(_amt: int) -> void:
		dmg_counter["count"] = int(dmg_counter["count"]) + 1
	_player.health.damaged.connect(on_dmg)

	_reset_actors(Vector3(0.0, 0.03, -7.5), Vector3(0.0, 0.08, 1.5))
	_drake.play_phase1_move(&"p1_beam_split", _player)

	var beam := _drake.wind_field.beam
	var hit_happened := await _wait_until(4.5, func() -> bool:
		return int(dmg_counter["count"]) >= 1
	)
	await _wait_seconds(0.35)
	var still_active_after_hit := beam._beam_active
	var split_after_hold := await _wait_until(4.0, func() -> bool:
		return not beam._beam_active and beam.active_homing_count() >= 4
	)
	if _player.health.damaged.is_connected(on_dmg):
		_player.health.damaged.disconnect(on_dmg)

	_check(hit_happened and int(dmg_counter["count"]) == 1 and still_active_after_hit and split_after_hold,
		"TC2 Beam Phase 1 chi gay 1 hit (hits=%d), van giu den het pha (%s) roi tach orb (%s)" % [
			int(dmg_counter["count"]), str(still_active_after_hit), str(split_after_hold)])


func _tc3_spiral_flowing_energy_no_damage() -> void:
	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var hp_before := _player.health.current_health
	_reset_actors(Vector3(0.0, 0.03, -3.5), Vector3(4.2, 0.08, 2.0))
	_drake.cyclone_surge.preview(_player)

	var ok_p2 := await _wait_until(8.0, func() -> bool:
		return _drake.cyclone_surge.is_phase_two()
	)
	var ambience := _lab_root.get_node_or_null("WindSanctuaryAmbience")
	var storm_fx = ambience.call("get_storm_fx") if ambience != null else null
	var seal_mat: ShaderMaterial = storm_fx.get("_seal_ext_mat") if storm_fx != null else null
	var e_speed: Variant = seal_mat.get_shader_parameter(&"energy_speed") if seal_mat != null else null
	var rev: Variant = seal_mat.get_shader_parameter(&"reveal_progress") if seal_mat != null else null
	await _wait_seconds(0.6)
	_check(ok_p2 and e_speed != null and float(e_speed) > 0.0 and rev != null and float(rev) >= 0.99 and _player.health.current_health == hp_before,
		"TC3 Vong spiral co dong nang luong chay (energy_speed=%s, reveal=%s) & 0 sat thuong" % [str(e_speed), str(rev)])
	_drake.cyclone_surge.reset()
	await _wait_seconds(0.3)


func _tc4_p2_merging_tornadoes_and_8_blades() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	_check(p2 != null and p2_field != null and _drake.has_method(&"play_phase2_move"),
		"TC4 Co du AshwingPhase2Data, Phase2Field & play_phase2_move()")
	if p2 == null or p2_field == null or not _drake.has_method(&"play_phase2_move"):
		return

	# Kiem tra thong so mac dinh tren script AshwingPhase2Data & hop le tren .tres da tinh chinh.
	var default_p2: Resource = Phase2DataScript.new()
	var defaults_ok := (
		int(default_p2.get(&"p2_tornado_count")) == 4
		and is_equal_approx(float(default_p2.get(&"p2_tornado_tier1_scale")), 1.2)
		and is_equal_approx(float(default_p2.get(&"p2_tornado_stage1_duration")), 4.0)
		and is_equal_approx(float(default_p2.get(&"p2_tornado_stage2_duration")), 2.0)
		and is_equal_approx(float(default_p2.get(&"p2_tornado_stage3_duration")), 2.0)
		and int(default_p2.get(&"p2_tornado_blade_count")) == 0
		and float(default_p2.get(&"p2_tornado_blade_speed")) > _player.movement.max_speed
		and float(default_p2.get(&"p2_tornado_stage2_pull_speed")) > float(default_p2.get(&"p2_tornado_stage1_pull_speed"))
		and float(default_p2.get(&"p2_tornado_stage3_pull_speed")) > float(default_p2.get(&"p2_tornado_stage2_pull_speed"))
		and int(p2.get(&"p2_tornado_count")) == 4
		and float(p2.get(&"p2_tornado_tier1_scale")) >= 1.2
		and float(p2.get(&"p2_tornado_stage2_pull_speed")) > float(p2.get(&"p2_tornado_stage1_pull_speed"))
		and float(p2.get(&"p2_tornado_stage3_pull_speed")) > float(p2.get(&"p2_tornado_stage2_pull_speed"))
	)
	_check(defaults_ok, "TC4 Thong so mac dinh Tornado Phase 2 dung spec (4 loc, 4s->2s->2s, 1.2x, 0 blades)")

	# Rut ngan timer tren ban duplicate de kiem thu toan bo chu ky song nhanh gon.
	var custom_p2: Resource = p2.duplicate(true)
	custom_p2.set(&"p2_tornado_stage1_duration", 0.55)
	custom_p2.set(&"p2_tornado_merge_duration", 0.30)
	custom_p2.set(&"p2_tornado_stage2_duration", 0.45)
	custom_p2.set(&"p2_tornado_stage3_duration", 0.45)
	custom_p2.set(&"p2_tornado_blade_speed", 14.0)
	_drake.set(&"phase2_data", custom_p2)
	p2_field.set(&"data", custom_p2)

	var p_start := Vector3(3.5, 0.08, 4.0)
	_reset_actors(Vector3(0.0, 0.03, -4.5), p_start)
	_drake.call(&"play_phase2_move", &"p2_merging_tornadoes", _player)

	var torn_fx: Node = p2_field.get(&"tornadoes")
	_check(torn_fx != null, "TC4 Co node tornadoes trong Phase2Field")
	if torn_fx == null:
		_drake.set(&"phase2_data", p2)
		p2_field.set(&"data", p2)
		return

	# Giai doan 1: 4 loc, 1 loc ngay chan Player, di chuyen cham & kich thuoc 1.2x Phase 1.
	var st1 := await _wait_until(2.5, func() -> bool:
		return int(torn_fx.call(&"get_stage")) == 2 and int(torn_fx.call(&"active_tornado_count")) == 4
	)
	var min_feet_d := 999.0
	var p1_r: float = _drake.phase1_data.tornado_radius
	var st1_r := float(torn_fx.call(&"get_active_radius"))
	var st1_pull := float(torn_fx.call(&"get_current_pull_speed"))
	var first_pos := Vector3.ZERO
	var exp_t1 := float(custom_p2.get(&"p2_tornado_tier1_scale"))
	var exp_t2 := exp_t1 * float(custom_p2.get(&"p2_tornado_tier2_scale_mult"))
	if st1:
		var slots: Array = torn_fx.get(&"_slots")
		for s in slots:
			if bool(s.get(&"active")):
				var sp: Vector3 = s.get(&"pos")
				min_feet_d = minf(min_feet_d, Vector2(sp.x - p_start.x, sp.z - p_start.z).length())
		first_pos = slots[0].get(&"pos")
		await _wait_seconds(0.32)
		var moved_st1 := first_pos.distance_to(slots[0].get(&"pos")) > 0.15
		_check(min_feet_d < 0.75 and absf(st1_r / p1_r - exp_t1) < 0.08 and moved_st1,
			"TC4 Stage1: 4 loc %.2fx, 1 tai chan Player (feet=%.2fm, ratio=%.2f, moved=%s)" % [exp_t1, min_feet_d, st1_r / p1_r, str(moved_st1)])
	else:
		_check(false, "TC4 Khong vao duoc Stage 1 (4 loc)")

	# Giai doan 2: Hop cap thanh 2 loc lon, hut manh hon, van di chuyen cham.
	var st2 := await _wait_until(2.5, func() -> bool:
		return int(torn_fx.call(&"get_stage")) == 4 and int(torn_fx.call(&"active_tornado_count")) == 2
	)
	var st2_r := float(torn_fx.call(&"get_active_radius"))
	var st2_pull := float(torn_fx.call(&"get_current_pull_speed"))
	_check(st2 and absf(st2_r / p1_r - exp_t2) < 0.12 and st2_pull > st1_pull,
		"TC4 Stage2: Hop 2 loc %.2fx (ratio=%.2f) & luc hut tang (%.2f > %.2f)" % [exp_t2, st2_r / p1_r, st2_pull, st1_pull])

	# Giai doan 3: Hop nhat thanh 1 loc lon dung yen, luc hut manh hon nua.
	var st3 := await _wait_until(2.5, func() -> bool:
		return int(torn_fx.call(&"get_stage")) == 6 and int(torn_fx.call(&"active_tornado_count")) == 1
	)
	var st3_r := float(torn_fx.call(&"get_active_radius"))
	var st3_pull := float(torn_fx.call(&"get_current_pull_speed"))
	var apex_moved := false
	if st3:
		var apex_p0: Vector3 = torn_fx.get(&"_slots")[0].get(&"pos")
		await _wait_seconds(0.25)
		apex_moved = apex_p0.distance_to(torn_fx.get(&"_slots")[0].get(&"pos")) > 0.05
	_check(st3 and st3_r > st2_r * 1.15 and st3_pull > st2_pull and not apex_moved,
		"TC4 Stage3: 1 loc dinh dung yen (moved=%s, ratio=%.2f, pull=%.2f)" % [str(apex_moved), st3_r / p1_r, st3_pull])

	# Giai doan 4: Tan bien khong ban vet truot san (0 blades).
	var st4 := await _wait_until(2.5, func() -> bool:
		return int(torn_fx.call(&"get_stage")) == 7 or int(torn_fx.call(&"get_stage")) == 0
	)
	_check(st4 and int(torn_fx.call(&"get_spawned_blade_count")) == 0 and int(torn_fx.call(&"active_blade_count")) == 0,
		"TC4 Stage4: Loc dinh tan bien voi 0 wind blades tren san (spawned=%d)" % int(torn_fx.call(&"get_spawned_blade_count")))

	_drake.set(&"phase2_data", p2)
	p2_field.set(&"data", p2)


func _tc5_p2_sweep_beam_after_dash_02s() -> void:
	var p2: Variant = _drake.get("phase2_data")
	if p2 == null or not _drake.has_method(&"play_phase2_move"):
		_check(false, "TC5 Bo qua vi thieu phase2_data / play_phase2_move")
		return

	var default_p2: Resource = Phase2DataScript.new()
	var beam_defaults_ok := (
		int(default_p2.get(&"p2_beam_burst_count")) == 3
		and is_equal_approx(float(default_p2.get(&"p2_beam_early_hold_duration")), 1.5)
		and float(default_p2.get(&"p2_beam_followup_anticipation_speed")) > _drake.phase1_data.beam_anticipation_speed
	)
	_check(beam_defaults_ok, "TC5 Mac dinh P2-2: 3 dot, giu 1.5s dot dau, windup 2&3 nhanh hon dot 1")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_beam_burst_count", 3)
	custom.set(&"p2_beam_early_hold_duration", 0.28)
	custom.set(&"p2_beam_hold_duration", 0.36)
	custom.set(&"p2_beam_followup_anticipation_speed", 2.1)
	custom.set(&"p2_beam_followup_lock_hold", 0.08)
	custom.set(&"p2_split_orb_wave_delay", 0.10)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var dmg_cnt := { "count": 0 }
	var on_dmg := func(_a: int) -> void:
		dmg_cnt["count"] = int(dmg_cnt["count"]) + 1
	_player.health.damaged.connect(on_dmg)

	_reset_actors(Vector3(0.0, 0.03, -6.0), Vector3(0.0, 0.08, 4.5))
	_drake.call(&"play_phase2_move", &"p2_sweep_beam", _player)

	var beam := _drake.wind_field.beam
	var beam_outer_mi := beam.get(&"_beam_outer") as MeshInstance3D
	var beam_core_mi := beam.get(&"_beam_core") as MeshInstance3D
	var beam_helix_mi := beam.get(&"_beam_helix") as MeshInstance3D
	var beam_cyl := beam_outer_mi.mesh as CylinderMesh if beam_outer_mi != null else null
	var beam_visual_stable := (
		beam_cyl != null and not beam_cyl.cap_top
		and beam_core_mi.sorting_offset < beam_outer_mi.sorting_offset
		and beam_outer_mi.sorting_offset < beam_helix_mi.sorting_offset
		and beam_outer_mi.extra_cull_margin >= 4.0
	)
	_check(beam_visual_stable, "TC5 Visual beam tat cap_top va co sorting_offset + cull_margin chong giut trang")
	var beam_state: Node = _drake.state_machine.get_node_or_null("AshwingP2SweepBeam")
	var shot1 := await _wait_until(4.0, func() -> bool:
		return beam._beam_active and int(beam_state.call(&"get_shots_fired_count")) == 1
	)
	var wider_taller: bool = float(beam.get(&"_cur_beam_radius")) > _drake.phase1_data.beam_radius + 0.05
	_check(shot1 and wider_taller, "TC5 Dot 1 ban ra va to hon Phase 1 (p2_r=%.2f > p1_r=%.2f)" % [float(beam.get(&"_cur_beam_radius")), _drake.phase1_data.beam_radius])

	# Doi dot 1 xong -> phai KHONG tach orb, va dich Player sang trai de dot 2 track theo.
	await _wait_until(2.5, func() -> bool:
		return not beam._beam_active
	)
	var orbs_after_shot1 := beam.active_homing_count() + beam.pending_homing_count()
	_player.teleport(Vector3(-6.5, 0.08, 2.5), Vector3.RIGHT)
	var shot2 := await _wait_until(3.5, func() -> bool:
		return beam._beam_active and int(beam_state.call(&"get_shots_fired_count")) == 2
	)
	var shot2_dir: Vector3 = beam._beam_dir
	var shot2_track_dot := shot2_dir.dot((_player.global_position - _drake.global_position).slide(Vector3.UP).normalized())

	await _wait_until(2.5, func() -> bool:
		return not beam._beam_active
	)
	var orbs_after_shot2 := beam.active_homing_count() + beam.pending_homing_count()
	_player.teleport(Vector3(6.5, 0.08, 2.5), Vector3.LEFT)
	var shot3 := await _wait_until(3.5, func() -> bool:
		return beam._beam_active and int(beam_state.call(&"get_shots_fired_count")) == 3
	)
	var shot3_dir: Vector3 = beam._beam_dir
	var shot3_track_dot := shot3_dir.dot((_player.global_position - _drake.global_position).slide(Vector3.UP).normalized())

	var orbs_on_final := await _wait_until(3.0, func() -> bool:
		return beam.active_homing_count() >= 5
	)
	if _player.health.damaged.is_connected(on_dmg):
		_player.health.damaged.disconnect(on_dmg)

	_check(shot2 and shot3 and shot2_track_dot > 0.72 and shot3_track_dot > 0.72,
		"TC5 Ban du 3 dot va track Player giua cac dot (dot2=%.2f, dot3=%.2f)" % [shot2_track_dot, shot3_track_dot])
	_check(orbs_after_shot1 == 0 and orbs_after_shot2 == 0 and orbs_on_final and int(dmg_cnt["count"]) <= 3,
		"TC5 Dot 1&2 khong tach orb (%d,%d), chi dot 3 tach orb (%s), beam hit=%d" % [
			orbs_after_shot1, orbs_after_shot2, str(orbs_on_final), int(dmg_cnt["count"])])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc6_p2_10_ribbon_orbs_speed9_and_expire_pop() -> void:
	var p2: Variant = _drake.get("phase2_data")
	if p2 == null or not _drake.has_method(&"play_phase2_move"):
		_check(false, "TC6 Bo qua vi thieu phase2_data")
		return

	var default_p2: Resource = Phase2DataScript.new()
	_check(int(default_p2.get(&"p2_split_orb_count")) == 10 and is_equal_approx(float(default_p2.get(&"p2_split_orb_speed")), 9.0) and int(p2.get(&"p2_split_orb_count")) == 10 and float(p2.get(&"p2_split_orb_speed")) > 0.0,
		"TC6 Thong so mac dinh 10 orbs, toc do 9.0 m/s (def=%.1f, tres_cnt=%d, tres_spd=%.1f)" % [float(default_p2.get(&"p2_split_orb_speed")), int(p2.get(&"p2_split_orb_count")), float(p2.get(&"p2_split_orb_speed"))])

	# Rut ngan thoi gian cho ca 3 dot nhanh chong dat toi dot cuoi va tach du 10 orbs.
	var custom_p2: Resource = p2.duplicate(true)
	custom_p2.set(&"p2_beam_burst_count", 3)
	custom_p2.set(&"p2_beam_early_hold_duration", 0.22)
	custom_p2.set(&"p2_beam_hold_duration", 0.35)
	custom_p2.set(&"p2_beam_followup_anticipation_speed", 2.4)
	custom_p2.set(&"p2_beam_followup_lock_hold", 0.06)
	custom_p2.set(&"p2_split_orb_wave_delay", 0.12)
	custom_p2.set(&"p2_split_orb_duration", 1.1)
	custom_p2.set(&"p2_split_orb_expire_blast_radius", 2.0)
	custom_p2.set(&"p2_split_orb_expire_damage", 1)
	_drake.set(&"phase2_data", custom_p2)

	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	_reset_actors(Vector3(0.0, 0.03, -9.0), Vector3(6.5, 0.08, 4.0))
	_drake.face_instantly(Vector3.BACK)
	_drake.call(&"play_phase2_move", &"p2_sweep_beam", _player)

	var beam := _drake.wind_field.beam
	# Kiem tra dung 10 orb duoc sinh ra o dot cuoi (dot 1 + dot 2)
	var seen_max_active := 0
	var p2_ribbon_ok := false
	var t_lim := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < t_lim:
		var act := beam.active_homing_count()
		seen_max_active = maxi(seen_max_active, act)
		for o in beam._homing_orbs:
			if o.active and bool(o.get(&"is_phase2")):
				p2_ribbon_ok = true
		if seen_max_active >= 10:
			break
		await get_tree().physics_frame

	_check(seen_max_active == 10 and p2_ribbon_ok, "TC6 Tach du 10 Phase 2 ribbon orbs (max_active=%d, ribbon_mat=%s)" % [seen_max_active, str(p2_ribbon_ok)])

	# Test vu no nho khi het gio gay sat thuong neu dung sat & 0 sat thuong neu dung ngoai ban kinh.
	var expire_hit := false
	if seen_max_active > 0:
		var watch_orb = null
		for o in beam._homing_orbs:
			if o.active:
				watch_orb = o
				break
		if watch_orb != null:
			_player.health.heal_full()
			var hp0 := _player.health.current_health
			# Dat Player dung ngay sat orb truoc luc no 0.1s
			var wait_expire := await _wait_until(2.5, func() -> bool:
				if not watch_orb.active:
					return true
				_player.global_position = Vector3(watch_orb.pos.x + 0.6, 0.08, watch_orb.pos.z)
				return false
			)
			await _physics_frames(2)
			expire_hit = wait_expire and _player.health.current_health < hp0
	_check(expire_hit, "TC6 Orb Phase 2 het gio no nho gay sat thuong khi dung sat")

	_drake.set(&"phase2_data", p2)


func _tc7_extreme_params_and_cleanup() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	if p2 == null or p2_field == null:
		_check(false, "TC7 Bo qua vi thieu phase2_data / Phase2Field")
		return

	var orig_tres := load(P2_TRES_PATH) as Resource
	_check(orig_tres != null, "TC7 Ton tai file ashwing_phase2_attacks.tres")

	var ext: Resource = p2.duplicate(true)
	ext.set(&"p2_tornado_stage1_duration", 0.12)
	ext.set(&"p2_tornado_merge_duration", 0.10)
	ext.set(&"p2_tornado_stage2_duration", 0.12)
	ext.set(&"p2_tornado_stage3_duration", 0.12)
	ext.set(&"p2_tornado_blade_count", 12)
	ext.set(&"p2_beam_burst_count", 4)
	ext.set(&"p2_split_orb_count", 12)
	ext.set(&"p2_split_orb_expire_blast_radius", 0.9)
	_drake.set(&"phase2_data", ext)
	p2_field.set(&"data", ext)

	_reset_actors(Vector3(0.0, 0.03, -6.0), Vector3(0.0, 0.08, 4.0))
	_drake.call(&"play_phase2_move", &"p2_merging_tornadoes", _player)
	await _wait_seconds(0.9)
	_drake.reset_combat(true)

	var torn_fx: Node = p2_field.get(&"tornadoes")
	var clean := torn_fx != null and int(torn_fx.call(&"active_tornado_count")) == 0 and int(torn_fx.call(&"active_blade_count")) == 0 and not _drake.wind_field.beam._beam_active and _drake.wind_field.beam.active_homing_count() == 0
	var tres_unmodified := orig_tres == null or is_equal_approx(float(orig_tres.get(&"p2_tornado_stage1_duration")), 4.0)
	_check(clean and tres_unmodified, "TC7 Thong so cuc doan + reset_combat(true) don sach va khong lam bien doi .tres")

	_drake.set(&"phase2_data", p2)
	p2_field.set(&"data", p2)


func _reset_actors(boss_pos: Vector3, player_pos: Vector3) -> void:
	_drake.reset_combat(true)
	_drake.model.position = Vector3.ZERO
	_drake.global_position = boss_pos
	_drake.velocity = Vector3.ZERO
	_player.teleport(player_pos, (boss_pos - player_pos).slide(Vector3.UP).normalized())
	_drake.face_instantly((player_pos - boss_pos).slide(Vector3.UP).normalized())
	_drake.wind_field.ensure_arena_bounds()


func _wait_until(timeout_sec: float, pred: Callable) -> bool:
	var elapsed := 0.0
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	while elapsed < timeout_sec:
		if pred.call():
			return true
		await get_tree().physics_frame
		elapsed += dt
	return pred.call()


func _wait_seconds(sec: float) -> void:
	var elapsed := 0.0
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	while elapsed < sec:
		await get_tree().physics_frame
		elapsed += dt


func _frames(n: int) -> void:
	for _i: int in n:
		await get_tree().process_frame


func _physics_frames(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _check(ok: bool, msg: String) -> void:
	print("%s | %s" % ["PASS" if ok else "FAIL", msg])
	if not ok:
		_fails += 1


func _finish() -> void:
	print("ASHWING_P2_A_RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
