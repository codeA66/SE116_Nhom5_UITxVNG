extends Node
## TDD cho Pyralon Phase 3 Đòn 2 (PyralonP3CrimsonGrid - Lưới Lông Đỏ Bát Giác):
## - TC1: Xích lửa cổng không gian cực nhanh không né được kéo về tâm (0 dmg) & trói cứng (khóa đi, dash, VÀ rướng đánh thường Attack), chỉ mở khóa khi đủ 8 cạnh cắm + dựng xong tường lửa.
## - TC2: Triệu hồi lông đỏ trên đầu với shader hiện dần từ dưới lên -> phóng lên trời -> cắm 4 cặp cạnh đối diện ngược chiều nhau (64 lông, thẳng hàng 100%); chạm lông viền gây dmg + hất vào giữa.
## - TC3: Tường lửa bát giác trong (~10.2m) chặn player (layer 9) với 0 sát thương, KHÔNG chặn lông đỏ bay xuyên phòng.
## - TC4: Pha 1 bắn từng cạnh ngẫu nhiên mỗi 1.4s (laser 0.5s + bay nhanh sang tường đối diện), khe trống rộng hơn Foxy, gió E (on_blast) thổi bật được lông đang bay.
## - TC5: Pha 2 chạy 4 đợt lưới vợt cầu lông (2 cạnh vuông góc 90°, không dùng lại cạnh đợt trước) -> dọn sạch tường & lông -> chuyển PyralonP3Kneel; chim luôn khóa mặt về cổng (+Z).
## - TC6: Đồng bộ Menu O, p3_move_states, reset_combat() ở cả Lab và pyralon_arena.tscn chính.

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
	await _tc1_to_tc5_full_move2_flow()
	await _tc4d_graze_forgiveness_and_wall_check()
	await _tc6_menu_parity_and_reset()
	_clear_host()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _clear_host() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_back")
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


