extends Node
## Unit test Chặng 1: Bão Tuyết Chu Kỳ (BlizzardZone). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/blizzard_zone/test_blizzard_zone.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Chu kỳ bão tự chuyển đúng thứ tự IDLE -> WARNING -> ACTIVE -> IDLE và phát signal phase_changed.
## UC2 Khi ACTIVE và player ở trong vùng không có vật che: player bị đẩy theo wind_direction và bị làm chậm (slow_scale).
## UC3 Vùng dẹt 14.0 x 2.0 m: ngoài cạnh hẹp Z không bị đẩy hay làm chậm.
## UC4 Nấp sau IcePillar ngược chiều gió -> is_player_sheltered() == true, không bị đẩy; khi IcePillar vỡ giữa bão -> mất che và bị đẩy ngay.
##
## ===== TEST CASE =====
## TC1 (UC1)   Chu kỳ 0.15 / 0.15 / 0.35 s: quan sát đủ chuỗi phase [0, 1, 2, 0] (IDLE -> WARNING -> ACTIVE -> IDLE).
## TC2 (UC2)   ACTIVE không che: is_player_sheltered() == false, vị trí X tăng rõ rệt theo gió (+X), max_speed giảm theo slow_scale.
## TC3 (UC3)   Vùng 14.0 x 4.0 x 2.0 m: đứng ngoài cạnh Z (z = 2.2) khi ACTIVE không bị đẩy và giữ MovementStats gốc.
## TC4 (UC4)   Đặt IcePillar ở (-2, 0, 0), player ở (0, 0.1, 0), gió (+X): được che (x giữ yên); phá vỡ cột -> mất che, bị đẩy theo +X.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const BLIZZARD_PATH: String = "res://objects/ice_puzzle/blizzard_zone/blizzard_zone.tscn"
const ICE_PILLAR_PATH: String = "res://objects/ice_puzzle/ice_pillar/ice_pillar.tscn"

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

	var blizzard_scene: PackedScene = load(BLIZZARD_PATH) as PackedScene
	var pillar_scene: PackedScene = load(ICE_PILLAR_PATH) as PackedScene
	_check(blizzard_scene != null and pillar_scene != null, "setup: tải được scene BlizzardZone và IcePillar")
	if blizzard_scene == null or pillar_scene == null:
		_finish()
		return

	await _tc1_cycle_transitions(blizzard_scene)
	await _tc2_and_tc3_push_and_nonsquare(blizzard_scene)
	await _tc4_shelter_and_pillar_break(blizzard_scene, pillar_scene)
	_finish()


func _tc1_cycle_transitions(blizzard_scene: PackedScene) -> void:
	var bz: Area3D = blizzard_scene.instantiate() as Area3D
	bz.set(&"rest_duration", 0.15)
	bz.set(&"warn_duration", 0.15)
	bz.set(&"active_duration", 0.35)
	bz.set(&"start_phase", 0)
	bz.position = Vector3(0.0, 0.0, -18.0)
	_lv.add_child(bz)
	_check(bz.get_script() != null, "setup: BlizzardZone biên dịch thành công")
	if bz.get_script() == null:
		bz.queue_free()
		return

	var phases: Array[int] = [int(bz.call(&"get_phase"))]
	bz.connect(&"phase_changed", func(p: int) -> void: phases.append(p))
	await _wait(0.75)

	_check(phases.size() >= 4 and phases[0] == 0 and phases[1] == 1 and phases[2] == 2 and phases[3] == 0,
		"TC1: chu kỳ chuyển đúng IDLE(0)->WARNING(1)->ACTIVE(2)->IDLE(0), thực tế=%s" % str(phases))
	bz.queue_free()
	await _f(2)


