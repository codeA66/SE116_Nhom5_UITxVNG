extends Node3D
## Test ký ức "Đêm đóng cổng" trong tầng 2 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1  Chưa có ấn gió của Gấu -> phòng 27 không có linh hồn, không bấm vào ký ức được, chưa thấy đèn và bùa.
## UC2  Vừa có ấn -> linh hồn hiện ngay ở chỗ chờ; đứng xa không bấm được, đứng gần bấm được thì vào ký ức, đầy máu.
## UC3  Gió: cú thổi từ phía cầu mở cổng; thổi ngược từ trong ra không tính. Lốc xoáy cũng đẩy được cổng. Hết thổi thì khép dần.
## UC4  Người chạy tới lúc khe hẹp thì đứng chờ, mực bò lên người; khe đủ rộng thì vào, đèn của họ sáng, chuông cao dần,
##      cáo được trả linh lực. Cổng khép không bao giờ làm thua.
## UC5  Không ai thổi: cổng tự rung gợi ý, lâu quá thì tự mở đủ cho người vào (không kẹt).
## UC6  Đợt 2, 3: người bị gọi hoá quái ngay chỗ họ đứng; hạ quái thì họ tỉnh, chạy tiếp vào cổng. Đợt sau gắt hơn đợt trước.
## UC7  Đợt cuối: một mình thổi không nổi; 4 người đã được cứu quay ra ghé vai; cú thổi cùng lúc bung cổng, tất cả vào.
## UC8  Người cầm đèn dừng lại chặn bão, người giữ cổng quay vào, cổng sập, im lặng, ba tiếng gõ, để đèn lại, tan qua cửa;
##      đèn cuối trong sân sáng. Camera trả về cáo trước khi mực loang.
## UC9  Về phòng 27: trời, cảnh, máu, linh lực như lúc vào; đèn và Bùa Ưng Nhãn hiện ra; linh hồn tan đi; chỉ xem một lần.
## UC10 Chết trong ký ức -> dựng lại từ đầu, chưa tính là đã xem.
## UC11 Bỏ qua từ menu -> vẫn tính đã xem, vẫn có đèn và bùa. Vào lại khu: đèn và bùa còn đó, không còn linh hồn.
## UC12 Đứng yên suốt (không thổi, bất tử) -> đợt cuối vẫn qua được.
## UC14 Hết sạch linh lực -> chém hình nộm trong sân là có lại, không phải đợi nhịp hồi.
## UC13 Thông số cực đoan: khép trong 0.2 s, thổi mở 1.0, mở 110 độ -> không vượt 0..1, không kẹt.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_2.tscn"
const SEAL := &"level_1.bear_wind_seal"
const SEEN := &"memory.closing_gate"
const LIMIT := 40.0

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _portal: MemoryPortal
var _guide: SpiritGuide
var _keepsake: MemoryKeepsake
var _charm: CharmPickup


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


## Chạy từng phần song song cho nhanh: thêm "-- story", "-- idle" hoặc "-- skip"; không ghi gì = chạy hết
func _run() -> void:
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	if parts.is_empty() or parts.has("story"):
		await _story()
	if parts.is_empty() or parts.has("idle"):
		await _load_zone([SEAL])
		await _uc5_uc12_idle()
	if parts.is_empty() or parts.has("skip"):
		await _uc13_extreme()
		await _load_zone([SEAL])
		await _uc11_skip()
		await _load_zone([SEAL, SEEN])
		await _uc11_reload()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _story() -> void:
	await _load_zone([])
	await _uc1_uc2_enter()
	if _portal.is_inside_memory():
		await _uc10_death()
		await _uc3_wind()
		await _uc14_dummy()
		await _uc4_first_wave()
		await _uc6_waves()
		await _uc7_together()
		await _uc8_farewell()
		await _uc9_back()


func _load_zone(flags: Array[StringName]) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
	GameState.replace_progress(PlayerProgress.new())
	for flag: StringName in flags:
		GameState.set_flag(flag)
	_zone = (load(TIER) as PackedScene).instantiate() as ZoneRoot
	add_child(_zone)
	if not _zone.is_combat_ready():
		await _zone.combat_ready
	_player = _zone.get_node(^"Player") as Player
	_portal = _zone.get_node(^"ClosingGateMemory") as MemoryPortal
	_guide = _zone.get_node_or_null(^"ClosingGateGuide") as SpiritGuide
	_keepsake = _zone.get_node(^"ClosingGateKeepsake") as MemoryKeepsake
	_charm = _keepsake.get_node_or_null(^"KeenEyeCharm") as CharmPickup
	_portal.ink.cover_time = 0.1
	_portal.ink.hold_time = 0.0
	_portal.ink.reveal_time = 0.1


