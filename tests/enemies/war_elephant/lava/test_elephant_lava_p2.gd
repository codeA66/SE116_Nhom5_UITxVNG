extends Node
## Unit test cho Voi Chiến Phase 2 — Đợt 1:
## Dung nham vàng-cam nóng chảy, tách .tres P1/P2 (làm chậm, tích tụ đốt, số tia, tự phun 3s),
## fallback âm thanh P2 -> P1, và tự chuyển Phase 2 khi cạn máu Phase 1.

const ELEPHANT_SCENE := "res://entities/bosses/fire/war_elephant.tscn"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const LAVA_P1_PATH := "res://resources/enemies/war_elephant/lava_phase_1.tres"
const LAVA_P2_PATH := "res://resources/enemies/war_elephant/lava_phase_2.tres"
const P2_SFX_PATH := "res://resources/enemies/war_elephant/war_elephant_p2_sfx.tres"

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

	await _tc1_separate_resources_and_extremes()
	await _tc2_five_jets_and_3s_auto_eruption()
	await _tc3_player_slow_and_burn_interval()
	await _tc4_phase_two_sfx_fallback()
	await _tc5_auto_phase_two_transition_and_true_death()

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


func _spawn_elephant() -> WarElephant:
	var packed := load(ELEPHANT_SCENE) as PackedScene
	var elephant := packed.instantiate() as WarElephant
	elephant.auto_introduction = false
	elephant.position = Vector3(0.0, 0.0, -6.0)
	_arena.add_child(elephant)
	return elephant


func _spawn_player() -> Player:
	var packed := load(PLAYER_SCENE) as PackedScene
	var player := packed.instantiate() as Player
	player.position = Vector3(0.0, 0.05, 6.0)
	_arena.add_child(player)
	return player


func _tc1_separate_resources_and_extremes() -> void:
	var p1_res := ResourceLoader.load(LAVA_P1_PATH)
	var p2_res := ResourceLoader.load(LAVA_P2_PATH)
	_check(p1_res != null and p1_res.get_class() == "Resource" and p1_res.get(&"eruption_count") == 3,
		"TC1: lava_phase_1.tres tồn tại với eruption_count = 3")
	_check(p2_res != null and p2_res.get(&"eruption_count") == 5,
		"TC1: lava_phase_2.tres tồn tại với eruption_count = 5")
	if p1_res == null or p2_res == null:
		return
	_check(is_zero_approx(float(p1_res.get(&"auto_erupt_interval"))) and bool(p1_res.get(&"trail_can_erupt")) == false,
		"TC1: P1 không tự phun (0s) và trail không phun")
	_check(is_equal_approx(float(p2_res.get(&"auto_erupt_interval")), 3.0) and bool(p2_res.get(&"trail_can_erupt")) == true,
		"TC1: P2 tự phun mỗi 3.0s và trail có phun")
	_check(float(p1_res.get(&"molten_mode")) <= 0.1 and float(p2_res.get(&"molten_mode")) >= 0.9,
		"TC1: P2 bật molten_mode vàng-cam, P1 giữ basalt")
	_check(not is_equal_approx(float(p1_res.get(&"ground_slow")), float(p2_res.get(&"ground_slow"))) \
		and not is_equal_approx(float(p1_res.get(&"burn_interval")), float(p2_res.get(&"burn_interval"))),
		"TC1: P1 và P2 có thông số ground_slow và burn_interval tách biệt trong .tres")

	var elephant := _spawn_elephant()
	await _frames(3)
	_check(elephant.has_method(&"set_phase_two_instant") and elephant.lava.has_method(&"get_active_style"),
		"TC1: WarElephant có set_phase_two_instant và ElephantLava có get_active_style")
	if elephant.has_method(&"set_phase_two_instant"):
		elephant.call(&"set_phase_two_instant", true)
		_check(bool(elephant.lava.call(&"is_phase_two")) == true and elephant.lava.call(&"get_active_style").get(&"eruption_count") == 5,
			"TC1: bật nhanh P2 chuyển sang bộ style 5 tia")
		elephant.call(&"set_phase_two_instant", false)
		_check(bool(elephant.lava.call(&"is_phase_two")) == false and elephant.lava.call(&"get_active_style").get(&"eruption_count") == 3,
			"TC1: tắt P2 trở về bộ style P1 3 tia")

		# Kiểm giá trị biên cực đoan qua bản sao style
		var extreme: Resource = p2_res.duplicate()
		extreme.set(&"eruption_count", 12)
		extreme.set(&"max_active_drops", 7)
		elephant.lava.set(&"phase_two_style", extreme)
		elephant.call(&"set_phase_two_instant", true)
		_check(elephant.lava.call(&"get_active_style").get(&"eruption_count") == 12,
			"TC1: nhận giá trị biên eruption_count = 12")
	elephant.queue_free()
	await _frames(2)


