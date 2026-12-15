extends Node
## Unit test cho 4 cơ chế mới: FallingIcicle, IceChute, WarmBrazier (+ ColdZone), GroundIceWave. Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice_hazards/test_ice_hazards.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 FallingIcicle: mặc định ở chế độ TREMOR (không tự rơi), chỉ chuyển REST -> WARN -> rơi nổ khi có rung chấn trong tầm nghe; tuân thủ cooldown.
## UC2 IceChute: đẩy trượt nhanh theo slide_direction và giảm ma sát khi ở bên trong; ngoài cạnh hẹp Z không bị ảnh hưởng.
## UC3 WarmBrazier + ColdZone: đứng trong vùng ấm của lò sưởi không bị lạnh/mất máu; rời vùng ấm trong ColdZone bị làm chậm và rút máu.
## UC4 GroundIceWave: phóng sóng băng theo chu kỳ, gây sát thương player trên đường đi và sinh mảng IceSurface tạm tự tan sau patch_duration.
## UC5 IcicleTremorController (toàn map): lắng nghe rung chấn từ IcePillar vỡ hoặc IceCharger đâm tường/cột -> thả đợt chông có cảnh báo, không lặp dây chuyền và tôn trọng cooldown.
##
## ===== TEST CASE =====
## TC1 (UC1)   FallingIcicle (mode=TREMOR, listen=12 m, warn=0.15, cooldown=0.45, radius=2.0, dmg=2): yên tĩnh 0.25 s không rơi; rung chấn xa (30 m) không rơi; rung chấn gần (3 m) gây 2 dmg tại 1.2 m, 0 dmg tại 4.5 m; rung chấn lại trong cooldown bị bỏ qua.
## TC2 (UC2)   IceChute dẹt 10x2x2 m (slide=+X, push_speed=6.0): bên trong trôi > 0.5 m và giảm ground_decel; ngoài Z khôi phục gốc.
## TC3 (UC3)   ColdZone + WarmBrazier (warm_radius=3.0): đứng sát lò giữ nguyên 4 máu và is_chilled=false; đi ra ngoài lò mất máu và is_chilled=true.
## TC4 (UC4)   GroundIceWave (interval=0.2, speed=14, dist=6, patch_duration=0.25): phát wave_launched & patch_spawned, gây damage và mảng băng tự tan.
## TC5 (UC5)   IcicleTremorController (drop=3, warn=0.12, cooldown=0.45): yên tĩnh 0.2 s -> 0 đợt; IcePillar.shatter() -> thả đợt (count>=1) và không kích hoạt dây chuyền sau nổ; shatter lại trong cooldown bị bỏ qua; hết cooldown gọi IceCharger.notify_crashed() -> thả đợt thứ 2.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const ICICLE_PATH: String = "res://objects/ice_hazards/falling_icicle/falling_icicle.tscn"
const CHUTE_PATH: String = "res://objects/ice_hazards/ice_chute/ice_chute.tscn"
const BRAZIER_PATH: String = "res://objects/ice_hazards/warm_brazier/warm_brazier.tscn"
const WAVE_PATH: String = "res://objects/ice_hazards/ground_ice_wave/ground_ice_wave.tscn"
const TREMOR_CTRL_PATH: String = "res://objects/ice_hazards/icicle_tremor_controller/icicle_tremor_controller.tscn"
const PILLAR_PATH: String = "res://objects/ice_puzzle/ice_pillar/ice_pillar.tscn"
const CHARGER_PATH: String = "res://entities/enemies/ice/ice_charger/ice_charger.tscn"
const TremorBus := preload("res://objects/ice_hazards/_base/ice_tremor_bus.gd")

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

	var s_icicle: PackedScene = load(ICICLE_PATH) as PackedScene
	var s_chute: PackedScene = load(CHUTE_PATH) as PackedScene
	var s_brazier: PackedScene = load(BRAZIER_PATH) as PackedScene
	var s_wave: PackedScene = load(WAVE_PATH) as PackedScene
	_check(s_icicle != null and s_chute != null and s_brazier != null and s_wave != null, "setup: tải được đủ 4 scene cơ chế mới")
	if s_icicle == null or s_chute == null or s_brazier == null or s_wave == null:
		_finish()
		return

	await _tc1_falling_icicle(s_icicle)
	await _tc2_ice_chute(s_chute)
	await _tc3_warm_brazier(s_brazier)
	await _tc4_ground_ice_wave(s_wave)
	await _tc5_tremor_controller()
	_finish()


