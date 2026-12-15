extends Node
## Unit test cho Voi Chiến Phase 2 — Đợt 3:
## Thiết kế lại chiêu vụt vòi 2 lần ra 2 sóng dung nham vàng-cam lớn dần & bay nhanh hơn, chỉnh được trong .tres.

const ELEPHANT_SCENE := "res://entities/bosses/fire/war_elephant.tscn"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const LAVA_P1_PATH := "res://resources/enemies/war_elephant/lava_phase_1.tres"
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

	await _tc1_wave_resources_and_extremes()
	await _tc2_p1_vs_p2_sweep_launch_and_escalation()
	await _tc3_player_hit_speed_high_velocity_and_angle_miss()
	await _tc4_fast_wave_triggers_pools_and_trails()
	await _tc5_cancel_mid_sweep_and_clear_cleanup()
	await _tc6_sweep_between_wave_delay()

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


func _sweep_skill(elephant: WarElephant) -> ElephantSkill:
	for entry: EnemySkillData in elephant.wildlife.skills:
		var skill := entry as ElephantSkill
		if skill != null and skill.kind == ElephantSkill.Kind.SWEEP:
			return skill
	return null


func _tc1_wave_resources_and_extremes() -> void:
	var p1 := ResourceLoader.load(LAVA_P1_PATH)
	var p2 := ResourceLoader.load(LAVA_P2_PATH)
	_check(p1 != null and p2 != null, "TC1: tồn tại lava_phase_1.tres và lava_phase_2.tres")
	if p1 == null or p2 == null:
		return

	var has_new_fields := p2.get(&"wave_acceleration") != null \
		and p2.get(&"wave_second_speed_mult") != null \
		and p2.get(&"wave_second_angle_mult") != null \
		and p2.get(&"wave_growth_scale") != null \
		and p2.get(&"wave_sweep_windup_mult") != null \
		and p2.get(&"wave_start_radius") != null \
		and p2.get(&"wave_damage") != null
	_check(has_new_fields, "TC1: ElephantLavaStyleData có đầy đủ thông số tinh chỉnh sóng trong .tres")
	if not has_new_fields:
		return

	_check(float(p2.get(&"wave_speed")) > float(p1.get(&"wave_speed")) \
		and float(p2.get(&"wave_range")) > float(p1.get(&"wave_range")) \
		and float(p2.get(&"wave_width")) > float(p1.get(&"wave_width")) \
		and float(p2.get(&"wave_half_angle_degrees")) > float(p1.get(&"wave_half_angle_degrees")) \
		and float(p2.get(&"wave_height_scale")) > float(p1.get(&"wave_height_scale")),
		"TC1: sóng Phase 2 nhanh, xa, rộng và cao hơn Phase 1")
	_check(float(p2.get(&"wave_acceleration")) > 0.0 \
		and float(p2.get(&"wave_second_speed_mult")) > 1.0 \
		and float(p2.get(&"wave_growth_scale")) > 1.0,
		"TC1: sóng Phase 2 có gia tốc, tia 2 nhanh hơn và lớn dần theo tầm bay")

	# Giá trị biên cực đoan
	var extreme: Resource = p2.duplicate()
	extreme.set(&"wave_speed", 32.0)
	extreme.set(&"wave_acceleration", 15.0)
	extreme.set(&"wave_range", 28.0)
	extreme.set(&"wave_half_angle_degrees", 80.0)
	extreme.set(&"wave_growth_scale", 2.4)
	_check(is_equal_approx(float(extreme.get(&"wave_speed")), 32.0) \
		and is_equal_approx(float(extreme.get(&"wave_acceleration")), 15.0) \
		and is_equal_approx(float(extreme.get(&"wave_half_angle_degrees")), 80.0),
		"TC1: cho phép cấu hình thông số sóng cực đoan")


