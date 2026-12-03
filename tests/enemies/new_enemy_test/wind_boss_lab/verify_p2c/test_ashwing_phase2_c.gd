extends Node
## Unit test TDD cho Chặng C Phase 2 Rồng Gió Ashwing (chạy trước khi code phải FAIL, sau khi code PASS hết).
##
## ===== USE CASE =====
## UC1  (P2-5) Rồng takeoff bay ra rìa Bắc ngoài sân (bat tu khi tren khong) va phà sương gió trắng nhiều dấu ngã ~ (0 sát thương); mỗi 2s cảnh báo xoáy gió khoét lỗ tròn trên lớp sương tại chân Player rồi 0.5s sau trồi lên lần lượt Rìu -> Kiếm -> Giáo -> Cung.
## UC2  (P2-5) Sương gió tan dần khi 4 thần khí kích hoạt lệch 1s và lặp mỗi 1s trong 10s: Rìu chém dọc, Kiếm chém ngang 3 lần rồi chuyển bay vút lao cắm xuống đất lặp lại, Giáo phóng tới tường nổ gió, Cung bắn tên xoáy bật ra bởi chiêu E của Player.
## UC3  (P2-6) Đuôi rồng uốn cong 360° qua đầu hướng thẳng về Player kể cả khi Player đứng ngay sau lưng rồng mà thân rồng KHÔNG cần xoay theo.
## UC4  (P2-6) Đuôi tụ lực -> bắn micro-laser siêu nhanh (0 sát thương) tạo vết nứt đất + đá văng -> 1s vòng cảnh báo cyclone surge -> nổ vòng xoáy Rasenshuriken 3s gây sát thương nhiều lần kèm đẩy lùi (giữa tâm tối đa ~2 lần vì bị hất văng ra, nhảy chạm rìa cũng bị đẩy văng).
## UC5  (P2-6) Lần dùng đầu bắn liên tục 4 phát (cách 3s), sau đó kích hoạt chế độ tự động mỗi 10s trong mọi đòn dưới đất nhưng TẠM DỪNG khi rồng đang bay trên không (P2-5).
## UC6  Phase 2 AI tuần tự lặp đúng thứ tự P2-1 -> P2-2 -> P2-3 -> P2-4 -> P2-5 -> P2-6 (4 lần đầu), sau đó lặp P2-1..P2-5 cùng đuôi tự động mỗi 10s.
## UC7  Thông số cực đoan và reset_combat(true) giữa chừng khi đang bay P2-5 / đang uốn đuôi P2-6 dọn sạch hoàn toàn và giữ nguyên .tres gốc.
##
## ===== TEST CASE =====
## TC1 (UC1) Rồng bay và bất tử, sương không gây sát thương và có 4 lỗ triệu hồi theo thứ tự.
## TC2 (UC2) Đủ 7 đợt, kiếm xen kẽ, nhả tên nối ngay lượt rìu và chỉ tan sau khi hết đòn. Tên bị E hất.
## TC3 (UC3)  Dat Player sau lung rong, goi p2_tail_rasenshuriken -> model.rotation.y lech < 3 deg, tail_rig.influence > 0.75, tail_10 cao hon pelvis va vector duoi chi ve phia Player.
## TC4 (UC4)  Kiem tra mac dinh 1.0s / 3.0s / 4 / 3.0s / 10.0s; do micro-laser 0 dmg -> vet nut -> dome 3s: dung tam mat <= 2 mau va bi day ra > 2.2m; nhay cham ria bi day vang ra.
## TC5 (UC5)  Dung timer rut ngan xac nhan lan dau ban 4 phat -> bat autonomous_tail -> tu dong ban khi chay P2-1 duoi dat, nhung tam dung khi dang bay P2-5.
## TC6 (UC6)  Bat _phase_two = true -> goi choose_phase2_move() du chu ky 1 (6 don) va chu ky 2 (5 don) dung thu tu, cung viec Phase1Advance tu chuyen sang AshwingPhase2Advance.
## TC7 (UC7)  Thong so cuc doan (dome radius 2.4m / 6.8m) + reset_combat(true) giua P2-5 & P2-6 dua rong ve mat dat sach se, tail_rig.influence == 0 va .tres goc nguyen ven.

const WIND_BOSS_LAB_PATH := "res://tests/enemies/new_enemy_test/wind_boss_lab/wind_boss_lab.tscn"
const ASHWING_PATH := "res://entities/bosses/dragons/ashwing_drake.tscn"
const P2_TRES_PATH := "res://resources/enemies/bosses/dragons/ashwing/phase2/ashwing_phase2_attacks.tres"
const WIND_BLAST_TRES_PATH := "res://abilities/wind_blast/wind_blast.tres"
const P2_DATA_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const SPIRIT_ANIM_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_animators.gd")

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

	await _tc1_p2_spirit_airborne_mist_4_holes_and_order()
	await _tc2_p2_spirit_4_weapon_skills_and_e_deflect()
	await _tc3_p2_tail_360_curl_independent_of_dragon()
	await _tc4_p2_tail_laser_crack_warning_rasenshuriken_kb()
	await _tc5_p2_tail_4x_first_cast_and_auto_10s_turret()
	await _tc6_phase2_sequential_ai_loop()
	await _tc7_extreme_params_and_cleanup()

	_finish()


