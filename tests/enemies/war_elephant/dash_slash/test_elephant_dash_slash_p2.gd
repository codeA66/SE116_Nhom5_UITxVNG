extends Node
## Unit test TDD cho Voi Chiến Phase 2 — Đợt 4:
## Lướt cực nhanh tới player (có tùy chọn để lại vệt lava), giữ pose đưa vòi về sau tích lực + chói sáng -> quật vòi ra after-slash vàng-cam 4 lần, không bắn sóng.

const ELEPHANT_SCENE := "res://entities/bosses/fire/war_elephant.tscn"
const PLAYER_SCENE := "res://entities/player/player.tscn"
const DASH_DATA_PATH := "res://resources/enemies/war_elephant/dash_slash_phase_2.tres"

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

	await _tc1_data_resource_and_extreme_values()
	await _tc2_routing_dash_speed_4_slashes_and_zero_waves()
	await _tc3_frontal_hitbox_hits_front_not_behind_or_far()
	await _tc4_lava_trail_toggle()
	await _tc5_mid_combo_interrupt_cleanup()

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
	box.size = Vector3(52.0, 1.0, 52.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	_arena.add_child(body)


func _spawn_elephant(pos: Vector3 = Vector3.ZERO) -> WarElephant:
	var packed := load(ELEPHANT_SCENE) as PackedScene
	var elephant := packed.instantiate() as WarElephant
	elephant.auto_introduction = false
	elephant.auto_phase_two = false
	elephant.position = pos
	_arena.add_child(elephant)
	return elephant


func _spawn_player(pos: Vector3) -> Player:
	var packed := load(PLAYER_SCENE) as PackedScene
	var player := packed.instantiate() as Player
	player.position = pos
	_arena.add_child(player)
	return player


func _charge_skill(elephant: WarElephant) -> ElephantSkill:
	for entry: EnemySkillData in elephant.wildlife.skills:
		var skill := entry as ElephantSkill
		if skill != null and skill.kind == ElephantSkill.Kind.CHARGE:
			return skill
	return null


func _tc1_data_resource_and_extreme_values() -> void:
	var exists := ResourceLoader.exists(DASH_DATA_PATH)
	_check(exists, "TC1: tồn tại resource dash_slash_phase_2.tres")
	if not exists:
		return
	var data := ResourceLoader.load(DASH_DATA_PATH)
	_check(data != null, "TC1: load được dash_slash_phase_2.tres")
	if data == null:
		return

	var has_fields := data.get(&"slash_count") != null \
		and data.get(&"dash_speed") != null \
		and data.get(&"leave_lava_trail") != null \
		and data.get(&"charge_hold_duration") != null \
		and data.get(&"glint_lead_time") != null \
		and data.get(&"slash_reach") != null \
		and data.get(&"after_slash_duration") != null
	_check(has_fields, "TC1: ElephantDashSlashData có đủ thông số chỉnh sửa")
	if not has_fields:
		return

	var count := int(data.get(&"slash_count"))
	var spd := float(data.get(&"dash_speed"))
	var trail := bool(data.get(&"leave_lava_trail"))
	var hold := float(data.get(&"charge_hold_duration"))
	var glint := float(data.get(&"glint_lead_time"))
	_check(count == 4 and spd >= 14.0 and trail == true and hold > glint and glint > 0.0,
		"TC1: mặc định 4 lần quật, dash_speed=%.1f >= 14, leave_lava_trail=true, hold=%.2f > glint=%.2f" % [spd, hold, glint])

	var extreme: Resource = data.duplicate()
	extreme.set(&"slash_count", 6)
	extreme.set(&"dash_speed", 28.0)
	extreme.set(&"leave_lava_trail", false)
	extreme.set(&"slash_reach", 7.8)
	_check(int(extreme.get(&"slash_count")) == 6 \
		and is_equal_approx(float(extreme.get(&"dash_speed")), 28.0) \
		and bool(extreme.get(&"leave_lava_trail")) == false,
		"TC1: hỗ trợ giá trị cực đoan (slash_count=6, dash_speed=28, leave_lava_trail=false)")


func _tc2_routing_dash_speed_4_slashes_and_zero_waves() -> void:
	var elephant := _spawn_elephant(Vector3(0.0, 0.0, -8.0))
	await _frames(3)
	var skill := _charge_skill(elephant)
	var has_api := skill != null \
		and elephant.has_signal(&"dash_glint_flashed") \
		and elephant.has_signal(&"dash_slash_executed") \
		and elephant.state_machine.has_state(&"ElephantDashSlash")
	_check(has_api, "TC2: WarElephant có signal dash_glint_flashed/dash_slash_executed và state ElephantDashSlash")
	if not has_api:
		elephant.queue_free()
		await _frames(2)
		return

	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 8.0)
	_arena.add_child(target)
	elephant.target = target

	# Phase 1 CHARGE giữ nguyên chạy trong SkillAttack
	elephant.set_phase_two_instant(false)
	elephant.begin_skill(skill)
	await _frames(2)
	_check(elephant.state_machine.current_state.name == &"SkillAttack",
		"TC2: Phase 1 CHARGE giữ nguyên trong SkillAttack (state=%s)" % elephant.state_machine.current_state.name)
	elephant.state_machine.transition_to(&"Idle")
	await _frames(2)

	# Phase 2 CHARGE chuyển sang ElephantDashSlash
	elephant.set_phase_two_instant(true)
	elephant.lava.clear()
	var start_pos := elephant.global_position
	var glints: Array[int] = []
	var slashes: Array[int] = []
	var waves: int = 0
	var finished_flags: Array[bool] = []
	var on_glint := func(idx: int) -> void: glints.append(idx)
	var on_slash := func(idx: int, _o: Vector3, _h: Vector3) -> void: slashes.append(idx)
	var on_wave := func(_i: int, _s: float, _r: float, _a: float) -> void: waves += 1
	var on_done := func(_s: EnemySkillData, ok: bool) -> void: finished_flags.append(ok)
	elephant.connect(&"dash_glint_flashed", on_glint)
	elephant.connect(&"dash_slash_executed", on_slash)
	elephant.connect(&"wave_launched", on_wave)
	elephant.skill_finished.connect(on_done)

	elephant.begin_skill(skill)
	await _frames(1)
	_check(elephant.state_machine.current_state.name == &"ElephantDashSlash",
		"TC2: Phase 2 CHARGE chạy đúng state ElephantDashSlash (state=%s)" % elephant.state_machine.current_state.name)

	var peak_speed := 0.0
	var t := 0.0
	while t < 12.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var horiz := Vector2(elephant.velocity.x, elephant.velocity.z).length()
		peak_speed = maxf(peak_speed, horiz)

	elephant.disconnect(&"dash_glint_flashed", on_glint)
	elephant.disconnect(&"dash_slash_executed", on_slash)
	elephant.disconnect(&"wave_launched", on_wave)
	elephant.skill_finished.disconnect(on_done)

	var moved := start_pos.distance_to(elephant.global_position)
	_check(peak_speed >= 10.0 and moved >= 6.0,
		"TC2: voi lướt cực nhanh tới mục tiêu (peak=%.1f m/s, quãng đường=%.1f m)" % [peak_speed, moved])
	_check(glints == [0, 1, 2, 3] and slashes == [0, 1, 2, 3],
		"TC2: chói sáng và quật vòi đúng 4 lần tuần tự (glints=%s, slashes=%s)" % [str(glints), str(slashes)])
	_check(waves == 0 and elephant.lava.get_active_wave_count() == 0,
		"TC2: tuyệt đối không bắn ra tia/sóng (waves=%d, active=%d)" % [waves, elephant.lava.get_active_wave_count()])
	_check(finished_flags.size() == 1 and finished_flags[0] == true and elephant.state_machine.current_state.name == &"Idle",
		"TC2: kết thúc combo 4 lần sạch sẽ và trở về Idle")

	elephant.target = null
	target.queue_free()
	elephant.queue_free()
	await _frames(2)


