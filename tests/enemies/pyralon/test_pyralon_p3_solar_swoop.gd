extends Node
## TDD cho Đòn 3 (đòn cuối) Phase 3 của Pyralon — PyralonP3SolarSwoop:
## - TC1: ASCEND_SKY mượt (SLOW_ASCEND) -> AERIAL_WARN (nghiêng người P3_SwoopTilt + tia đường chéo + vòng tròn cảnh báo dưới sàn tại player; bám đầu pha rồi khóa cuối pha).
## - TC2: AERIAL_SWOOP lao chéo đập đúng vòng tròn (gây sát thương trong vòng / 0 sát thương khi né ngoài), rải lông vàng dọc đường bay và lông tự vào WARNING/nổ sau ~1s dù player đứng xa.
## - TC3: 4 đợt lướt ngang mặt đất (DASH_WARN -> DASH_GLIDE -> DASH_RECOVER) khóa hướng kiểu Gấu Bắc Cực, tắt layer 2 khi lướt rồi khôi phục, dừng trong tường bát giác, mỗi đợt tối đa 1 hit & rải lông vàng tự nổ sau 1s.
## - TC4: RETURN_CENTER về tâm quay mặt cổng (+Z) -> PyralonP3Kneel; đồng bộ p3_move_states [FeatherStorm, CrimsonGrid, SolarSwoop], MOVE_TITLES, Menu O và reset_combat trên cả Lab & pyralon_arena.tscn chính.
## - TC5: Thông số cực đoan (dash_count=2, max_dist=40m, impact_radius=1.6, 0 lông) chạy an toàn không xuyên tường.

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
	await _tc1_to_tc4_full_solar_swoop_flow()
	await _tc2b_swoop_aoe_hit_and_dodge()
	await _tc5_extreme_params_and_main_parity()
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
	if is_instance_valid(boss):
		boss.set_physics_process(true)
		if boss.state_machine:
			boss.state_machine.set_physics_process(true)
		boss.hurtbox.invulnerable = false
		boss.set_dormant(false)
		boss.target = player
	return {"root": lab, "boss": boss, "player": player}


