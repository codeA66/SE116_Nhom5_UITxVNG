extends Node
## Test chặng lướt né (DodgeDrill): tượng bắn tia thật nhưng tia không trừ máu trong hành lang tập.
##
## ===== TEST CASE =====
## TC01 Đứng yên trên đường tia một lượt: máu không đổi, có báo trúng, chưa tính né.
## TC02 Tượng khoá mục tiêu rồi lướt ngang: tính 1 lần né, máu không đổi.
## TC03 Né hai lượt: chặng xong, cổng đá mở, tượng thôi bắn.
## TC04 Lướt quá sớm (trước khi tượng khoá): không tính né.
## TC03 (thêm) Xong chặng: vệt tia trên sàn mờ hết rồi tượng mới thôi xử lý (không để vệt sáng nằm lại).
## TC05 Đang lướt sẵn đúng lúc tượng khoá (chưa bấm lướt sau khi khoá): không tính né. Chỉ lần lướt bấm sau khi
##      khoá mới được tính, để lần né nào cũng đi qua cảnh chậm dạy bấm lướt.

const STATUE: PackedScene = preload("res://objects/combat/hazards/laser_statue/laser_statue.tscn")
const GATE: PackedScene = preload("res://objects/gates/stone_gate/stone_gate.tscn")
const DATA: LaserStatueData = preload("res://levels/tutorial/course/dodge_drill/tutorial_laser_statue.tres")
const SHOT_TIMEOUT_MS: int = 12_000

var _fails: int = 0
var _player: Player
var _statue: LaserStatue
var _drill: DodgeDrill
var _step: CourseStep


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var zone := _build_zone()
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	if not zone.is_combat_ready():
		await zone.combat_ready
	_player = zone.get_node(^"Player") as Player
	_player.set_controls_enabled(true)
	var gate := zone.get_node(^"Gate") as StoneGate
	var hits: Array[int] = [0]
	_drill.hit_taken.connect(func() -> void: hits[0] += 1)
	var hp := _player.health.current_health

	# TC01: đứng yên
	await _wait_shot_end()
	_check(hits[0] >= 1, "TC01 tia trúng được báo (thấy %d)" % hits[0])
	_check(_player.health.current_health == hp, "TC01 máu không đổi")
	_check(_step.count == 0, "TC01 chưa tính né")

	# TC04: lướt lúc tượng còn đang ngắm (trước khi khoá)
	await _statue.aim_started
	_dash_sideways()
	await _wait_shot_end()
	_check(_step.count == 0, "TC04 lướt quá sớm không tính (count %d)" % _step.count)
	_back_to_line()

	# TC05: bấm lướt ngay trước khi khoá, lúc khoá vẫn đang lướt
	await _statue.aim_started
	var state_at_lock: Array[StringName] = [&""]
	_statue.locked.connect(func(_c: Vector3) -> void:
		state_at_lock[0] = _player.state_machine.current_state.name, CONNECT_ONE_SHOT)
	await get_tree().create_timer(DATA.aim_time - 0.06, true, true).timeout
	_dash_sideways()
	await _wait_shot_end()
	_check(state_at_lock[0] == PlayerState.DASH, "TC05 đúng lúc khoá đang lướt (state %s)" % state_at_lock[0])
	_check(_step.count == 0, "TC05 đang lướt sẵn lúc khoá không tính né (count %d)" % _step.count)
	_back_to_line()

	# TC02: lướt ngang ngay khi tượng khoá
	await _statue.locked
	_dash_sideways()
	await _wait_shot_end()
	_check(_step.count == 1, "TC02 lướt lúc tượng khoá thì tính né (count %d)" % _step.count)
	_check(_player.health.current_health == hp, "TC02 máu không đổi")
	_back_to_line()

	# TC03: lượt né thứ hai
	await _statue.locked
	_dash_sideways()
	await _wait_shot_end()
	_check(_step.is_active(), "TC03 hai lần né thì chặng xong")
	await get_tree().create_timer(DATA.trail_fade_time + 0.4).timeout
	_check(not (_statue.get_node(^"Trail") as Node3D).visible, "TC03 xong chặng thì vệt tia trên sàn đã tắt")
	_check(_statue.process_mode == Node.PROCESS_MODE_DISABLED, "TC03 xong chặng thì tượng thôi xử lý")
	await get_tree().create_timer(0.3).timeout
	_check(gate.is_open, "TC03 cổng mở")
	var fired: Array[int] = [0]
	_statue.fired.connect(func(_a: Vector3, _b: Vector3) -> void: fired[0] += 1)
	await get_tree().create_timer(DATA.aim_time + DATA.lock_time + 1.0).timeout
	_check(fired[0] == 0, "TC03 xong chặng thì tượng thôi bắn")

	print("DODGE_DRILL RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _dash_sideways() -> void:
	_player.teleport(_player.global_position, Vector3.RIGHT)
	_player.state_machine.transition_to(&"Dash")


func _back_to_line() -> void:
	_player.teleport(Vector3.ZERO, Vector3.FORWARD)


func _wait_shot_end() -> void:
	var done: Array[bool] = [false]
	var cb := func(_a: Vector3, _b: Vector3) -> void: done[0] = true
	_statue.fired.connect(cb, CONNECT_ONE_SHOT)
	var deadline := Time.get_ticks_msec() + SHOT_TIMEOUT_MS
	while not done[0] and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	if not done[0]:
		_check(false, "tượng không bắn trong %d ms" % SHOT_TIMEOUT_MS)
		return
	await get_tree().create_timer(DATA.sweep_time + 0.3).timeout


func _build_zone() -> ZoneRoot:
	var zone := ZoneRoot.new()
	zone.name = "DodgeZone"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	zone.add_child(floor_body)
	var start := SpawnPoint.new()
	start.name = "Start"
	start.spawn_id = &"start"
	zone.add_child(start)
	_statue = STATUE.instantiate() as LaserStatue
	_statue.name = "Statue"
	_statue.data = DATA
	_statue.position = Vector3(0, 0, -7)
	zone.add_child(_statue)
	var area := Area3D.new()
	area.name = "Corridor"
	area.collision_layer = 0
	area.collision_mask = 2
	var area_shape := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(30, 4, 30)
	area_shape.shape = area_box
	area_shape.position = Vector3(0, 2, 0)
	area.add_child(area_shape)
	zone.add_child(area)
	_step = CourseStep.new()
	_step.name = "Step"
	_step.required = 2
	zone.add_child(_step)
	var gate := GATE.instantiate() as StoneGate
	gate.name = "Gate"
	gate.position = Vector3(15, 0, 0)
	gate.sources = [_step]
	zone.add_child(gate)
	_drill = DodgeDrill.new()
	_drill.name = "DodgeDrill"
	_drill.statue = _statue
	_drill.step = _step
	_drill.zone_area = area
	zone.add_child(_drill)
	return zone


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