func _stage() -> ClosingGate:
	return _portal.get_stage() as ClosingGate


func _press() -> bool:
	return (_player.find_children("*", "InteractorComponent", true, false)[0] as InteractorComponent).try_interact()


func _blow(stage: ClosingGate) -> void:
	# Đúng bộ nhận gió mà kỹ năng thật gọi vào
	stage.gate.receiver.push_from_blast(Vector3.FORWARD * 12.0, stage.gate.global_position + Vector3(0.0, 0.0, 4.0), 1.25)


func _uc13_extreme() -> void:
	var gate := (load("res://levels/zone_1_wind/memories/closing_gate/gate/wind_gate.tscn") as PackedScene).instantiate() as WindGate
	gate.close_time = 0.2
	gate.blow_gain = 1.0
	gate.open_angle = deg_to_rad(110.0)
	add_child(gate)
	gate.start_closing()
	await _wait(0.6)
	_check(is_equal_approx(gate.openness, gate.rest_openness), "UC13: khép rất nhanh vẫn dừng ở khe chờ (%.2f)" % gate.openness)
	for i: int in 20:
		gate.receiver.push(Vector3.FORWARD * 12.0)
	var widest: Array[float] = [0.0]
	await _until(func() -> bool:
		widest[0] = maxf(widest[0], gate.openness)
		return false, 0.6)
	_check(widest[0] > 0.98 and widest[0] <= 1.0, "UC13: thổi dồn dập mở hết cỡ, không vượt quá (%.2f)" % widest[0])
	await _wait(1.0)
	_check(is_equal_approx(gate.openness, gate.rest_openness), "UC13: thổi dồn xong vẫn khép lại")
	gate.receiver.push(Vector3.BACK * 12.0)
	await _wait(0.1)
	_check(is_equal_approx(gate.openness, gate.rest_openness), "UC3: thổi ngược từ trong ra thì cổng không mở")
	gate.queue_free()


func _uc1_uc2_enter() -> void:
	_player.teleport(_guide.global_position + Vector3(1.4, 0.1, 0.0), Vector3.LEFT)
	await _wait(0.5)
	_check(not _guide.spirit.visible and not _press(), "UC1: chưa có ấn gió thì chưa có linh hồn")
	_check(not _keepsake.visible and not _charm.visible, "UC1: chưa thấy đèn và bùa")
	GameState.set_flag(SEAL)
	await _wait(0.2)
	_check(_guide.is_waiting() and _guide.spirit.visible, "UC2: có ấn gió là linh hồn hiện ra")
	_player.teleport(_guide.global_position + Vector3(8.0, 0.1, 2.0), Vector3.LEFT)
	await _wait(0.4)
	_check(not _press() and not _portal.is_inside_memory(), "UC2: đứng xa không bấm được, không tự vào")
	_player.health.set_current_health(1)
	_player.energy.set_current(2)
	_player.teleport(_guide.global_position + Vector3(1.4, 0.1, 0.0), Vector3.LEFT)
	await _wait(0.4)
	_check(_press(), "UC2: đứng gần bấm được")
	_check(await _until(_portal.can_skip), "UC2: vào ký ức")
	_check(_stage() != null, "UC2: đúng cảnh Đêm đóng cổng")
	_check(_player.health.current_health == _player.health.max_health, "UC2: vào ký ức thì đầy máu")
	_check(await _until(_player.is_on_floor, 2.0), "UC2: cáo đứng trên sàn")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return not node.visible), "UC2: cảnh hiện tại đã ẩn")


func _uc10_death() -> void:
	var before: int = _stage().get_instance_id()
	_player.health.take_damage(_player.health.current_health)
	_check(await _until(func() -> bool: return _portal.is_inside_memory() and _stage().get_instance_id() != before), "UC10: gục thì dựng lại cảnh")
	await _until(func() -> bool: return _player.controls_enabled and _player.is_on_floor())
	_check(not GameState.has_flag(SEEN) and _stage().get_saved_count() == 0, "UC10: làm lại từ đầu, chưa tính là đã xem")
	_check(_stage().waves[0].souls()[0].stand_lamp.lit == false, "UC10: đèn cũng tắt lại")


