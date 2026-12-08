extends Node
## Unit test Chặng 2: Thú Săn Tuyết Sâu (SnowStalker). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/enemies/test_snow_stalker.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Ngoài DeepSnow: SnowStalker chạy tốc độ thường (normal_speed_mult).
## UC2 Trong DeepSnow: SnowStalker tăng tốc (snow_speed_mult > 1.0), trong khi Player ở cùng vùng vẫn bị chậm.
## UC3 Rời DeepSnow: SnowStalker trở về normal_speed_mult (hỗ trợ vùng tuyết dẹt 10.0 x 1.5 m).
##
## ===== TEST CASE =====
## TC1 (UC1)   Ngoài tuyết: is_in_snow() == false, move_speed_scale == normal_speed_mult.
## TC2 (UC2)   Trong DeepSnow (10.0 x 1.5 m) tại (4.0, 0.1, 0.0): quái có is_in_snow() == true, move_speed_scale == snow_speed_mult; Player trong cùng vùng bị chậm 0.55x.
## TC3 (UC3)   Ra ngoài cạnh hẹp Z (z = 2.0): is_in_snow() == false, phát snow_state_changed, move_speed_scale == normal_speed_mult.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const STALKER_PATH: String = "res://entities/enemies/ice/snow_stalker/snow_stalker.tscn"
const DEEP_SNOW_PATH: String = "res://objects/ice_puzzle/deep_snow/deep_snow.tscn"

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

	var stalker_scene: PackedScene = load(STALKER_PATH) as PackedScene
	var snow_scene: PackedScene = load(DEEP_SNOW_PATH) as PackedScene
	_check(stalker_scene != null and snow_scene != null, "setup: tải được scene SnowStalker và DeepSnow")
	if stalker_scene == null or snow_scene == null:
		_finish()
		return

	await _tc1_to_tc3_snow_contrast(stalker_scene, snow_scene)
	_finish()


func _tc1_to_tc3_snow_contrast(stalker_scene: PackedScene, snow_scene: PackedScene) -> void:
	var snow: Area3D = snow_scene.instantiate() as Area3D
	snow.set(&"zone_size", Vector3(10.0, 2.0, 1.5))
	snow.position = Vector3(0.0, 0.0, -8.0)
	_lv.add_child(snow)

	var stalker: CharacterBody3D = stalker_scene.instantiate() as CharacterBody3D
	stalker.position = Vector3(0.0, 0.0, -14.0)
	_lv.add_child(stalker)
	_check(stalker.get_script() != null, "setup: SnowStalker biên dịch thành công")
	if stalker.get_script() == null:
		snow.queue_free()
		stalker.queue_free()
		_finish()
		return
	await _f(4)

	var data: Resource = stalker.get(&"data") as Resource
	var normal_mult: float = float(data.get(&"normal_speed_mult"))
	var snow_mult: float = float(data.get(&"snow_speed_mult"))
	var events: Array[bool] = []
	stalker.connect(&"snow_state_changed", func(in_snow: bool) -> void: events.append(in_snow))

	# TC1: ngoài tuyết
	_check(not bool(stalker.call(&"is_in_snow")), "TC1: ngoài tuyết is_in_snow() == false")
	_check(is_equal_approx(float(stalker.get(&"move_speed_scale")), normal_mult), "TC1: ngoài tuyết giữ normal_speed_mult=%.2f" % normal_mult)

	# TC2: cả SnowStalker và Player vào cùng vùng tuyết dẹt 10x1.5 m tại X=4.0
	stalker.teleport(Vector3(4.0, 0.1, -8.0), Vector3.FORWARD)
	_p.teleport(Vector3(-4.0, 0.1, -8.0), Vector3.FORWARD)
	await _f(5)
	_check(bool(stalker.call(&"is_in_snow")), "TC2: trong DeepSnow (10x1.5 m) is_in_snow() == true")
	_check(is_equal_approx(float(stalker.get(&"move_speed_scale")), snow_mult) and snow_mult > 1.0, "TC2: trong tuyết quái tăng tốc %.2fx" % snow_mult)
	var player_eff_speed: float = _p.movement.max_speed * _p.get_terrain_speed()
	var expected_eff_speed: float = _base_stats.max_speed * float(snow.get(&"max_speed_scale")) * float(snow.get(&"roll_speed_scale"))
	_check(is_equal_approx(player_eff_speed, expected_eff_speed) and player_eff_speed < _base_stats.max_speed, "TC2: Player trong cùng DeepSnow vẫn bị chậm")

	# TC3: ra ngoài cạnh hẹp Z
	stalker.teleport(Vector3(4.0, 0.1, -6.0), Vector3.FORWARD)
	_p.teleport(Vector3(0.0, 0.1, 12.0), Vector3.FORWARD)
	await _f(5)
	_check(not bool(stalker.call(&"is_in_snow")), "TC3: rời cạnh hẹp Z -> is_in_snow() == false")
	_check(events == [true, false], "TC3: snow_state_changed phát đúng [true, false]")
	_check(is_equal_approx(float(stalker.get(&"move_speed_scale")), normal_mult), "TC3: rời tuyết trở lại normal_speed_mult")

	snow.queue_free()
	stalker.queue_free()
	await _f(2)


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
