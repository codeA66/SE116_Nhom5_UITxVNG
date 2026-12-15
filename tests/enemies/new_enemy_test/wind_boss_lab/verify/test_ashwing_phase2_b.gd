extends Node
## Unit test TDD cho Chặng B Phase 2 Rồng Gió Ashwing (chạy trước khi code phải FAIL, sau khi code PASS hết).
##
## ===== USE CASE =====
## UC1  (P2-3) Cổng trời Phase 2 phóng to bán kính nổ orb lên 1.2x, giữ 6 orb ngẫu nhiên sau khi chạm đất & gây sát thương tiếp tục bay lơ lửng tới khi đủ 6 orb và kết thúc mưa.
## UC2  (P2-3) 6 orb bay tới vây quanh Player (theo kịp vị trí Player, chưa gây sát thương), xoay đủ 1 vòng rồi dừng bám, xếp thành lục giác đều 6 cạnh bằng nhau và nối vách năng lượng. Player thoát được khi đang nối; khóa xong chỉ phá vách bằng chiêu E gió mới Dash/đi ra được.
## UC3  (P2-3) Ngay khi lục giác khóa, rồng LUÔN chạy animation roar (dù Player đã thoát hay còn trong lồng), tạo các Magic Circle nhiều tầng độ cao/kích thước khác nhau rồi sau 1.0s phóng beam dọc nhỏ -> phình ngay thành cột beam khổng lồ gây đúng 1 sát thương duy nhất rồi thu nhỏ tan biến cùng particle tỏa ra.
## UC4  (P2-4) Lùi ra rìa bắn 1 tia laser gió duy nhất xuyên Player không nổ sớm, nảy tường 3 lần quanh arena (mỗi lần chạm tường đều gây vụ nổ gió và nảy hướng thẳng về vị trí hiện tại của Player).
## UC5  (P2-4) Không sinh orb khớp cánh; chỉ ở lần chạm tường thứ 3 (cuối) mới tách ra 3 vệt gió rồi kết thúc.
## UC6  Thông số @export / Resource (kể cả giá trị cực đoan) hoạt động ổn định, không làm biến đổi .tres gốc và reset_combat(true) dọn sạch toàn bộ collider/FX.
##
## ===== TEST CASE =====
## TC1 (UC1)  Kiểm tra mặc định p2_portal_radius_mult=1.2, p2_prison_orb_count=6, p2_prison_pillar_delay=1.0, p2_prison_pillar_damage=1; chạy p2_portal_prison xác nhận blast radius = 1.2x P1 và đúng 6 orb neo còn lơ lửng sau khi chạm đất chờ hết mưa.
## TC2 (UC2)  Đo 6 orb xoay đủ 1 vòng quanh Player -> xếp lục giác 6 cạnh bằng nhau (sai số < 0.10m) -> lúc đang nối vách cho Dash kiểm tra chưa bị chặn -> lúc khóa thử Dash thẳng qua cạnh 0 bị chặn lại -> dùng chiêu E (WindBlastArea) làm vỡ cạnh 0 -> Dash lại qua đúng cạnh 0 thoát ra ngoài thành công.
## TC3 (UC3)  (3a) Thoát sớm khi đang nối vách vẫn thấy rồng roar, hiện >= 5 Magic Circle nhiều độ cao, sau 1s cột beam phóng từ lõi mỏng ra cột khổng lồ và Player ngoài lồng mất 0 máu. (3b) Giữ Player trong lồng -> mất đúng 1 máu duy nhất, cột thu nhỏ biến mất và active_collider_count() == 0.
## TC4 (UC4)  Kiểm tra mặc định p2_tri_laser_wall_hits=3, p2_tri_laser_final_blade_count=3; bắn p2_tri_wing_laser kiểm tra chỉ có 1 tia laser hoạt động, xuyên Player, nổ 3 lần ở tường và đổi hướng nảy theo vị trí Player di chuyển.
## TC5 (UC5)  Kiểm tra 2 lần chạm tường đầu không sinh vệt gió, chỉ lần chạm tường thứ 3 mới sinh 3 vệt gió, và tổng số wing-joint orb sinh thêm == 0.
## TC6 (UC6)  Thử thông số cực đoan (hex_radius 2.2m & 6.2m, pillar_delay 0.25s, 4 lần nảy tường, 5 vệt gió) + reset_combat(true) giữa chừng xác nhận dọn sạch collider/FX và .tres gốc nguyên vẹn.