func _tc1_p2_spirit_airborne_mist_4_holes_and_order() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var spirit: Node = p2_field.get(&"spirit") if p2_field != null else null
	var has_api := (
		p2 != null
		and p2.get(&"p2_spirit_spawn_interval") != null
		and spirit != null
		and spirit.has_method(&"get_spawn_order")
		and spirit.has_method(&"active_hole_count")
		and _drake.has_method(&"is_airborne")
		and _drake.PHASE2_MOVE_TO_STATE.has(&"p2_spirit_weapons")
	)
	_check(has_api, "TC1 Co du API P2-5 (phase2_data, Phase2Field.spirit, is_airborne, p2_spirit_weapons)")
	if not has_api:
		return

	var def_spirit: Resource = P2_DATA_SCRIPT.new()
	var defaults_ok: bool = (
		is_equal_approx(float(def_spirit.get(&"p2_spirit_spawn_interval")), 2.0)
		and is_equal_approx(float(def_spirit.get(&"p2_spirit_warning_time")), 0.5)
		and def_spirit.get(&"p2_spirit_round_count") == 7
		and def_spirit.get(&"p2_spirit_weapon_scale") == 2.0
		and is_equal_approx(float(def_spirit.get(&"p2_spirit_skill_interval")), 1.0)
		and int(p2.get(&"p2_spirit_round_count")) == 7
	)
	_check(defaults_ok, "TC1 P2-5 có 7 đợt, scale 2× và lệch nhịp 1 giây")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_spirit_fly_duration", 0.35)
	custom.set(&"p2_spirit_spawn_interval", 0.45)
	custom.set(&"p2_spirit_warning_time", 0.20)
	custom.set(&"p2_spirit_skill_interval", 0.35)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var hp0 := _player.health.current_health
	var start_boss := Vector3(0.0, 0.03, -2.0)
	_reset_actors(start_boss, Vector3(0.0, 0.08, 4.0))
	_drake.face_instantly(Vector3.BACK)
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)

	# TC1b: Khi bay ra ria Bac, rong phai xoay dau huong theo chieu bay (FORWARD = -Z) va takeoff -> fly -> landing KHONG giut cao do.
	var fly_out_dot := -1.0
	var prev_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
	var max_pelvis_jump := 0.0
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	var elapsed_fly := 0.0
	while elapsed_fly < 4.5:
		var cur_pelvis_y := _drake.get_bone_world_position(&"pelvis").y
		max_pelvis_jump = maxf(max_pelvis_jump, absf(cur_pelvis_y - prev_pelvis_y))
		prev_pelvis_y = cur_pelvis_y
		if _drake.global_position.z < start_boss.z - 1.2 and _drake.global_position.z > -_drake.wind_field.wall_radius + 0.5:
			var fdir := _drake.get_facing_direction().slide(Vector3.UP).normalized()
			fly_out_dot = maxf(fly_out_dot, fdir.dot(Vector3.FORWARD))
		if float(spirit.call(&"get_mist_alpha")) > 0.45:
			break
		await get_tree().physics_frame
		elapsed_fly += dt
	var mist_ok := float(spirit.call(&"get_mist_alpha")) > 0.45
	var turn_back_dot := _drake.get_facing_direction().slide(Vector3.UP).normalized().dot(Vector3.BACK)
	_check(fly_out_dot > 0.65 and turn_back_dot > 0.90 and max_pelvis_jump < 0.45,
		"TC1b Rong bay dau huong theo chieu di chuyen (fly_dot=%.2f), quay mat (%.2f) & khong giut cao do (jump=%.2fm)" % [
			fly_out_dot, turn_back_dot, max_pelvis_jump])
	var air_ok := bool(_drake.call(&"is_airborne")) and _drake.hurtbox.invulnerable and _drake.global_position.z < -_drake.wind_field.wall_radius + 0.5
	var mist_no_dmg := _player.health.current_health == hp0

	# Dich chuyen nhe moi dot de kiem tra dung 4 lo khoet & thu tu 4 than khi Riu->Kiem->Giao->Cung.
	var spots := [Vector3(-4.0, 0.08, 3.0), Vector3(4.0, 0.08, 3.0), Vector3(-3.5, 0.08, -3.5), Vector3(3.5, 0.08, -3.5)]
	var last_cnt := 0
	var wait_spawn_ok := await _wait_until(5.0, func() -> bool:
		var hc := int(spirit.call(&"active_hole_count"))
		if hc > last_cnt and hc <= spots.size():
			last_cnt = hc
			if hc < spots.size():
				_player.teleport(spots[hc], Vector3.FORWARD)
		return (spirit.call(&"get_spawn_order") as Array).size() == 4
	)
	var order: Array = spirit.call(&"get_spawn_order")
	var order_ok := order.size() == 4 and int(order[0]) == 0 and int(order[1]) == 1 and int(order[2]) == 2 and int(order[3]) == 3
	var holes_ok := int(spirit.call(&"active_hole_count")) == 4
	_check(mist_ok and air_ok and mist_no_dmg and wait_spawn_ok and order_ok and holes_ok,
		"TC1 Bay rìa Bắc bất tử (%s), sương 0 sát thương (%s), khoét 4 lỗ (%d) theo thứ tự (%s)" % [
			str(air_ok), str(mist_no_dmg), int(spirit.call(&"active_hole_count")), str(order)])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc2_p2_spirit_4_weapon_skills_and_e_deflect() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var spirit: Node = p2_field.get(&"spirit") if p2_field != null else null
	if spirit == null or not spirit.has_method(&"deflected_arrow_count"):
		_check(false, "TC2 Bo qua vi thieu API P2-5")
		return

	var default_p2: AshwingPhase2Data = P2_DATA_SCRIPT.new()
	var v2_defaults_ok: bool = (
		default_p2.get(&"p2_spirit_sword_arc_width") != null
		and float(default_p2.get(&"p2_spirit_sword_arc_width")) >= 7.5
		and default_p2.get(&"p2_spirit_axe_arc_height") != null
		and float(default_p2.get(&"p2_spirit_axe_arc_height")) >= 4.5
		and default_p2.get(&"p2_spirit_arrow_scale") != null
		and float(default_p2.get(&"p2_spirit_arrow_scale")) >= 1.2
		and default_p2.get(&"p2_spirit_impact_hold") != null
		and float(default_p2.get(&"p2_spirit_impact_hold")) >= 0.1
		and default_p2.get(&"p2_spirit_spear_wall_margin") != null
		and float(default_p2.get(&"p2_spirit_spear_wall_margin")) >= 1.2
	)
	_check(v2_defaults_ok, "TC2c Thong so V2 P2-5 (Arc Width >= 7.5m, Axe Height >= 4.5m, Arrow >= 1.2x, Impact Hold, Spear Margin)")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_spirit_fly_duration", 0.30)
	custom.set(&"p2_spirit_spawn_interval", 0.30)
	custom.set(&"p2_spirit_warning_time", 0.16)
	custom.set(&"p2_spirit_skill_interval", 0.30)
	custom.set(&"p2_spirit_arrow_speed", 12.0)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -2.0), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)

	var barrage_ok := await _wait_until(8.5, func() -> bool:
		return (spirit.call(&"get_activation_order") as Array).size() >= 4
	)
	var spear_home0: Vector3 = spirit.call(&"get_weapon_world_position", 2)
	var act_order: Array = spirit.call(&"get_activation_order")
	var act_order_ok := act_order.size() >= 4 and int(act_order[0]) == 0 and int(act_order[1]) == 1 and int(act_order[2]) == 2 and int(act_order[3]) == 3

	var projectiles: Node = spirit.get(&"_projectiles")
	var seen_wall_press := false
	var t_skills := 0.0
	var dt_skills := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	while t_skills < 6.0:
		if projectiles != null and projectiles.has_method(&"active_wall_press_count"):
			if int(projectiles.call(&"active_wall_press_count")) >= 1:
				seen_wall_press = true
		if (
			int(spirit.call(&"axe_slash_count")) >= 1
			and int(spirit.call(&"sword_horizontal_count")) >= 1
			and int(spirit.call(&"sword_plunge_count")) >= 1
			and int(spirit.call(&"spear_wall_blast_count")) >= 1
			and int(spirit.call(&"arrow_fired_count")) >= 1
		):
			break
		await get_tree().physics_frame
		t_skills += dt_skills
	var skills_ok := (
		int(spirit.call(&"axe_slash_count")) >= 1
		and int(spirit.call(&"sword_horizontal_count")) >= 1
		and int(spirit.call(&"sword_plunge_count")) >= 1
		and int(spirit.call(&"spear_wall_blast_count")) >= 1
		and int(spirit.call(&"arrow_fired_count")) >= 1
	)
	var mist_cleared := float(spirit.call(&"get_mist_alpha")) < 0.12

	# TC2b: Giao cham tuong xong phai dung dung tai tuong cho dot tiep theo (khong quay ve home cu).
	var weapons_arr: Array = spirit.get(&"_weapons")
	var spear_slot = weapons_arr[2] if weapons_arr.size() > 2 else null
	var spear_idle_at_wall := await _wait_until(2.5, func() -> bool:
		return spear_slot != null and int(spear_slot.get(&"stage")) == int(SPIRIT_ANIM_SCRIPT.Stage.IDLE)
	)
	var spear_pos1: Vector3 = spirit.call(&"get_weapon_world_position", 2)
	var spear_moved := spear_pos1.distance_to(spear_home0)
	var spear_arena_r := Vector2(spear_pos1.x - _drake.wind_field.arena_center.x, spear_pos1.z - _drake.wind_field.arena_center.z).length()
	_check(spear_idle_at_wall and spear_moved > 4.5 and spear_arena_r >= _drake.wind_field.wall_radius - 4.0,
		"TC2b Giao dung cho tai tuong sau khi lao (moved=%.2fm, r=%.2f / wall=%.2f)" % [
			spear_moved, spear_arena_r, _drake.wind_field.wall_radius])

	# TC2c: Arc slash co pha ep tuong & splash tren tuong; Stage.HOLD ton tai.
	var has_wall_splash := projectiles != null and projectiles.has_method(&"wall_splash_count") and await _wait_until(1.5, func() -> bool:
		if int(projectiles.call(&"active_wall_press_count")) >= 1:
			seen_wall_press = true
		return int(projectiles.call(&"wall_splash_count")) >= 2
	)
	var has_hold_stage := SPIRIT_ANIM_SCRIPT.Stage.has("HOLD")
	_check(has_wall_splash and seen_wall_press and has_hold_stage,
		"TC2c/d Arc Slash ep tuong & Wall Splash (splash=%s, press=%s, HOLD=%s)" % [
			str(has_wall_splash), str(seen_wall_press), str(has_hold_stage)])

	# Test chieu E WindBlastArea hat vang mui ten cung gio.
	var bow_pos: Vector3 = spirit.call(&"get_weapon_world_position", 3)
	var blast_data := load(WIND_BLAST_TRES_PATH) as WindBlastData
	var to_bow := (bow_pos - _player.global_position).slide(Vector3.UP)
	if to_bow.length() > 0.1:
		_player.teleport(Vector3(bow_pos.x, 0.08, bow_pos.z) - to_bow.normalized() * 2.5, to_bow.normalized())
	var arrow_before := int(spirit.call(&"arrow_fired_count"))
	await _wait_until(2.5, func() -> bool:
		return int(spirit.call(&"arrow_fired_count")) > arrow_before and int(spirit.call(&"active_arrow_count")) > 0
	)
	_player.wind_blast.activate(blast_data)
	await _wait_seconds(0.35)
	_player.wind_blast.deactivate()
	var deflected := int(spirit.call(&"deflected_arrow_count"))

	_check(barrage_ok and act_order_ok and skills_ok and mist_cleared and deflected >= 1,
		"TC2 Sương tan (%s), kích hoạt (%s), Rìu (%d), Kiếm (%d+%d), Giáo (%d), Cung (%d), E hất tên (%d)" % [
			str(mist_cleared), str(act_order),
			int(spirit.call(&"axe_slash_count")), int(spirit.call(&"sword_horizontal_count")),
			int(spirit.call(&"sword_plunge_count")), int(spirit.call(&"spear_wall_blast_count")),
			int(spirit.call(&"arrow_fired_count")), deflected])

	await _check_spirit_waves(spirit)
	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _check_spirit_waves(spirit: Node) -> void:
	if not spirit.has_signal(&"weapon_started") or not spirit.has_signal(&"arrow_released") or not spirit.has_signal(&"dissolve_started"):
		_check(false, "P2-5 công bố mốc bắt đầu lượt, tên rời cung và tan biến")
		return

	# Chạy lại với đủ thông số mặc định để đo mốc và thứ tự theo tick vật lý.
	_drake.reset_combat(true)
	var tres_p2 := load(P2_TRES_PATH) as Resource
	_drake.set(&"phase2_data", tres_p2)
	var stagger_ticks := roundi(float(tres_p2.get(&"p2_spirit_skill_interval")) * float(Engine.physics_ticks_per_second))
	var starts: Array[Vector4i] = []
	var releases: Array[Vector2i] = []
	var dissolves: Array[int] = []
	var totals: Array[int] = []
	var finished: Array[bool] = []
	var start_cb: Callable = func(round_index: int, kind: int, dive: bool) -> void:
		starts.append(Vector4i(round_index, kind, int(dive), Engine.get_physics_frames()))
	var release_cb: Callable = func(round_index: int) -> void:
		releases.append(Vector2i(round_index, Engine.get_physics_frames()))
	var dissolve_cb: Callable = func() -> void:
		dissolves.append(Engine.get_physics_frames())
		totals.assign([
			spirit.call(&"axe_slash_count"), spirit.call(&"sword_horizontal_count"),
			spirit.call(&"sword_plunge_count"), spirit.call(&"spear_wall_blast_count"),
			spirit.call(&"arrow_fired_count"), spirit.call(&"active_arrow_count"),
		])
	var finish_cb: Callable = func() -> void: finished.append(true)
	spirit.connect(&"weapon_started", start_cb)
	spirit.connect(&"arrow_released", release_cb)
	spirit.connect(&"dissolve_started", dissolve_cb)
	spirit.connect(&"barrage_finished", finish_cb)
	_reset_actors(Vector3(0.0, 0.03, -2.0), Vector3(0.0, 0.08, 3.0))
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)
	var completed := await _wait_until(60.0, func() -> bool: return not finished.is_empty())
	spirit.disconnect(&"weapon_started", start_cb)
	spirit.disconnect(&"arrow_released", release_cb)
	spirit.disconnect(&"dissolve_started", dissolve_cb)
	spirit.disconnect(&"barrage_finished", finish_cb)

	var ordered := starts.size() == 28 and releases.size() == 7
	var synced := ordered
	var ticks := Engine.physics_ticks_per_second
	if ordered:
		for i: int in 28:
			var round_index := floori(float(i) / 4.0) + 1
			var kind := i % 4
			var entry := starts[i]
			var dive := kind == 1 and round_index % 2 == 0
			ordered = ordered and entry.x == round_index and entry.y == kind and entry.z == int(dive)
			if kind > 0:
				synced = synced and absi(entry.w - starts[i - 1].w - stagger_ticks) <= 1
			elif round_index > 1:
				var release := releases[round_index - 2]
				synced = synced and release.x == round_index - 1 and release.y == entry.w
	_check(ordered and synced, "P2-5 đủ 28 lượt theo thứ tự, kiếm xen kẽ, rìu vào đợt cùng tick nhả tên (%d/%d)" % [starts.size(), releases.size()])
	_check(completed and dissolves.size() == 1 and finished.size() == 1 and totals == [7, 4, 3, 7, 7, 0],
		"P2-5 chỉ tan một lần sau đủ đòn và hết tên đang bay (%s)" % str(totals))
	await _check_fast_spirit_restart(spirit)