func _tc1_to_tc5_full_move2_flow() -> void:
	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if lab == null or boss == null or player == null:
		_check(false, "TC1: nạp được fire_pyralon_lab và Player/Pyralon")
		return
	lab.call(&"_set_training", false)
	var hurt_shape := player.get_node(^"HurtboxComponent/CollisionShape3D") as CollisionShape3D
	var hurt_radius_before := (hurt_shape.shape as CapsuleShape3D).radius if hurt_shape != null and hurt_shape.shape is CapsuleShape3D else 0.0
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	if p_hurt != null:
		p_hurt.set_invincible(9999.0)

	if not boss.state_machine.has_state(&"PyralonP3CrimsonGrid"):
		_check(false, "TC1_pre: Pyralon chưa có state PyralonP3CrimsonGrid")
		return

	# Chuẩn bị P3 & đặt player ở rìa xa tâm
	player.global_position = Vector3(12.0, 0.32, 4.0)
	player.reset_physics_interpolation()
	var hp_before_chain := player.health.current_health
	boss.global_position = Vector3(0.0, 0.32, 0.0)
	boss.face_instantly(Vector3.RIGHT)
	boss.phase_three.set_phase_three_form(true, true)
	boss.set(&"_phase_three_started", true)
	boss.state_machine.transition_to(&"PyralonP3CrimsonGrid")

	var grid_state := boss.state_machine.current_state
	var pulled_to_center := false
	var saw_root_locked := false
	var dash_blocked := false
	var lunge_tested := false
	var lunge_blocked := false
	var saw_materialize_zero := false
	var saw_materialize_full := false
	var saw_wall_erected := false
	var released_after_wall := false
	var tested_perimeter_touch := false
	var tested_inner_wall := false
	var tested_wind_deflect := false
	var gate_locked_all_move := true
	var stage_seq: Array[StringName] = []
	var anim_on_enter := &""
	var sky_before_burst := false

	var sim_t := 0.0
	var lunge_start_xz := Vector2.ZERO
	var lunge_elapsed := 0.0
	var lunging := false
	while sim_t < 75.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		sim_t += dt
		if boss.state_machine.current_state != grid_state:
			break
		if boss.get_facing_direction().dot(Vector3.BACK) <= 0.95:
			gate_locked_all_move = false

		var st_name := StringName(grid_state.call(&"get_stage_name"))
		if stage_seq.is_empty() or stage_seq[-1] != st_name:
			stage_seq.append(st_name)
		var anim_pl := boss.animation_player()
		if anim_on_enter.is_empty() and anim_pl != null:
			anim_on_enter = StringName(anim_pl.current_animation)

		var feathers: Array = grid_state.call(&"get_feathers")
		if not feathers.is_empty():
			var f0_mode := int(feathers[0].get(&"mode"))
			if f0_mode == 2 and not stage_seq.has(&"BURST_SPREAD"): # SKY_RISE before BURST_SPREAD
				sky_before_burst = true
			if stage_seq.has(&"SUMMON_OVERHEAD"):
				var mt := float(feathers[0].get(&"_materialize_t"))
				if mt < 0.45:
					saw_materialize_zero = true
				elif mt >= 0.99:
					saw_materialize_full = true

		var pull_chain := grid_state.call(&"get_pull_chain") as Node
		var chain_holding := pull_chain != null and bool(pull_chain.call(&"is_holding_at_center"))
		if player.root_locked():
			saw_root_locked = true
			if not player.can_dash():
				dash_blocked = true
			var center_dist := Vector2(player.global_position.x, player.global_position.z).length()
			if chain_holding and center_dist < 0.45:
				pulled_to_center = true
				# Thử chém đánh thường ngay khi đang bị trói tại tâm để xác minh KHÔNG rướng tới
				if not lunge_tested and not lunging and player.state_machine.has_state(&"Attack"):
					lunging = true
					lunge_start_xz = Vector2(player.global_position.x, player.global_position.z)
					lunge_elapsed = 0.0
					Input.action_press(&"move_right")
					if player.has_weapon():
						player.state_machine.transition_to(&"Attack")
				if lunging:
					lunge_elapsed += dt
					if lunge_elapsed >= 0.28:
						var moved := Vector2(player.global_position.x, player.global_position.z).distance_to(lunge_start_xz)
						lunge_blocked = moved < 0.06
						lunge_tested = true
						lunging = false
						Input.action_release(&"move_right")

		# Sau khi dựng xong tường lửa nội vi: kiểm tra xích đã mở khóa + va chạm lông viền + tường lửa chặn không dmg + gió E thổi lông
		var fire_wall := grid_state.call(&"get_fire_wall") as Node
		if fire_wall != null and bool(fire_wall.call(&"is_active")):
			saw_wall_erected = true
			if st_name != &"ERECT_WALL" and not player.root_locked():
				released_after_wall = true

			if not tested_inner_wall and st_name == &"SINGLE_EDGE_BARRAGE":
				tested_inner_wall = true
				if lunging:
					Input.action_release(&"move_right")
					lunging = false
				# Thử đi xuyên tường lửa tại +X (~10.2m) với hurtbox mở (kiểm tra chặn đi & 0 dmg)
				p_hurt.set(&"_invincible_timer", 0.0)
				p_hurt.invulnerable = false
				var hp_wall_before := player.health.current_health
				player.global_position = Vector3(9.4, 0.32, 0.0)
				player.reset_physics_interpolation()
				Input.action_press(&"move_right")
				for _wf: int in 24:
					await get_tree().physics_frame
					sim_t += get_physics_process_delta_time()
				Input.action_release(&"move_right")
				var wall_blocked_x := player.global_position.x < 10.65
				var wall_zero_dmg := player.health.current_health == hp_wall_before
				var fw_vis_h := float(fire_wall.call(&"get_visual_height"))
				var fw_col_h := float(fire_wall.call(&"get_collider_height"))
				_check(wall_blocked_x and wall_zero_dmg,
					"TC3a: tường lửa bát giác (10.2m) chặn player (x=%.2f < 10.65) và gây 0 sát thương (%d == %d)" % [player.global_position.x, player.health.current_health, hp_wall_before])
				_check(fw_vis_h <= 1.8 and fw_col_h >= 3.2,
					"TC3c: tường lửa thấp gọn dễ nhìn (vis=%.2fm <= 1.8m) nhưng collider vẫn đủ cao chặn nhảy (col=%.2fm >= 3.2m)" % [fw_vis_h, fw_col_h])

				# Test va chạm lông đỏ ngoại vi ở 17.2m (gây dmg + hất về giữa phòng)
				var stuck_f := _find_feather_in_mode(feathers, 4) # PERIMETER_STUCK
				if stuck_f == null:
					stuck_f = _find_feather_in_mode(feathers, 8) # WALL_STUCK
				if stuck_f != null:
					tested_perimeter_touch = true
					p_hurt.set(&"_invincible_timer", 0.0)
					p_hurt.invulnerable = false
					var hp_f_before := player.health.current_health
					player.global_position = Vector3((stuck_f as Node3D).global_position.x, 0.32, (stuck_f as Node3D).global_position.z)
					player.reset_physics_interpolation()
					for _ff: int in 4:
						await get_tree().physics_frame
						sim_t += get_physics_process_delta_time()
					var inward_dir := -Vector3(player.global_position.x, 0.0, player.global_position.z).normalized()
					var knocked := player.wind_receiver != null and player.wind_receiver._push_velocity.dot(inward_dir) > 2.0
					_check(player.health.current_health < hp_f_before and knocked,
						"TC2c: chạm lông đỏ cắm rìa gây sát thương và hất ngược về giữa phòng")
				p_hurt.set_invincible(9999.0)
				player.global_position = Vector3(0.0, 0.32, 0.0)
				player.reset_physics_interpolation()

		# Kiểm tra gió E (on_blast) thổi bật lông đỏ đang bay
		if not tested_wind_deflect:
			var fly_f := _find_feather_in_mode(feathers, 7) # CROSS_FLY
			if fly_f != null:
				tested_wind_deflect = true
				var mask_ignores_wall := (int(fly_f.call(&"get_sweep_mask")) & 256) == 0 if fly_f.has_method(&"get_sweep_mask") else false
				fly_f.call(&"on_blast", Vector3.UP * 8.0 + Vector3.RIGHT * 14.0)
				var deflected_ok := int(fly_f.get(&"mode")) == 9 # DEFLECTED
				_check(mask_ignores_wall and deflected_ok,
					"TC3b+4c: lông đỏ bay xuyên tường lửa (ignores layer 9=%s) và bị gió E thổi bật đi (deflected=%s)" % [mask_ignores_wall, deflected_ok])

	Input.action_release(&"move_right")
	_check(player.health.current_health == hp_before_chain or tested_perimeter_touch, "TC1a: xích kéo về tâm gây 0 sát thương ban đầu")
	_check(saw_root_locked and pulled_to_center and dash_blocked and lunge_blocked,
		"TC1b: xích kéo về tâm (<0.95m=%s), khóa trói (%s), chặn dash (%s) & chặn rướng đòn đánh thường (%s)" % [pulled_to_center, saw_root_locked, dash_blocked, lunge_blocked])
	_check(saw_wall_erected and released_after_wall and not player.root_locked(),
		"TC1c: giữ trói tới khi dựng xong tường lửa rồi mới thả xích")
	var open_order_ok := (
		stage_seq.find(&"ASCEND_SLOW") == 0
		and stage_seq.find(&"SUMMON_OVERHEAD") > 0
		and stage_seq.find(&"COIL_X") > stage_seq.find(&"SUMMON_OVERHEAD")
		and stage_seq.find(&"BURST_SPREAD") > stage_seq.find(&"COIL_X")
		and stage_seq.find(&"SKY_LAUNCH") > stage_seq.find(&"BURST_SPREAD")
	)
	_check(open_order_ok and anim_on_enter == PyralonPhaseThreeRig.SLOW_ASCEND and not sky_before_burst,
		"TC1d: mở màn bay lên chậm (SLOW_ASCEND) -> triệu hồi -> gồng chữ X -> duỗi bung -> mới phóng lông (stages=%s)" % [str(stage_seq)])
	var hurt_radius_after := (hurt_shape.shape as CapsuleShape3D).radius if hurt_shape != null and hurt_shape.shape is CapsuleShape3D else 0.0
	_check(is_equal_approx(hurt_radius_before, hurt_radius_after),
		"TC4e: bán kính HurtboxComponent gốc của Player không bị biến đổi sau Đòn 2 (%.2f == %.2f)" % [hurt_radius_before, hurt_radius_after])
	_check(saw_materialize_zero and saw_materialize_full,
		"TC2a: lông đỏ trên đầu hiện dần từ dưới lên theo shader cháy (materialize_t 0 -> 1)")

	# Kiểm tra hình học 8 cạnh x 8 lông = 64 lông và độ thẳng hàng đối diện 100%
	var all_feathers: Array = grid_state.call(&"get_feathers")
	_check(all_feathers.size() == 64, "TC2b: đủ 64 lông đỏ cho 8 cạnh bát giác (8/cạnh) (thực tế: %d)" % all_feathers.size())
	var collinear_ok := _verify_opposite_collinearity(grid_state)
	_check(collinear_ok, "TC2d: 2 cạnh đối diện thẳng hàng 100%% (sai số < 0.02m) để tạo lưới cầu lông vuông góc")

	# Kiểm tra lịch sử bắn Pha 1 (8 cạnh mỗi 1.4s) & Pha 2 (4 đợt vuông góc 90°, không lặp cạnh liền kề)
	var single_hist: Array = grid_state.call(&"get_single_edge_history")
	var unique_single := {}
	for e: Variant in single_hist:
		unique_single[int(e)] = true
	_check(single_hist.size() == 8 and unique_single.size() == 8,
		"TC4a: Pha 1 bắn đủ 8 cạnh ngẫu nhiên không trùng (%s)" % [str(single_hist)])

	var grid_waves: Array = grid_state.call(&"get_grid_wave_history")
	var waves_ok := grid_waves.size() == 4
	var no_repeat_ok := true
	var prev_pair: Array[int] = []
	for w: Variant in grid_waves:
		var pair := w as Array
		if pair.size() != 2:
			waves_ok = false
			break
		var a := int(pair[0])
		var b := int(pair[1])
		# Trên bát giác đều, 2 cạnh cách nhau 2 bước (mod 8) là vuông góc đúng 90 độ
		var diff := posmod(b - a, 8)
		if diff != 2 and diff != 6:
			waves_ok = false
		if prev_pair.has(a) or prev_pair.has(b):
			no_repeat_ok = false
		prev_pair = [a, b]
	_check(waves_ok and no_repeat_ok,
		"TC5a: Pha 2 chạy đủ 4 đợt lưới 2 cạnh vuông góc 90° và không dùng lại cạnh của đợt liền trước (%s)" % [str(grid_waves)])
	_check(gate_locked_all_move, "TC5b: suốt Đòn 2 Pyralon khóa hướng mặt về cổng (+Z)")
	_check(boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"PyralonP3Kneel",
		"TC5c: kết thúc 4 đợt lưới chuyển sang PyralonP3Kneel (thực tế: %s)" % [boss.state_machine.current_state.name if boss.state_machine.current_state else &"none"])


