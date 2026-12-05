extends Node
## Unit test Chặng 2: Pháp Sư Băng (FrostCaster + IceBolt + mảng IceSurface tạm). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/enemies/test_frost_caster.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Bị tường che tầm nhìn -> has_line_of_sight() == false, không bắn đạn băng.
## UC2 Có đường ngắm -> bắn IceBolt từ ObjectPool, gây sát thương Player và tạo mảng IceSurface tạm thời tại điểm va chạm.
## UC3 Mảng băng tạm tự tan sau patch_duration (trả lại MovementStats gốc cho Player) và đạn tái sử dụng từ ObjectPool.
##
## ===== TEST CASE =====
## TC1 (UC1)   Đặt tường che giữa FrostCaster và Player: has_line_of_sight() == false, không có bolt_fired sau 0.9 s.
## TC2 (UC2)   Bỏ tường che: bắn IceBolt (bolt_fired), Player mất máu, sinh IceSurface tạm (ice_patch_spawned) làm giảm ground_decel của Player.
## TC3 (UC3)   Đặt patch_duration = 0.25 s: sau 0.4 s mảng băng tự thu hồi và Player khôi phục base_stats; bắn 3 phát dùng lại pool (total_created <= 4).

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const CASTER_PATH: String = "res://entities/enemies/ice/frost_caster/frost_caster.tscn"

var _fails: int = 0
var _lv: Node
var _p: Player
var _base_stats: MovementStats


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
	_base_stats = _p.movement

	var caster_scene: PackedScene = load(CASTER_PATH) as PackedScene
	_check(caster_scene != null, "setup: tải được scene FrostCaster")
	if caster_scene == null:
		_finish()
		return

	await _tc1_los_blocked(caster_scene)
	await _tc2_and_tc3_fire_patch_and_pool(caster_scene)
	_finish()


func _tc1_los_blocked(caster_scene: PackedScene) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 3.0, 0.8)
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	wall.add_child(shape)
	wall.position = Vector3(0.0, 0.0, -5.0)
	_lv.add_child(wall)

	var caster: CharacterBody3D = caster_scene.instantiate() as CharacterBody3D
	caster.position = Vector3(0.0, 0.0, -9.0)
	_lv.add_child(caster)
	_check(caster.get_script() != null, "setup: FrostCaster biên dịch thành công")
	if caster.get_script() == null:
		wall.queue_free()
		caster.queue_free()
		_finish()
		return

	var fired_events: Array[bool] = []
	caster.connect(&"bolt_fired", func(_bolt: Node) -> void: fired_events.append(true))
	_p.get_node("HurtboxComponent").set_invincible(9999.0)
	_p.teleport(Vector3(0.0, 0.1, -1.0), Vector3.FORWARD)
	await _f(4)
	caster.set(&"target", _p)
	caster.call(&"invalidate_line_of_sight")
	var los: bool = bool(caster.call(&"has_line_of_sight"))
	_check(not los, "TC1: có tường che -> has_line_of_sight() == false")
	await _wait(0.9)
	_check(fired_events.is_empty(), "TC1: bị tường che nên không bắn IceBolt")

	wall.queue_free()
	caster.queue_free()
	await _f(2)


func _tc2_and_tc3_fire_patch_and_pool(caster_scene: PackedScene) -> void:
	var caster: CharacterBody3D = caster_scene.instantiate() as CharacterBody3D
	var data_orig: Resource = caster.get(&"data") as Resource
	var data_copy: Resource = data_orig.duplicate() as Resource
	var bolt_orig: Resource = data_copy.get(&"bolt") as Resource
	var bolt_copy: Resource = bolt_orig.duplicate() as Resource
	bolt_copy.set(&"patch_duration", 0.25)
	bolt_copy.set(&"speed", 14.0)
	data_copy.set(&"bolt", bolt_copy)
	data_copy.set(&"cast_time", 0.2)
	data_copy.set(&"attack_cooldown", 0.2)
	caster.set(&"data", data_copy)
	caster.position = Vector3(0.0, 0.0, -7.0)
	_lv.add_child(caster)
	await _f(3)

	var fired_events: Array[bool] = []
	var patch_events: Array[Area3D] = []
	caster.connect(&"bolt_fired", func(_bolt: Node) -> void: fired_events.append(true))
	caster.connect(&"ice_patch_spawned", func(patch: Area3D) -> void: patch_events.append(patch))

	# Tắt invincibility tạm để kiểm tra đạn băng gây sát thương thật lên Player
	var hurtbox: HurtboxComponent = _p.get_node("HurtboxComponent") as HurtboxComponent
	hurtbox.set(&"_invincible_timer", 0.0)
	_p.health.heal_full()
	var start_hp: int = _p.health.current_health
	_p.teleport(Vector3(0.0, 0.1, -2.0), Vector3.FORWARD)
	caster.set(&"target", _p)
	caster.call(&"invalidate_line_of_sight")
	_check(bool(caster.call(&"has_line_of_sight")), "TC2: đường ngắm thông thoáng -> has_line_of_sight() == true")

	for i: int in 40:
		await _wait(0.05)
		if not patch_events.is_empty():
			break

	_check(not fired_events.is_empty(), "TC2: FrostCaster đã bắn IceBolt")
	_check(_p.health.current_health < start_hp, "TC2: IceBolt gây sát thương cho Player (%d -> %d)" % [start_hp, _p.health.current_health])
	_check(not patch_events.is_empty(), "TC2: va chạm tạo mảng băng tạm (ice_patch_spawned)")
	_check(_p.movement.ground_decel < _base_stats.ground_decel, "TC2: đứng trên mảng băng tạm làm giảm ground_decel")

	# Chờ mảng băng hết patch_duration=0.25 s và tự thu hồi
	await _wait(0.40)
	_check(_p.movement == _base_stats, "TC3: mảng băng tạm tự tan sau patch_duration, khôi phục MovementStats gốc")

	# Kiểm tra tái sử dụng pool khi bắn thêm nhiều phát
	_p.get_node("HurtboxComponent").set_invincible(9999.0)
	for i: int in 3:
		caster.call(&"fire_bolt", Vector3.BACK)
		await _wait(0.06)
	var bolt_pool: ObjectPool = caster.get_node("BoltPool") as ObjectPool
	_check(bolt_pool.get_total_created() <= 4, "TC3: ObjectPool tái sử dụng đạn (total_created=%d <= 4)" % bolt_pool.get_total_created())

	caster.queue_free()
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