func _tc1_falling_icicle(s_icicle: PackedScene) -> void:
	var icicle: Node3D = s_icicle.instantiate() as Node3D
	icicle.set(&"warn_duration", 0.15)
	icicle.set(&"impact_radius", 2.0)
	icicle.set(&"impact_damage", 200)
	icicle.set(&"listen_radius", 12.0)
	icicle.set(&"tremor_cooldown", 0.45)
	icicle.position = Vector3(0.0, 0.0, -6.0)
	_lv.add_child(icicle)
	_check(icicle.get_script() != null, "setup: FallingIcicle biên dịch thành công")
	if icicle.get_script() == null:
		icicle.queue_free()
		return
	_check(int(icicle.get(&"trigger_mode")) == 0, "TC1: mặc định FallingIcicle dùng chế độ TREMOR (0)")

	var near_target := _make_dummy_target(Vector3(1.2, 0.0, -6.0), 500)
	var far_target := _make_dummy_target(Vector3(4.5, 0.0, -6.0), 500)
	_lv.add_child(near_target)
	_lv.add_child(far_target)

	var impacts: Array[int] = []
	icicle.connect(&"impacted", func(_pos: Vector3, hits: int) -> void: impacts.append(hits))

	# Yên tĩnh -> không tự rơi
	await _wait(0.25)
	_check(impacts.is_empty() and int(icicle.call(&"get_phase")) == 0, "TC1: không có rung chấn thì chông băng không tự rơi")

	# Rung chấn ngoài tầm nghe -> bỏ qua
	TremorBus.emit_tremor(Vector3(30.0, 0.0, -6.0), 10.0, 1.0, null)
	await _f(2)
	_check(int(icicle.call(&"get_phase")) == 0, "TC1: rung chấn ngoài listen_radius không kích hoạt chông")

	# Rung chấn trong tầm nghe -> WARN -> nổ rơi
	TremorBus.emit_tremor(Vector3(3.0, 0.0, -6.0), 12.0, 1.0, null)
	_check(int(icicle.call(&"get_phase")) == 1, "TC1: rung chấn trong tầm chuyển chông sang pha WARN")
	for i: int in 20:
		if not impacts.is_empty():
			break
		await _wait(0.05)

	var near_hp: HealthComponent = near_target.get_node("HealthComponent") as HealthComponent
	var far_hp: HealthComponent = far_target.get_node("HealthComponent") as HealthComponent
	_check(not impacts.is_empty(), "TC1: FallingIcicle rơi sau WARN và phát signal impacted")
	_check(near_hp.current_health == 300, "TC1: mục tiêu trong bán kính (1.2 m) mất 200 máu (còn %d)" % near_hp.current_health)
	_check(far_hp.current_health == 500, "TC1: mục tiêu ngoài bán kính (4.5 m) không mất máu (còn %d)" % far_hp.current_health)

	# Rung chấn lại ngay trong cooldown -> bỏ qua
	TremorBus.emit_tremor(Vector3(1.0, 0.0, -6.0), 12.0, 1.0, null)
	await _f(2)
	_check(int(icicle.call(&"get_phase")) == 0, "TC1: rung chấn lặp lại trong cooldown bị bỏ qua")

	near_target.queue_free()
	far_target.queue_free()
	icicle.queue_free()
	await _f(2)


