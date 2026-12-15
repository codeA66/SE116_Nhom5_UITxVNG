extends Node
## TDD cho Pyralon Phase 3 (Đợt 1) & Thu gọn đấu trường 0.80x (Main + Lab parity):
## - TC1: Chết Phase 2 -> chuyển Phase 3 (15 HP), phát phase_three_changed(true), vào Move 1 (Mưa lông vàng 6s).
## - TC2: Thay thế Burst cũ (cylinder + torus) bằng 1 VFX sóng năng lượng vàng (PyralonP3BurstVfx).
## - TC3: Move 1 giữ BURST_HOLD 6s, bắn dày đặc lông vàng tự nổ sau 1s khi chạm sàn; Phase 1/2 giữ nguyên hành vi cũ.
## - TC4: Khuỵu gối 3s (Royal Guard), chặn cứng tối đa 5 dmg mỗi lượt khuỵu -> bất tử + đẩy lùi kiểu Resonance Slam; hết 3s vẫn chuyển sang chiêu kế tiếp (không lặp); 0 HP -> PyralonTrueDeath.
## - TC5: Đấu trường thu gọn 0.80x (~14.4m) + hiệu ứng logo cánh cháy rực & vệt lửa viền màn hình đồng nhất giữa pyralon_arena.tscn và fire_pyralon_lab.tscn.

const MAIN_ARENA := "res://levels/zone_2_fire/level_3/pyralon_arena/pyralon_arena.tscn"
const LAB_ARENA := "res://tests/enemies/new_enemy_test/boss_labs/fire/fire_pyralon_lab.tscn"
const INTRO_FLAG := &"zone_2_fire.t3.pyralon_intro_seen"

var _fails: int = 0
var _host: Node


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	call_deferred(&"_run")


func _run() -> void:
	_host = Node.new()
	_host.name = &"TestHost"
	get_tree().root.add_child(_host)
	await _tc1_phase_two_to_phase_three_transition()
	await _tc2_single_golden_burst_vfx()
	await _tc3_move1_feather_storm_and_auto_detonate()
	await _tc4_kneel_damage_clamp_repel_and_true_death()
	await _tc5_main_and_lab_arena_tight_and_p3_environment()
	_clear_host()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _clear_host() -> void:
	if is_instance_valid(_host):
		for ch: Node in _host.get_children():
			ch.queue_free()


func _spawn_lab() -> Dictionary:
	_clear_host()
	await _wait_frames(3)
	GameState.replace_progress(PlayerProgress.new())
	var packed := load(LAB_ARENA) as PackedScene
	if packed == null:
		return {}
	var lab := packed.instantiate() as Node3D
	_host.add_child(lab)
	var timer := 0.0
	var boss: Pyralon = null
	while timer < 8.0:
		await get_tree().process_frame
		timer += get_process_delta_time()
		boss = lab.call(&"get_spawned_boss") as Pyralon
		if is_instance_valid(boss) and boss.is_node_ready():
			break
	await _wait_frames(4)
	var player := lab.get_node_or_null(^"Player") as Player
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent if player != null else null
	if p_hurt != null:
		p_hurt.set_invincible(9999.0)
	if is_instance_valid(boss):
		boss.set_physics_process(true)
		if boss.state_machine:
			boss.state_machine.set_physics_process(true)
		boss.hurtbox.invulnerable = false
		boss.set_dormant(false)
		boss.target = player
	return {"root": lab, "boss": boss, "player": player}