func _tc2_five_jets_and_3s_auto_eruption() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	if not elephant.has_method(&"set_phase_two_instant") or not elephant.lava.has_method(&"spawn_rain_pool"):
		_check(false, "TC2: thiếu API mới trên WarElephant / ElephantLava")
		elephant.queue_free()
		await _frames(2)
		return

	# P1: pool bắn 3 tia khi erupt, chờ 3.3s không tự phun, trail không bắn khi sóng đi qua
	elephant.call(&"set_phase_two_instant", false)
	var before_p1 := int(elephant.lava.call(&"get_total_drops_spawned"))
	elephant.lava.call(&"spawn_rain_pool", Vector3(2.0, 0.0, 2.0))
	await _wait_physics(3.3)
	var after_idle_p1 := int(elephant.lava.call(&"get_total_drops_spawned"))
	_check(after_idle_p1 == before_p1, "TC2: P1 đứng yên 3.3s không tự phun tia")

	elephant.lava.erupt_all(Vector3.ZERO, elephant.wildlife.skills[2] as ElephantSkill)
	await _wait_physics(0.65)
	_check(int(elephant.lava.call(&"get_total_drops_spawned")) - after_idle_p1 == 3,
		"TC2: P1 kích hoạt 1 vũng bắn đúng 3 tia")
	elephant.lava.clear()

	# P2 với stagger=0 để đo chu kỳ tự phun 3.0s chính xác
	var deterministic_p2: Resource = ResourceLoader.load(LAVA_P2_PATH).duplicate()
	deterministic_p2.set(&"auto_erupt_stagger_max", 0.0)
	elephant.lava.set(&"phase_two_style", deterministic_p2)
	elephant.call(&"set_phase_two_instant", true)

	var base_p2 := int(elephant.lava.call(&"get_total_drops_spawned"))
	elephant.lava.call(&"spawn_rain_pool", Vector3(2.0, 0.0, 2.0))
	await _wait_physics(2.2)
	_check(int(elephant.lava.call(&"get_total_drops_spawned")) == base_p2,
		"TC2: P2 chưa tới 3.0s (2.2s) thì chưa tự phun")
	await _wait_physics(1.0)
	var after_first_auto := int(elephant.lava.call(&"get_total_drops_spawned"))
	_check(after_first_auto - base_p2 == 5,
		"TC2: P2 sau đúng 3.0s tự phun 5 tia (thực tế: %d)" % (after_first_auto - base_p2))

	# Đợi thêm 3.1s -> tự phun lần 2 (thêm 5 tia)
	await _wait_physics(3.1)
	var after_second_auto := int(elephant.lava.call(&"get_total_drops_spawned"))
	_check(after_second_auto - after_first_auto == 5,
		"TC2: P2 sau mỗi 3.0s tiếp tục tự phun thêm 5 tia (thực tế: %d)" % (after_second_auto - after_first_auto))

	# Kích hoạt bằng giẫm reset bộ đếm 3s (không phun đúp ngay sau đó)
	elephant.lava.erupt_all(Vector3.ZERO, elephant.wildlife.skills[2] as ElephantSkill)
	await _wait_physics(0.65)
	var after_manual := int(elephant.lava.call(&"get_total_drops_spawned"))
	_check(after_manual - after_second_auto == 5,
		"TC2: kích hoạt giẫm P2 bắn 5 tia (thực tế: %d)" % (after_manual - after_second_auto))
	await _wait_physics(1.5)
	_check(int(elephant.lava.call(&"get_total_drops_spawned")) == after_manual,
		"TC2: kích hoạt tay reset đồng hồ tự phun 3s (không phun đúp ở 1.5s)")
	elephant.lava.clear()

	# Trail P2 cũng tự phun 5 tia
	var trail_base := int(elephant.lava.call(&"get_total_drops_spawned"))
	elephant.lava.leave_trail(Vector3(-2.0, 0.0, 2.0))
	await _wait_physics(3.2)
	_check(int(elephant.lava.call(&"get_total_drops_spawned")) - trail_base == 5,
		"TC2: vệt chạy P2 (trail) cũng tự phun 5 tia sau 3s")

	# Trần max_active_drops bảo vệ FPS Web/Mobile
	elephant.lava.clear()
	deterministic_p2.set(&"max_active_drops", 7)
	elephant.call(&"set_phase_two_instant", true)
	elephant.lava.call(&"spawn_rain_pool", Vector3(2.0, 0.0, 2.0))
	elephant.lava.call(&"spawn_rain_pool", Vector3(-2.0, 0.0, -2.0))
	elephant.lava.erupt_all(Vector3.ZERO, elephant.wildlife.skills[2] as ElephantSkill)
	await _wait_physics(0.65)
	var active_capped := int(elephant.lava.call(&"get_active_drop_count"))
	_check(active_capped > 0 and active_capped <= 7,
		"TC2: tôn trọng trần max_active_drops = 7 (thực tế: %d)" % active_capped)

	elephant.queue_free()
	await _frames(2)