func _tc2_and_tc3_push_and_nonsquare(blizzard_scene: PackedScene) -> void:
	var bz: Area3D = blizzard_scene.instantiate() as Area3D
	bz.set(&"zone_size", Vector3(14.0, 4.0, 2.0))
	bz.set(&"wind_direction", Vector3(1.0, 0.0, 0.0))
	bz.set(&"push_speed", 5.0)
	bz.set(&"slow_scale", 0.7)
	bz.set(&"rest_duration", 10.0)
	bz.set(&"warn_duration", 10.0)
	bz.set(&"active_duration", 10.0)
	bz.set(&"start_phase", 2)
	bz.position = Vector3(0.0, 0.0, 0.0)
	_lv.add_child(bz)
	await _f(2)

	_p.teleport(Vector3(-2.0, 0.1, 0.0), Vector3.FORWARD)
	await _f(4)
	var start_x: float = _p.global_position.x
	_check(bool(bz.call(&"is_player_sheltered")) == false, "TC2: ngoài trời trống is_player_sheltered() == false")
	_check(is_equal_approx(_p.movement.max_speed, _base_stats.max_speed * 0.7), "TC2: bão ACTIVE làm chậm player theo slow_scale")
	await _wait(0.25)
	var dx: float = _p.global_position.x - start_x
	_check(dx > 0.5, "TC2: bão ACTIVE đẩy player theo +X (dx=%.2f m)" % dx)

	# TC3: đứng ngoài cạnh hẹp Z của vùng 14x2 m (chờ quán tính gió từ TC2 tan hết rồi mới đo)
	_p.teleport(Vector3(0.0, 0.1, 2.2), Vector3.FORWARD)
	await _wait(0.3)
	if _p.wind_receiver != null:
		_p.wind_receiver.clear_push()
	await _f(4)
	var outside_x: float = _p.global_position.x
	await _wait(0.2)
	var outside_dx: float = absf(_p.global_position.x - outside_x)
	_check(outside_dx < 0.05, "TC3: đứng ngoài cạnh hẹp Z không bị gió đẩy (dx=%.3f m)" % outside_dx)
	_check(_p.movement == _base_stats, "TC3: đứng ngoài vùng khôi phục MovementStats gốc")
	bz.queue_free()
	await _f(2)


func _tc4_shelter_and_pillar_break(blizzard_scene: PackedScene, pillar_scene: PackedScene) -> void:
	var bz: Area3D = blizzard_scene.instantiate() as Area3D
	bz.set(&"zone_size", Vector3(12.0, 4.0, 8.0))
	bz.set(&"wind_direction", Vector3(1.0, 0.0, 0.0))
	bz.set(&"push_speed", 5.0)
	bz.set(&"shelter_check_distance", 8.0)
	bz.set(&"rest_duration", 10.0)
	bz.set(&"warn_duration", 10.0)
	bz.set(&"active_duration", 10.0)
	bz.set(&"start_phase", 2)
	bz.position = Vector3(0.0, 0.0, -8.0)
	_lv.add_child(bz)

	var pillar: StaticBody3D = pillar_scene.instantiate() as StaticBody3D
	pillar.set(&"max_hits", 1)
	pillar.set(&"shatter_damage", 0)
	pillar.set(&"respawn_delay", 0.0)
	pillar.position = Vector3(-2.0, 0.0, -8.0)
	_lv.add_child(pillar)
	await _f(3)

	_p.teleport(Vector3(0.2, 0.1, -8.0), Vector3.FORWARD)
	await _f(6)
	var sheltered_x: float = _p.global_position.x
	_check(bool(bz.call(&"is_player_sheltered")) == true, "TC4: đứng xuôi gió sau IcePillar -> is_player_sheltered() == true")
	await _wait(0.25)
	_check(absf(_p.global_position.x - sheltered_x) < 0.05, "TC4: khi được che không bị gió đẩy (dx=%.3f m)" % (_p.global_position.x - sheltered_x))

	var hurtbox: HurtboxComponent = pillar.get_node("HurtboxComponent") as HurtboxComponent
	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.LEFT, _p))
	await _f(4)
	_check(bool(bz.call(&"is_player_sheltered")) == false, "TC4: cột vỡ giữa bão -> mất che chắn ngay")
	var exposed_x: float = _p.global_position.x
	await _wait(0.25)
	_check(_p.global_position.x - exposed_x > 0.5, "TC4: mất che chắn bị gió đẩy theo +X (dx=%.2f m)" % (_p.global_position.x - exposed_x))

	pillar.queue_free()
	bz.queue_free()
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