func _check_fast_spirit_restart(spirit: Node) -> void:
	var fast := (load(P2_TRES_PATH) as AshwingPhase2Data).duplicate() as AshwingPhase2Data
	fast.p2_spirit_round_count = 3
	fast.p2_spirit_weapon_scale = 3.0
	fast.p2_spirit_fly_duration = 0.20
	fast.p2_spirit_spawn_interval = 0.20
	fast.p2_spirit_warning_time = 0.10
	fast.p2_spirit_skill_interval = 0.15
	fast.p2_spirit_axe_recover = 0.85
	fast.p2_spirit_bow_draw = 0.10
	_reset_actors(Vector3(0.0, 0.03, -2.0), Vector3(5.0, 0.08, 3.0))
	_drake.phase2_data = fast
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)
	var fired := await _wait_until(15.0, func() -> bool: return spirit.call(&"arrow_fired_count") == 3)
	var order: Array = spirit.call(&"get_activation_order")
	var living_arrow: int = int(spirit.call(&"active_arrow_count"))
	_drake.reset_combat(true)
	await _physics_frames(2)
	var cleared: bool = not spirit.call(&"is_busy") and spirit.call(&"active_arrow_count") == 0
	_check(fired and order == [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3] and living_arrow > 0 and cleared,
		"P2-5 nhịp cực ngắn và scale 3× vẫn đủ lượt, reset dọn tên đang bay")

	# TC2e: Kiem tra khong giut xoay 1 frame sau khi troi (EMERGE->IDLE), mui ten bay muot khong giut 15°, va thong so p2_spirit_track_lock_ratio.
	var smooth_p2: AshwingPhase2Data = (load(P2_TRES_PATH) as AshwingPhase2Data).duplicate() as AshwingPhase2Data
	smooth_p2.p2_spirit_fly_duration = 0.20
	smooth_p2.p2_spirit_spawn_interval = 0.22
	smooth_p2.p2_spirit_warning_time = 0.12
	smooth_p2.p2_spirit_skill_interval = 0.18
	smooth_p2.p2_spirit_track_lock_ratio = 0.85
	_reset_actors(Vector3(0.0, 0.03, -2.0), Vector3(0.0, 0.08, 5.0))
	_drake.phase2_data = smooth_p2
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)
	var weapons_arr: Array = spirit.get(&"_weapons")
	var sword_slot: Variant = weapons_arr[1]
	var entered_emerge: bool = await _wait_until(8.5, func() -> bool:
		return int(sword_slot.get(&"stage")) == int(SPIRIT_ANIM_SCRIPT.Stage.EMERGE)
	)
	var prev_b: Basis = (sword_slot.get(&"root") as Node3D).basis.orthonormalized()
	var max_emerge_snap: float = 0.0
	for _k: int in 45:
		await get_tree().physics_frame
		var cur_b: Basis = (sword_slot.get(&"root") as Node3D).basis.orthonormalized()
		var step_deg: float = maxf(rad_to_deg(prev_b.y.angle_to(cur_b.y)), rad_to_deg(prev_b.z.angle_to(cur_b.z)))
		max_emerge_snap = maxf(max_emerge_snap, step_deg)
		prev_b = cur_b
		if int(sword_slot.get(&"stage")) == int(SPIRIT_ANIM_SCRIPT.Stage.IDLE):
			await get_tree().physics_frame
			var idle_b: Basis = (sword_slot.get(&"root") as Node3D).basis.orthonormalized()
			var idle_step_deg: float = maxf(rad_to_deg(prev_b.y.angle_to(idle_b.y)), rad_to_deg(prev_b.z.angle_to(idle_b.z)))
			max_emerge_snap = maxf(max_emerge_snap, idle_step_deg)
			break

	await _wait_until(6.0, func() -> bool:
		return int(spirit.call(&"active_arrow_count")) > 0
	)
	var proj: Node = spirit.get(&"_projectiles") as Node
	var arrow_list: Array = proj.get(&"_arrows") if proj != null else []
	var tracked_arrow: Variant = null
	for ar: Variant in arrow_list:
		if bool(ar.get(&"active")):
			tracked_arrow = ar
			break
	var max_arrow_pitch_step: float = 0.0
	if tracked_arrow != null:
		var a_root: Node3D = tracked_arrow.get(&"root") as Node3D
		var prev_rx: float = a_root.rotation.x
		for _f: int in 32:
			await get_tree().physics_frame
			if not bool(tracked_arrow.get(&"active")):
				break
			max_arrow_pitch_step = maxf(max_arrow_pitch_step, rad_to_deg(absf(a_root.rotation.x - prev_rx)))
			prev_rx = a_root.rotation.x
	_check(entered_emerge and max_emerge_snap < 6.0 and max_arrow_pitch_step < 6.0 and smooth_p2.get(&"p2_spirit_track_lock_ratio") != null,
		"P2-5 Khong giut xoay EMERGE->IDLE (%.2f° < 6°, emerge=%s), mui ten muot (%.2f° < 6°), co lock_ratio" % [
			max_emerge_snap, str(entered_emerge), max_arrow_pitch_step])
	_drake.reset_combat(true)