func _uc3_wind() -> void:
	_player.grant_invincibility(400.0, false)
	var stage := _stage()
	var gate: WindGate = stage.gate
	_check(await _until(func() -> bool: return not gate.is_passable(), 12.0), "UC3: cổng tự khép dần")
	# Kỹ năng thật: đứng trước cổng, quay mặt vào, thổi
	_player.teleport(gate.global_position + Vector3(1.5, 0.1, 4.0), Vector3.FORWARD)
	await _wait(0.2)
	var before: float = gate.openness
	var blast := _player.find_children("*", "WindBlastArea", true, false)
	_check(blast.size() == 1, "UC3: tìm thấy cú thổi thật của cáo")
	(blast[0] as WindBlastArea).activate(load("res://abilities/wind_blast/wind_blast.tres"))
	await _wait(0.5)
	_check(gate.openness > before + 0.3, "UC3: cú thổi thật mở được cổng (%.2f -> %.2f)" % [before, gate.openness])
	var opened: float = gate.openness
	await _wait(1.0)
	_check(gate.openness < opened, "UC3: hết thổi lại khép dần")
	# Lốc xoáy thật
	await _until(func() -> bool: return gate.openness <= gate.rest_openness + 0.01, 15.0)
	var tornado := (load("res://abilities/wind_tornado/wind_tornado.tscn") as PackedScene).instantiate() as WindTornado
	stage.add_child(tornado)
	before = gate.openness
	tornado.launch(_player, load("res://abilities/wind_tornado/wind_tornado.tres"), gate.global_position + Vector3(0.0, 0.1, 5.0), Vector3.FORWARD)
	await _wait(1.6)
	_check(gate.openness > before + 0.3, "UC3: lốc xoáy cũng mở được cổng (%.2f -> %.2f)" % [before, gate.openness])


func _uc14_dummy() -> void:
	var stage := _stage()
	var dummy := stage.get_node(^"Dummy") as TrainingDummy
	# Tắt nhịp hồi tự động để chắc linh lực có lại là nhờ cú chém
	stage._energy_clock.stop()
	_player.teleport(dummy.global_position + Vector3(0.0, 0.1, 1.3), Vector3.FORWARD)
	await _until(_player.is_on_floor, 2.0)
	GameState.set_weapon(preload("res://resources/combat/weapons/sword.tres"))
	_player.energy.set_current(0)
	# Người vừa vào cổng cũng trả linh lực: đo ngay quanh cú chém
	var saved: int = stage.get_saved_count()
	Input.action_press(&"attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack")
	_check(await _until(func() -> bool: return _player.energy.current > 0, 2.0) and stage.get_saved_count() == saved, "UC14: chém hình nộm thì có lại linh lực")
	stage._energy_clock.start(stage.energy_interval)


func _uc4_first_wave() -> void:
	var stage := _stage()
	var soul: GateSoul = stage.waves[0].free[0]
	# Các cú thổi ở UC3 có thể đã cho người đầu tiên vào: chỉ kiểm tra kết quả
	if not soul.stand_lamp.lit:
		_check(await _until(func() -> bool: return stage.gate.is_passable() or soul.called > 0.05, 12.0), "UC4: chờ ngoài cổng thì mực bò lên")
		_blow(stage)
	_check(await _until(func() -> bool: return soul.stand_lamp.lit, 12.0), "UC4: vào được thì đèn sáng")
	_check(stage.get_saved_count() == 1, "UC4: đếm đúng 1 người")
	_check(soul.global_position.distance_to(soul.stand.global_position) < 0.3 and soul.called < 0.05, "UC4: đứng đúng chỗ, hết mực")
	_check(is_equal_approx(stage.chime.pitch_scale, ClosingGate.SCALE[0]), "UC4: chuông nốt đầu")