func _tc1_phase_two_to_phase_three_transition() -> void:
	var ctx := await _spawn_lab()
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if boss == null or player == null:
		_check(false, "TC1: nạp được fire_pyralon_lab và Pyralon")
		return

	var has_p3_sig := boss.has_signal(&"phase_three_changed")
	var sig_events: Array[bool] = []
	if has_p3_sig:
		boss.connect(&"phase_three_changed", func(active: bool) -> void: sig_events.append(active))

	# Đưa boss vào cuối Phase 2 rồi hạ về 0 HP
	boss.phase.show_phase_two_form(true)
	boss.set(&"_phase_two_started", true)
	boss.health.max_health = boss.profile.phase_two_health
	boss.health.current_health = 1
	boss.health.take_damage(5)
	await _wait_frames(3)

	_check(not boss.encounter_complete, "TC1a: hết máu Phase 2 không đánh dấu chết hẳn encounter_complete")
	_check(boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Transform",
		"TC1b: hết máu Phase 2 chuyển vào state PyralonP3Transform (thực tế: %s)" % [boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])
	var expected_hp: Variant = boss.profile.get(&"phase_three_health")
	_check(expected_hp != null and int(expected_hp) == 15 and boss.health.max_health == 15 and boss.health.current_health == 15,
		"TC1c: máu Phase 3 chuẩn 15 HP (max=%d, cur=%d)" % [boss.health.max_health, boss.health.current_health])

	# Tua nhanh cutscene transform -> hoàn tất -> vào thẳng Move 1 (PyralonP3FeatherStorm)
	var p3_t := 0.0
	while boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Transform" and p3_t < 18.0:
		await get_tree().physics_frame
		p3_t += get_physics_process_delta_time()
	await _wait_frames(3)

	var in_p3 := bool(boss.call(&"is_phase_three")) if boss.has_method(&"is_phase_three") else false
	_check(has_p3_sig and sig_events.has(true) and in_p3, "TC1d: transform xong phát phase_three_changed(true) và is_phase_three() == true")
	_check(boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3FeatherStorm",
		"TC1e: transform xong vào thẳng Đòn 1 PyralonP3FeatherStorm (thực tế: %s)" % [boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])


func _tc2_single_golden_burst_vfx() -> void:
	var ctx := await _spawn_lab()
	var boss := ctx.get("boss") as Pyralon
	if boss == null or boss.phase_three == null:
		_check(false, "TC2: có PyralonPhaseThree")
		return

	var legacy_pillar: Variant = boss.phase_three.get(&"_burst_pillar")
	var legacy_sphere: Variant = boss.phase_three.get(&"_burst_sphere")
	var legacy_ring: Variant = boss.phase_three.get(&"_burst_ring")
	_check(legacy_pillar == null and legacy_sphere == null and legacy_ring == null,
		"TC2a: đã bỏ 3 mesh burst thô cũ (_burst_pillar/_burst_sphere/_burst_ring)")

	var vfx_node: Node = boss.phase_three.get(&"_burst_vfx") as Node
	var has_method := boss.phase_three.has_method(&"play_golden_burst_vfx")
	_check(vfx_node != null and has_method, "TC2b: có 1 VFX sóng năng lượng vàng duy nhất _burst_vfx + play_golden_burst_vfx()")
	if has_method and vfx_node != null:
		boss.phase_three.call(&"play_golden_burst_vfx", boss.global_position + Vector3.UP * 2.5)
		await _wait_frames(2)
		_check((vfx_node as Node3D).visible, "TC2c: gọi play_golden_burst_vfx() bật hiển thị VFX")