func _tc3_p2_tail_360_curl_independent_of_dragon() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var tail_fx: Node = p2_field.get(&"tail_fx") if p2_field != null else null
	var tail_rig: SkeletonModifier3D = p2_field.get(&"tail_rig") as SkeletonModifier3D if p2_field != null else null
	var has_api := (
		p2 != null
		and p2.get(&"p2_tail_dome_duration") != null
		and tail_fx != null
		and tail_rig != null
		and _drake.PHASE2_MOVE_TO_STATE.has(&"p2_tail_rasenshuriken")
	)
	_check(has_api, "TC3 Co du API P2-6 (tail_fx, tail_rig SkeletonModifier3D, p2_tail_rasenshuriken)")
	if not has_api:
		return

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_tail_charge_duration", 0.55)
	custom.set(&"p2_tail_first_cast_shots", 1)
	custom.set(&"p2_tail_first_cast_interval", 0.5)
	custom.set(&"p2_tail_warning_duration", 0.4)
	custom.set(&"p2_tail_dome_duration", 0.5)
	_drake.set(&"phase2_data", custom)

	# Dat rong quay ve +Z (BACK), con Player dung ngay SAU LUNG rong tai -Z (FORWARD).
	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.08, -7.5))
	_drake.face_instantly(Vector3.BACK)
	var yaw0 := _drake.model.rotation.y
	_drake.play_phase2_move(&"p2_tail_rasenshuriken", _player)

	var curled := await _wait_until(3.5, func() -> bool:
		var p_y := _drake.get_bone_world_position(&"pelvis").y
		var t_p: Vector3 = tail_rig.call(&"get_tip_world_position")
		return tail_rig.influence >= 0.75 and t_p.y > p_y + 1.0 and bool(tail_rig.call(&"is_aim_aligned", 20.0))
	)
	await _physics_frames(15)
	var yaw_drift := rad_to_deg(absf(wrapf(_drake.model.rotation.y - yaw0, -PI, PI)))
	var pelvis_y := _drake.get_bone_world_position(&"pelvis").y
	var tip_pos: Vector3 = tail_rig.call(&"get_tip_world_position")
	var aim_dir: Vector3 = tail_rig.call(&"get_aim_direction_world")
	var to_player_3d := (_player.global_position - tip_pos).normalized()
	var aim_dot_3d := aim_dir.normalized().dot(to_player_3d)
	var head_yaw_when_behind := absf(float(tail_rig.call(&"get_head_yaw_deg"))) if tail_rig.has_method(&"get_head_yaw_deg") else 0.0

	_check(curled and yaw_drift < 3.0 and tip_pos.y > pelvis_y + 1.0 and aim_dot_3d > 0.75 and aim_dir.y < -0.15 and head_yaw_when_behind < 3.0,
		"TC3 Chuoi duoi chia thang muc tieu 3D (dot3d=%.2f, dir.y=%.2f, head_behind=%.1f°) va than KHONG xoay (drift=%.1f°)" % [
			aim_dot_3d, aim_dir.y, head_yaw_when_behind, yaw_drift])

	# TC3f: Player o truoc mat chech ben -> co/dau hoi xoay nhe theo Player & khi ban co giut lui 1 nhip.
	_drake.reset_combat(true)
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(4.5, 0.08, 6.0))
	_drake.face_instantly(Vector3.BACK)
	_drake.set_physics_process(false)
	custom.set(&"p2_tail_charge_duration", 0.25)
	tail_rig.call(&"begin_aim", Vector3(4.5, 0.08, 6.0), custom)
	await _wait_seconds(0.55)
	var head_yaw_front := absf(float(tail_rig.call(&"get_head_yaw_deg"))) if tail_rig.has_method(&"get_head_yaw_deg") else 0.0
	tail_rig.call(&"trigger_fire_recoil")
	var recoil_active := float(tail_rig.get(&"_recoil_age")) >= 0.0
	var front_aligned := await _wait_until(2.5, func() -> bool:
		return bool(tail_rig.call(&"is_aim_aligned", 12.0))
	)
	var front_tip: Vector3 = tail_rig.call(&"get_tip_world_position")
	var front_aim: Vector3 = tail_rig.call(&"get_aim_direction_world")
	var front_to_p := (Vector3(4.5, 0.08, 6.0) - front_tip).normalized()
	var front_dot3d := front_aim.normalized().dot(front_to_p)
	_drake.set_physics_process(true)
	_check(head_yaw_front > 3.5 and recoil_active and front_aligned and front_dot3d > 0.90 and front_aim.y < -0.20,
		"TC3f Dau hoi xoay theo Player o truoc mat (yaw=%.1f°, giut=%s) & chot duoi chia xuong Player (dot=%.2f, dir.y=%.2f)" % [
			head_yaw_front, str(recoil_active), front_dot3d, front_aim.y])

	# TC3g Hồi quy: Khi đang ở Phase 2 (CycloneSurge), CycloneHalberd, TailVortexRing & 5 dải gió đuôi phải bám sát đuôi đang uốn ở cả IDLE và PHYSICS frame.
	_drake.reset_combat(true)
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(4.5, 0.08, 6.0))
	_drake.face_instantly(Vector3.BACK)
	_drake.cyclone_surge.call(&"activate_instant_phase_two")
	_drake.set_physics_process(false)
	tail_rig.call(&"begin_aim", Vector3(4.5, 0.08, 6.0), custom)
	var synced_aim := await _wait_until(3.5, func() -> bool:
		return bool(tail_rig.call(&"is_aim_aligned", 12.0))
	)
	await _frames(4)
	await _physics_frames(2)
	var body_fx: Node3D = _drake.cyclone_surge.call(&"get_body_fx") as Node3D
	var halberd_root: Node3D = body_fx.call(&"get_halberd_root") as Node3D if body_fx != null else null
	var vortex_root: Node3D = body_fx.call(&"get_tail_vortex_root") as Node3D if body_fx != null else null
	var j_positions: PackedVector3Array = tail_rig.call(&"get_joint_world_positions")
	var halberd_dist: float = halberd_root.global_position.distance_to(tail_rig.call(&"get_tip_world_position") as Vector3) if halberd_root != null else 999.0
	var halberd_dot: float = halberd_root.global_basis.y.normalized().dot((tail_rig.call(&"get_aim_direction_world") as Vector3).normalized()) if halberd_root != null else 0.0
	var vortex_dist: float = vortex_root.global_position.distance_to(j_positions[8]) if (vortex_root != null and j_positions.size() >= 9) else 999.0
	_drake.set_physics_process(true)
	_check(synced_aim and halberd_root != null and halberd_root.visible and halberd_dist < 0.15 and halberd_dot > 0.95 and vortex_root != null and vortex_root.visible and vortex_dist < 0.55,
		"TC3g Duoi Phase 2 (Halberd/Vortex) bam khit chop duoi dang uon (dist=%.3fm, dot=%.3f, vortex=%.3fm)" % [
			halberd_dist, halberd_dot, vortex_dist])

	_drake.reset_combat(true)
	await _tc3_tail_articulation_smoothness_and_hold(tail_rig, tail_fx, p2)
	_drake.set(&"phase2_data", p2)