func _tc3_frontal_hitbox_hits_front_not_behind_or_far() -> void:
	var elephant := _spawn_elephant(Vector3.ZERO)
	await _frames(3)
	var skill := _charge_skill(elephant)
	if skill == null or not elephant.has_method(&"get_dash_slash_data") or not elephant.has_signal(&"dash_glint_flashed"):
		_check(false, "TC3: thiếu API ElephantDashSlash")
		elephant.queue_free()
		await _frames(2)
		return

	elephant.set_dormant(true)
	elephant.set_phase_two_instant(true)
	var custom: Resource = ResourceLoader.load(DASH_DATA_PATH).duplicate()
	custom.set(&"slash_count", 1)
	custom.set(&"min_dash_time", 0.04)
	custom.set(&"leave_lava_trail", false)
	elephant.set(&"dash_slash_data", custom)

	var player := _spawn_player(Vector3(0.0, 0.05, 3.4))
	await _frames(3)
	var hits := [0]
	var dmg_cb := func(_amt: int) -> void: hits[0] += 1
	player.health.damaged.connect(dmg_cb)

	# 1. Đứng ngay trước mặt (3.4m): phải trúng after-slash
	hits[0] = 0
	player.health.heal_full()
	elephant.target = player
	elephant.begin_skill(skill)
	var t := 0.0
	while t < 4.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check(hits[0] >= 1, "TC3: player đứng trước mặt trúng đòn after-slash (hits=%d)" % hits[0])

	await _wait_physics(0.65)

	# 2. Né ra sau lưng ngay khi thấy ánh chói báo hiệu (hướng đánh đã khóa) -> hụt
	hits[0] = 0
	player.health.heal_full()
	elephant.global_position = Vector3.ZERO
	elephant.face_instantly(Vector3.BACK)
	player.teleport(Vector3(0.0, 0.05, 3.4))
	var dodge_behind := func(_idx: int) -> void:
		player.teleport(Vector3(0.0, 0.05, -6.5))
	elephant.connect(&"dash_glint_flashed", dodge_behind, CONNECT_ONE_SHOT)
	elephant.begin_skill(skill)
	t = 0.0
	while t < 4.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check(hits[0] == 0, "TC3: né ra sau lưng khi lóe chói -> không bị trúng (hits=%d)" % hits[0])

	await _wait_physics(0.65)

	# 3. Đứng xa phía trước (13.0m) -> không có tia sóng bay tới gây sát thương
	hits[0] = 0
	player.health.heal_full()
	elephant.global_position = Vector3.ZERO
	elephant.face_instantly(Vector3.BACK)
	player.teleport(Vector3(0.0, 0.05, 3.4))
	var dodge_far := func(_idx: int) -> void:
		player.teleport(Vector3(0.0, 0.05, 13.5))
	elephant.connect(&"dash_glint_flashed", dodge_far, CONNECT_ONE_SHOT)
	elephant.begin_skill(skill)
	t = 0.0
	while t < 4.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	await _wait_physics(0.6)
	_check(hits[0] == 0, "TC3: đứng xa phía trước sau khi lóe chói -> không có tia bay tới (hits=%d)" % hits[0])

	player.health.damaged.disconnect(dmg_cb)
	elephant.forget_target()
	elephant.lava.set_target(null)
	player.queue_free()
	elephant.queue_free()
	await _frames(3)