func _tc3_move1_feather_storm_and_auto_detonate() -> void:
	var ctx := await _spawn_lab()
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if boss == null or player == null:
		_check(false, "TC3: đủ boss & player")
		return
	if not boss.state_machine.has_state(&"PyralonP3FeatherStorm"):
		_check(false, "TC3a: Pyralon có state PyralonP3FeatherStorm")
		return

	# Kiểm soát ngược Phase 1/2: drop_gold thông thường khi player ở xa 12m KHÔNG tự phát nổ sau 2.2s
	player.global_position = Vector3(12.0, 0.32, 0.0)
	player.reset_physics_interpolation()
	boss.global_position = Vector3(0.0, 0.32, 0.0)
	boss.field.drop_gold(Vector3(0.0, 2.3, 0.0), Vector3(-6.0, 0.32, -6.0))
	await _wait_time(2.2)
	var normal_still_hover := false
	for ch: Node in boss.field.get_children():
		if ch is ObjectPool:
			for item: Node in ch.get_children():
				if item is PyralonFeather and (item as PyralonFeather).mode == PyralonFeather.Mode.HOVER:
					normal_still_hover = true
	_check(normal_still_hover, "TC3_ctrl: lông vàng Phase 1/2 giữ HOVER khi player xa (không tự nổ)")
	boss.field.clear()

	# Chạy Move 1 từ đầu (skip coil sau transform để test 6s storm thẳng)
	boss.phase_three.set_phase_three_form(true, true)
	boss.set(&"_phase_three_started", true)
	if boss.has_method(&"mark_p3_skip_opening_coil"):
		boss.call(&"mark_p3_skip_opening_coil", true)
	boss.state_machine.transition_to(&"PyralonP3FeatherStorm")

	var peak_gold := 0
	var exploded_count := 0
	# Đếm số lông chuyển từ dropped -> WARNING -> nổ thông qua tick
	var seen_feathers: Dictionary[int, bool] = {}
	var seen_warnings: Dictionary[int, bool] = {}
	var sim_time := 0.0
	var saw_burst_hold := false
	var saw_air_invuln := false
	while sim_time < 7.8:
		await get_tree().physics_frame
		sim_time += get_physics_process_delta_time()
		var cur_state := boss.state_machine.current_state
		if cur_state != null and cur_state.name == &"PyralonP3FeatherStorm":
			if boss.animation_player().current_animation == PyralonPhaseThreeRig.BURST_HOLD:
				saw_burst_hold = true
			if boss.hurtbox.invulnerable:
				saw_air_invuln = true
		for ch: Node in boss.field.get_children():
			if ch is ObjectPool:
				for item: Node in ch.get_children():
					var f := item as PyralonFeather
					if f != null and f.mode != PyralonFeather.Mode.OFF:
						seen_feathers[f.get_instance_id()] = true
						if f.mode == PyralonFeather.Mode.WARNING:
							seen_warnings[f.get_instance_id()] = true
		peak_gold = maxi(peak_gold, boss.field.gold_count())
		if cur_state != null and cur_state.name == &"PyralonP3Kneel" and sim_time >= 6.8:
			break

	exploded_count = seen_warnings.size()
	_check(saw_burst_hold and saw_air_invuln, "TC3a: Move 1 giữ pose BURST_HOLD & bất tử trên không")
	_check(boss.field.p3_gold_dropped_count >= 24, "TC3b: Move 1 bắn dày đặc lông vàng khắp phòng (%d lượt thả, %d slot pool)" % [boss.field.p3_gold_dropped_count, seen_feathers.size()])
	_check(exploded_count >= 12, "TC3c: lông vàng tự vào cảnh báo nổ sau ~1s dù player đứng xa (%d lông vào WARNING)" % exploded_count)
	_check(boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Kneel",
		"TC3d: hết 6s bão lông chuyển sang PyralonP3Kneel (thực tế: %s)" % [boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])