func _tc3_tail_articulation_smoothness_and_hold(tail_rig: SkeletonModifier3D, tail_fx: Node, p2: Resource) -> void:
	var has_joint_api := (
		tail_rig.has_method(&"get_joint_world_directions")
		and tail_rig.has_method(&"begin_aim")
		and tail_rig.has_method(&"is_aim_aligned")
		and tail_rig.has_method(&"is_idle")
		and tail_fx.has_method(&"is_aiming_or_charging")
	)
	_check(has_joint_api, "TC3a Co du API rig nhieu khop (get_joint_world_directions, begin_aim, is_aim_aligned, is_idle)")
	if not has_joint_api:
		return

	var def_p2 := P2_DATA_SCRIPT.new()
	var tail_defaults_ok: bool = (
		def_p2.get(&"p2_tail_joint_max_turn_deg") != null
		and def_p2.get(&"p2_tail_joint_lag") != null
		and is_equal_approx(float(def_p2.get(&"p2_tail_hold_after_last")), 0.8)
		and is_equal_approx(float(def_p2.get(&"p2_tail_return_duration")), 1.6)
	)
	_check(tail_defaults_ok, "TC3d Thong so mac dinh duoi (hold=0.8s, return=1.6s, max_turn, lag)")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_tail_joint_max_turn_deg", 75.0)
	custom.set(&"p2_tail_joint_lag", 0.05)
	custom.set(&"p2_tail_aim_tolerance_deg", 10.0)
	custom.set(&"p2_tail_aim_wait_max", 4.0)
	custom.set(&"p2_tail_charge_duration", 0.12)
	custom.set(&"p2_tail_warning_duration", 0.20)
	custom.set(&"p2_tail_dome_duration", 0.35)
	custom.set(&"p2_tail_first_cast_shots", 4)
	custom.set(&"p2_tail_first_cast_interval", 0.50)
	custom.set(&"p2_tail_hold_after_last", 0.45)
	custom.set(&"p2_tail_return_duration", 0.70)
	_drake.set(&"phase2_data", custom)

	# TC3a + TC3b + TC3c: Ngam o phia truoc -> doi dot ngot 180° ra sau -> do toc do tung khop, tre pha goc->chop & do cong khop ke.
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.08, 7.0))
	_drake.face_instantly(Vector3.BACK)
	_drake.set_physics_process(false)
	tail_rig.call(&"begin_aim", Vector3(0.0, 0.08, 7.0), custom)
	await _wait_until(2.5, func() -> bool:
		return bool(tail_rig.call(&"is_aim_aligned", 10.0))
	)
	var dirs_start: Array = tail_rig.call(&"get_joint_world_directions")
	var prev_dirs: Array = dirs_start.duplicate()
	var target_back := Vector3(0.0, 0.08, -7.0)
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	var max_step_allowed := deg_to_rad(75.0) * dt * 1.45 + 0.015
	var max_step_seen := 0.0
	var max_kink_deg := 0.0
	var tip_align_time := -1.0
	var root_25_t := -1.0
	var tip_25_t := -1.0
	var elapsed := 0.0
	while elapsed < 4.2:
		tail_rig.call(&"set_target_world", target_back)
		await get_tree().physics_frame
		elapsed += dt
		var cur_dirs: Array = tail_rig.call(&"get_joint_world_directions")
		if cur_dirs.size() == 10 and prev_dirs.size() == 10:
			for i: int in 10:
				var a: Vector3 = prev_dirs[i]
				var b: Vector3 = cur_dirs[i]
				max_step_seen = maxf(max_step_seen, a.angle_to(b))
				if i < 9:
					var c: Vector3 = cur_dirs[i + 1]
					max_kink_deg = maxf(max_kink_deg, rad_to_deg(b.angle_to(c)))
			var d_root := (cur_dirs[0] as Vector3).angle_to(dirs_start[0] as Vector3)
			var d_tip := (cur_dirs[9] as Vector3).angle_to(dirs_start[9] as Vector3)
			if root_25_t < 0.0 and d_root > 0.08:
				root_25_t = elapsed
			if tip_25_t < 0.0 and d_tip > 0.20:
				tip_25_t = elapsed
			prev_dirs = cur_dirs
		if tip_align_time < 0.0 and bool(tail_rig.call(&"is_aim_aligned", 12.0)):
			tip_align_time = elapsed
		if tip_align_time >= 0.0 and tip_25_t >= 0.0 and elapsed >= 0.50:
			break
	_drake.set_physics_process(true)
	_check(max_step_seen <= max_step_allowed and tip_align_time >= 0.40,
		"TC3a Duoi khong giut khi doi 180° (max_step=%.4f <= %.4f rad, align_t=%.2fs)" % [
			max_step_seen, max_step_allowed, tip_align_time])
	_check(root_25_t >= 0.0 and tip_25_t >= 0.0 and root_25_t < tip_25_t,
		"TC3b Do tre pha goc->chop (root_t=%.2fs < tip_t=%.2fs)" % [root_25_t, tip_25_t])
	_check(max_kink_deg <= 38.0 and max_kink_deg > 1.0,
		"TC3c Dang cung cong deu khong gay giua than (max_joint_angle=%.1f° <= 38°)" % max_kink_deg)

	# TC3e: Cong cho ngam dung moi sac & ban khi sai lech lon.
	_drake.reset_combat(true)
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.08, 7.0))
	_drake.face_instantly(Vector3.BACK)
	custom.set(&"p2_tail_joint_max_turn_deg", 45.0)
	tail_rig.call(&"begin_aim", Vector3(0.0, 0.08, 7.0), custom)
	await _wait_until(2.5, func() -> bool:
		return bool(tail_rig.call(&"is_aim_aligned", 10.0))
	)
	_player.teleport(Vector3(0.0, 0.08, -7.0), Vector3.BACK)
	tail_fx.call(&"fire_single_shot", custom, false)
	await _wait_seconds(0.35)
	var held_in_wait := int(tail_fx.call(&"active_crack_count")) == 0 and not bool(tail_rig.call(&"is_aim_aligned", 10.0))
	var fired_after_align := await _wait_until(4.5, func() -> bool:
		return int(tail_fx.call(&"active_crack_count")) >= 1
	)
	_check(held_in_wait and fired_after_align,
		"TC3e Cho duoi xoay gan dung moi sac & ban (wait=%s, fired=%s)" % [str(held_in_wait), str(fired_after_align)])

	# TC3d: Trong 4 phat dau duoi giu im (influence >= 0.85), giu sau phat 4 roi tra ve cham.
	_drake.reset_combat(true)
	custom.set(&"p2_tail_joint_max_turn_deg", 120.0)
	_reset_actors(Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.08, 6.5))
	_drake.face_instantly(Vector3.BACK)
	_drake.play_phase2_move(&"p2_tail_rasenshuriken", _player)
	await _wait_until(2.5, func() -> bool:
		return int(tail_fx.call(&"total_shots_fired")) >= 1 and tail_rig.influence >= 0.85
	)
	var min_inf_between := 1.0
	var t_seq := 0.0
	while t_seq < 6.0 and not (_drake.state_machine.current_state == null or _drake.state_machine.current_state.name != &"AshwingP2TailShuriken"):
		if int(tail_fx.call(&"total_shots_fired")) >= 4 and int(tail_rig.call(&"get_mode")) == 2:
			break
		if int(tail_fx.call(&"total_shots_fired")) == 2:
			_player.teleport(Vector3(5.0, 0.08, 3.0), Vector3.LEFT)
		if int(tail_fx.call(&"total_shots_fired")) < 4 or int(tail_rig.call(&"get_mode")) == 1:
			min_inf_between = minf(min_inf_between, tail_rig.influence)
		await get_tree().physics_frame
		t_seq += dt
	var hold_ok := await _wait_until(2.5, func() -> bool:
		return int(tail_rig.call(&"get_mode")) == 2
	)
	var ret_t := 0.0
	while ret_t < 2.5 and not bool(tail_rig.call(&"is_idle")):
		await get_tree().physics_frame
		ret_t += dt
	var returned_idle := bool(tail_rig.call(&"is_idle")) and is_zero_approx(tail_rig.influence)
	_check(min_inf_between >= 0.85 and hold_ok and returned_idle and ret_t >= 0.35,
		"TC3d Giu duoi giua 4 phat (min_inf=%.2f) -> giu & tra ve cham (ret_t=%.2fs, idle=%s, mode=%s, age=%.2f, inf=%.3f, act=%s)" % [
			min_inf_between, ret_t, str(returned_idle), str(tail_rig.call(&"get_mode")), float(tail_rig.get(&"_mode_age")), tail_rig.influence, str(tail_rig.active)])
	_drake.reset_combat(true)


