extends Node
## Unit test Chặng 1: Sàn Băng Nứt -> Nước Lạnh Nông (CrackingIce). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/cracking_ice/test_cracking_ice.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Player bước lên ô INTACT -> chuyển CRACKING -> sau crack_delay vỡ thành BROKEN_WATER.
## UC2 Khi BROKEN_WATER: không có hố rơi (player vẫn đứng ở y >= -0.05), bị làm chậm theo water_speed_scale.
## UC3 Nước lạnh trừ máu theo damage_interval nhưng không làm máu tụt dưới min_health (không chết vì lạnh).
## UC4 Sau refreeze_delay tự đóng băng lại INTACT, khôi phục tốc độ, và kích hoạt lại được vòng 2.
## UC5 Thông số lệch/cực đoan: ô hình chữ nhật 10.0 x 1.5 m.
##
## ===== TEST CASE =====
## TC1 (UC1)   Mới tạo state=0 (INTACT); player bước lên -> ngay lập tức state=1 (CRACKING); sau crack_delay=0.2 s -> state=2 (BROKEN_WATER).
## TC2 (UC2,3) Trong BROKEN_WATER 0.55 s: player.y >= -0.05, max_speed giảm theo water_speed_scale=0.45, cold_tick giảm máu từ 4 (test tự đặt) xuống 1 và dừng ở min_health=1.
## TC3 (UC4)   Player bước ra -> sau refreeze_delay=0.25 s trở về INTACT, tốc độ khôi phục, bước vào lại kích hoạt vòng 2 thành công.
## TC4 (UC5)   Ô chữ nhật 10.0 x 1.5 m tại (0, 0, 10): đầu xa X=4.2 m kích hoạt nứt, ngoài cạnh hẹp Z=12.0 m không kích hoạt.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const CRACKING_ICE_PATH: String = "res://objects/ice_puzzle/cracking_ice/cracking_ice.tscn"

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
	_p.get_node("HurtboxComponent").set_invincible(9999.0)
	_base_stats = _p.movement

	var tile_scene: PackedScene = load(CRACKING_ICE_PATH) as PackedScene
	_check(tile_scene != null, "setup: tải được scene CrackingIce")
	if tile_scene == null:
		_finish()
		return

	await _tc1_to_tc3_full_cycles(tile_scene)
	await _tc4_nonsquare_extreme(tile_scene)
	_finish()


func _tc1_to_tc3_full_cycles(tile_scene: PackedScene) -> void:
	var tile: Area3D = tile_scene.instantiate() as Area3D
	tile.set(&"zone_size", Vector3(4.0, 2.0, 4.0))
	tile.set(&"crack_delay", 0.2)
	tile.set(&"refreeze_delay", 0.6)
	tile.set(&"water_speed_scale", 0.45)
	tile.set(&"damage_interval", 0.12)
	tile.set(&"min_health", 1)
	tile.position = Vector3(0.0, 0.0, -6.0)
	_lv.add_child(tile)
	_check(tile.get_script() != null, "setup: CrackingIce biên dịch thành công")
	if tile.get_script() == null:
		tile.queue_free()
		return
	await _f(2)

	var states: Array[int] = []
	var ticks: Array[int] = []
	tile.connect(&"state_changed", func(s: int) -> void: states.append(s))
	tile.connect(&"cold_tick", func(hp: int) -> void: ticks.append(hp))

	_check(int(tile.call(&"get_state")) == 0, "TC1: trạng thái ban đầu là INTACT (0)")

	# 4 máu để đếm đủ 3 nhịp lạnh, không phụ thuộc máu khởi đầu của cáo
	_p.health.max_health = 4
	_p.health.heal_full()
	_p.teleport(Vector3(0.0, 0.1, -6.0), Vector3.FORWARD)
	await _f(3)
	_check(int(tile.call(&"get_state")) == 1, "TC1: player bước lên -> CRACKING (1)")

	await _wait(0.24)
	_check(int(tile.call(&"get_state")) == 2, "TC1: sau crack_delay=0.2 s -> BROKEN_WATER (2)")
	_check(is_equal_approx(_p.movement.max_speed, _base_stats.max_speed * 0.45), "TC2: trong nước lạnh tốc độ giảm còn 0.45x")

	await _wait(0.40)
	_check(_p.global_position.y >= -0.05, "TC2: không có hố rơi, player đứng trên sàn (y=%.3f)" % _p.global_position.y)
	_check(ticks.size() >= 3 and _p.health.current_health == 1, "TC2: cold_tick giảm máu về min_health=1 và không chết (hp=%d, ticks=%s)" % [_p.health.current_health, str(ticks)])

	# Bước ra khỏi ô -> tốc độ về gốc, chờ đóng băng lại -> vòng 2
	_p.teleport(Vector3(0.0, 0.1, 14.0), Vector3.FORWARD)
	await _f(3)
	_check(_p.movement == _base_stats, "TC3: rời nước lạnh khôi phục MovementStats gốc")

	await _wait(0.30)
	_check(int(tile.call(&"get_state")) == 0, "TC3: sau refreeze_delay=0.6 s tự đóng băng lại INTACT (0)")

	_p.teleport(Vector3(0.0, 0.1, -6.0), Vector3.FORWARD)
	await _f(3)
	var cycle2_cracking: bool = int(tile.call(&"get_state")) == 1
	await _wait(0.24)
	var cycle2_broken: bool = int(tile.call(&"get_state")) == 2
	_check(cycle2_cracking and cycle2_broken, "TC3: vòng 2 hoạt động đúng CRACKING -> BROKEN_WATER (states=%s)" % str(states))

	_p.teleport(Vector3(0.0, 0.1, 14.0), Vector3.FORWARD)
	await _f(3)
	tile.queue_free()
	await _f(2)


func _tc4_nonsquare_extreme(tile_scene: PackedScene) -> void:
	var tile: Area3D = tile_scene.instantiate() as Area3D
	tile.set(&"zone_size", Vector3(10.0, 2.0, 1.5))
	tile.set(&"crack_delay", 0.2)
	tile.position = Vector3(0.0, 0.0, 10.0)
	_lv.add_child(tile)
	await _f(2)

	_p.teleport(Vector3(0.0, 0.1, 12.0), Vector3.FORWARD)
	await _f(4)
	_check(int(tile.call(&"get_state")) == 0, "TC4: ngoài cạnh hẹp Z (z=12.0) không kích hoạt nứt")

	_p.teleport(Vector3(4.2, 0.1, 10.0), Vector3.RIGHT)
	await _f(4)
	_check(int(tile.call(&"get_state")) == 1, "TC4: đầu xa X=4.2 của ô 10x1.5 m kích hoạt nứt")
	tile.queue_free()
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