func _tc4d_graze_forgiveness_and_wall_check() -> void:
	# Xác minh shader tường lửa dùng UV hợp lệ (không bị v_uv=0 làm tàng hình) và cơ chế "gọt hitbox" Đòn 2.
	var wall_shader := load("res://entities/bosses/fire/pyralon/phase_three/crimson_grid/pyralon_p3_fire_wall.gdshader") as Shader
	var shader_ok := wall_shader != null and wall_shader.code.contains("UV.") and not wall_shader.code.contains("v_uv")
	_check(shader_ok, "TC3d: shader tường lửa dùng UV trực tiếp (không còn bug v_uv=0 tàng hình)")

	var ctx := await _spawn_lab()
	var lab := ctx.get("root") as Node
	var boss := ctx.get("boss") as Pyralon
	var player := ctx.get("player") as Player
	if lab == null or boss == null or player == null:
		_check(false, "TC4d: nạp Lab để test gọt hitbox Đòn 2")
		return
	lab.call(&"_set_training", false)
	var p_hurt := player.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	var f := PyralonP3CrimsonFeather.new()
	boss.add_child(f)
	f.start_summon(boss, Vector3.ZERO, 0, 0, Vector3(12.0, 0.32, 0.0), Vector3.LEFT, Vector3(0.0, 4.0, 0.0), 0.3, boss.profile)

	# Đợt 1: Sượt ngang lệch 0.48m (tai/đuôi nằm ngoài bán kính lõi 0.34m) -> 0 sát thương
	p_hurt.set(&"_invincible_timer", 0.0)
	p_hurt.invulnerable = false
	player.global_position = Vector3(0.0, 0.32, 0.48)
	player.reset_physics_interpolation()
	var hp_graze_before := player.health.current_health
	f.snap_ready_for_wave(Vector3(6.0, 0.32, 0.0), Vector3.LEFT, 0)
	f.launch_cross(55.0, 12.0)
	for _i: int in 24:
		await get_tree().physics_frame
	var graze_safe := player.health.current_health == hp_graze_before

	# Đợt 2: Bay sát lõi lệch 0.14m (<= 0.34m) -> trúng đòn mất máu
	p_hurt.set(&"_invincible_timer", 0.0)
	p_hurt.invulnerable = false
	player.global_position = Vector3(0.0, 0.32, 0.14)
	player.reset_physics_interpolation()
	var hp_core_before := player.health.current_health
	f.snap_ready_for_wave(Vector3(6.0, 0.32, 0.0), Vector3.LEFT, 0)
	f.launch_cross(55.0, 12.0)
	for _j: int in 24:
		await get_tree().physics_frame
	var core_hit := player.health.current_health < hp_core_before
	f.queue_free()

	_check(graze_safe and core_hit,
		"TC4d: gọt hitbox Đòn 2 cho phép sượt tai/đuôi (0.48m -> 0 dmg=%s) và vẫn trúng lõi thân (0.14m -> hit=%s)" % [graze_safe, core_hit])