func _tc4_kneel_damage_clamp_repel_and_true_death() -> void:
	var ctx := await _spawn_lab()
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if boss == null or player == null:
		_check(false, "TC4: đủ boss & player")
		return
	if not boss.state_machine.has_state(&"PyralonP3Kneel"):
		_check(false, "TC4a: Pyralon có state PyralonP3Kneel")
		return

	# 4a: Test chặn cứng tối đa 5 dmg mỗi lượt khuỵu + bất tử ngay + đẩy lùi kiểu ResonanceSlam
	boss.phase.show_phase_two_form(true)
	boss.set(&"_phase_two_started", true)
	boss.phase_three.set_phase_three_form(true, true)
	boss.set(&"_phase_three_started", true)
	boss.health.max_health = 15
	boss.health.current_health = 15
	boss.global_position = Vector3(0.0, 0.32, 0.0)
	player.global_position = Vector3(0.0, 0.32, 2.5)
	player.reset_physics_interpolation()
	boss.state_machine.transition_to(&"PyralonP3Kneel")

	# Chờ đến khi hết bước hạ cánh -> mở hurtbox
	var wait_t := 0.0
	while boss.hurtbox.invulnerable and wait_t < 4.5:
		await get_tree().physics_frame
		wait_t += get_physics_process_delta_time()
	_check(not boss.hurtbox.invulnerable, "TC4a_open: khi khuỵu gối xong hurtbox mở nhận sát thương")

	var hit1 := DamageInfo.new(3, DamageInfo.Type.PHYSICAL, Vector3.ZERO, player)
	var hit2 := DamageInfo.new(4, DamageInfo.Type.PHYSICAL, Vector3.ZERO, player)
	var hit3 := DamageInfo.new(5, DamageInfo.Type.PHYSICAL, Vector3.ZERO, player)
	boss.hurtbox.receive_hit(hit1)
	boss.hurtbox.receive_hit(hit2)
	var accepted3 := boss.hurtbox.receive_hit(hit3)

	_check(boss.health.current_health == 10, "TC4b: chặn cứng tối đa 5 dmg/lượt khuỵu (15 -> %d, không bị trừ thành 8)" % boss.health.current_health)
	_check(boss.hurtbox.invulnerable and not accepted3, "TC4c: đạt mốc 5 dmg bật bất tử ngay và từ chối đòn tiếp theo")
	_check(player.wind_receiver != null and player.wind_receiver._push_velocity.length() > 5.0,
		"TC4d: kích sóng đẩy lùi Resonance Slam đẩy player ra xa")

	# 4b: Test hết 3s không đủ 5 dmg -> vẫn sang chiêu kế tiếp (KHÔNG lặp lại chiêu cũ)
	boss.set(&"p3_move_states", [&"PyralonP3FeatherStorm", &"PyralonP3FeatherStorm", &"PyralonP3FeatherStorm"] as Array[StringName])
	boss.set(&"_p3_move_index", 0)
	boss.health.current_health = 10
	boss.state_machine.transition_to(&"PyralonP3Kneel")
	wait_t = 0.0
	while boss.hurtbox.invulnerable and wait_t < 4.5:
		await get_tree().physics_frame
		wait_t += get_physics_process_delta_time()
	boss.hurtbox.receive_hit(DamageInfo.new(2, DamageInfo.Type.PHYSICAL, Vector3.ZERO, player))
	_check(boss.health.current_health == 8, "TC4e: gây 2 dmg (10 -> %d)" % boss.health.current_health)
	var timeout_wait := 0.0
	while boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Kneel" and timeout_wait < 4.2:
		await get_tree().physics_frame
		timeout_wait += get_physics_process_delta_time()
	var next_idx := int(boss.call(&"get_p3_move_index")) if boss.has_method(&"get_p3_move_index") else -1
	_check(boss.health.current_health == 8 and next_idx == 1, "TC4f: hết 3s tự kết thúc khuỵu và tiến sang chiêu kế tiếp index=1 (thực tế: %d)" % next_idx)

	# 4c: Test máu <= 5 khi khuỵu đánh chết hẳn -> vào PyralonTrueDeath, không đẩy lùi
	boss.health.current_health = 4
	boss.state_machine.transition_to(&"PyralonP3Kneel")
	wait_t = 0.0
	while boss.hurtbox.invulnerable and wait_t < 4.5:
		await get_tree().physics_frame
		wait_t += get_physics_process_delta_time()
	boss.hurtbox.receive_hit(DamageInfo.new(5, DamageInfo.Type.PHYSICAL, Vector3.ZERO, player))
	await _wait_frames(3)
	_check(boss.health.current_health == 0, "TC4g: đòn kết liễu đưa máu về 0")
	_check(boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonTrueDeath",
		"TC4h: kết liễu Phase 3 vào thẳng PyralonTrueDeath (thực tế: %s)" % [boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])