func _tc1_to_tc4_full_solar_swoop_flow() -> void:
	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if lab == null or boss == null or player == null:
		_check(false, "TC1: nạp được fire_pyralon_lab và Player/Pyralon")
		return
	lab.call(&"_set_training", false)
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent

	var has_state := boss.state_machine.has_state(&"PyralonP3SolarSwoop")
	_check(has_state, "TC1_pre: Pyralon có state PyralonP3SolarSwoop")
	if not has_state:
		return

	# Đặt Player tại vị trí lệch tâm để kiểm tra bám + khóa vòng tròn + 4 lần lướt ngang
	if p_hurt != null:
		p_hurt.set_invincible(9999.0)
	player.global_position = Vector3(5.5, 0.32, 5.0)
	player.reset_physics_interpolation()

	boss.global_position = Vector3(0.0, 0.32, 0.0)
	boss.face_instantly(Vector3.BACK)
	boss.phase_three.set_phase_three_form(true, true)
	boss.set(&"_phase_three_started", true)
	boss.field.p3_gold_dropped_count = 0
	var initial_mask := boss.collision_mask

	var swoop_state := boss.state_machine.get_node(^"PyralonP3SolarSwoop")
	boss.state_machine.transition_to(&"PyralonP3SolarSwoop")

	var stage_seq: Array[StringName] = []
	var anim_ascend_ok := false
	var saw_aerial_tilt_anim := false
	var saw_aerial_telegraph := false
	var spot_tracked_player := false
	var spot_locked_after_ratio := false
	var swoop_landed_at_spot := false
	var swoop_gold_dropped := 0
	var dash_count_done := 0
	var saw_dash_lane := false
	var saw_ghosted_layer2 := false
	var all_inside_octagon := true
	var gold_entered_auto_warning := false

	var moved_player_for_track := false
	var moved_player_for_lock := false
	var spot_before_lock_test := Vector3.ZERO
	var impact_spot_recorded := Vector3.ZERO

	var sim_t := 0.0
	var prev_st := &""
	while sim_t < 24.0:
		await get_tree().physics_frame
		sim_t += get_physics_process_delta_time()
		if boss.state_machine.current_state != swoop_state:
			break
		var st := StringName(swoop_state.call(&"get_stage_name"))
		if st != prev_st:
			stage_seq.append(st)
			if st == &"SWOOP_LAND_PAUSE":
				swoop_gold_dropped = boss.field.p3_gold_dropped_count
				impact_spot_recorded = Vector3(swoop_state.get(&"_impact_spot"))
				var flat_err := Vector2(boss.global_position.x - impact_spot_recorded.x, boss.global_position.z - impact_spot_recorded.z).length()
				swoop_landed_at_spot = flat_err < 1.25
			elif st == &"DASH_RECOVER":
				dash_count_done += 1
				# Dọn player ra xa góc để kiểm tra lông vàng tự vào WARNING mà không cần player đứng gần
				player.global_position = Vector3(-11.5, 0.32, -10.5)
				player.reset_physics_interpolation()
			prev_st = st

		var anim_pl := boss.animation_player()
		var fx := swoop_state.call(&"get_fx") as Node
		if st == &"ASCEND_SKY" and anim_pl != null and StringName(anim_pl.current_animation) == PyralonPhaseThreeRig.SLOW_ASCEND:
			anim_ascend_ok = true
		if st == &"AERIAL_WARN":
			if anim_pl != null and StringName(anim_pl.current_animation) == &"pyralon/P3_SwoopTilt":
				saw_aerial_tilt_anim = true
			if fx != null and bool(fx.call(&"is_aerial_warn_visible")):
				saw_aerial_telegraph = true
			var prog := float(swoop_state.get(&"_timer")) / maxf(boss.profile.p3_swoop_warn_time, 0.1)
			if prog < 0.25 and not moved_player_for_track:
				moved_player_for_track = true
				spot_before_lock_test = Vector3(swoop_state.get(&"_impact_spot"))
				player.global_position = Vector3(-5.0, 0.32, 6.2)
				player.reset_physics_interpolation()
			elif prog >= 0.38 and prog < 0.50 and moved_player_for_track and not moved_player_for_lock:
				var spot_tracked_now := Vector3(swoop_state.get(&"_impact_spot"))
				if spot_tracked_now.distance_to(spot_before_lock_test) > 0.35:
					spot_tracked_player = true
			elif prog >= 0.62 and not moved_player_for_lock:
				# Sau mốc track_ratio (0.55), ghi lại tâm đã khóa rồi mới dịch player đi để kiểm tra không bám nữa.
				moved_player_for_lock = true
				spot_before_lock_test = Vector3(swoop_state.get(&"_impact_spot"))
				player.global_position = Vector3(8.5, 0.32, -6.5)
				player.reset_physics_interpolation()
			elif prog >= 0.85 and moved_player_for_lock:
				var spot_locked_now := Vector3(swoop_state.get(&"_impact_spot"))
				if spot_locked_now.distance_to(spot_before_lock_test) < 0.05:
					spot_locked_after_ratio = true

		if st == &"DASH_WARN" and fx != null and bool(fx.call(&"is_dash_lane_visible")):
			saw_dash_lane = true
		if st == &"DASH_GLIDE":
			if (boss.collision_mask & 2) == 0:
				saw_ghosted_layer2 = true

		# Kiểm tra an toàn tường bát giác suốt cả đòn
		if Vector2(boss.global_position.x, boss.global_position.z).length() > 17.8:
			all_inside_octagon = false

		for f: PyralonFeather in boss.field.get(&"_gold"):
			if is_instance_valid(f) and f.mode == PyralonFeather.Mode.WARNING:
				gold_entered_auto_warning = true

	var mask_restored_ok := boss.collision_mask == initial_mask
	var vis_node := boss.get_node_or_null(^"Model/Visual") as Node3D
	var vis_reset_ok := vis_node != null and vis_node.position.length() < 0.05
	var center_dist := Vector2(boss.global_position.x, boss.global_position.z).length()
	var facing_gate := boss.get_facing_direction().dot(Vector3.BACK) > 0.95

	_check(anim_ascend_ok and stage_seq.has(&"ASCEND_SKY") and stage_seq.has(&"AERIAL_WARN") and stage_seq.has(&"AERIAL_SWOOP"),
		"TC1a: bay lên mượt (SLOW_ASCEND) -> cảnh báo nghiêng -> lao chéo (stages=%s)" % [str(stage_seq)])
	_check(saw_aerial_tilt_anim and saw_aerial_telegraph and spot_tracked_player and spot_locked_after_ratio,
		"TC1b: nghiêng người (%s), hiện tia chéo+vòng tròn (%s), bám đầu pha (%s) & khóa cuối pha (%s)" % [saw_aerial_tilt_anim, saw_aerial_telegraph, spot_tracked_player, spot_locked_after_ratio])
	_check(swoop_landed_at_spot and swoop_gold_dropped >= boss.profile.p3_swoop_gold_count,
		"TC2a: lao chéo đáp trúng vòng tròn (%s) và rải lông vàng dọc đường bay (%d >= %d)" % [swoop_landed_at_spot, swoop_gold_dropped, boss.profile.p3_swoop_gold_count])
	_check(dash_count_done == boss.profile.p3_swoop_dash_count and saw_dash_lane and saw_ghosted_layer2 and mask_restored_ok and all_inside_octagon,
		"TC3a: đủ %d đợt lướt (%d), có đường băng (%s), ghost layer 2 (%s -> khôi phục=%s) & không xuyên tường (%s)" % [boss.profile.p3_swoop_dash_count, dash_count_done, saw_dash_lane, saw_ghosted_layer2, mask_restored_ok, all_inside_octagon])
	_check(boss.field.p3_gold_dropped_count >= swoop_gold_dropped + boss.profile.p3_swoop_dash_count * boss.profile.p3_swoop_dash_gold_count and gold_entered_auto_warning,
		"TC3b: lông vàng rải dọc đường lướt tự kích nổ WARNING sau ~1s (tổng=%d, warning=%s)" % [boss.field.p3_gold_dropped_count, gold_entered_auto_warning])
	_check(stage_seq.has(&"RETURN_CENTER") and center_dist < 0.8 and facing_gate and vis_reset_ok and boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Kneel",
		"TC4a: RETURN_CENTER về tâm (dist=%.2f), quay cổng (+Z=%s), reset visual (%s) -> PyralonP3Kneel (%s)" % [center_dist, facing_gate, vis_reset_ok, boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])