func _tc2_p1_vs_p2_sweep_launch_and_escalation() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _sweep_skill(elephant)
	_check(skill != null and elephant.has_signal(&"wave_launched") and elephant.lava.has_method(&"get_active_wave_count"),
		"TC2: có skill SWEEP, signal wave_launched và API get_active_wave_count")
	if skill == null or not elephant.has_signal(&"wave_launched") or not elephant.lava.has_method(&"get_active_wave_count"):
		elephant.queue_free()
		await _frames(2)
		return

	# Phase 1: bắn 2 sóng ở tốc độ Phase 1
	elephant.set_phase_two_instant(false)
	var p1_waves: Array = []
	var cb1 := func(idx: int, spd: float, rng: float, ang: float) -> void:
		p1_waves.append([idx, spd, rng, ang])
	elephant.connect(&"wave_launched", cb1)
	elephant.begin_skill(skill)
	var t := 0.0
	while t < 5.0 and elephant.state_machine.current_state.name == &"SkillAttack":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	elephant.disconnect(&"wave_launched", cb1)
	_check(p1_waves.size() == 2, "TC2: Phase 1 bắn đủ 2 sóng (thực tế: %d)" % p1_waves.size())

	# Phase 2: bắn 2 sóng, sóng 2 nhanh & rộng hơn sóng 1, cả hai đều nhanh hơn Phase 1
	elephant.set_phase_two_instant(true)
	var p2_waves: Array = []
	var cb2 := func(idx: int, spd: float, rng: float, ang: float) -> void:
		p2_waves.append([idx, spd, rng, ang])
	elephant.connect(&"wave_launched", cb2)
	elephant.begin_skill(skill)
	t = 0.0
	while t < 5.0 and elephant.state_machine.current_state.name == &"SkillAttack":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	elephant.disconnect(&"wave_launched", cb2)
	_check(p2_waves.size() == 2, "TC2: Phase 2 bắn đủ 2 sóng (thực tế: %d)" % p2_waves.size())
	if p1_waves.size() == 2 and p2_waves.size() == 2:
		_check(p2_waves[0][0] == 0 and p2_waves[1][0] == 1, "TC2: index sóng tuần tự 0 rồi 1")
		_check(float(p2_waves[1][1]) > float(p2_waves[0][1]) and float(p2_waves[0][1]) > float(p1_waves[0][1]),
			"TC2: tốc độ sóng tăng vọt (P1=%.1f < P2_w0=%.1f < P2_w1=%.1f)" % [float(p1_waves[0][1]), float(p2_waves[0][1]), float(p2_waves[1][1])])
		_check(float(p2_waves[1][3]) > float(p2_waves[0][3]),
			"TC2: góc quét sóng 2 rộng hơn sóng 1 (%.1f > %.1f)" % [float(p2_waves[1][3]), float(p2_waves[0][3])])

	elephant.queue_free()
	await _frames(2)


func _tc3_player_hit_speed_high_velocity_and_angle_miss() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	if not elephant.lava.has_method(&"get_active_wave_count"):
		_check(false, "TC3: thiếu get_active_wave_count")
		elephant.queue_free()
		await _frames(2)
		return
	elephant.set_dormant(true)
	elephant.target = null

	var player := _spawn_player(Vector3(0.0, 0.05, 10.0))
	await _frames(3)
	elephant.lava.set_target(player)

	# 1. Đo thời gian sóng Phase 1 chạm tới 10.0 m
	elephant.set_phase_two_instant(false)
	var t_p1 := await _measure_wave_hit_time(elephant, player, Vector3.BACK, 0)
	_check(t_p1 > 0.0, "TC3: sóng Phase 1 đánh trúng player ở 10.0 m (t=%.2fs)" % t_p1)

	# Chờ hết i-frame 0.5s của player
	await _wait_physics(0.75)

	# 2. Đo thời gian sóng Phase 2 chạm tới 10.0 m (phải nhanh hơn 45%+ so với P1)
	elephant.lava.clear()
	elephant.set_phase_two_instant(true)
	var t_p2 := await _measure_wave_hit_time(elephant, player, Vector3.BACK, 0)
	_check(t_p2 > 0.0 and t_p2 < t_p1 * 0.55,
		"TC3: sóng Phase 2 bay tới 10.0m nhanh hơn nhiều so với P1 (t_p2=%.2fs < 55%% t_p1=%.2fs)" % [t_p2, t_p1])

	await _wait_physics(0.75)

	# 3. Kiểm tra tốc độ cực cao 24.0 m/s không bị xuyên (no tunneling)
	elephant.lava.clear()
	var fast_style: Resource = ResourceLoader.load(LAVA_P2_PATH).duplicate()
	fast_style.set(&"wave_speed", 24.0)
	fast_style.set(&"wave_acceleration", 10.0)
	elephant.lava.set(&"phase_two_style", fast_style)
	elephant.set_phase_two_instant(true)
	var t_fast := await _measure_wave_hit_time(elephant, player, Vector3.BACK, 0)
	_check(t_fast > 0.0 and t_fast < 0.65,
		"TC3: sóng siêu nhanh (24 m/s + gia tốc) vẫn bắt dính va chạm player (t=%.2fs)" % t_fast)

	await _wait_physics(0.75)

	# 4. Player lệch góc 75° ngoài cánh cung (half_angle ~54°) -> hụt hoàn toàn
	elephant.lava.clear()
	var t_miss := await _measure_wave_hit_time(elephant, player, Vector3.BACK.rotated(Vector3.UP, deg_to_rad(75.0)), 0)
	_check(t_miss < 0.0, "TC3: player đứng lệch góc 75° ngoài cung sóng -> không bị trúng")

	elephant.lava.set_target(null)
	elephant.forget_target()
	player.queue_free()
	elephant.queue_free()
	await _frames(3)