func _tc5_main_and_lab_arena_tight_and_p3_environment() -> void:
	# Kiểm tra Lab arena
	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node3D
	var lab_boss := ctx.get("boss") as Pyralon
	if lab == null or lab_boss == null:
		_check(false, "TC5_lab: nạp được Lab")
		return

	_check(_check_lab_walls(lab, 0.32), "TC5a: fire_pyralon_lab 7 hướng tường bát giác (13.0..15.8 m) & hành lang nam (~20.7 m) chuẩn")
	var lab_fx := _find_p3_arena_fx(lab)
	_check(lab_fx != null, "TC5b: fire_pyralon_lab có PyralonP3ArenaFx dùng chung")
	lab_boss.phase_three.set_phase_three_form(true, true)
	await _wait_time(0.55)
	if lab_fx != null:
		_check(bool(lab_fx.call(&"is_active")) and float(lab_fx.call(&"get_blaze_intensity")) > 0.3 and float(lab_fx.call(&"get_screen_intensity")) > 0.3,
			"TC5c: Lab bật logo cánh cháy & vệt lửa màn hình đồng bộ với Phase 3")
	lab_boss.phase_three.set_phase_three_form(false)
	await _wait_time(0.80)
	if lab_fx != null:
		_check(not bool(lab_fx.call(&"is_active")) and float(lab_fx.call(&"get_blaze_intensity")) < 0.05,
			"TC5d: Lab tắt hiệu ứng Phase 3 khi tắt form Phase 3")

	# Kiểm tra Main level arena (pyralon_arena.tscn)
	_clear_host()
	await _wait_frames(3)
	var p := PlayerProgress.new()
	p.flags[INTRO_FLAG] = true
	GameState.replace_progress(p)
	var main_packed := load(MAIN_ARENA) as PackedScene
	if main_packed == null:
		_check(false, "TC5_main: nạp được pyralon_arena.tscn")
		return
	var main_zone := main_packed.instantiate() as Node3D
	_host.add_child(main_zone)
	await ZoneRoot.wait_combat_ready(main_zone)
	var main_player := main_zone.get_node_or_null(^"Player") as Player
	await _wait_frames(3)
	if main_player == null:
		_check(false, "TC5_main: có Player trong pyralon_arena")
		return

	var inside := main_zone.get_node_or_null(^"Anchors/ArenaInside") as Node3D
	var mp_hurt := main_player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	if mp_hurt != null:
		mp_hurt.set_invincible(9999.0)
	main_player.teleport(inside.global_position, Vector3.FORWARD)
	await _wait_time(0.4)
	_check(_check_8way_walls(main_zone, 0.32, 13.0, 15.8), "TC5e: pyralon_arena chính 8 hướng tường khớp 13.0..15.8 m (~14.4 m) khi đóng cổng")
	var fight := main_zone.get_node_or_null(^"PyralonFight") as BossFight
	var main_boss := fight.boss as Pyralon if fight else null
	var main_fx := _find_p3_arena_fx(main_zone)
	_check(main_boss != null and main_fx != null, "TC5f: pyralon_arena chính có PyralonP3ArenaFx")
	if main_boss != null and main_fx != null:
		main_boss.phase_three.set_phase_three_form(true, true)
		await _wait_time(0.25)
		_check(bool(main_fx.call(&"is_active")) and float(main_fx.call(&"get_blaze_intensity")) > 0.3 and float(main_fx.call(&"get_screen_intensity")) > 0.3,
			"TC5g: pyralon_arena chính bật logo cánh cháy & vệt lửa màn hình 100%% giống Lab")
		main_boss.phase_three.set_phase_three_form(false)
		await _wait_time(0.2)
		_check(not bool(main_fx.call(&"is_active")), "TC5h: pyralon_arena chính tắt hiệu ứng Phase 3 sạch sẽ")


func _find_p3_arena_fx(root: Node) -> Node:
	for ch: Node in root.find_children("*", "CanvasLayer", true, false):
		if ch.get_script() != null and (ch.get_script() as Script).get_global_name() == &"PyralonP3ArenaFx":
			return ch
	for ch: Node in root.find_children("*", "Node", true, false):
		if ch.has_method(&"get_blaze_intensity") and ch.has_method(&"get_screen_intensity"):
			return ch
	return null


func _check_lab_walls(arena_node: Node3D, floor_y: float) -> bool:
	var space := arena_node.get_world_3d().direct_space_state
	for step: int in 8:
		var ang := float(step) * PI * 0.25
		var dir := Vector3(cos(ang), 0.0, sin(ang)).normalized()
		var min_d := 19.5 if step == 2 else 13.0
		var max_d := 22.0 if step == 2 else 15.8
		for h: float in [1.15, 3.0]:
			var from := Vector3(0.0, floor_y + h, 0.0)
			var to := from + dir * 24.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
			if hit.is_empty():
				return false
			var dist := Vector2((hit.position as Vector3).x, (hit.position as Vector3).z).length()
			if dist < min_d or dist > max_d:
				return false
	return true


func _check_8way_walls(arena_node: Node3D, floor_y: float, min_d: float, max_d: float) -> bool:
	var space := arena_node.get_world_3d().direct_space_state
	for step: int in 8:
		var ang := float(step) * PI * 0.25
		var dir := Vector3(cos(ang), 0.0, sin(ang)).normalized()
		for h: float in [1.15, 3.0]:
			var from := Vector3(0.0, floor_y + h, 0.0)
			var to := from + dir * 24.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
			if hit.is_empty():
				return false
			var dist := Vector2((hit.position as Vector3).x, (hit.position as Vector3).z).length()
			if dist < min_d or dist > max_d:
				return false
	return true


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _wait_time(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