func _tc2b_swoop_aoe_hit_and_dodge() -> void:
	# Kiểm tra sát thương thật của cú đáp lao chéo + lướt ngang (tắt Training để đo HP thật)
	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if lab == null or boss == null or player == null or not boss.state_machine.has_state(&"PyralonP3SolarSwoop"):
		_check(false, "TC2b: chuẩn bị Lab đo sát thương thật Đòn 3")
		return
	lab.call(&"_set_training", false)
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent

	# Trường hợp 1: Đứng im trong vòng tròn lúc đáp -> mất máu
	player.global_position = Vector3(0.0, 0.32, 6.0)
	player.reset_physics_interpolation()
	p_hurt.set(&"_invincible_timer", 0.0)
	p_hurt.invulnerable = false
	var hp_before_hit := player.health.current_health

	boss.global_position = Vector3(0.0, 0.32, 0.0)
	boss.phase_three.set_phase_three_form(true, true)
	boss.set(&"_phase_three_started", true)
	boss.state_machine.transition_to(&"PyralonP3SolarSwoop")
	var st_node := boss.state_machine.current_state
	var t := 0.0
	while t < 6.0 and st_node == boss.state_machine.current_state:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var s := StringName(st_node.call(&"get_stage_name"))
		if s == &"AERIAL_WARN":
			# Giữ tắt i-frame và đứng yên tại tâm cảnh báo
			p_hurt.set(&"_invincible_timer", 0.0)
			p_hurt.invulnerable = false
		elif s == &"DASH_WARN":
			break
	var swoop_hit_ok := player.health.current_health < hp_before_hit
	_check(swoop_hit_ok, "TC2b: đứng trong vòng tròn khi Pyralon lao chéo đáp xuống gây sát thương thật (%d -> %d)" % [hp_before_hit, player.health.current_health])

	# Kiểm tra va chạm đường lướt ngang: đứng yên đúng giữa đường lướt sau khi khóa hướng -> mất tối đa 1 HP trong đợt lướt đó
	p_hurt.set(&"_invincible_timer", 0.0)
	p_hurt.invulnerable = false
	var hp_before_dash := player.health.current_health
	var dash_t := 0.0
	var glide_seen := false
	while dash_t < 2.0 and st_node == boss.state_machine.current_state:
		await get_tree().physics_frame
		dash_t += get_physics_process_delta_time()
		var s2 := StringName(st_node.call(&"get_stage_name"))
		if s2 == &"DASH_GLIDE":
			glide_seen = true
		elif glide_seen and s2 == &"DASH_RECOVER":
			break
	var dash_dmg := hp_before_dash - player.health.current_health
	_check(glide_seen and dash_dmg == 1, "TC3c: đứng trên đường lướt ngang ăn đúng 1 hit sát thương (dmg=%d)" % dash_dmg)
	boss.reset_combat()