func _uc6_waves() -> void:
	var stage := _stage()
	for index: int in [1, 2]:
		var wave: GateWave = stage.waves[index]
		var goal: int = stage.get_saved_count() + wave.size()
		_player.energy.set_current(0)
		_player.teleport(stage.global_position + Vector3(0.0, 0.1, 2.0), Vector3.FORWARD)
		for soul: GateSoul in wave.called:
			_check(await _until(soul.enemy.is_inside_tree, 25.0), "UC6: đợt %d, %s hoá quái" % [index + 1, soul.name])
			_check(_flat(soul.enemy.global_position, soul.caught_at.global_position) < 3.5, "UC6: quái hiện đúng chỗ người đó đứng")
			_check(not soul.visible, "UC6: bóng người đã tan vào quái")
			await _wait(0.2)
			soul.enemy.health.take_damage(soul.enemy.health.current_health)
			_check(await _until(func() -> bool: return soul.visible and soul.fade < 0.1, 5.0), "UC6: hạ quái thì %s tỉnh lại" % soul.name)
		var guard: float = 40.0
		while stage.get_saved_count() < goal and guard > 0.0:
			_blow(stage)
			await _wait(0.8)
			guard -= 0.8
		_check(stage.get_saved_count() == goal, "UC6: đợt %d vào đủ (%d/%d)" % [index + 1, stage.get_saved_count(), goal])
		_check(_player.energy.current > 0, "UC4: có linh lực trở lại")
		_check(is_equal_approx(stage.chime.pitch_scale, ClosingGate.SCALE[goal - 1]), "UC4: chuông cao dần theo số người")
	var order: Array[GateWave] = stage.waves + ([stage.last_wave] as Array[GateWave])
	for i: int in range(1, order.size()):
		_check(order[i].wind_density >= order[i - 1].wind_density and order[i].wind_volume > order[i - 1].wind_volume, "UC6: bão đợt %d to hơn đợt trước" % (i + 1))


func _uc7_together() -> void:
	var stage := _stage()
	var gate: WindGate = stage.gate
	var widest: Array[float] = [0.0]
	_check(await _until(func() -> bool: return is_equal_approx(gate.blow_gain, stage.last_wave.blow_gain), 5.0), "UC7: đợt cuối bắt đầu")
	await _until(func() -> bool: return gate.openness <= gate.rest_openness + 0.01, 15.0)
	var tries: int = 0
	while not stage.is_pushing_together() and tries < 60:
		_blow(stage)
		tries += 1
		await _wait(0.6)
		widest[0] = maxf(widest[0], gate.openness)
	_check(stage.is_pushing_together(), "UC7: mọi người quay ra giúp")
	_check(widest[0] < gate.passable_openness, "UC7: trước đó một mình thổi không mở nổi (%.2f)" % widest[0])
	_check(stage.get_saved_count() == 8, "UC7: hai người cuối vẫn kẹt ngoài cổng")
	var helpers: Array[GateSoul] = stage._helpers()
	_check(helpers.size() == 4, "UC7: 4 người giữ cổng")
	_check(await _until(func() -> bool: return helpers.all(func(soul: GateSoul) -> bool: return soul.get_parent() == soul.brace_spot), 12.0), "UC7: cả 4 ghé vai vào cánh cổng")
	await _wait(1.6)
	_blow(stage)
	_check(await _until(func() -> bool: return gate.openness > 0.95, 3.0), "UC7: thổi cùng lúc thì cổng bung ra")
	_check(await _until(func() -> bool: return stage.get_saved_count() == 10, 12.0), "UC7: đủ 10 người vào")
	_check(not stage.last_lamp.lit, "UC7: đèn giữa sân vẫn tối: còn thiếu một người")


func _uc8_farewell() -> void:
	var stage := _stage()
	var bearer: LampBearer = stage.bearer
	var knocks: Array[int] = [0]
	bearer.knocked.connect(func(count: int) -> void: knocks[0] = count)
	_check(await _until(stage.shot.is_processing, 5.0), "UC8: camera nhìn người cầm đèn")
	_check(not _player.controls_enabled, "UC8: cáo đứng nhìn")
	var calm: float = bearer.lamp_light.light_energy
	_check(await _until(func() -> bool: return bearer.lamp_light.light_energy > calm * 2.0, 25.0), "UC8: đèn bùng sáng chặn bão")
	_check(bearer.global_basis.z.dot(Vector3.BACK) > 0.9, "UC8: mặt quay về phía bão")
	_check(await _until(stage.is_gate_shut, 12.0), "UC8: cổng sập")
	_check(stage.gate.openness < 0.001 and stage.gate.glow.light_energy < 0.01, "UC8: cổng đóng kín, hết ánh sáng")
	_check(stage._helpers().all(func(soul: GateSoul) -> bool: return soul.global_position.z < stage.gate.global_position.z), "UC8: người giữ cổng đã vào trong")
	await _wait(0.6)
	_check(stage.wind_sound.volume_db < -50.0 and stage.wind.density < 0.05, "UC8: gió im hẳn")
	_check(await _until(func() -> bool: return knocks[0] == 3, 25.0), "UC8: gõ cửa ba tiếng")
	_check(await _until(func() -> bool: return not bearer.visible, 15.0), "UC8: người cầm đèn tan qua cửa")
	_check(bearer.lamp.lit and _flat(bearer.lamp.global_position, stage.lamp_rest.global_position) < 0.1, "UC8: đèn để lại trước cổng, vẫn sáng")
	await _wait(0.2)
	_check(stage.last_lamp.lit, "UC8: đèn giữa sân sáng lên")
	_check(await _until(func() -> bool: return _portal.ink.visible, 10.0), "UC8: xong thì rời ký ức")