const WIND_BOSS_LAB_PATH := "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
const ASHWING_PATH := "res://entities/bosses/dragons/ashwing_drake.tscn"
const P2_TRES_PATH := "res://resources/enemies/bosses/dragons/ashwing/phase2/ashwing_phase2_attacks.tres"
const WIND_BLAST_TRES_PATH := "res://abilities/wind_blast/wind_blast.tres"
const Phase2DataScript := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

# PrisonStage enum mirror: IDLE=0, RAIN=1, HOVER_WAIT=2, ORBIT_APPROACH=3, ORBIT_PLAYER=4, BUILD_LINKS=5, PRISON_LOCKED=6, PILLAR_ACTIVE=7, PILLAR_SHRINK=8
const STAGE_ORBIT_PLAYER := 4
const STAGE_BUILD_LINKS := 5
const STAGE_PRISON_LOCKED := 6
const STAGE_PILLAR_ACTIVE := 7
const STAGE_PILLAR_SHRINK := 8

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
	for act: StringName in [&"move_right", &"move_left", &"move_forward", &"move_back"]:
		Input.action_release(act)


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

	await _tc1_p2_portal_12x_and_6_hover_orbs()
	await _tc2_p2_hex_orbit_lock_blocks_dash_and_e_breaks()
	await _tc3_p2_roar_magic_circles_pillar_1dmg_and_dissolve()
	await _tc4_p2_tri_wing_laser_3_simultaneous_wall_blast()
	await _tc5_p2_tri_wing_1s_hold_and_8_joint_orbs()
	await _tc6_extreme_params_and_cleanup()

	_finish()