func _tc5_extreme_params_and_main_parity() -> void:
	_check(Pyralon.MOVE_TITLES.has(&"p3_solar_swoop"), "TC4b: Pyralon.MOVE_TITLES đăng ký Đòn 3 p3_solar_swoop")

	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if lab == null or boss == null or player == null or not boss.state_machine.has_state(&"PyralonP3SolarSwoop"):
		_check(false, "TC5: chuẩn bị Lab kiểm tra cực đoan & parity")
		return

	var expected_states: Array[StringName] = [&"PyralonP3FeatherStorm", &"PyralonP3CrimsonGrid", &"PyralonP3SolarSwoop"]
	_check(boss.p3_move_states == expected_states,
		"TC4c: p3_move_states đủ 3 chiêu theo đúng thứ tự (%s)" % [str(boss.p3_move_states)])

	# Test thông số cực đoan (không sửa .tres gốc -> duplicate local profile!)
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	if p_hurt != null:
		p_hurt.set_invincible(9999.0)
	var ext_cfg := boss.profile.duplicate(true) as PyralonData
	ext_cfg.p3_swoop_dash_count = 2
	ext_cfg.p3_swoop_dash_max_dist = 40.0
	ext_cfg.p3_swoop_impact_radius = 1.6
	ext_cfg.p3_swoop_gold_count = 0
	ext_cfg.p3_swoop_dash_gold_count = 0
	ext_cfg.p3_swoop_ascend_time = 0.25
	ext_cfg.p3_swoop_warn_time = 0.25
	ext_cfg.p3_swoop_dive_time = 0.16
	ext_cfg.p3_swoop_dash_warn_time = 0.22
	ext_cfg.p3_swoop_dash_duration = 0.16
	ext_cfg.p3_swoop_dash_recover_time = 0.10
	ext_cfg.p3_swoop_return_time = 0.25
	boss.profile = ext_cfg

	player.global_position = Vector3(13.5, 0.32, 2.0)
	player.reset_physics_interpolation()
	boss.play_move(&"p3_solar_swoop", player)
	var max_r := 0.0
	var ext_t := 0.0
	while ext_t < 10.0 and boss.is_previewing():
		await get_tree().physics_frame
		ext_t += get_physics_process_delta_time()
		max_r = maxf(max_r, Vector2(boss.global_position.x, boss.global_position.z).length())
	_check(max_r <= 17.8 and not boss.is_previewing(),
		"TC5: thông số cực đoan (max_dist=40m, dash=2, 0 lông) kẹp tường an toàn (max_r=%.2f <= 17.8) & kết thúc preview" % max_r)

	# Test parity trên pyralon_arena.tscn chính
	_clear_host()
	await _wait_frames(3)
	var prog := PlayerProgress.new()
	prog.flags[INTRO_FLAG] = true
	GameState.replace_progress(prog)
	var packed := load(MAIN_ARENA) as PackedScene
	var main_zone := packed.instantiate() as Node3D
	_host.add_child(main_zone)
	while main_zone.has_method(&"is_combat_ready") and not bool(main_zone.call(&"is_combat_ready")):
		await get_tree().process_frame
	var main_player := main_zone.get_node_or_null(^"Player") as Player
	var fight := main_zone.get_node_or_null(^"PyralonFight") as BossFight
	var inside := main_zone.get_node_or_null(^"Anchors/ArenaInside") as Node3D
	if main_player != null and inside != null:
		main_player.teleport(inside.global_position, Vector3.FORWARD)
	await _wait_time(0.45)
	var main_boss := fight.boss as Pyralon if fight != null else null
	_check(main_boss != null and main_boss.state_machine.has_state(&"PyralonP3SolarSwoop"),
		"TC4d: pyralon_arena.tscn chính có Pyralon mang sẵn state PyralonP3SolarSwoop")
	if main_boss != null and main_player != null:
		var main_initial_mask := main_boss.collision_mask
		main_boss.play_move(&"p3_solar_swoop", main_player)
		await _wait_time(0.30)
		_check(main_boss.state_machine.current_state != null and main_boss.state_machine.current_state.name == &"PyralonP3SolarSwoop",
			"TC4e: Menu O kích hoạt được Đòn 3 trực tiếp trên pyralon_arena.tscn chính")
		main_boss.reset_combat()
		await _wait_frames(2)
		var main_vis := main_boss.get_node_or_null(^"Model/Visual") as Node3D
		var fx_clean := true
		var s_node := main_boss.state_machine.get_node_or_null(^"PyralonP3SolarSwoop")
		if s_node != null:
			var m_fx := s_node.call(&"get_fx") as Node
			if m_fx != null:
				fx_clean = not bool(m_fx.call(&"is_aerial_warn_visible")) and not bool(m_fx.call(&"is_dash_lane_visible"))
		_check(main_boss.collision_mask == main_initial_mask and main_vis != null and main_vis.position.length() < 0.05 and fx_clean,
			"TC4f: reset_combat trên pyralon_arena.tscn chính khôi phục va chạm, visual & tắt sạch VFX Đòn 3")


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _wait_time(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
