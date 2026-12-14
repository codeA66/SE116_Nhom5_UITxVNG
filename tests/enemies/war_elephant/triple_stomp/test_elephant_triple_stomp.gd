extends Node
## Unit test cho Voi Chiến Phase 2 — Đợt 2:
## Chiêu giẫm 3 lần liên hoàn (nhịp 1 thường -> nhịp 2 chuẩn bị nhanh giậm nhanh ->
## nhịp 3 giơ chân chậm giậm cực mạnh phạm vi gần hết phòng và chỉ nhịp 3 kích hoạt vũng/vệt).

const ELEPHANT_SCENE := "res://entities/bosses/fire/war_elephant.tscn"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const TRIPLE_STOMP_RES := "res://resources/enemies/war_elephant/triple_stomp_phase_2.tres"
const LAVA_P2_PATH := "res://resources/enemies/war_elephant/lava_phase_2.tres"

var _fails: int = 0
var _arena: Node3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(90.0, true, true).timeout.connect(func() -> void:
		print("FAIL timeout")
		print("RESULT fails=TIMEOUT")
		get_tree().quit(2))

	_setup_ground()
	await _frames(3)

	await _tc1_triple_stomp_resource_and_extremes()
	await _tc2_p1_vs_p2_routing_and_tempo()
	await _tc3_expanding_hitbox_radii_against_player()
	await _tc4_only_third_stomp_triggers_pools_and_trails()
	await _tc5_cancel_mid_combo_cleans_up()

	if is_instance_valid(_arena):
		_arena.queue_free()
		await _frames(2)

	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _setup_ground() -> void:
	_arena = Node3D.new()
	add_child(_arena)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(44.0, 1.0, 44.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	_arena.add_child(body)


func _spawn_elephant(pos: Vector3 = Vector3.ZERO) -> WarElephant:
	var packed := load(ELEPHANT_SCENE) as PackedScene
	var elephant := packed.instantiate() as WarElephant
	elephant.auto_introduction = false
	elephant.position = pos
	_arena.add_child(elephant)
	return elephant


func _spawn_player(pos: Vector3) -> Player:
	var packed := load(PLAYER_SCENE) as PackedScene
	var player := packed.instantiate() as Player
	player.position = pos
	_arena.add_child(player)
	return player


func _stomp_skill(elephant: WarElephant) -> ElephantSkill:
	for entry: EnemySkillData in elephant.wildlife.skills:
		var skill := entry as ElephantSkill
		if skill != null and skill.kind == ElephantSkill.Kind.STOMP:
			return skill
	return null


func _tc1_triple_stomp_resource_and_extremes() -> void:
	var res := ResourceLoader.load(TRIPLE_STOMP_RES)
	_check(res != null, "TC1: tồn tại triple_stomp_phase_2.tres")
	if res == null:
		return
	var r1 := float(res.get(&"stomp_1_radius"))
	var r2 := float(res.get(&"stomp_2_radius"))
	var r3 := float(res.get(&"stomp_3_radius"))
	var raise1 := float(res.get(&"stomp_1_raise_speed"))
	var raise2 := float(res.get(&"stomp_2_raise_speed"))
	var raise3 := float(res.get(&"stomp_3_raise_speed"))
	var slam1 := float(res.get(&"stomp_1_slam_speed"))
	var slam3 := float(res.get(&"stomp_3_slam_speed"))
	_check(r1 < r2 and r2 < r3 and r3 >= 11.5,
		"TC1: bán kính tăng dần và lần 3 gần hết phòng (%.1f < %.1f < %.1f)" % [r1, r2, r3])
	_check(raise2 > raise1 and raise1 > raise3 and slam3 > slam1,
		"TC1: nhịp 2 chuẩn bị nhanh nhất, nhịp 3 giơ chậm nhất nhưng giậm nhanh hơn nhịp 1")
	_check(bool(res.get(&"stomp_1_trigger_pools")) == false \
		and bool(res.get(&"stomp_2_trigger_pools")) == false \
		and bool(res.get(&"stomp_3_trigger_pools")) == true,
		"TC1: chỉ lần giẫm thứ 3 kích hoạt toàn bộ vũng dung nham")

	# Kiểm giá trị biên cực đoan qua bản sao resource
	var extreme: Resource = res.duplicate()
	extreme.set(&"stomp_1_radius", 1.5)
	extreme.set(&"stomp_3_radius", 20.0)
	extreme.set(&"stomp_3_raise_speed", 0.2)
	extreme.set(&"stomp_3_slam_speed", 4.0)
	_check(is_equal_approx(float(extreme.get(&"stomp_1_radius")), 1.5) \
		and is_equal_approx(float(extreme.get(&"stomp_3_radius")), 20.0) \
		and is_equal_approx(float(extreme.get(&"stomp_3_raise_speed")), 0.2) \
		and is_equal_approx(float(extreme.get(&"stomp_3_slam_speed")), 4.0),
		"TC1: cho phép cấu hình thông số cực đoan không lỗi")


func _tc2_p1_vs_p2_routing_and_tempo() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _stomp_skill(elephant)
	_check(skill != null and elephant.has_signal(&"stomp_impacted") and elephant.state_machine.has_state(&"ElephantTripleStomp"),
		"TC2: có skill STOMP, signal stomp_impacted và state ElephantTripleStomp")
	if skill == null or not elephant.has_signal(&"stomp_impacted") or not elephant.state_machine.has_state(&"ElephantTripleStomp"):
		elephant.queue_free()
		await _frames(2)
		return

	# Phase 1: giữ nguyên SkillAttack (1 nhịp giẫm)
	elephant.set_phase_two_instant(false)
	var p1_events: Array = []
	var cb := func(idx: int, radius: float, trig: bool) -> void:
		p1_events.append([idx, radius, trig])
	elephant.connect(&"stomp_impacted", cb)
	elephant.begin_skill(skill)
	_check(elephant.state_machine.current_state != null and elephant.state_machine.current_state.name == &"SkillAttack",
		"TC2: Phase 1 giữ nguyên state SkillAttack")
	var wait_p1 := 0.0
	while wait_p1 < 4.0 and elephant.state_machine.current_state.name == &"SkillAttack":
		await get_tree().physics_frame
		wait_p1 += get_physics_process_delta_time()
	elephant.disconnect(&"stomp_impacted", cb)
	_check(p1_events.size() == 1, "TC2: Phase 1 chỉ giẫm 1 lần (thực tế: %d)" % p1_events.size())

	# Phase 2: vào ElephantTripleStomp (3 nhịp liên hoàn)
	elephant.set_phase_two_instant(true)
	var p2_steps: Array[int] = []
	var p2_radii: Array[float] = []
	var p2_times: Array[float] = []
	var finished_ok := [false]
	var t_elapsed := [0.0]
	var cb2 := func(idx: int, radius: float, _trig: bool) -> void:
		p2_steps.append(idx)
		p2_radii.append(radius)
		p2_times.append(t_elapsed[0])
	var fin_cb := func(_sk: EnemySkillData, completed: bool) -> void:
		if completed:
			finished_ok[0] = true
	elephant.connect(&"stomp_impacted", cb2)
	elephant.skill_finished.connect(fin_cb, CONNECT_ONE_SHOT)

	elephant.begin_skill(skill)
	_check(elephant.state_machine.current_state != null and elephant.state_machine.current_state.name == &"ElephantTripleStomp",
		"TC2: Phase 2 chuyển sang state ElephantTripleStomp")

	while t_elapsed[0] < 10.0 and not finished_ok[0]:
		await get_tree().physics_frame
		t_elapsed[0] += get_physics_process_delta_time()

	elephant.disconnect(&"stomp_impacted", cb2)
	_check(finished_ok[0], "TC2: combo giẫm 3 nhịp hoàn tất và phát skill_finished(true)")
	_check(p2_steps == [0, 1, 2], "TC2: phát đúng 3 nhịp step_index = [0, 1, 2] (thực tế: %s)" % [p2_steps])
	if p2_radii.size() == 3 and p2_times.size() == 3:
		_check(p2_radii[0] < p2_radii[1] and p2_radii[1] < p2_radii[2],
			"TC2: bán kính tăng dần qua 3 lần giẫm (%.1f < %.1f < %.1f)" % [p2_radii[0], p2_radii[1], p2_radii[2]])
		var dt1: float = p2_times[0]
		var dt2: float = p2_times[1] - p2_times[0]
		var dt3: float = p2_times[2] - p2_times[1]
		_check(dt2 < dt1 and dt3 > dt1,
			"TC2: nhịp 2 nhanh hơn nhịp 1, nhịp 3 chuẩn bị chậm hơn nhịp 1 (dt1=%.2fs, dt2=%.2fs, dt3=%.2fs)" % [dt1, dt2, dt3])

	elephant.queue_free()
	await _frames(2)


func _tc3_expanding_hitbox_radii_against_player() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _stomp_skill(elephant)
	if skill == null or not elephant.has_signal(&"stomp_impacted") or not elephant.state_machine.has_state(&"ElephantTripleStomp"):
		_check(false, "TC3: thiếu thành phần ElephantTripleStomp")
		elephant.queue_free()
		await _frames(2)
		return
	elephant.set_phase_two_instant(true)
	elephant.set_dormant(true)
	elephant.target = null

	# 1. Giữ voi đứng yên ở tâm (0,0,0) để đo chính xác bán kính va chạm ở các cự ly cố định
	# Cự ly 6.8 m: hụt lần 1 (5.2 m), trúng lần 2 (8.4 m)
	var player := _spawn_player(Vector3(6.8, 0.05, 0.0))
	await _frames(3)
	var hp_hits := await _measure_hits_per_step(elephant, skill, player)
	_check(hp_hits == [0, 1, 0] or hp_hits == [0, 1, 1],
		"TC3: ở cự ly 6.8m -> hụt lần 1, trúng lần 2 (hits=%s)" % [hp_hits])
	elephant.forget_target()
	player.queue_free()
	await _frames(3)

	# 2. Cự ly 10.8 m: hụt lần 1 & 2, trúng lần 3 (12.8 m)
	player = _spawn_player(Vector3(10.8, 0.05, 0.0))
	await _frames(3)
	hp_hits = await _measure_hits_per_step(elephant, skill, player)
	_check(hp_hits == [0, 0, 1],
		"TC3: ở cự ly 10.8m -> hụt lần 1 & 2, trúng lần 3 (hits=%s)" % [hp_hits])
	elephant.forget_target()
	player.queue_free()
	await _frames(3)

	# 3. Cự ly 13.6 m: hụt cả 3 lần
	player = _spawn_player(Vector3(13.6, 0.05, 0.0))
	await _frames(3)
	hp_hits = await _measure_hits_per_step(elephant, skill, player)
	_check(hp_hits == [0, 0, 0],
		"TC3: ở cự ly 13.6m (ngoài vùng lần 3) -> hụt cả 3 lần (hits=%s)" % [hp_hits])
	elephant.forget_target()
	player.queue_free()
	elephant.queue_free()
	await _frames(3)


func _measure_hits_per_step(elephant: WarElephant, skill: ElephantSkill, player: Player) -> Array[int]:
	player.health.heal_full()
	var results: Array[int] = [0, 0, 0]
	var active_step := [0]
	var step_cb := func(idx: int, _r: float, _t: bool) -> void:
		active_step[0] = idx
	var dmg_cb := func(_amount: int) -> void:
		var idx: int = active_step[0]
		if idx >= 0 and idx < 3:
			results[idx] = 1
	elephant.connect(&"stomp_impacted", step_cb)
	player.health.damaged.connect(dmg_cb)
	elephant.begin_skill(skill)

	var elapsed := 0.0
	while elapsed < 10.0 and elephant.state_machine.current_state.name == &"ElephantTripleStomp":
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	await _frames(3)
	elephant.disconnect(&"stomp_impacted", step_cb)
	player.health.damaged.disconnect(dmg_cb)
	return results


func _tc4_only_third_stomp_triggers_pools_and_trails() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _stomp_skill(elephant)
	if skill == null or not elephant.has_signal(&"stomp_impacted") or not elephant.state_machine.has_state(&"ElephantTripleStomp"):
		_check(false, "TC4: thiếu thành phần ElephantTripleStomp")
		elephant.queue_free()
		await _frames(2)
		return

	# Tắt auto-erupt để đo chính xác tác động kích hoạt của 3 nhịp giẫm
	var style: Resource = ResourceLoader.load(LAVA_P2_PATH).duplicate()
	style.set(&"auto_erupt_interval", 0.0)
	style.set(&"eruption_count", 5)
	style.set(&"trail_can_erupt", true)
	elephant.lava.set(&"phase_two_style", style)
	elephant.set_phase_two_instant(true)
	elephant.lava.spawn_rain_pool(Vector3(3.0, 0.0, 2.0))
	elephant.lava.leave_trail(Vector3(-3.0, 0.0, -2.0))

	var drop_counts := [-1, -1, -1]
	var current_step := [-1]
	var step_cb := func(idx: int, _r: float, _t: bool) -> void: current_step[0] = idx
	elephant.connect(&"stomp_impacted", step_cb)
	elephant.begin_skill(skill)

	var elapsed := 0.0
	var checked := -1
	while elapsed < 10.0 and elephant.state_machine.current_state.name == &"ElephantTripleStomp":
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if current_step[0] != checked:
			checked = current_step[0]
			await _wait_physics(0.60)
			elapsed += 0.60
			drop_counts[checked] = elephant.lava.get_total_drops_spawned()

	elephant.disconnect(&"stomp_impacted", step_cb)
	_check(drop_counts[0] == 0 and drop_counts[1] == 0 and drop_counts[2] == 10,
		"TC4: chỉ nhịp 3 kích hoạt cả vũng lẫn vệt bắn 5+5=10 tia (counts=%s)" % [drop_counts])
	elephant.queue_free()
	await _frames(2)


func _tc5_cancel_mid_combo_cleans_up() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _stomp_skill(elephant)
	if skill == null or not elephant.has_signal(&"stomp_impacted") or not elephant.state_machine.has_state(&"ElephantTripleStomp"):
		_check(false, "TC5: thiếu thành phần ElephantTripleStomp")
		elephant.queue_free()
		await _frames(2)
		return
	elephant.set_phase_two_instant(true)
	var saw_step_1 := [false]
	var cb := func(idx: int, _r: float, _t: bool) -> void:
		if idx == 1:
			saw_step_1[0] = true
	elephant.connect(&"stomp_impacted", cb)
	elephant.begin_skill(skill)

	var elapsed := 0.0
	while elapsed < 6.0 and not saw_step_1[0]:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	elephant.disconnect(&"stomp_impacted", cb)

	# Hủy ngang ngay sau nhịp 2 -> phải dừng sạch hitbox và VFX cảnh báo
	elephant.state_machine.transition_to(&"Idle")
	await _frames(2)
	var hitbox_active := bool(elephant.lava.call(&"is_stomp_hitbox_active")) if elephant.lava.has_method(&"is_stomp_hitbox_active") else true
	_check(saw_step_1[0] and not hitbox_active and elephant.state_machine.current_state.name == &"Idle",
		"TC5: hủy giữa chừng tắt hitbox và trở về Idle sạch sẽ")
	elephant.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _wait_physics(seconds: float) -> void:
	var steps := ceili(seconds / get_physics_process_delta_time())
	await _frames(steps)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
