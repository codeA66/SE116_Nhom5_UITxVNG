extends Node
## Unit test Chặng 1: Băng Trơn (IceSurface), Tuyết Sâu (DeepSnow) và SurfaceMovementStack. Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/surface_movement/test_surface_movement.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Player vào IceSurface -> giảm accel/decel/turn_accel, tăng max_speed, nhả nút chạy trượt xa hơn sàn thường; ra khỏi vùng thì khôi phục đúng MovementStats gốc.
## UC2 Player vào DeepSnow -> giảm max_speed và ground_accel; ra khỏi vùng thì khôi phục đúng MovementStats gốc.
## UC3 Chỉ ảnh hưởng Player: quái / CharacterBody3D khác đi vào IceSurface / DeepSnow không kích hoạt.
## UC4 Chồng nhiều vùng (Ice -> Snow -> thoát Ice -> thoát Snow, và ngược lại) -> cộng dồn đúng tỉ lệ và trả đúng MovementStats gốc khi rời hết.
## UC5 Thông số lệch/cực đoan: vùng hình chữ nhật 12.0 x 1.5 m, decel_scale = 0.05.
##
## ===== TEST CASE =====
## TC1 (UC1)   Vào IceSurface: MovementStats nhân đúng hệ số, quãng trượt sau khi nhả move_right > sàn thường; rời vùng trả đúng base_stats.
## TC2 (UC2)   Vào DeepSnow: signal player_snow_changed(true), max_speed & accel giảm đúng hệ số; rời vùng phát false và trả base_stats.
## TC3 (UC3)   CharacterBody3D không phải Player (layer enemy) vào vùng: không phát signal, không đổi movement player.
## TC4 (UC4)   Chồng Ice + Snow theo 2 thứ tự thoát khác nhau: vùng còn lại giữ đúng tỉ lệ, thoát hết trả đúng reference base_stats.
## TC5 (UC5)   Vùng chữ nhật 12.0 x 1.5 m, decel_scale = 0.05: góc xa X bên trong vùng nhận hiệu ứng, ngoài cạnh hẹp Z không nhận.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const ICE_SURFACE_PATH: String = "res://objects/ice_puzzle/ice_surface/ice_surface.tscn"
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

	var ice_scene: PackedScene = load(ICE_SURFACE_PATH) as PackedScene
	var snow_scene: PackedScene = load(DEEP_SNOW_PATH) as PackedScene
	_check(ice_scene != null and snow_scene != null, "setup: tải được scene IceSurface và DeepSnow")
	if ice_scene == null or snow_scene == null:
		_finish()
		return

	await _tc1_ice_surface(ice_scene)
	await _tc2_deep_snow(snow_scene)
	await _tc3_player_only(ice_scene, snow_scene)
	await _tc4_overlap_stack(ice_scene, snow_scene)
	await _tc5_extreme_non_square(ice_scene)
	_finish()


func _tc1_ice_surface(ice_scene: PackedScene) -> void:
	var normal_slide: float = await _measure_slide_distance(Vector3(0.0, 0.1, 18.0))
	var ice: Area3D = ice_scene.instantiate() as Area3D
	ice.set(&"zone_size", Vector3(12.0, 2.0, 12.0))
	ice.position = Vector3(0.0, 0.0, 0.0)
	_lv.add_child(ice)
	_check(ice.get_script() != null, "setup: IceSurface biên dịch thành công")
	if ice.get_script() == null:
		ice.queue_free()
		return
	await _f(2)

	_p.teleport(Vector3(-3.0, 0.1, 0.0), Vector3.RIGHT)
	await _f(4)
	var ice_decel: float = float(ice.get(&"decel_scale"))
	var ice_accel: float = float(ice.get(&"accel_scale"))
	var ice_turn: float = float(ice.get(&"turn_accel_scale"))
	var ice_speed: float = float(ice.get(&"max_speed_scale"))
	_check(is_equal_approx(_p.movement.ground_decel, _base_stats.ground_decel * ice_decel), "TC1: vào IceSurface giảm ground_decel đúng tỉ lệ")
	_check(is_equal_approx(_p.movement.ground_accel, _base_stats.ground_accel * ice_accel), "TC1: vào IceSurface giảm ground_accel đúng tỉ lệ")
	_check(is_equal_approx(_p.movement.turn_accel, _base_stats.turn_accel * ice_turn), "TC1: vào IceSurface giảm turn_accel đúng tỉ lệ")
	_check(is_equal_approx(_p.movement.max_speed, _base_stats.max_speed * ice_speed), "TC1: vào IceSurface đổi max_speed đúng tỉ lệ")

	var ice_slide: float = await _measure_slide_distance(Vector3(-3.0, 0.1, 0.0))
	_check(ice_slide > normal_slide * 1.5, "TC1: nhả phím trên băng trượt xa hơn sàn thường (băng=%.2f m, thường=%.2f m)" % [ice_slide, normal_slide])

	_p.teleport(Vector3(0.0, 0.1, 18.0), Vector3.FORWARD)
	await _f(4)
	_check(_p.movement == _base_stats, "TC1: rời IceSurface khôi phục đúng MovementStats gốc")
	ice.queue_free()
	await _f(2)