func _uc9_back() -> void:
	_check(await _until(func() -> bool: return not _portal.is_inside_memory() and _player.controls_enabled), "UC9: về hiện tại")
	await _wait(1.0)
	_check(_flat(_player.global_position, _portal.return_point.global_position) < 1.5 and _player.is_on_floor(), "UC9: cáo đứng vững ở phòng 27")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return node.visible), "UC9: cảnh hiện tại hiện lại")
	_check(_player.health.current_health == 1 and _player.energy.current == 2, "UC9: máu và linh lực như lúc vào")
	_check(get_viewport().get_camera_3d() == _player.get_node(^"CameraRig/Camera3D"), "UC9: camera về với cáo")
	_check(not SceneManager._zone_music.is_overridden_by_boss(), "UC9: nhạc khu được trả lại")
	_check(GameState.has_flag(SEEN), "UC9: đã tính là xem")
	_check(_keepsake.visible and _charm.is_visible_in_tree(), "UC9: đèn và bùa hiện ra")
	_check(GameState.get_kill_count(&"enemy_1") == 0, "UC9: quái trong ký ức không vào Sổ Quái Vật")
	_player.teleport(_charm.global_position + Vector3(0.9, 0.1, 0.0), Vector3.LEFT)
	await _wait(0.4)
	_check(_press() and GameState.owns_charm(&"keen_eye_charm"), "UC9: nhặt được Bùa Ưng Nhãn")
	_check(await _until(func() -> bool: return not is_instance_valid(_guide), 6.0), "UC9: linh hồn tan đi")


func _open_directly() -> void:
	_player.teleport(_guide.global_position + Vector3(1.4, 0.1, 0.0), Vector3.LEFT)
	await _wait(0.4)
	_check(_guide.is_waiting() and _press(), "UC11: save đã có ấn gió thì linh hồn đứng sẵn, bấm được")
	await _until(_portal.can_skip)


func _uc5_uc12_idle() -> void:
	await _open_directly()
	_player.grant_invincibility(900.0, false)
	var stage := _stage()
	stage.hint_interval = 0.6
	var first: GateSoul = stage.waves[0].free[0]
	_check(await _until(func() -> bool: return first.stand_lamp.lit, 40.0), "UC5: không ai thổi thì cổng tự mở cho người vào")
	for wave: GateWave in stage.waves:
		for soul: GateSoul in wave.called:
			if await _until(soul.enemy.is_inside_tree, 60.0):
				await _wait(0.2)
				soul.enemy.health.take_damage(soul.enemy.health.current_health)
	_check(await _until(func() -> bool: return stage.get_saved_count() == 10, 90.0), "UC12: đứng yên suốt vẫn qua được đợt cuối (%d)" % stage.get_saved_count())


func _uc11_skip() -> void:
	await _open_directly()
	await _wait(1.0)
	_portal.skip()
	_check(await _until(func() -> bool: return not _portal.is_inside_memory() and _player.controls_enabled), "UC11: bỏ qua thì về hiện tại")
	await _wait(1.0)
	_check(GameState.has_flag(SEEN) and _keepsake.visible and _charm.is_visible_in_tree(), "UC11: bỏ qua vẫn có đèn và bùa")


func _uc11_reload() -> void:
	await _wait(0.3)
	_check(not is_instance_valid(_guide), "UC11: đã xem thì không còn linh hồn")
	_check(_keepsake.visible and _charm.is_visible_in_tree(), "UC11: vào lại khu vẫn còn đèn và bùa chưa nhặt")


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _until(condition: Callable, limit: float = LIMIT) -> bool:
	var left := limit
	while left > 0.0:
		if condition.call():
			return true
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	return false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1