func _tc4_p2_tail_laser_crack_warning_rasenshuriken_kb() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var tail_fx: Node = p2_field.get(&"tail_fx") if p2_field != null else null
	if tail_fx == null or not tail_fx.has_method(&"active_dome_count"):
		_check(false, "TC4 Bo qua vi thieu API P2-6")
		return

	var def_p2_check := P2_DATA_SCRIPT.new()
	var defaults_ok := (
		is_equal_approx(float(def_p2_check.get(&"p2_tail_warning_duration")), 1.0)
		and is_equal_approx(float(def_p2_check.get(&"p2_tail_dome_duration")), 3.0)
		and int(def_p2_check.get(&"p2_tail_first_cast_shots")) == 4
		and is_equal_approx(float(def_p2_check.get(&"p2_tail_first_cast_interval")), 3.0)
		and is_equal_approx(float(def_p2_check.get(&"p2_tail_auto_interval")), 10.0)
	)
	_check(defaults_ok, "TC4 Thong so mac dinh P2-6 dung spec (1s warn, 3s dome, 4x3s, auto 10s)")

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_tail_charge_duration", 0.25)
	custom.set(&"p2_tail_warning_duration", 0.40)
	custom.set(&"p2_tail_dome_duration", 1.25)
	custom.set(&"p2_tail_dome_hit_tick", 0.30)
	custom.set(&"p2_tail_dome_radius", 4.5)
	_drake.set(&"phase2_data", custom)

	# 4a: Micro-laser 0 dmg -> vet nut -> dung giua tam dome bi day vang ra & chi mat <= 2 mau.
	_lab_root.call("_set_training", false)
	_player.health.heal_full()
	var dmg_cnt := { "count": 0 }
	var on_dmg := func(_a: int) -> void:
		dmg_cnt["count"] = int(dmg_cnt["count"]) + 1
	_player.health.damaged.connect(on_dmg)

	var lock_pos := Vector3(0.0, 0.08, 4.5)
	_reset_actors(Vector3(0.0, 0.03, -4.0), lock_pos)
	tail_fx.call(&"fire_single_shot", custom)

	var crack_ok := await _wait_until(3.2, func() -> bool:
		return int(tail_fx.call(&"active_crack_count")) >= 1
	)
	var laser_0_dmg := int(dmg_cnt["count"]) == 0
	var dome_ok := await _wait_until(2.0, func() -> bool:
		return int(tail_fx.call(&"active_dome_count")) >= 1
	)
	await _wait_seconds(0.95)
	var dist_pushed := Vector2(_player.global_position.x - lock_pos.x, _player.global_position.z - lock_pos.z).length()
	if _player.health.damaged.is_connected(on_dmg):
		_player.health.damaged.disconnect(on_dmg)

	_check(crack_ok and laser_0_dmg and dome_ok and int(dmg_cnt["count"]) >= 1 and int(dmg_cnt["count"]) <= 2 and dist_pushed > 2.0,
		"TC4a Micro-laser 0 dmg (%s) -> vet nut (%s) -> Rasenshuriken day ra (dist=%.2fm, hits=%d)" % [
			str(laser_0_dmg), str(crack_ok), dist_pushed, int(dmg_cnt["count"])])

	# 4b: Nhay cham ria dome cung bi sat thuong va day ra xa.
	_drake.reset_combat(true)
	_player.health.heal_full()
	var hp_rim0 := _player.health.current_health
	var center_b := Vector3(0.0, 0.08, 4.5)
	_reset_actors(Vector3(0.0, 0.03, -4.0), center_b)
	tail_fx.call(&"fire_single_shot", custom, false)
	await _wait_until(3.5, func() -> bool:
		return int(tail_fx.call(&"active_dome_count")) >= 1
	)
	var rim_spot := center_b + Vector3(4.1, 0.75, 0.0)
	_player.teleport(rim_spot, Vector3.LEFT)
	await _wait_seconds(0.35)
	var rim_dist := Vector2(_player.global_position.x - center_b.x, _player.global_position.z - center_b.z).length()
	_check(_player.health.current_health < hp_rim0 and rim_dist > 4.6,
		"TC4b Nhay cham ria dome bi gay dmg & day vang xa (dist=%.2fm)" % rim_dist)

	# TC4c Regression: Buoc vao dome giua luc dang tick hoặc het i-frames ben trong phai mat mau NGAY (<= 4 frames).
	_drake.reset_combat(true)
	var player_hb := _player.get_node_or_null("HurtboxComponent") as HurtboxComponent
	if player_hb != null:
		player_hb.invulnerable = false
		if player_hb.has_method(&"reset_invulnerability"):
			player_hb.call(&"reset_invulnerability")
		elif player_hb.get(&"_invulnerability_timer") != null:
			player_hb.set(&"_invulnerability_timer", 0.0)
	_player.health.heal_full()
	custom.set(&"p2_tail_dome_hit_tick", 0.65)
	custom.set(&"p2_tail_dome_duration", 2.0)
	var center_c := Vector3(0.0, 0.08, 4.5)
	_reset_actors(Vector3(0.0, 0.03, -4.0), center_c)
	tail_fx.call(&"fire_single_shot", custom, false)
	await _wait_until(3.2, func() -> bool:
		return int(tail_fx.call(&"active_crack_count")) >= 1
	)
	_player.teleport(Vector3(-9.0, 0.08, -9.0), Vector3.FORWARD)
	await _wait_until(2.5, func() -> bool:
		return int(tail_fx.call(&"active_dome_count")) >= 1
	)
	await _wait_seconds(0.24)
	var hp_c1 := _player.health.current_health
	_player.teleport(center_c + Vector3(2.2, 0.0, 0.0), Vector3.LEFT)
	await _physics_frames(4)
	var hit_enter_instant := _player.health.current_health < hp_c1

	await _wait_seconds(0.70)
	_player.health.heal_full()
	if player_hb != null:
		player_hb.invulnerable = true
		if player_hb.get(&"_invulnerability_timer") != null:
			player_hb.set(&"_invulnerability_timer", 0.0)
	_player.teleport(center_c + Vector3(1.8, 0.0, 0.0), Vector3.LEFT)
	await _wait_seconds(0.18)
	var hp_c2 := _player.health.current_health
	if player_hb != null:
		player_hb.invulnerable = false
	await _physics_frames(3)
	var hit_iframe_instant := _player.health.current_health < hp_c2
	_check(hit_enter_instant and hit_iframe_instant,
		"TC4c Buoc vao dome / vua het i-frames dinh sat thuong NGAY (enter=%s, post_iframe=%s)" % [
			str(hit_enter_instant), str(hit_iframe_instant)])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc5_p2_tail_4x_first_cast_and_auto_10s_turret() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	var tail_fx: Node = p2_field.get(&"tail_fx") if p2_field != null else null
	if tail_fx == null or not p2_field.has_method(&"is_autonomous_tail_enabled"):
		_check(false, "TC5 Bo qua vi thieu API autonomous tail")
		return

	var custom: Resource = p2.duplicate(true)
	custom.set(&"p2_tail_first_cast_shots", 4)
	custom.set(&"p2_tail_first_cast_interval", 0.35)
	custom.set(&"p2_tail_charge_duration", 0.15)
	custom.set(&"p2_tail_warning_duration", 0.20)
	custom.set(&"p2_tail_dome_duration", 0.35)
	custom.set(&"p2_tail_auto_interval", 0.65)
	custom.set(&"p2_spirit_fly_duration", 0.35)
	custom.set(&"p2_spirit_spawn_interval", 0.50)
	custom.set(&"p2_spirit_warning_time", 0.20)
	custom.set(&"p2_spirit_round_count", 1)
	_drake.set(&"phase2_data", custom)

	_lab_root.call("_set_training", true)
	_reset_actors(Vector3(0.0, 0.03, -5.0), Vector3(0.0, 0.08, 4.0))
	_drake.play_phase2_move(&"p2_tail_rasenshuriken", _player)

	var first4_ok := await _wait_until(7.0, func() -> bool:
		return bool(p2_field.call(&"is_autonomous_tail_enabled")) and int(tail_fx.call(&"total_shots_fired")) >= 4
	)
	var count_after_first4 := int(tail_fx.call(&"total_shots_fired"))

	# Cho chay don mat dat P2-1 -> duoi tu dong ban them >= 1 phat.
	_drake.play_phase2_move(&"p2_merging_tornadoes", _player)
	var auto_ground_ok := await _wait_until(3.0, func() -> bool:
		return int(tail_fx.call(&"total_shots_fired")) > count_after_first4
	)

	# Chuyen sang P2-5 bay tren khong -> trong luc bay duoi KHONG duoc ban them.
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)
	await _wait_until(2.5, func() -> bool:
		return bool(_drake.call(&"is_airborne"))
	)
	var count_air0 := int(tail_fx.call(&"total_shots_fired"))
	await _wait_seconds(1.1)
	var count_air1 := int(tail_fx.call(&"total_shots_fired"))
	var paused_while_air := (count_air1 == count_air0)

	_check(first4_ok and auto_ground_ok and paused_while_air,
		"TC5 Lan dau ban %d phat (%s), tu dong ban khi danh duoi dat (%s), tam dung khi bay (%s)" % [
			count_after_first4, str(first4_ok), str(auto_ground_ok), str(paused_while_air)])

	_drake.reset_combat(true)
	_drake.set(&"phase2_data", p2)