func _tc4_lava_trail_toggle() -> void:
	var elephant := _spawn_elephant(Vector3(0.0, 0.0, -7.0))
	await _frames(3)
	var skill := _charge_skill(elephant)
	if skill == null or not elephant.has_method(&"get_dash_slash_data"):
		_check(false, "TC4: thiếu API ElephantDashSlash")
		elephant.queue_free()
		await _frames(2)
		return

	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 7.0)
	_arena.add_child(target)
	elephant.target = target
	elephant.set_phase_two_instant(true)

	# Bật để lại vệt lava
	var on_data: Resource = ResourceLoader.load(DASH_DATA_PATH).duplicate()
	on_data.set(&"slash_count", 1)
	on_data.set(&"leave_lava_trail", true)
	elephant.set(&"dash_slash_data", on_data)
	elephant.lava.clear()
	elephant.begin_skill(skill)
	var t := 0.0
	while t < 4.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var patches_on := elephant.lava.get_patch_count()

	# Tắt để lại vệt lava
	var off_data: Resource = ResourceLoader.load(DASH_DATA_PATH).duplicate()
	off_data.set(&"slash_count", 1)
	off_data.set(&"leave_lava_trail", false)
	elephant.set(&"dash_slash_data", off_data)
	elephant.global_position = Vector3(0.0, 0.0, -7.0)
	elephant.lava.clear()
	elephant.begin_skill(skill)
	t = 0.0
	while t < 4.0 and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var patches_off := elephant.lava.get_patch_count()

	_check(patches_on >= 3 and patches_off == 0,
		"TC4: bật/tắt leave_lava_trail trong .tres hoạt động đúng (ON=%d, OFF=%d)" % [patches_on, patches_off])

	elephant.target = null
	target.queue_free()
	elephant.queue_free()
	await _frames(2)


func _tc5_mid_combo_interrupt_cleanup() -> void:
	var elephant := _spawn_elephant(Vector3(0.0, 0.0, -6.0))
	await _frames(3)
	var skill := _charge_skill(elephant)
	if skill == null or not elephant.has_signal(&"dash_slash_executed") or not elephant.state_machine.has_state(&"ElephantDashSlash"):
		_check(false, "TC5: thiếu API ElephantDashSlash")
		elephant.queue_free()
		await _frames(2)
		return

	var orig_pos := elephant.attack_collision.position
	var orig_size := (elephant.attack_collision.shape as BoxShape3D).size
	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, 6.0)
	_arena.add_child(target)
	elephant.target = target
	elephant.set_phase_two_instant(true)

	var saw_second_slash := [false]
	var interrupt_cb := func(idx: int, _o: Vector3, _h: Vector3) -> void:
		if idx == 1:
			saw_second_slash[0] = true
			elephant.state_machine.transition_to(&"Idle")
	elephant.connect(&"dash_slash_executed", interrupt_cb)
	elephant.begin_skill(skill)
	var t := 0.0
	while t < 8.0 and not saw_second_slash[0] and elephant.state_machine.current_state.name == &"ElephantDashSlash":
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	await _frames(2)
	elephant.disconnect(&"dash_slash_executed", interrupt_cb)

	var restored_pos := elephant.attack_collision.position.is_equal_approx(orig_pos)
	var restored_size := (elephant.attack_collision.shape as BoxShape3D).size.is_equal_approx(orig_size)
	var glint_hidden := (not elephant.coat.has_method(&"is_trunk_glint_visible")) or (not bool(elephant.coat.call(&"is_trunk_glint_visible")))
	_check(saw_second_slash[0] and not elephant.hitbox.is_active() and restored_pos and restored_size and glint_hidden,
		"TC5: ngắt giữa combo tắt hitbox, trả kích thước hitbox gốc và tắt hiệu ứng vòi sạch sẽ")

	elephant.target = null
	target.queue_free()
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