func _measure_wave_hit_time(elephant: WarElephant, player: Player, heading: Vector3, wave_idx: int) -> float:
	player.health.heal_full()
	var hit_at := [-1.0]
	var elapsed := [0.0]
	var dmg_cb := func(_amt: int) -> void:
		if hit_at[0] < 0.0:
			hit_at[0] = elapsed[0]
	player.health.damaged.connect(dmg_cb)
	elephant.lava.call(&"send_wave", Vector3(0.0, 0.0, 0.0), heading.normalized(), wave_idx)
	while elapsed[0] < 3.5 and int(elephant.lava.call(&"get_active_wave_count")) > 0 and hit_at[0] < 0.0:
		await get_tree().physics_frame
		elapsed[0] += get_physics_process_delta_time()
	if hit_at[0] < 0.0:
		await _frames(2)
	player.health.damaged.disconnect(dmg_cb)
	return hit_at[0]


func _tc4_fast_wave_triggers_pools_and_trails() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var style: Resource = ResourceLoader.load(LAVA_P2_PATH).duplicate()
	style.set(&"auto_erupt_interval", 0.0)
	style.set(&"eruption_count", 5)
	style.set(&"trail_can_erupt", true)
	elephant.lava.set(&"phase_two_style", style)
	elephant.set_phase_two_instant(true)

	elephant.lava.spawn_rain_pool(Vector3(0.0, 0.0, 6.0))
	elephant.lava.leave_trail(Vector3(1.5, 0.0, 10.0))
	var before := elephant.lava.get_total_drops_spawned()
	elephant.lava.send_wave(Vector3.ZERO, Vector3.BACK)
	await _wait_physics(1.35)
	var after := elephant.lava.get_total_drops_spawned()
	_check(after - before == 10,
		"TC4: sóng nhanh P2 quét qua vũng + vệt kích hoạt bắn đủ 5+5=10 tia (thực tế: %d)" % (after - before))
	elephant.queue_free()
	await _frames(2)


func _tc5_cancel_mid_sweep_and_clear_cleanup() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _sweep_skill(elephant)
	if skill == null or not elephant.lava.has_method(&"get_active_wave_count"):
		_check(false, "TC5: thiếu thành phần SWEEP")
		elephant.queue_free()
		await _frames(2)
		return
	elephant.set_phase_two_instant(true)
	elephant.begin_skill(skill)
	await _wait_physics(0.75)
	elephant.state_machine.transition_to(&"Idle")
	elephant.lava.clear()
	await _frames(2)
	var active_count := int(elephant.lava.call(&"get_active_wave_count"))
	_check(active_count == 0 and elephant.state_machine.current_state.name == &"Idle",
		"TC5: hủy giữa chừng và clear() thu hồi toàn bộ sóng sạch sẽ")
	elephant.queue_free()
	await _frames(2)