func _tc3_player_slow_and_burn_interval() -> void:
	var elephant := _spawn_elephant()
	var player := _spawn_player()
	await _frames(4)
	if not elephant.lava.has_method(&"spawn_rain_pool"):
		_check(false, "TC3: thiếu API spawn_rain_pool")
		elephant.queue_free()
		player.queue_free()
		await _frames(2)
		return

	elephant.lava.set_target(player)
	var p1_style: Resource = ResourceLoader.load(LAVA_P1_PATH).duplicate()
	var p2_style: Resource = ResourceLoader.load(LAVA_P2_PATH).duplicate()
	p1_style.set(&"ground_slow", 0.65)
	p1_style.set(&"burn_interval", 1.1)
	p2_style.set(&"ground_slow", 0.30)
	p2_style.set(&"burn_interval", 0.45)
	p2_style.set(&"auto_erupt_interval", 0.0)
	elephant.lava.set(&"phase_one_style", p1_style)
	elephant.lava.set(&"phase_two_style", p2_style)

	# Đo P1
	elephant.call(&"set_phase_two_instant", false)
	player.health.heal_full()
	var hp0 := player.health.current_health
	elephant.lava.call(&"spawn_rain_pool", player.global_position)
	await _frames(2)
	_check(is_equal_approx(player.get_terrain_speed(), 0.65),
		"TC3: P1 áp dụng đúng ground_slow = 0.65 (thực tế: %.2f)" % player.get_terrain_speed())
	await _wait_physics(0.70)
	_check(player.health.current_health == hp0,
		"TC3: P1 ở 0.70s (< 1.1s) chưa đốt")
	await _wait_physics(0.55)
	_check(player.health.current_health < hp0,
		"TC3: P1 sau 1.1s đốt gây sát thương")

	# Đo P2 (chờ hết i-frame 1.0s của cú đốt P1 rồi mới đặt vũng P2)
	elephant.lava.clear()
	await _wait_physics(1.15)
	elephant.call(&"set_phase_two_instant", true)
	player.health.heal_full()
	var hp1 := player.health.current_health
	elephant.lava.call(&"spawn_rain_pool", player.global_position)
	await _frames(2)
	_check(is_equal_approx(player.get_terrain_speed(), 0.30),
		"TC3: P2 áp dụng đúng ground_slow = 0.30 (thực tế: %.2f)" % player.get_terrain_speed())
	await _wait_physics(0.55)
	_check(player.health.current_health < hp1,
		"TC3: P2 tích tụ nhanh hơn (burn_interval = 0.45s) đã gây sát thương ở 0.55s")

	elephant.queue_free()
	player.queue_free()
	await _frames(2)