func _tc2_deep_snow(snow_scene: PackedScene) -> void:
	var normal_dash: float = await _measure_dash_distance(Vector3(0.0, 0.1, 18.0))
	await _wait(0.5)

	var snow: Area3D = snow_scene.instantiate() as Area3D
	snow.set(&"zone_size", Vector3(12.0, 2.0, 12.0))
	snow.position = Vector3(16.0, 0.0, 0.0)
	_lv.add_child(snow)
	await _f(2)

	var events: Array[bool] = []
	snow.connect(&"player_snow_changed", func(in_snow: bool) -> void: events.append(in_snow))

	_p.teleport(Vector3(16.0, 0.1, 0.0), Vector3.FORWARD)
	await _f(4)
	var snow_speed: float = float(snow.get(&"max_speed_scale"))
	var snow_accel: float = float(snow.get(&"accel_scale"))
	var snow_roll: float = float(snow.get(&"roll_speed_scale"))
	var eff_speed: float = _p.movement.max_speed * _p.get_terrain_speed()
	_check(events == [true], "TC2: vào DeepSnow phát player_snow_changed(true)")
	_check(is_equal_approx(eff_speed, _base_stats.max_speed * snow_speed * snow_roll), "TC2: vào DeepSnow giảm tốc độ thực tế đúng tỉ lệ")
	_check(is_equal_approx(_p.movement.ground_accel, _base_stats.ground_accel * snow_accel), "TC2: vào DeepSnow giảm ground_accel đúng tỉ lệ")
	_check(is_equal_approx(_p.get_terrain_speed(), snow_roll), "TC2: vào DeepSnow giảm terrain_speed cho roll/dash (%.2f)" % snow_roll)

	var snow_dash: float = await _measure_dash_distance(Vector3(13.0, 0.1, 0.0))
	_check(normal_dash > 1.5 and snow_dash < normal_dash * 0.7, "TC2: quãng roll trong tuyết sâu ngắn hơn sàn thường (tuyết=%.2f m, thường=%.2f m)" % [snow_dash, normal_dash])

	_p.teleport(Vector3(0.0, 0.1, 18.0), Vector3.FORWARD)
	await _f(4)
	_check(events == [true, false], "TC2: rời DeepSnow phát player_snow_changed(false)")
	_check(_p.movement == _base_stats and is_equal_approx(_p.get_terrain_speed(), 1.0), "TC2: rời DeepSnow khôi phục đúng MovementStats và terrain_speed gốc")
	snow.queue_free()
	await _f(2)


func _tc3_player_only(ice_scene: PackedScene, snow_scene: PackedScene) -> void:
	var ice: Area3D = ice_scene.instantiate() as Area3D
	ice.position = Vector3(-14.0, 0.0, 0.0)
	var snow: Area3D = snow_scene.instantiate() as Area3D
	snow.position = Vector3(-14.0, 0.0, 0.0)
	_lv.add_child(ice)
	_lv.add_child(snow)
	await _f(2)

	var ice_events: Array[bool] = []
	var snow_events: Array[bool] = []
	ice.connect(&"player_entered_ice", func(_player: Player) -> void: ice_events.append(true))
	snow.connect(&"player_snow_changed", func(_in_snow: bool) -> void: snow_events.append(true))

	var dummy := CharacterBody3D.new()
	dummy.collision_layer = 4
	dummy.collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	dummy.add_child(shape)
	dummy.position = Vector3(-14.0, 0.5, 0.0)
	_lv.add_child(dummy)
	await _f(6)

	_check(ice_events.is_empty() and snow_events.is_empty(), "TC3: CharacterBody3D khác (không phải Player) vào băng/tuyết bị bỏ qua")
	_check(_p.movement == _base_stats, "TC3: MovementStats của Player không bị ảnh hưởng")
	dummy.queue_free()
	ice.queue_free()
	snow.queue_free()
	await _f(2)