func _tc2_ice_chute(s_chute: PackedScene) -> void:
	var chute: Area3D = s_chute.instantiate() as Area3D
	chute.set(&"zone_size", Vector3(10.0, 2.0, 2.0))
	chute.set(&"slide_direction", Vector3(1.0, 0.0, 0.0))
	chute.set(&"push_speed", 6.0)
	chute.position = Vector3(0.0, 0.0, -12.0)
	_lv.add_child(chute)
	_check(chute.get_script() != null, "setup: IceChute biên dịch thành công")
	if chute.get_script() == null:
		chute.queue_free()
		return
	await _f(2)

	_p.teleport(Vector3(-2.0, 0.1, -12.0), Vector3.FORWARD)
	await _f(3)
	var start_x: float = _p.global_position.x
	_check(_p.movement.ground_decel < _base_stats.ground_decel, "TC2: vào IceChute giảm ma sát ground_decel")
	await _wait(0.25)
	var dx: float = _p.global_position.x - start_x
	_check(dx > 0.5, "TC2: IceChute đẩy trượt theo +X (dx=%.2f m)" % dx)

	# Rời cạnh hẹp Z
	_p.teleport(Vector3(0.0, 0.1, -9.8), Vector3.FORWARD)
	await _wait(0.3)
	if _p.wind_receiver != null:
		_p.wind_receiver.clear_push()
	await _f(4)
	var out_x: float = _p.global_position.x
	await _wait(0.2)
	_check(absf(_p.global_position.x - out_x) < 0.05 and _p.movement == _base_stats, "TC2: ngoài cạnh hẹp Z không bị đẩy và trả MovementStats gốc")

	chute.queue_free()
	await _f(2)


func _tc3_warm_brazier(s_brazier: PackedScene) -> void:
	var brazier: Node3D = s_brazier.instantiate() as Node3D
	brazier.set(&"warm_radius", 3.0)
	brazier.position = Vector3(0.0, 0.0, 0.0)
	_lv.add_child(brazier)
	_check(brazier.get_script() != null, "setup: WarmBrazier biên dịch thành công")
	if brazier.get_script() == null:
		brazier.queue_free()
		return

	var cold := ColdZone.new()
	cold.collision_layer = 0
	cold.collision_mask = 2
	cold.damage_interval = 0.12
	cold.min_health = 1
	var wz: WarmZone = brazier.call(&"get_warm_zone") as WarmZone
	var zones: Array[WarmZone] = [wz]
	cold.warm_zones = zones
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16.0, 3.0, 16.0)
	col.shape = box
	col.position = Vector3(0.0, 1.5, 0.0)
	cold.add_child(col)
	_lv.add_child(cold)
	await _f(2)

	_p.health.heal_full()
	_p.teleport(Vector3(1.6, 0.1, 0.0), Vector3.FORWARD)
	await _wait(0.35)
	_check(not cold.is_chilled and _p.health.current_health == _p.health.max_health, "TC3: đứng trong WarmBrazier không bị lạnh/mất máu (hp=%d)" % _p.health.current_health)

	_p.teleport(Vector3(5.5, 0.1, 0.0), Vector3.FORWARD)
	await _wait(0.35)
	_check(cold.is_chilled and _p.health.current_health < _p.health.max_health, "TC3: rời WarmBrazier trong ColdZone bị lạnh và mất máu (hp=%d)" % _p.health.current_health)

	_p.teleport(Vector3(0.0, 0.1, 16.0), Vector3.FORWARD)
	await _f(3)
	cold.queue_free()
	brazier.queue_free()
	await _f(2)


func _tc4_ground_ice_wave(s_wave: PackedScene) -> void:
	var wave: Node3D = s_wave.instantiate() as Node3D
	wave.set(&"wave_interval", 0.2)
	wave.set(&"wave_speed", 14.0)
	wave.set(&"wave_distance", 6.0)
	wave.set(&"wave_direction", Vector3(1.0, 0.0, 0.0))
	wave.set(&"patch_duration", 0.25)
	wave.position = Vector3(-4.0, 0.0, 8.0)
	_lv.add_child(wave)
	_check(wave.get_script() != null, "setup: GroundIceWave biên dịch thành công")
	if wave.get_script() == null:
		wave.queue_free()
		return

	var launched: Array[bool] = []
	var patches: Array[Area3D] = []
	wave.connect(&"wave_launched", func() -> void: launched.append(true))
	wave.connect(&"patch_spawned", func(patch: Area3D) -> void: patches.append(patch))

	var hurtbox: HurtboxComponent = _p.get_node("HurtboxComponent") as HurtboxComponent
	hurtbox.set(&"_invincible_timer", 0.0)
	_p.health.heal_full()
	var start_hp: int = _p.health.current_health
	_p.teleport(Vector3(-0.5, 0.1, 8.0), Vector3.FORWARD)

	for i: int in 25:
		if not patches.is_empty():
			break
		await _wait(0.05)
	await _f(2)

	_check(not launched.is_empty(), "TC4: GroundIceWave phát wave_launched")
	_check(_p.health.current_health < start_hp, "TC4: sóng băng gây sát thương Player (%d -> %d)" % [start_hp, _p.health.current_health])
	_check(not patches.is_empty(), "TC4: sóng băng tạo mảng băng tạm (patch_spawned)")
	_check(_p.movement.ground_decel < _base_stats.ground_decel, "TC4: mảng băng tạm giảm ground_decel của Player")

	await _wait(0.35)
	_check(_p.movement == _base_stats, "TC4: mảng băng tạm tự tan sau patch_duration và khôi phục MovementStats")

	_p.get_node("HurtboxComponent").set_invincible(9999.0)
	wave.queue_free()
	await _f(2)


