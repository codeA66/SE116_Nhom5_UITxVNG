extends Node
## Unit test Chặng 2: Quái Lao Trượt (IceCharger). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/enemies/test_ice_charger.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Phát hiện Player -> vào state ChargeAttack, khoá hướng và lao thẳng về phía trước.
## UC2 Lao đâm trúng IcePillar -> phá vỡ cột ngay lập tức (1 cú húc vỡ luôn) và chuyển state Stunned trong crash_stun_time.
## UC3 Lao đâm trúng tường (layer 1 world) -> chuyển state Stunned.
## UC4 Thông số cực đoan (crash_stun_time = 0.15 s) -> vào Stunned rồi hồi lại chase/idle trong < 0.35 s.
##
## ===== TEST CASE =====
## TC1 (UC1)   Player đứng trong tầm phát hiện: quái vào ChargeAttack, phát charge_started, lao đi quãng > 2.0 m.
## TC2 (UC2)   Đặt IcePillar (max_hits=3) chắn đường lao: va chạm làm pillar.is_intact() == false ngay và quái sang Stunned.
## TC3 (UC3)   Đặt tường StaticBody3D (layer 1) chắn đường lao: va chạm chuyển quái sang Stunned.
## TC4 (UC4)   crash_stun_time = 0.15 s: sau 0.3 s quái thoát Stunned về Chase/Idle.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const CHARGER_PATH: String = "res://entities/enemies/ice/ice_charger/ice_charger.tscn"
const PILLAR_PATH: String = "res://objects/ice_puzzle/ice_pillar/ice_pillar.tscn"

var _fails: int = 0
var _lv: Node
var _p: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_lv = (load(SANDBOX_PATH) as PackedScene).instantiate()
	get_tree().root.add_child(_lv)
	await ZoneRoot.wait_combat_ready(_lv)
	await _f(4)
	_p = _lv.get_node("Player") as Player
	_p.get_node("HurtboxComponent").set_invincible(9999.0)

	var charger_scene: PackedScene = load(CHARGER_PATH) as PackedScene
	var pillar_scene: PackedScene = load(PILLAR_PATH) as PackedScene
	_check(charger_scene != null and pillar_scene != null, "setup: tải được scene IceCharger và IcePillar")
	if charger_scene == null or pillar_scene == null:
		_finish()
		return

	await _tc1_charge_distance(charger_scene)
	await _tc2_crash_ice_pillar(charger_scene, pillar_scene)
	await _tc3_and_tc4_crash_wall_and_extreme_stun(charger_scene)
	_finish()


func _tc1_charge_distance(charger_scene: PackedScene) -> void:
	var charger: CharacterBody3D = charger_scene.instantiate() as CharacterBody3D
	charger.position = Vector3(0.0, 0.0, -10.0)
	_lv.add_child(charger)
	_check(charger.get_script() != null, "setup: IceCharger biên dịch thành công")
	if charger.get_script() == null:
		charger.queue_free()
		_finish()
		return

	var charge_events: Array[bool] = []
	charger.connect(&"charge_started", func() -> void: charge_events.append(true))
	_p.teleport(Vector3(0.0, 0.1, -3.5), Vector3.FORWARD)
	await _f(3)

	var start_pos: Vector3 = charger.global_position
	var saw_charge_state: bool = false
	var sm: Node = charger.get_node("StateMachine")
	for i: int in 45:
		await _wait(0.05)
		var cur: Node = sm.get(&"current_state") as Node
		if cur != null and cur.name == &"ChargeAttack":
			saw_charge_state = true
		if charger.global_position.distance_to(start_pos) > 2.2:
			break

	_check(saw_charge_state and not charge_events.is_empty(), "TC1: phát hiện Player -> vào ChargeAttack và phát charge_started")
	_check(charger.global_position.distance_to(start_pos) > 2.0, "TC1: lao thẳng về phía trước (> 2.0 m, thực tế=%.2f m)" % charger.global_position.distance_to(start_pos))
	charger.queue_free()
	await _f(2)


func _tc2_crash_ice_pillar(charger_scene: PackedScene, pillar_scene: PackedScene) -> void:
	var charger: CharacterBody3D = charger_scene.instantiate() as CharacterBody3D
	charger.position = Vector3(-12.0, 0.0, -10.0)
	var pillar: StaticBody3D = pillar_scene.instantiate() as StaticBody3D
	pillar.set(&"max_hits", 3)
	pillar.set(&"shatter_damage", 0)
	pillar.set(&"respawn_delay", 0.0)
	pillar.position = Vector3(-12.0, 0.0, -6.5)
	_lv.add_child(pillar)
	_lv.add_child(charger)

	var crash_events: Array[bool] = []
	charger.connect(&"crashed", func(_collider: Object) -> void: crash_events.append(true))
	_p.teleport(Vector3(-12.0, 0.1, -2.0), Vector3.FORWARD)

	var sm: Node = charger.get_node("StateMachine")
	var saw_stunned: bool = false
	for i: int in 50:
		await _wait(0.05)
		var cur: Node = sm.get(&"current_state") as Node
		if cur != null and cur.name == &"Stunned":
			saw_stunned = true
			break

	_check(not bool(pillar.call(&"is_intact")), "TC2: húc trúng IcePillar (max_hits=3) làm cột vỡ ngay lập tức")
	_check(saw_stunned and not crash_events.is_empty(), "TC2: húc cột phát crashed và chuyển sang Stunned")
	pillar.queue_free()
	charger.queue_free()
	await _f(2)


func _tc3_and_tc4_crash_wall_and_extreme_stun(charger_scene: PackedScene) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 3.0, 1.0)
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	wall.add_child(shape)
	wall.position = Vector3(12.0, 0.0, -6.0)
	_lv.add_child(wall)

	var charger: CharacterBody3D = charger_scene.instantiate() as CharacterBody3D
	var base_data: Resource = charger.get(&"data") as Resource
	var custom_data: Resource = base_data.duplicate() as Resource
	custom_data.set(&"crash_stun_time", 0.15)
	charger.set(&"data", custom_data)
	charger.position = Vector3(12.0, 0.0, -10.0)
	_lv.add_child(charger)

	_p.teleport(Vector3(12.0, 0.1, -2.5), Vector3.FORWARD)
	var sm: Node = charger.get_node("StateMachine")
	var saw_stunned: bool = false
	for i: int in 50:
		await _wait(0.05)
		var cur: Node = sm.get(&"current_state") as Node
		if cur != null and cur.name == &"Stunned":
			saw_stunned = true
			break

	_check(saw_stunned, "TC3: húc trúng tường (layer 1) chuyển sang Stunned")
	await _wait(0.30)
	var cur_after: Node = sm.get(&"current_state") as Node
	_check(cur_after != null and cur_after.name != &"Stunned", "TC4: crash_stun_time=0.15 s hồi lại khỏi Stunned trong < 0.3 s (state=%s)" % (cur_after.name if cur_after else "null"))

	wall.queue_free()
	charger.queue_free()
	await _f(2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _f(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