func _tc4_overlap_stack(ice_scene: PackedScene, snow_scene: PackedScene) -> void:
	var ice: Area3D = ice_scene.instantiate() as Area3D
	ice.set(&"zone_size", Vector3(6.0, 2.0, 6.0))
	ice.position = Vector3(-2.0, 0.0, -14.0)
	var snow: Area3D = snow_scene.instantiate() as Area3D
	snow.set(&"zone_size", Vector3(6.0, 2.0, 6.0))
	snow.position = Vector3(2.0, 0.0, -14.0)
	_lv.add_child(ice)
	_lv.add_child(snow)
	await _f(2)

	var ice_speed: float = float(ice.get(&"max_speed_scale"))
	var snow_speed: float = float(snow.get(&"max_speed_scale")) * float(snow.get(&"roll_speed_scale"))

	# Thứ tự 1: vào Ice -> vào vùng chồng (Ice+Snow) -> ra Ice (còn Snow) -> ra Snow (gốc)
	_p.teleport(Vector3(-3.5, 0.1, -14.0), Vector3.RIGHT)
	await _f(4)
	_check(is_equal_approx(_p.movement.max_speed * _p.get_terrain_speed(), _base_stats.max_speed * ice_speed), "TC4a: chỉ trong Ice")

	_p.teleport(Vector3(0.0, 0.1, -14.0), Vector3.RIGHT)
	await _f(4)
	_check(is_equal_approx(_p.movement.max_speed * _p.get_terrain_speed(), _base_stats.max_speed * ice_speed * snow_speed), "TC4a: chồng Ice + Snow nhân dồn đúng")

	_p.teleport(Vector3(3.5, 0.1, -14.0), Vector3.RIGHT)
	await _f(4)
	_check(is_equal_approx(_p.movement.max_speed * _p.get_terrain_speed(), _base_stats.max_speed * snow_speed), "TC4a: thoát Ice khi còn Snow -> giữ đúng Snow")

	_p.teleport(Vector3(0.0, 0.1, 18.0), Vector3.FORWARD)
	await _f(4)
	_check(_p.movement == _base_stats and is_equal_approx(_p.get_terrain_speed(), 1.0), "TC4a: thoát hết trả đúng MovementStats và terrain_speed gốc")

	# Thứ tự 2: vào Snow -> vào chồng -> ra Snow (còn Ice) -> ra Ice (gốc)
	_p.teleport(Vector3(3.5, 0.1, -14.0), Vector3.LEFT)
	await _f(4)
	_p.teleport(Vector3(0.0, 0.1, -14.0), Vector3.LEFT)
	await _f(4)
	_p.teleport(Vector3(-3.5, 0.1, -14.0), Vector3.LEFT)
	await _f(4)
	_check(is_equal_approx(_p.movement.max_speed * _p.get_terrain_speed(), _base_stats.max_speed * ice_speed), "TC4b: thoát Snow khi còn Ice -> giữ đúng Ice")

	_p.teleport(Vector3(0.0, 0.1, 18.0), Vector3.FORWARD)
	await _f(4)
	_check(_p.movement == _base_stats and is_equal_approx(_p.get_terrain_speed(), 1.0), "TC4b: thoát hết theo thứ tự ngược vẫn trả đúng MovementStats và terrain_speed gốc")
	ice.queue_free()
	snow.queue_free()
	await _f(2)


func _tc5_extreme_non_square(ice_scene: PackedScene) -> void:
	var ice: Area3D = ice_scene.instantiate() as Area3D
	ice.set(&"zone_size", Vector3(12.0, 2.0, 1.5))
	ice.set(&"decel_scale", 0.05)
	ice.position = Vector3(0.0, 0.0, 8.0)
	_lv.add_child(ice)
	await _f(2)

	_p.teleport(Vector3(5.0, 0.1, 8.0), Vector3.RIGHT)
	await _f(4)
	_check(is_equal_approx(_p.movement.ground_decel, _base_stats.ground_decel * 0.05), "TC5: vùng dẹt 12x1.5 m tại X=5.0 nhận decel_scale=0.05")

	_p.teleport(Vector3(0.0, 0.1, 9.6), Vector3.FORWARD)
	await _f(4)
	_check(_p.movement == _base_stats, "TC5: ngoài cạnh hẹp Z (z=9.6) không nhận hiệu ứng")
	ice.queue_free()
	await _f(2)


func _measure_slide_distance(start_pos: Vector3) -> float:
	_p.teleport(start_pos, Vector3.RIGHT)
	await _f(4)
	Input.action_press(&"move_right")
	await _wait(0.25)
	Input.action_release(&"move_right")
	var release_pos: Vector3 = _p.global_position
	await _wait(0.35)
	return _p.global_position.distance_to(release_pos)


func _measure_dash_distance(start_pos: Vector3) -> float:
	_p.teleport(start_pos, Vector3.RIGHT)
	await _f(5)
	var origin: Vector3 = _p.global_position
	Input.action_press(&"dash")
	await _f(2)
	Input.action_release(&"dash")
	await _wait(0.28)
	return origin.distance_to(_p.global_position)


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
	Input.action_release(&"move_right")
	Input.action_release(&"dash")
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