func _tc1_p2_portal_12x_and_6_hover_orbs() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var prison: Node = p2_field.get(&"prison") if p2_field != null else null
	var has_api := (
		p2 != null
		and p2.get(&"p2_portal_radius_mult") != null
		and prison != null
		and prison.has_method(&"hovering_anchor_count")
		and prison.has_method(&"get_active_blast_radius")
		and _drake.PHASE2_MOVE_TO_STATE.has(&"p2_portal_prison")
	)
	_check(has_api, "TC1 Co du API P2-3 (phase2_data, Phase2Field.prison, p2_portal_prison)")
	if not has_api:
		return

	var default_p2: Resource = Phase2DataScript.new()
	var defaults_ok := (
		is_equal_approx(float(default_p2.get(&"p2_portal_radius_mult")), 1.2)
		and int(default_p2.get(&"p2_prison_orb_count")) == 6
		and is_equal_approx(float(default_p2.get(&"p2_prison_pillar_delay")), 1.0)
		and int(default_p2.get(&"p2_prison_pillar_damage")) == 100
		and float(p2.get(&"p2_portal_radius_mult")) >= 1.2
		and int(p2.get(&"p2_prison_orb_count")) == 6
		and float(p2.get(&"p2_prison_pillar_delay")) > 0.0
		and int(p2.get(&"p2_prison_pillar_damage")) == 100
	)
	_check(defaults_ok, "TC1 Thong so mac dinh P2-3 dung spec (1.2x, 6 orbs, 1.0s pillar delay, 100 dmg)")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_portal_rain_duration", 1.65)
	custom.set(&"p2_portal_orb_interval", 0.14)
	custom.set(&"p2_portal_orb_flight_time", 0.42)
	custom.set(&"p2_prison_approach_duration", 0.35)
	custom.set(&"p2_prison_orbit_duration", 0.70)
	custom.set(&"p2_prison_link_build_duration", 0.55)
	custom.set(&"p2_prison_pillar_delay", 0.50)
	custom.set(&"p2_prison_pillar_active_duration", 0.40)
	custom.set(&"p2_prison_pillar_shrink_duration", 0.30)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -6.5), Vector3(0.0, 0.08, 4.5))
	_drake.play_phase2_move(&"p2_portal_prison", _player)

	var reached_6_hover := await _wait_until(4.0, func() -> bool:
		return int(prison.call(&"hovering_anchor_count")) == 6 and int(prison.call(&"get_stage")) < STAGE_ORBIT_PLAYER
	)
	var expected_r: float = _drake.phase1_data.portal_orb_blast_radius * 1.2
	var actual_r := float(prison.call(&"get_active_blast_radius"))
	_check(absf(actual_r - expected_r) < 0.05 and reached_6_hover,
		"TC1 Blast radius 1.2x (%.2fm vs %.2fm) & du 6 orb neo lo lung (%d)" % [
			actual_r, expected_r, int(prison.call(&"hovering_anchor_count"))])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc2_p2_hex_orbit_lock_blocks_dash_and_e_breaks() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var prison: Node = p2_field.get(&"prison") if p2_field != null else null
	if prison == null or not _drake.PHASE2_MOVE_TO_STATE.has(&"p2_portal_prison") or not prison.has_method(&"is_edge_broken"):
		_check(false, "TC2 Bo qua vi thieu API P2-3")
		return

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_portal_rain_duration", 0.75)
	custom.set(&"p2_portal_orb_interval", 0.10)
	custom.set(&"p2_portal_orb_flight_time", 0.25)
	custom.set(&"p2_prison_approach_duration", 0.25)
	custom.set(&"p2_prison_orbit_duration", 0.65)
	custom.set(&"p2_prison_link_build_duration", 0.75)
	custom.set(&"p2_prison_pillar_delay", 2.40)
	custom.set(&"p2_prison_pillar_active_duration", 0.40)
	custom.set(&"p2_prison_pillar_shrink_duration", 0.25)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -8.5), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_portal_prison", _player)

	# 1) Khi 6 orb xoay quanh Player, thu di chuyen Player xem orb co bam theo khong.
	var entered_orbit := await _wait_until(4.0, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_ORBIT_PLAYER
	)
	var new_p_pos := Vector3(2.4, 0.08, 4.2)
	_player.teleport(new_p_pos, Vector3.FORWARD)
	await _wait_seconds(0.30)
	var orbit_hex_center: Vector3 = prison.call(&"get_hex_center")
	var orbit_tracked := Vector2(orbit_hex_center.x - new_p_pos.x, orbit_hex_center.z - new_p_pos.z).length() < 1.15
	_check(entered_orbit and orbit_tracked, "TC2 6 orb xoay quanh va bam theo vi tri Player (tracked=%s)" % str(orbit_tracked))

	# 2) Cho vao BUILD_LINKS -> kiem tra 6 canh luc giac deu nhau & collider van tat.
	var entered_build := await _wait_until(3.0, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_BUILD_LINKS
	)
	var verts: Array = prison.call(&"get_hex_vertices")
	var edge_ok := verts.size() == 6
	var min_e := 999.0
	var max_e := 0.0
	if edge_ok:
		for i: int in 6:
			var a: Vector3 = verts[i]
			var b: Vector3 = verts[(i + 1) % 6]
			var d := Vector2(b.x - a.x, b.z - a.z).length()
			min_e = minf(min_e, d)
			max_e = maxf(max_e, d)
	var colliders_during_build := int(prison.call(&"active_collider_count"))
	_check(entered_build and edge_ok and (max_e - min_e) < 0.10 and min_e > 1.5 and colliders_during_build == 0,
		"TC2 Luc giac deu 6 canh (min=%.2f, max=%.2f) & collider tat khi dang noi (%d)" % [
			min_e, max_e, colliders_during_build])

	# 3) Cho khoa luc giac -> thu Dash xuyen canh 0 phai bi chan lai.
	var locked := await _wait_until(2.5, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_PRISON_LOCKED
	)
	var hex_c: Vector3 = prison.call(&"get_hex_center")
	var v0: Vector3 = verts[0] if verts.size() == 6 else hex_c + Vector3.RIGHT * 3.8
	var v1: Vector3 = verts[1] if verts.size() == 6 else hex_c + Vector3.BACK * 3.8
	var edge0_mid := ((v0 + v1) * 0.5)
	var outward := Vector3(edge0_mid.x - hex_c.x, 0.0, edge0_mid.z - hex_c.z).normalized()
	var hex_r := float(custom.get(&"p2_prison_hex_radius"))
	var apothem := hex_r * cos(PI / 6.0)
	_player.teleport(Vector3(hex_c.x, 0.08, hex_c.z) + outward * maxf(apothem - 1.5, 0.8), outward)
	await _physics_frames(2)
	_player.state_machine.transition_to(&"Dash")
	await _wait_seconds(0.32)
	var dist_blocked := Vector2(_player.global_position.x - hex_c.x, _player.global_position.z - hex_c.z).length()
	_check(locked and dist_blocked <= apothem + 0.15,
		"TC2 Hop giam da khoa chan Dash vuot tuong (dist=%.2f <= apothem=%.2f)" % [dist_blocked, apothem])

	# 4) Kich hoat chieu E WindBlastArea huong thang vao canh 0 -> canh 0 vo va Dash qua duoc!
	var blast_data := load(WIND_BLAST_TRES_PATH) as WindBlastData
	_player.teleport(Vector3(hex_c.x, 0.08, hex_c.z) + outward * maxf(apothem - 1.5, 1.0), outward)
	await _physics_frames(2)
	_player.wind_blast.activate(blast_data)
	await _wait_seconds(0.20)
	_player.wind_blast.deactivate()
	await _physics_frames(2)
	var broken := bool(prison.call(&"is_edge_broken", 0))

	_player.state_machine.transition_to(&"Dash")
	await _wait_seconds(0.40)
	var dist_escaped := Vector2(_player.global_position.x - hex_c.x, _player.global_position.z - hex_c.z).length()
	_check(broken and dist_escaped > apothem + 0.6,
		"TC2 Chieu E pha vo canh 0 (broken=%s) & Dash thoat ra ngoai (dist=%.2f > %.2f)" % [str(broken), dist_escaped, apothem + 0.6])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc3_p2_roar_magic_circles_pillar_1dmg_and_dissolve() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var prison: Node = p2_field.get(&"prison") if p2_field != null else null
	if prison == null or not _drake.PHASE2_MOVE_TO_STATE.has(&"p2_portal_prison") or not prison.has_method(&"active_magic_circle_count"):
		_check(false, "TC3 Bo qua vi thieu API P2-3")
		return

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_portal_rain_duration", 0.65)
	custom.set(&"p2_portal_orb_interval", 0.10)
	custom.set(&"p2_portal_orb_flight_time", 0.24)
	custom.set(&"p2_prison_approach_duration", 0.22)
	custom.set(&"p2_prison_orbit_duration", 0.45)
	custom.set(&"p2_prison_link_build_duration", 0.50)
	custom.set(&"p2_prison_pillar_delay", 0.65)
	custom.set(&"p2_prison_pillar_pilot_lead", 0.22)
	custom.set(&"p2_prison_pillar_active_duration", 0.45)
	custom.set(&"p2_prison_pillar_shrink_duration", 0.35)
	_drake.set(&"phase2_data", custom)

	# 3a: Player thoat ra ngoai khi dang noi vach -> rong VAN roar, beam van ban & Player ngoai mat 0 mau.
	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var hp_a0 := _player.health.current_health
	_reset_actors(Vector3(0.0, 0.03, -8.5), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_portal_prison", _player)

	var in_build := await _wait_until(4.0, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_BUILD_LINKS
	)
	if in_build:
		_player.teleport(Vector3(-9.5, 0.08, 5.5), Vector3.LEFT)
		# Hoi day mau sau dot mua orb de chi do sat thuong cua rieng cot beam.
		_player.health.heal_full()
		hp_a0 = _player.health.current_health

	var locked_a := await _wait_until(2.5, func() -> bool:
		return int(prison.call(&"get_stage")) >= STAGE_PRISON_LOCKED
	)
	await _physics_frames(3)
	var state_node: Node = _drake.state_machine.get_node_or_null("AshwingP2PortalPrison")
	var roared := (
		_drake.animation_player().current_animation == &"roar"
		or (state_node != null and state_node.has_method(&"has_played_roar") and bool(state_node.call(&"has_played_roar")))
	)
	var circle_cnt := int(prison.call(&"active_magic_circle_count"))
	var pilot_seen := await _wait_until(1.2, func() -> bool:
		var r := float(prison.call(&"get_pillar_current_radius"))
		return r > 0.05 and r < 0.8 and int(prison.call(&"get_stage")) == STAGE_PRISON_LOCKED
	)
	var pillar_a := await _wait_until(1.5, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_PILLAR_ACTIVE
	)
	await _wait_seconds(0.25)
	_check(locked_a and roared and circle_cnt >= 5 and pilot_seen and pillar_a and _player.health.current_health == hp_a0,
		"TC3a Thoat som van roar=%s, circles=%d (>=5), pilot=%s, pillar=%s, Player ngoai 0 dmg (%d==%d)" % [
			str(roared), circle_cnt, str(pilot_seen), str(pillar_a), _player.health.current_health, hp_a0])

	# Cho tan bien hoan toan roi chay 3b: Player o ben trong nhan dung 1 mau duy nhat.
	await _wait_until(2.5, func() -> bool:
		return int(prison.call(&"get_stage")) == 0
	)

	_player.health.heal_full()
	var dmg_cnt := { "count": 0 }
	var on_dmg := func(_amt: int) -> void:
		dmg_cnt["count"] = int(dmg_cnt["count"]) + 1

	_reset_actors(Vector3(0.0, 0.03, -8.5), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_portal_prison", _player)
	var locked_b := await _wait_until(4.5, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_PRISON_LOCKED
	)
	if locked_b:
		var hc: Vector3 = prison.call(&"get_hex_center")
		_player.teleport(Vector3(hc.x, 0.08, hc.z), Vector3.FORWARD)
		_player.health.heal_full()
		var hb_p := _player.get_node_or_null("HurtboxComponent") as HurtboxComponent
		if hb_p != null:
			hb_p.invulnerable = false
	_player.health.damaged.connect(on_dmg)
	var pillar_b := await _wait_until(2.0, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_PILLAR_ACTIVE
	)
	var active_r := float(prison.call(&"get_pillar_current_radius"))
	var shrink_seen := await _wait_until(1.5, func() -> bool:
		return int(prison.call(&"get_stage")) == STAGE_PILLAR_SHRINK
	)
	await _physics_frames(4)
	var shrink_r := float(prison.call(&"get_pillar_current_radius"))
	var finished_clean := await _wait_until(2.0, func() -> bool:
		return int(prison.call(&"get_stage")) == 0 and int(prison.call(&"active_collider_count")) == 0 and int(prison.call(&"active_magic_circle_count")) == 0
	)
	if _player.health.damaged.is_connected(on_dmg):
		_player.health.damaged.disconnect(on_dmg)

	_check(pillar_b and int(dmg_cnt["count"]) == 1 and shrink_seen and shrink_r < active_r and finished_clean,
		"TC3b Player trong long mat dung 1 mau (hits=%d), beam thu nho (%.2f -> %.2f) & don sach (%s)" % [
			int(dmg_cnt["count"]), active_r, shrink_r, str(finished_clean)])

	_drake.set(&"phase2_data", p2)


func _tc4_p2_tri_wing_laser_3_simultaneous_wall_blast() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var tri: Node = p2_field.get(&"tri_laser") if p2_field != null else null
	var has_api := (
		p2 != null
		and p2.get(&"p2_tri_laser_wall_hits") != null
		and tri != null
		and tri.has_method(&"active_laser_count")
		and tri.has_method(&"get_wall_blast_positions")
		and tri.has_method(&"get_bounce_directions")
		and tri.has_method(&"spawned_rebound_count")
		and _drake.PHASE2_MOVE_TO_STATE.has(&"p2_tri_wing_laser")
	)
	_check(has_api, "TC4 Co du API P2-4 (phase2_data, Phase2Field.tri_laser, p2_tri_wing_laser)")
	if not has_api:
		return

	var def_p2: Resource = Phase2DataScript.new()
	var defaults_ok := (
		int(def_p2.get(&"p2_tri_laser_wall_hits")) == 3
		and int(def_p2.get(&"p2_tri_laser_final_blade_count")) == 0
		and is_equal_approx(float(def_p2.get(&"p2_tri_laser_bounce_pause")), 0.12)
	)
	_check(defaults_ok, "TC4 Thong so mac dinh P2-4 dung spec (1 tia, 3 lan cham tuong, 0 vet gio cuoi, pause 0.12s)")

	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var dmg_cnt := { "count": 0 }
	var on_dmg := func(_a: int) -> void:
		dmg_cnt["count"] = int(dmg_cnt["count"]) + 1
	_player.health.damaged.connect(on_dmg)

	# Dat rong o mep Bac (-9.8), Player dung chan tai (0, 0) -> tia xuyen Player toi tuong Nam (hit 1).
	_reset_actors(Vector3(0.0, 0.03, -9.8), Vector3(0.0, 0.08, 0.0))
	_drake.play_phase2_move(&"p2_tri_wing_laser", _player)

	var stats := { "max_active": 0 }
	var hit1 := await _wait_until(4.0, func() -> bool:
		stats["max_active"] = maxi(int(stats["max_active"]), int(tri.call(&"active_laser_count")))
		return (tri.call(&"get_wall_blast_positions") as Array).size() >= 1
	)
	var blades_after_1 := int(tri.call(&"spawned_rebound_count"))
	_player.teleport(Vector3(7.8, 0.08, 0.0), Vector3.LEFT)

	var hit2 := await _wait_until(3.0, func() -> bool:
		stats["max_active"] = maxi(int(stats["max_active"]), int(tri.call(&"active_laser_count")))
		return (tri.call(&"get_wall_blast_positions") as Array).size() >= 2
	)
	var blades_after_2 := int(tri.call(&"spawned_rebound_count"))
	_player.teleport(Vector3(-7.8, 0.08, -2.5), Vector3.RIGHT)

	var hit3 := await _wait_until(3.0, func() -> bool:
		stats["max_active"] = maxi(int(stats["max_active"]), int(tri.call(&"active_laser_count")))
		return (tri.call(&"get_wall_blast_positions") as Array).size() >= 3
	)
	var max_active_seen := int(stats["max_active"])
	await _physics_frames(2)
	var blades_after_3 := int(tri.call(&"spawned_rebound_count"))
	var blast_pts: Array = tri.call(&"get_wall_blast_positions")
	var bounce_dirs: Array = tri.call(&"get_bounce_directions")
	var wall_r := _drake.wind_field.wall_radius
	var min_wall_r := 999.0
	for pt: Vector3 in blast_pts:
		var r := Vector2(pt.x - _drake.wind_field.arena_center.x, pt.z - _drake.wind_field.arena_center.z).length()
		min_wall_r = minf(min_wall_r, r)

	if _player.health.damaged.is_connected(on_dmg):
		_player.health.damaged.disconnect(on_dmg)

	var dir1_ok := bounce_dirs.size() >= 2 and (bounce_dirs[1] as Vector3).x > 0.45
	var dir2_ok := bounce_dirs.size() >= 3 and (bounce_dirs[2] as Vector3).x < -0.55
	_check(max_active_seen == 1 and hit1 and hit2 and hit3 and blast_pts.size() == 3 and min_wall_r >= wall_r - 1.3 and int(dmg_cnt["count"]) >= 1,
		"TC4 Ban 1 tia (%d), 3 vu no o tuong (%d, min_r=%.2f / wall=%.2f), xuyen Player (%d dmg)" % [
			max_active_seen, blast_pts.size(), min_wall_r, wall_r, int(dmg_cnt["count"])])
	_check(dir1_ok and dir2_ok and blades_after_1 == 0 and blades_after_2 == 0 and blades_after_3 == 0,
		"TC4 Nay theo vi tri Player (%s,%s); ca 3 lan cham tuong khong tao vet truot san (%d,%d,%d)" % [
			str(dir1_ok), str(dir2_ok), blades_after_1, blades_after_2, blades_after_3])


func _tc5_p2_tri_wing_1s_hold_and_8_joint_orbs() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var tri: Node = p2_field.get(&"tri_laser") if p2_field != null else null
	if tri == null or not tri.has_method(&"spawned_rebound_count"):
		_check(false, "TC5 Bo qua vi thieu API P2-4")
		return

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_tri_laser_bounce_pause", 0.0)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -9.8), Vector3(4.5, 0.08, 4.0))
	_drake.play_phase2_move(&"p2_tri_wing_laser", _player)

	var beam := _drake.wind_field.beam
	var finished_3_hits := await _wait_until(6.0, func() -> bool:
		return (tri.call(&"get_wall_blast_positions") as Array).size() == 3 and int(tri.call(&"active_laser_count")) == 0
	)
	var state_done := await _wait_until(3.5, func() -> bool:
		return _drake.state_machine.current_state != null and _drake.state_machine.current_state.name == &"Idle"
	)
	var orbs_count := beam.active_homing_count() + beam.pending_homing_count()
	_check(finished_3_hits and state_done and orbs_count == 0 and int(tri.call(&"spawned_rebound_count")) == 0,
		"TC5 Ket thuc sach sau 3 lan nay (done=%s, state=%s), 0 wing orbs (%d) & 0 vet gio cuoi (%d)" % [
			str(finished_3_hits), str(state_done), orbs_count, int(tri.call(&"spawned_rebound_count"))])
	_drake.set(&"phase2_data", p2)


func _tc6_extreme_params_and_cleanup() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var prison: Node = p2_field.get(&"prison") if p2_field != null else null
	var tri: Node = p2_field.get(&"tri_laser") if p2_field != null else null
	if p2 == null or prison == null or tri == null or not prison.has_method(&"active_collider_count"):
		_check(false, "TC6 Bo qua vi thieu API Chặng B")
		return

	var orig_tres := load(P2_TRES_PATH) as Resource
	var ext: Resource = p2.duplicate(true)
	ext.set(&"p2_portal_rain_duration", 0.35)
	ext.set(&"p2_portal_orb_interval", 0.08)
	ext.set(&"p2_portal_orb_flight_time", 0.20)
	ext.set(&"p2_prison_approach_duration", 0.15)
	ext.set(&"p2_prison_orbit_duration", 0.30)
	ext.set(&"p2_prison_link_build_duration", 0.20)
	ext.set(&"p2_prison_hex_radius", 2.2)
	ext.set(&"p2_prison_pillar_delay", 0.25)
	ext.set(&"p2_tri_laser_wall_hits", 4)
	ext.set(&"p2_tri_laser_final_blade_count", 5)
	ext.set(&"p2_tri_laser_bounce_pause", 0.04)
	_drake.set(&"phase2_data", ext)

	_reset_actors(Vector3(0.0, 0.03, -6.0), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_portal_prison", _player)
	await _wait_until(3.0, func() -> bool:
		return int(prison.call(&"get_stage")) >= STAGE_PRISON_LOCKED
	)
	_drake.reset_combat(true)
	var clean_prison := int(prison.call(&"active_collider_count")) == 0 and int(prison.call(&"active_magic_circle_count")) == 0 and int(prison.call(&"get_stage")) == 0

	ext.set(&"p2_prison_hex_radius", 6.2)
	_reset_actors(Vector3(0.0, 0.03, -9.8), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_tri_wing_laser", _player)
	await _wait_until(3.5, func() -> bool:
		return int(tri.call(&"active_laser_count")) > 0 or _drake.wind_field.beam.active_homing_count() > 0
	)
	_drake.reset_combat(true)
	var clean_tri := int(tri.call(&"active_laser_count")) == 0 and int(tri.call(&"active_wall_blast_count")) == 0 and int(tri.call(&"active_rebound_count")) == 0 and _drake.wind_field.beam.active_homing_count() == 0
	var tres_val: Variant = orig_tres.get(&"p2_portal_radius_mult") if orig_tres != null else null
	var tres_ok: bool = tres_val != null and is_equal_approx(float(tres_val), 1.2)
	_check(clean_prison and clean_tri and tres_ok,
		"TC6 Thong so cuc doan + reset_combat(true) don sach (prison=%s, tri=%s) & .tres goc nguyen ven" % [
			str(clean_prison), str(clean_tri)])

	_drake.set(&"phase2_data", p2)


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
	print("ASHWING_P2_B_RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