func _tc6_phase2_sequential_ai_loop() -> void:
	if not _drake.has_method(&"choose_phase2_move") or not _drake.has_method(&"is_phase_two"):
		_check(false, "TC6 Bo qua vi thieu API Phase 2 AI")
		return

	_drake.reset_combat(true)
	_drake.cyclone_surge.set(&"_phase_two", true)
	var p2_flag := bool(_drake.call(&"is_phase_two"))

	var expected_cycle1 := [
		&"AshwingP2Tornadoes",
		&"AshwingP2SweepBeam",
		&"AshwingP2PortalPrison",
		&"AshwingP2TriLaser",
		&"AshwingP2SpiritWeapons",
		&"AshwingP2TailShuriken",
	]
	var got_cycle1: Array[StringName] = []
	for _i: int in 6:
		got_cycle1.append(_drake.call(&"choose_phase2_move"))
	# Gia lap sau khi P2-6 lan dau mo khoa duoi tu dong -> chu ky lap lai bo qua P2-6.
	_drake.phase2_field.call(&"set_autonomous_tail_enabled", true)
	var expected_cycle2 := [
		&"AshwingP2Tornadoes",
		&"AshwingP2SweepBeam",
		&"AshwingP2PortalPrison",
		&"AshwingP2TriLaser",
		&"AshwingP2SpiritWeapons",
	]
	var got_cycle2: Array[StringName] = []
	for _i: int in 5:
		got_cycle2.append(_drake.call(&"choose_phase2_move"))

	# Kiem tra AshwingPhase1Advance tu dieu huong sang AshwingPhase2Advance khi da o Phase 2.
	_drake.target = _player
	_drake.state_machine.transition_to(&"AshwingPhase1Advance")
	await _physics_frames(2)
	var routed_p2 := _drake.state_machine.current_state != null and _drake.state_machine.current_state.name == &"AshwingPhase2Advance"

	_check(p2_flag and got_cycle1 == expected_cycle1 and got_cycle2 == expected_cycle2 and routed_p2,
		"TC6 AI Phase 2 tuan tu Cycle1=%s, Cycle2=%s, AdvanceRoute=%s" % [
			str(got_cycle1), str(got_cycle2), str(routed_p2)])

	_drake.reset_combat(true)