func _tc5_tremor_controller() -> void:
	var s_ctrl: PackedScene = load(TREMOR_CTRL_PATH) as PackedScene
	var s_pillar: PackedScene = load(PILLAR_PATH) as PackedScene
	var s_charger: PackedScene = load(CHARGER_PATH) as PackedScene
	_check(s_ctrl != null and s_pillar != null and s_charger != null, "TC5 setup: tải được IcicleTremorController, IcePillar, IceCharger")
	if s_ctrl == null or s_pillar == null or s_charger == null:
		return

	var ctrl: Node3D = s_ctrl.instantiate() as Node3D
	ctrl.set(&"drop_count", 3)
	ctrl.set(&"warn_duration", 0.12)
	ctrl.set(&"cooldown", 0.25)
	ctrl.set(&"activation_radius", 24.0)
	ctrl.set(&"spawn_radius", 6.0)
	ctrl.set(&"min_spacing", 2.5)
	ctrl.set(&"tremor_threshold", 10.0)
	ctrl.set(&"decay_delay", 0.25)
	ctrl.set(&"decay_rate", 24.0)
	ctrl.set(&"icicle_impact_tremor_points", 1.5)
	_lv.add_child(ctrl)
	await _f(2)

	var waves: Array[int] = []
	var meter_events: Array[Vector2] = []
	ctrl.connect(&"wave_triggered", func(_origin: Vector3, count: int) -> void: waves.append(count))
	_check(ctrl.has_signal(&"tremor_changed") and ctrl.has_method(&"get_tremor_points"), "TC5 setup: IcicleTremorController co he thong diem tremor")
	if not ctrl.has_signal(&"tremor_changed") or not ctrl.has_method(&"get_tremor_points"):
		ctrl.queue_free()
		return
	ctrl.connect(&"tremor_changed", func(cur: float, thr: float) -> void: meter_events.append(Vector2(cur, thr)))

	# 1. Yên tĩnh -> không có điểm và không thả chông
	await _wait(0.2)
	_check(waves.is_empty() and float(ctrl.call(&"get_tremor_points")) == 0.0, "TC5: yen tinh -> 0 diem, 0 dot chong")

	# 2. Phá 1 cột băng (+4 điểm < ngưỡng 10) -> cộng điểm nhưng CHƯA thả chông
	_p.teleport(Vector3(0.0, 0.1, -10.0), Vector3.FORWARD)
	await _f(2)
	var pillar1: Node3D = s_pillar.instantiate() as Node3D
	pillar1.position = Vector3(2.0, 0.0, -12.0)
	pillar1.set(&"tremor_intensity", 4.0)
	_lv.add_child(pillar1)
	await _f(2)
	pillar1.call(&"shatter", _p)
	await _f(2)
	var pts_after_one: float = float(ctrl.call(&"get_tremor_points"))
	_check(waves.is_empty() and absf(pts_after_one - 4.0) < 0.05, "TC5: 1 cot bang vo cong 4.0 diem va chua du moc 10.0 (pts=%.2f)" % pts_after_one)

	# 3. Quái lao tông tường (+6 điểm -> tổng 10.0) -> đạt mốc thả đợt 1 và trừ 10.0 điểm
	var charger: Node3D = s_charger.instantiate() as Node3D
	charger.position = Vector3(0.0, 0.0, -14.0)
	charger.set(&"crash_tremor_intensity", 6.0)
	_lv.add_child(charger)
	await _f(2)
	charger.call(&"notify_crashed", null)
	await _f(2)
	_check(waves.size() == 1 and waves[0] >= 1 and float(ctrl.call(&"get_tremor_points")) < 1.0, "TC5: dat moc 10 diem -> tha dot chong va tru moc (waves=%d, pts=%.2f)" % [waves.size(), float(ctrl.call(&"get_tremor_points"))])

	# 4. Đợi 3 chông vừa thả rơi chạm đất -> cộng điểm tremor nhỏ (3 * 1.5 = 4.5) nhưng không lặp vô hạn
	await _wait(0.28)
	var pts_after_icicles: float = float(ctrl.call(&"get_tremor_points"))
	_check(waves.size() == 1 and pts_after_icicles >= 3.0 and pts_after_icicles < 10.0, "TC5: chong bang roi cham dat cong them tremor nho (pts=%.2f, waves=%d)" % [pts_after_icicles, waves.size()])

	# 5. Yên tĩnh qua decay_delay -> điểm tremor tự giảm về 0
	await _wait(0.60)
	var pts_after_decay: float = float(ctrl.call(&"get_tremor_points"))
	_check(pts_after_decay < 0.5, "TC5: yen tinh lau -> diem tremor tu giam (pts=%.2f)" % pts_after_decay)

	# 6. IceCharger lao húc trúng IceCharger khác -> húc văng + gây dmg + tự dừng Stunned + cộng điểm tremor
	ctrl.call(&"reset_tremor")
	var victim: Node3D = s_charger.instantiate() as Node3D
	victim.position = Vector3(0.0, 0.0, -17.0)
	_lv.add_child(victim)
	await _f(1)
	if victim.get(&"sensor") != null:
		(victim.get(&"sensor") as Area3D).monitoring = false
	victim.set(&"target", null)
	charger.position = Vector3(0.0, 0.0, -14.0)
	charger.velocity = Vector3.ZERO
	_p.teleport(Vector3(0.0, 0.1, -24.0), Vector3.FORWARD)
	await _f(2)
	var victim_hp_before: int = (victim.get_node("HealthComponent") as HealthComponent).current_health
	var victim_z_before: float = victim.global_position.z
	charger.set(&"target", _p)
	charger.set(&"ram_enemy_tremor_points", 5.0)
	charger.state_machine.transition_to(&"ChargeAttack")
	for i: int in 90:
		await _f(1)
		if charger.state_machine.current_state != null and charger.state_machine.current_state.name == &"Stunned":
			break
	await _f(4)
	var victim_hp_after: int = (victim.get_node("HealthComponent") as HealthComponent).current_health
	var charger_state: StringName = charger.state_machine.current_state.name if charger.state_machine.current_state != null else &""
	var pts_after_ram: float = float(ctrl.call(&"get_tremor_points"))
	_check(
		charger_state == &"Stunned" and victim_hp_after < victim_hp_before and victim.global_position.z < victim_z_before - 0.15 and pts_after_ram >= 4.5,
		"TC5: IceCharger tong quai khac -> huc vang (dz=%.2f), tru mau (%d->%d), dung Stunned (%s), +tremor (%.2f)" % [victim.global_position.z - victim_z_before, victim_hp_before, victim_hp_after, charger_state, pts_after_ram]
	)

	# 7. IceCharger gây sát thương Player -> cộng thêm hit_player_tremor_points
	ctrl.call(&"reset_tremor")
	var p_hurtbox: HurtboxComponent = _p.get_node("HurtboxComponent") as HurtboxComponent
	p_hurtbox.set(&"_invincible_timer", 0.0)
	charger.set(&"hit_player_tremor_points", 4.0)
	charger.call(&"notify_hit_player", _p)
	_check(float(ctrl.call(&"get_tremor_points")) >= 3.9, "TC5: IceCharger tong Player cong diem tremor (pts=%.2f)" % float(ctrl.call(&"get_tremor_points")))

	await _wait(0.15)
	p_hurtbox.set_invincible(9999.0)
	victim.queue_free()
	charger.queue_free()
	pillar1.queue_free()
	ctrl.queue_free()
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