func _find_feather_in_mode(feathers: Array, target_mode: int) -> Object:
	for f: Variant in feathers:
		if is_instance_valid(f) and int(f.get(&"mode")) == target_mode:
			return f
	return null


func _verify_opposite_collinearity(grid_state: Node) -> bool:
	if not grid_state.has_method(&"get_edge_slot_position"):
		return false
	var count := 8
	for k: int in 4:
		var n_a := Vector3(cos(float(k) * PI * 0.25), 0.0, sin(float(k) * PI * 0.25))
		var t_a := Vector3(-n_a.z, 0.0, n_a.x)
		for i: int in count:
			var p_a := Vector3(grid_state.call(&"get_edge_slot_position", k, i))
			var p_b := Vector3(grid_state.call(&"get_edge_slot_position", k + 4, count - 1 - i))
			var proj_a := p_a.dot(t_a)
			var proj_b := p_b.dot(t_a)
			if absf(proj_a - proj_b) > 0.02:
				return false
	return true


func _tc6_menu_parity_and_reset() -> void:
	_check(Pyralon.MOVE_TITLES.has(&"p3_crimson_grid"), "TC6a: Pyralon.MOVE_TITLES đăng ký Đòn 2 p3_crimson_grid")
	# Kiểm tra Lab reset_combat
	var ctx := await _spawn_lab()
	var lab_boss := ctx.get("boss") as Pyralon
	var lab_player := ctx.get("player") as Player
	if lab_boss == null or lab_player == null:
		_check(false, "TC6_lab: nạp được Lab")
		return
	_check(lab_boss.p3_move_states.has(&"PyralonP3FeatherStorm") and lab_boss.p3_move_states.has(&"PyralonP3CrimsonGrid"),
		"TC6b: Pyralon.p3_move_states có đủ [FeatherStorm, CrimsonGrid]")

	lab_boss.play_move(&"p3_crimson_grid", lab_player)
	await _wait_time(0.55)
	lab_boss.reset_combat()
	await _wait_frames(3)
	var grid_lab := lab_boss.state_machine.get_node_or_null(^"PyralonP3CrimsonGrid")
	var fw_lab := grid_lab.call(&"get_fire_wall") as Node if grid_lab != null else null
	_check(not lab_player.root_locked() and (fw_lab == null or not bool(fw_lab.call(&"is_active"))),
		"TC6c: Lab reset_combat() mở khóa player và tắt tường lửa/lông đỏ sạch sẽ")

	# Kiểm tra pyralon_arena.tscn chính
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
	_check(main_boss != null and main_boss.state_machine.has_state(&"PyralonP3CrimsonGrid"),
		"TC6d: pyralon_arena.tscn chính có Pyralon mang sẵn state PyralonP3CrimsonGrid")
	if main_boss != null and main_player != null:
		main_boss.play_move(&"p3_crimson_grid", main_player)
		await _wait_time(0.45)
		_check(main_boss.state_machine.current_state != null and main_boss.state_machine.current_state.name == &"PyralonP3CrimsonGrid",
			"TC6e: Menu O kích hoạt được Đòn 2 trực tiếp trên pyralon_arena.tscn chính")
		main_boss.reset_combat()
		await _wait_frames(2)
		_check(not main_player.root_locked(), "TC6f: reset_combat trên pyralon_arena.tscn chính mở trói sạch sẽ")


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _wait_time(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