func _tc7_extreme_params_and_cleanup() -> void:
	var p2: Variant = _drake.get("phase2_data")
	var p2_field: Node = _drake.get_node_or_null("Phase2Field")
	if p2 == null or p2_field == null:
		_check(false, "TC7 Bo qua vi thieu phase2_data")
		return
	var spirit: Node = p2_field.get(&"spirit")
	var tail_fx: Node = p2_field.get(&"tail_fx")
	var tail_rig: SkeletonModifier3D = p2_field.get(&"tail_rig") as SkeletonModifier3D
	if spirit == null or tail_fx == null or tail_rig == null:
		_check(false, "TC7 Bo qua vi thieu spirit / tail_fx / tail_rig")
		return

	var orig_tres := load(P2_TRES_PATH) as Resource
	var orig_radius: float = float(orig_tres.get(&"p2_tail_dome_radius")) if orig_tres != null else -1.0
	var ext: Resource = p2.duplicate(true)
	ext.set(&"p2_spirit_fly_duration", 0.20)
	ext.set(&"p2_spirit_spawn_interval", 0.25)
	ext.set(&"p2_spirit_warning_time", 0.12)
	ext.set(&"p2_spirit_round_count", 1)
	ext.set(&"p2_tail_dome_radius", 6.8)
	ext.set(&"p2_tail_dome_duration", 0.40)
	_drake.set(&"phase2_data", ext)

	_reset_actors(Vector3(0.0, 0.03, -2.0), Vector3(0.0, 0.08, 4.0))
	_drake.play_phase2_move(&"p2_spirit_weapons", _player)
	await _wait_until(2.5, func() -> bool:
		return bool(_drake.call(&"is_airborne"))
	)
	_drake.reset_combat(true)
	var clean_air := (
		not bool(_drake.call(&"is_airborne"))
		and is_zero_approx(_drake.model.position.y)
		and not bool(spirit.call(&"is_busy"))
		and _drake.global_position.distance_to(_drake.wind_field.arena_center) <= _drake.wind_field.wall_radius
	)

	_reset_actors(Vector3(0.0, 0.03, -4.0), Vector3(0.0, 0.08, -9.0))
	ext.set(&"p2_tail_joint_max_turn_deg", 20.0)
	ext.set(&"p2_tail_joint_lag", 0.18)
	ext.set(&"p2_spirit_sword_arc_width", 14.0)
	_drake.play_phase2_move(&"p2_tail_rasenshuriken", _player)
	await _wait_until(1.5, func() -> bool:
		return tail_rig.influence > 0.25
	)
	if tail_rig.has_method(&"set_target_world"):
		tail_rig.call(&"set_target_world", _drake.global_position)
	await _physics_frames(4)
	_drake.reset_combat(true)
	var clean_tail := is_zero_approx(tail_rig.influence) and not bool(tail_fx.call(&"is_busy"))
	var tres_val: Variant = orig_tres.get(&"p2_tail_dome_radius") if orig_tres != null else null
	var tres_ok: bool = tres_val != null and is_equal_approx(float(tres_val), orig_radius) and not is_equal_approx(float(tres_val), 6.8)

	_check(clean_air and clean_tail and tres_ok,
		"TC7 Thong so cuc doan + reset_combat(true) don sach (air=%s, tail=%s) & .tres nguyen ven" % [
			str(clean_air), str(clean_tail)])

	# TC8: Mau rieng tung phase (P1 -> het mau chuyen P2 + nap mau P2 -> het mau chet hoa da co collision).
	_drake.reset_combat(true)
	var p1_test: AshwingPhase1Data = _drake.phase1_data.duplicate() as AshwingPhase1Data
	var p2_test: AshwingPhase2Data = p2.duplicate() as AshwingPhase2Data
	p1_test.phase1_max_health = 12
	p2_test.phase2_max_health = 20
	p2_test.p2_death_roar_freeze_time = 0.35
	p2_test.p2_death_petrify_duration = 0.45
	p2_test.p2_death_camera_hold = 0.15
	p2_test.p2_death_camera_return = 0.15
	_drake.phase1_data = p1_test
	_drake.phase2_data = p2_test
	_drake.reset_combat(true)
	_drake.target = null

	var p1_hp_ok := _drake.health.max_health == 12 and _drake.health.current_health == 12
	var died_counter := { "count": 0 }
	var on_true_death := func(_e: Enemy) -> void:
		died_counter["count"] = int(died_counter["count"]) + 1
	_drake.died.connect(on_true_death)

	var death_comp := _drake.get_node_or_null("DeathEffectComponent")
	var loot_comp := _drake.get_node_or_null("LootDropComponent")
	var no_early_death_hooks: bool = (
		(death_comp == null or not _drake.health.died.is_connected(Callable(death_comp, &"_on_died")))
		and (loot_comp == null or not _drake.health.died.is_connected(Callable(loot_comp, &"_on_died")))
	)
	var def_cam_p2 := P2_DATA_SCRIPT.new()
	var cam_dist_ok: bool = float(def_cam_p2.get(&"p2_death_camera_distance")) >= 12.0

	# Giet Phase 1 (target=null de camera headless khong khoa dieu khien) -> phai vao PhaseTransition roi Phase 2 voi max_health=20 va KHONG thu nho tang hinh.
	_drake.health.take_damage(12)
	var entered_p2 := await _wait_until(6.5, func() -> bool:
		return _drake.is_phase_two() and _drake.state_machine.current_state != null and _drake.state_machine.current_state.name == &"AshwingPhase2Advance"
	)
	await _wait_seconds(0.35)
	var p2_visible_ok: bool = _drake.model.visible and _drake.model.scale.is_equal_approx(Vector3.ONE)
	var p2_hp_ok := _drake.health.max_health == 20 and _drake.health.current_health == 20 and int(died_counter["count"]) == 0

	# Giet Phase 2 -> gầm roar -> hóa đá -> tượng đá giữ nguyên collision, model hiện đầy đủ và phát died.
	_drake.health.take_damage(20)
	var entered_death := await _wait_until(1.5, func() -> bool:
		return _drake.state_machine.current_state != null and _drake.state_machine.current_state.name == &"AshwingP2Death"
	)
	var statue_done := await _wait_until(4.0, func() -> bool:
		return bool(_drake.call(&"is_petrified")) and int(died_counter["count"]) == 1
	)
	var statue_visible_ok: bool = _drake.model.visible and _drake.model.scale.is_equal_approx(Vector3.ONE)
	var blockers_kept := _drake.body_colliders.active_blocker_count() >= 10 and bool(_drake.body_colliders.call(&"is_statue_locked"))
	if _drake.died.is_connected(on_true_death):
		_drake.died.disconnect(on_true_death)

	_check(p1_hp_ok and no_early_death_hooks and cam_dist_ok and entered_p2 and p2_visible_ok and p2_hp_ok and entered_death and statue_done and statue_visible_ok and blockers_kept,
		"TC8 Mau rieng P1(%d)->P2(%d, vis=%s) -> chet hoa da (%s,%s,vis=%s) & giu collision (%s)" % [
			_drake.health.max_health, p2_test.phase2_max_health, str(p2_visible_ok),
			str(entered_death), str(statue_done), str(statue_visible_ok), str(blockers_kept)])

	_drake.phase1_data = load("res://resources/enemies/bosses/dragons/ashwing/ashwing_phase1_attacks.tres")
	_drake.set(&"phase2_data", p2)
	_drake.reset_combat(true)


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
	print("ASHWING_P2_C_RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