func _tc6_sweep_between_wave_delay() -> void:
	var p1 := ResourceLoader.load(LAVA_P1_PATH)
	var p2 := ResourceLoader.load(LAVA_P2_PATH)
	var has_delay_field := p1 != null and p2 != null and p2.get(&"wave_between_delay") != null and p1.get(&"wave_between_delay") != null
	_check(has_delay_field, "TC6: ElephantLavaStyleData có thông số wave_between_delay")
	if not has_delay_field:
		return

	_check(is_zero_approx(float(p1.get(&"wave_between_delay"))) and float(p2.get(&"wave_between_delay")) >= 0.35,
		"TC6: Phase 1 delay = 0.0s, Phase 2 delay >= 0.35s (thực tế: %.2fs)" % float(p2.get(&"wave_between_delay")))

	var elephant := _spawn_elephant()
	await _frames(3)
	var skill := _sweep_skill(elephant)
	if skill == null:
		_check(false, "TC6: thiếu skill SWEEP")
		elephant.queue_free()
		await _frames(2)
		return

	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 9.0)
	_arena.add_child(target)
	elephant.target = target

	# 1. Đo thời gian giữa 2 sóng khi delay = 0.0s
	var zero_style: Resource = p2.duplicate()
	zero_style.set(&"wave_between_delay", 0.0)
	elephant.lava.set(&"phase_two_style", zero_style)
	elephant.set_phase_two_instant(true)
	var dt_zero := await _measure_sweep_wave_gap(elephant, skill)

	# 2. Đo thời gian giữa 2 sóng với cấu hình mặc định trong lava_phase_2.tres
	var default_delay := float(p2.get(&"wave_between_delay"))
	elephant.lava.set(&"phase_two_style", p2)
	elephant.set_phase_two_instant(true)
	var dt_default := await _measure_sweep_wave_gap(elephant, skill)
	_check(dt_zero > 0.0 and dt_default >= dt_zero + default_delay - 0.12,
		"TC6: khoảng cách 2 sóng tăng đúng theo wave_between_delay (zero=%.2fs, default=%.2fs)" % [dt_zero, dt_default])

	# 3. Kiểm tra giá trị delay lớn hơn (1.2s)
	var slow_style: Resource = p2.duplicate()
	slow_style.set(&"wave_between_delay", 1.2)
	elephant.lava.set(&"phase_two_style", slow_style)
	elephant.set_phase_two_instant(true)
	var dt_slow := await _measure_sweep_wave_gap(elephant, skill)
	_check(dt_slow >= dt_zero + 1.05,
		"TC6: hỗ trợ chỉnh wave_between_delay dài hơn (1.2s -> %.2fs)" % dt_slow)

	# 4. Ngắt giữa lúc đang dừng delay giữa 2 sóng phải thoát sạch về Idle
	var w1_seen := [false]
	var on_w1 := func(idx: int, _s: float, _r: float, _a: float) -> void:
		if idx == 0:
			w1_seen[0] = true
	elephant.connect(&"wave_launched", on_w1)
	elephant.begin_skill(skill)
	var wait_t := 0.0
	while wait_t < 3.0 and not w1_seen[0]:
		await get_tree().physics_frame
		wait_t += get_physics_process_delta_time()
	elephant.disconnect(&"wave_launched", on_w1)
	await _wait_physics(0.25)
	elephant.target = null
	elephant.state_machine.transition_to(&"Idle")
	await _frames(2)
	_check(w1_seen[0] and elephant.state_machine.current_state.name == &"Idle",
		"TC6: hủy chiêu giữa lúc chờ delay giữa 2 sóng trở về Idle sạch sẽ")

	elephant.target = null
	target.queue_free()
	elephant.queue_free()
	await _frames(2)


func _measure_sweep_wave_gap(elephant: WarElephant, skill: ElephantSkill) -> float:
	var times: Array[float] = []
	var elapsed := [0.0]
	var cb := func(_idx: int, _spd: float, _rng: float, _ang: float) -> void:
		times.append(elapsed[0])
	elephant.connect(&"wave_launched", cb)
	elephant.begin_skill(skill)
	while elapsed[0] < 6.0 and elephant.state_machine.current_state.name == &"SkillAttack":
		await get_tree().physics_frame
		elapsed[0] += get_physics_process_delta_time()
	elephant.disconnect(&"wave_launched", cb)
	if times.size() < 2:
		return -1.0
	return times[1] - times[0]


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
