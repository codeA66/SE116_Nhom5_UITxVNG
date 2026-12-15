extends Node
## Unit test Chặng 1: Cột Băng Giòn (IcePillar). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/ice_pillar/test_ice_pillar.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Cột nguyên chặn Player đi xuyên qua.
## UC2 Đánh đủ max_hits vào HurtboxComponent -> cột vỡ: tắt va chạm thân, ẩn mesh, phát signal shattered.
## UC3 Lúc vỡ gây sát thương nổ mảnh trong shatter_radius (mục tiêu ngoài bán kính không dính).
## UC4 respawn_delay = 0.0 -> vỡ vĩnh viễn không tự mọc lại.
## UC5 Thông số cực đoan: respawn_delay = 0.2, max_hits = 1 -> tự mọc lại, chặn lại và vỡ được tiếp.
##
## ===== TEST CASE =====
## TC1 (UC1)   Cột nguyên tại (0, 0, -6): test_move xuyên qua bị chặn (true), is_intact() == true.
## TC2 (UC2)   2 đòn chưa vỡ, đòn thứ 3 vỡ: is_intact() == false, shattered phát 1 lần, test_move xuyên qua trả false.
## TC3 (UC3)   Target gần (2.0 m) nhận đúng shatter_damage (2), target xa (5.0 m) nhận 0 sát thương.
## TC4 (UC4)   Cột respawn_delay = 0.0 sau 0.35 s vẫn chưa hồi.
## TC5 (UC5)   Cột respawn_delay = 0.2, max_hits = 1: vỡ 1 hit -> sau 0.3 s hồi lại (respawned, test_move bị chặn) -> vỡ tiếp 1 hit.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const ICE_PILLAR_PATH: String = "res://objects/ice_puzzle/ice_pillar/ice_pillar.tscn"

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

	var pillar_scene: PackedScene = load(ICE_PILLAR_PATH) as PackedScene
	_check(pillar_scene != null, "setup: tải được scene IcePillar")
	if pillar_scene == null:
		_finish()
		return

	await _tc1_to_tc4_permanent_pillar(pillar_scene)
	await _tc5_respawn_extreme(pillar_scene)
	_finish()


func _tc1_to_tc4_permanent_pillar(pillar_scene: PackedScene) -> void:
	var pillar: StaticBody3D = pillar_scene.instantiate() as StaticBody3D
	pillar.set(&"max_hits", 3)
	pillar.set(&"shatter_damage", 200)
	pillar.set(&"shatter_radius", 3.5)
	pillar.set(&"respawn_delay", 0.0)
	pillar.position = Vector3(0.0, 0.0, -6.0)
	_lv.add_child(pillar)

	var near_target := _make_dummy_target(Vector3(2.0, 0.0, -6.0), 500)
	var far_target := _make_dummy_target(Vector3(5.0, 0.0, -6.0), 500)
	_lv.add_child(near_target)
	_lv.add_child(far_target)
	await _f(4)

	var shattered_events: Array[bool] = []
	pillar.connect(&"shattered", func() -> void: shattered_events.append(true))

	_p.teleport(Vector3(0.0, 0.2, -4.0), Vector3.FORWARD)
	await _f(4)
	_check(bool(pillar.call(&"is_intact")) == true, "TC1: cột mới tạo is_intact() == true")
	_check(_p.test_move(_p.global_transform, Vector3(0.0, 0.0, -4.0)), "TC1: cột nguyên chặn player đi xuyên qua")

	var hurtbox: HurtboxComponent = pillar.get_node("HurtboxComponent") as HurtboxComponent
	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.FORWARD, _p))
	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.FORWARD, _p))
	await _f(2)
	_check(bool(pillar.call(&"is_intact")) == true and shattered_events.is_empty(), "TC2: 2 hit chưa vỡ cột (max_hits=3)")

	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.FORWARD, _p))
	await _f(4)
	_check(bool(pillar.call(&"is_intact")) == false and shattered_events.size() == 1, "TC2: hit thứ 3 vỡ cột, shattered phát 1 lần")
	_check(not _p.test_move(_p.global_transform, Vector3(0.0, 0.0, -4.0)), "TC2: cột vỡ tắt va chạm, player đi qua được")

	var near_hp: HealthComponent = near_target.get_node("HealthComponent") as HealthComponent
	var far_hp: HealthComponent = far_target.get_node("HealthComponent") as HealthComponent
	_check(near_hp.current_health == 300, "TC3: mục tiêu trong bán kính (2.0 m < 3.5 m) mất đúng 200 máu (còn %d)" % near_hp.current_health)
	_check(far_hp.current_health == 500, "TC3: mục tiêu ngoài bán kính (5.0 m > 3.5 m) không mất máu (còn %d)" % far_hp.current_health)

	await _wait(0.35)
	_check(bool(pillar.call(&"is_intact")) == false, "TC4: respawn_delay = 0.0 không tự hồi")

	near_target.queue_free()
	far_target.queue_free()
	pillar.queue_free()
	await _f(2)


func _tc5_respawn_extreme(pillar_scene: PackedScene) -> void:
	var pillar: StaticBody3D = pillar_scene.instantiate() as StaticBody3D
	pillar.set(&"max_hits", 1)
	pillar.set(&"shatter_damage", 100)
	pillar.set(&"respawn_delay", 0.2)
	pillar.position = Vector3(0.0, 0.0, -10.0)
	_lv.add_child(pillar)
	await _f(3)

	var respawn_events: Array[bool] = []
	pillar.connect(&"respawned", func() -> void: respawn_events.append(true))

	var hurtbox: HurtboxComponent = pillar.get_node("HurtboxComponent") as HurtboxComponent
	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.FORWARD, _p))
	await _f(3)
	_check(bool(pillar.call(&"is_intact")) == false, "TC5: max_hits=1 vỡ ngay sau 1 hit")

	await _wait(0.3)
	await _f(2)
	_check(bool(pillar.call(&"is_intact")) == true and respawn_events.size() == 1, "TC5: sau respawn_delay=0.2 cột mọc lại và phát respawned")
	_p.teleport(Vector3(0.0, 0.2, -8.0), Vector3.FORWARD)
	await _f(3)
	_check(_p.test_move(_p.global_transform, Vector3(0.0, 0.0, -4.0)), "TC5: cột mọc lại bật lại va chạm chặn player")

	hurtbox.receive_hit(DamageInfo.new(1, DamageInfo.Type.PHYSICAL, Vector3.FORWARD, _p))
	await _f(3)
	_check(bool(pillar.call(&"is_intact")) == false, "TC5: cột mọc lại vỡ được lần 2")
	pillar.queue_free()
	await _f(2)


func _make_dummy_target(pos: Vector3, hp_max: int) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var health := HealthComponent.new()
	health.name = &"HealthComponent"
	health.max_health = hp_max
	root.add_child(health)

	var hurtbox := HurtboxComponent.new()
	hurtbox.name = &"HurtboxComponent"
	hurtbox.health = health
	hurtbox.collision_layer = 4
	hurtbox.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	hurtbox.add_child(shape)
	root.add_child(hurtbox)
	return root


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