func _tc4_phase_two_sfx_fallback() -> void:
	var p2_sfx := ResourceLoader.load(P2_SFX_PATH) as ActionSfxSet
	_check(p2_sfx != null, "TC4: tồn tại war_elephant_p2_sfx.tres")
	if p2_sfx == null:
		return
	var elephant := _spawn_elephant()
	await _frames(3)
	_check(elephant.has_method(&"resolve_phase_sfx_stream"), "TC4: WarElephant có resolve_phase_sfx_stream")
	if elephant.has_method(&"resolve_phase_sfx_stream"):
		var resolved_fallback := elephant.call(&"resolve_phase_sfx_stream", &"p2_lava_auto_erupt", &"pool_erupt") as AudioStream
		var p1_stream: AudioStream = elephant.sfx.sfx.get_stream(&"pool_erupt") if elephant.sfx and elephant.sfx.sfx else null
		_check(resolved_fallback != null and resolved_fallback == p1_stream,
			"TC4: slot P2 để trống (null) tự fallback đúng về stream P1 pool_erupt")

		var p2_copy := p2_sfx.duplicate(true) as ActionSfxSet
		var custom_stream := AudioStreamGenerator.new()
		p2_copy.streams[&"p2_lava_auto_erupt"] = custom_stream
		elephant.set(&"phase_two_sfx", p2_copy)
		var resolved_custom := elephant.call(&"resolve_phase_sfx_stream", &"p2_lava_auto_erupt", &"pool_erupt") as AudioStream
		_check(resolved_custom == custom_stream,
			"TC4: khi gắn file âm thanh P2 mới thì ưu tiên phát stream P2")
	elephant.queue_free()
	await _frames(2)


func _tc5_auto_phase_two_transition_and_true_death() -> void:
	var elephant := _spawn_elephant()
	await _frames(3)
	elephant.set(&"auto_phase_two", true)
	elephant.set(&"phase_two_health", 40)
	if elephant.phase:
		elephant.phase.transform_duration = 2.5

	var died_count := [0]
	elephant.died.connect(func(_e: Enemy) -> void: died_count[0] += 1)

	# Sát thương kết liễu Phase 1 -> biến hình Phase 2, chưa chết
	elephant.health.take_damage(elephant.health.max_health)
	await _frames(3)
	_check(died_count[0] == 0, "TC5: hết máu P1 không phát signal died ngay")
	_check(elephant.state_machine.current_state != null and elephant.state_machine.current_state.name == &"ElephantTransformation",
		"TC5: hết máu P1 chuyển sang state ElephantTransformation (thực tế: %s)" % [elephant.state_machine.current_state.name if elephant.state_machine.current_state else &"null"])
	_check(elephant.hurtbox.invulnerable == true, "TC5: bất tử trong lúc biến hình Phase 2")
	_check(elephant.health.max_health == 40 and elephant.health.current_health == 40,
		"TC5: hồi đầy sang máu Phase 2 (40)")

	var t := 0.0
	while t < 6.0 and (elephant.phase == null or not elephant.phase.is_in_phase_two or (elephant.state_machine.current_state != null and elephant.state_machine.current_state.name == &"ElephantTransformation")):
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(elephant.phase != null and elephant.phase.is_in_phase_two, "TC5: biến hình xong sang Phase 2")
	_check(elephant.lava.has_method(&"is_phase_two") and bool(elephant.lava.call(&"is_phase_two")),
		"TC5: dung nham tự chuyển sang cấu hình Phase 2")
	_check(elephant.hurtbox.invulnerable == false, "TC5: hết biến hình thì mở lại hurtbox")

	# Chết thật ở Phase 2
	elephant.health.take_damage(elephant.health.max_health)
	await _frames(3)
	_check(died_count[0] == 1, "TC5: hết máu Phase 2 phát signal died đúng 1 lần")
	_check(elephant.state_machine.current_state != null and elephant.state_machine.current_state.name == &"Dead",
		"TC5: hết máu Phase 2 vào trạng thái Dead")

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
