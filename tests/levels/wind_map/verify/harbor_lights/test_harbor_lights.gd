extends Node3D
## Test màn "Thắp lại bến phà" ở sân trên thang gió, trong tầng 1 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Thang gió đưa cáo lên tới nơi -> năng lượng đầy.
## UC2 Mỗi cối: có chỗ đứng vững để thổi tới; thổi MỘT lần bằng nút thật -> đèn sáng, quay mãi, đợi lâu không tắt.
##     Thổi hụt thì không có gì xảy ra. Thổi lại cối đã sáng không đổi gì.
## UC3 Đủ 3 cối (thứ tự bất kỳ) -> linh hồn hiện ở mép bến, phà tới mà không trừ ngọc, linh hồn tan hết, trả điều khiển.
## UC4 Chưa xem ký ức -> 5 người, trống một chỗ. Đã xem -> đủ 6.
## UC12 Đã xem ký ức -> người thứ sáu hiện sau cùng, đứa trẻ chạy tới bên họ, hai người bay lên cùng nhau.
##     Chưa xem -> đứa trẻ đứng yên chỗ cũ.
## UC5 Người Giữ Bến giao nhiệm vụ: nói đứt quãng, không bao giờ đòi ngọc. Nói xong camera cho xem 3 cối, đèn chớp rồi tắt,
##     ô đếm "Đèn bến 0/3" hiện ra; nói lại thì được nhắc, không quay lại cảnh cũ. Bấm thoát giữa chừng thì chưa tính là đã nhận.
## UC10 Ô đếm: chỉ hiện trong sân bến; chưa nhận nhiệm vụ mà thắp trước vẫn đếm; đủ 3/3 thì tự ẩn; đổi ngôn ngữ thì đổi chữ.
## UC11 Đủ đèn -> lời Người Giữ Bến đổi: đã xem ký ức thì đếm đủ sáu, chưa xem thì vẫn thiếu một; xem ký ức sau thì được nghe câu đủ.
## UC6 Vào lại khu khi đã thắp đủ -> đèn sáng sẵn, phà tới sẵn, không diễn lại, không thêm ngọc.
## UC7 Vào lại khu khi mới thắp 1 cối -> cối đó vẫn sáng, hai cối kia tắt.
## UC9 Đủ 3 cối -> cả sân đổi sang màu ảo mộng, xong thì nắng, môi trường, biển mây trở lại y như cũ.
## UC8 Hết năng lượng -> chém hình nộm trên sân thì nạp lại được.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BLAST: AbilityData = preload("res://abilities/wind_blast/wind_blast.tres")
const HARBOR := ^"HarborLights"
const LIFT := ^"Rooms/Tier1/Room07SailStorage/RoyalWindLift"
const KEEPER := ^"Rooms/Tier1/Room10Tier2Gate/FerryAttendant"
const FERRY := ^"Rooms/Tier1/Room10Tier2Gate/SkyFerry"
const TOWER_FLAG := &"level_1.enc_tower_fight"
const MEMORY_FLAG := &"memory.last_ferry"
const JADE := 10
## Phòng dưới chân thang, ngoài sân bến
const LIFT_FOOT := Vector3(-10.0, 5.6, -78.0)

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _harbor: HarborLights
var _npc: Npc
var _quest: HarborQuest
var _fare: FerryFareService
var _ferry: SkyFerry
var _day_environment: Environment
var _day_backdrop: Array
var _day_sun: Color
var _day_energy: float


func _ready() -> void:
	TranslationServer.set_locale("vi")
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	await _load_zone()
	if _harbor != null:
		await _uc1_lift()
		await _uc2_mills()
		await _uc3_complete(5)
		await _uc11_after(false)
		await _load_zone([MEMORY_FLAG], false)
		await _uc6_reload_done()
		await _load_zone([MEMORY_FLAG])
		await _uc5_quest()
		await _uc5_light_all()
		await _uc11_after(true)
		await _load_zone([_harbor.mills[1].persistent_id])
		await _uc7_one_lit()
		await _uc8_dummy()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _load_zone(flags: Array[StringName] = [], reset: bool = true) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	if reset:
		GameState.replace_progress(PlayerProgress.new())
		GameState.add_weapon(SWORD)
		GameState.unlock_ability(BLAST)
		GameState.set_flag(TOWER_FLAG)
		GameState.add_currency(GameState.UPGRADE_CURRENCY, JADE)
	for flag: StringName in flags:
		GameState.set_flag(flag)
	_zone = (load(TIER) as PackedScene).instantiate() as ZoneRoot
	add_child(_zone)
	if not _zone.is_combat_ready():
		await _zone.combat_ready
	_player = _zone.get_node(^"Player") as Player
	_harbor = _zone.get_node_or_null(HARBOR) as HarborLights
	_npc = _zone.get_node(KEEPER) as Npc
	_fare = _npc.get_node(^"FerryFareService") as FerryFareService
	_ferry = _zone.get_node(FERRY) as SkyFerry
	_check(_harbor != null, "tầng 1 có màn thắp đèn bến phà")
	_quest = _harbor.get_node(^"Quest") as HarborQuest
	await _wait(0.3)


func _jade() -> int:
	return GameState.get_currency(GameState.UPGRADE_CURRENCY)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)


## Chỗ đứng vững gần cối nhất trong tầm gió, thử quanh cối; INF nếu không có
func _stand_for(mill: BeaconMill) -> Vector3:
	var space := get_world_3d().direct_space_state
	for ring: float in [3.0, 4.0, 5.0, 6.0, 7.0]:
		for step: int in 24:
			var at: Vector3 = mill.global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 24.0) * ring
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 1.0, 1)
			var hit: Dictionary = space.intersect_ray(ray)
			if not hit.is_empty() and absf(hit.position.y - _harbor.global_position.y) < 0.3 and not (mill.needs_clear_path and _is_walled(mill, hit.position)):
				return hit.position
	return Vector3.INF


func _is_walled(mill: BeaconMill, from: Vector3) -> bool:
	var up := Vector3.UP * 0.9
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from + up, mill.global_position + up, 1, [_player.get_rid()]))
	return not hit.is_empty() and not mill.is_ancestor_of(hit.collider as Node)


## Xoay vùng gió thẳng vào cối: hướng thổi theo chuột, headless không điều khiển được chuột nên quay ngay khi vào state
func _blast_at(mill: BeaconMill, from: Vector3) -> void:
	_player.teleport(from + Vector3.UP * 0.05)
	await _wait(0.8)
	_check(_player.is_on_floor(), "UC2: %s có chỗ đứng vững" % mill.name)
	var way: Vector3 = mill.global_position - _player.global_position
	way.y = 0.0
	Input.action_press(&"skill")
	for i: int in 6:
		await get_tree().physics_frame
		if _player.state_machine.current_state.name == &"WindBlast":
			_player.face_instantly(way.normalized())
	Input.action_release(&"skill")
	await _wait(0.7)


func _uc1_lift() -> void:
	var lift: Node3D = _zone.get_node(LIFT) as Node3D
	lift.set(&"rise_time", 1.0)
	_player.energy.set_current(0)
	_player.teleport(lift.global_position + Vector3.UP * 0.3)
	_check(await _until(func() -> bool: return bool(lift.call(&"is_docked")), 20.0), "UC1: thang lên tới nơi")
	_check(_player.energy.current == _player.energy.get_max(), "UC1: tới nơi thì năng lượng đầy (%d/%d)" % [_player.energy.current, _player.energy.get_max()])
	await _until(func() -> bool: return _player.controls_enabled, 5.0)


func _uc2_mills() -> void:
	_day_environment = _harbor.dream.world_environment.environment
	_day_backdrop = _harbor.dream.backdrop.map(func(item: GeometryInstance3D) -> Material: return item.material_override)
	_day_sun = _harbor.dream.sun.light_color
	_day_energy = _harbor.dream.sun.light_energy
	_check(_harbor.mills.size() == 3, "UC2: có 3 cối")
	_check(_harbor.mills.all(func(mill: BeaconMill) -> bool: return not mill.is_active() and not mill.lamp.lit), "UC2: lúc đầu cả 3 đèn tắt")
	_check(_harbor.souls.all(func(soul: MemoryShade) -> bool: return not soul.visible) and not _harbor.missing.visible, "UC2: chưa có linh hồn")
	for i: int in _harbor.mills.size():
		var mill: BeaconMill = _harbor.mills[i]
		var from: Vector3 = _stand_for(mill)
		_check(from != Vector3.INF, "UC2: %s có chỗ đứng trong tầm gió" % mill.name)
		if from == Vector3.INF:
			continue
		if i == _harbor.mills.size() - 1:
			await _wait(8.0)
			_check(_harbor.mills[0].is_active() and _harbor.mills[0].lamp.lit, "UC2: đợi 8 giây đèn đầu vẫn sáng")
			_check(_harbor.mills[0].get_spin_speed() > 0.5, "UC2: cối đầu vẫn quay (%.1f)" % _harbor.mills[0].get_spin_speed())
			_check(not _harbor.is_complete() and not _fare.has_called(), "UC2: mới 2 cối thì phà chưa tới")
			_check(_counter_says("2/3"), "UC10: chưa nói chuyện mà thắp trước thì ô đếm vẫn hiện 2/3")
		_player.energy.set_current(_player.energy.get_max())
		if mill.needs_clear_path:
			var behind_wall: Vector3 = mill.global_position + Vector3.LEFT * 4.0
			_check(_is_walled(mill, behind_wall), "UC2: phía tây %s có tường chắn thật" % mill.name)
			await _blast_at(mill, behind_wall)
			_check(not mill.is_active(), "UC2: thổi từ sau tường thì %s không quay" % mill.name)
		await _blast_at(mill, from)
		_check(mill.is_active() and mill.lamp.lit, "UC2: thổi một lần %s sáng đèn (đứng cách %.1f m)" % [mill.name, _flat(from, mill.global_position)])


func _uc3_complete(expected: int) -> void:
	_check(_harbor.is_complete(), "UC3: đủ 3 cối là xong")
	var dream: HarborDream = _harbor.dream
	_check(dream.is_playing() and dream.world_environment.environment != _day_environment, "UC9: đủ 3 cối thì sân hoá ảo mộng")
	_check(await _until(func() -> bool: return dream.sun.light_color.is_equal_approx(dream.sun_color), 8.0), "UC9: nắng đổi hẳn màu")
	_check(await _until(func() -> bool: return _visible_souls() == expected, 8.0), "UC4: chưa xem ký ức thì hiện %d người (%d)" % [expected, _visible_souls()])
	_check(_harbor.souls.all(func(soul: MemoryShade) -> bool: return _has_floor(soul.global_position)), "UC3: mỗi linh hồn đứng trên sàn bến")
	var child_at: Vector3 = _harbor.child.global_position
	_check(await _until(_fare.has_called, 15.0), "UC3: phà được gọi")
	_check(_flat(_harbor.child.global_position, child_at) < 0.1, "UC12: chưa xem ký ức thì đứa trẻ đứng yên")
	_check(_jade() == JADE, "UC3: không trừ ngọc (%d)" % _jade())
	_check(_fare.try_pay_fare() == FerryFareService.FareResult.ALREADY_CALLED, "UC3: nói chuyện với Người Giữ Bến cũng không bị thu nữa")
	_check(await _until(func() -> bool: return _visible_souls() == 0 and _player.controls_enabled, 15.0), "UC3: linh hồn tan hết, trả điều khiển")
	_check(await _until(func() -> bool: return not dream.is_playing(), 10.0), "UC9: ảo mộng kết thúc")
	_check(dream.world_environment.environment == _day_environment, "UC9: môi trường như cũ")
	_check(dream.backdrop.map(func(item: GeometryInstance3D) -> Material: return item.material_override) == _day_backdrop, "UC9: biển mây và tàn tích như cũ")
	_check(dream.sun.light_color.is_equal_approx(_day_sun) and is_equal_approx(dream.sun.light_energy, _day_energy), "UC9: nắng như cũ")
	_check(await _until(func() -> bool: return _ferry.state_machine.current_state.name == SkyFerryState.WAITING, 60.0), "UC3: phà cập bến")


func _uc5_quest() -> void:
	_player.teleport(_npc.global_position + Vector3(0.0, 0.05, 2.0), Vector3.FORWARD)
	await _wait(0.5)
	_check(not _counter_shown(), "UC10: chưa nhận nhiệm vụ, chưa thắp gì thì chưa có ô đếm")
	var greeting: Dialogue = _npc.pick_dialogue(Npc.CONTEXT_GREETING)
	_check(greeting.resource_path.ends_with("harbor/quest.tres"), "UC5: lần đầu gặp là lời giao nhiệm vụ (%s)" % greeting.resource_path)
	var spoken: String = " ".join(greeting.lines.map(func(line: DialogueLine) -> String: return line.text)).to_lower()
	for word: String in ["gió", "cánh quạt", "đèn bật", "ba"]:
		_check(spoken.contains(word), "UC5: lời giao có '%s'" % word)

	_npc.talk_requested.emit(_player)
	await _wait(0.2)
	await _press(&"ui_cancel")
	await _wait(0.6)
	_check(not GameState.has_flag(&"level_1.story.ferry_met") and not _quest.cutscene.is_processing() and _player.controls_enabled, "UC5: thoát giữa chừng thì chưa nhận, không quay cảnh")

	var flickered: Dictionary[BeaconMill, bool] = {}
	await _talk()
	_check(_jade() == JADE and not _fare.has_called(), "UC5: nói xong không mất ngọc, không gọi phà")
	_check(await _until(_quest.cutscene.is_processing, 3.0), "UC5: nói xong thì camera cho xem 3 cối")
	_check(not _counter_shown(), "UC10: đang quay cảnh thì chưa hiện ô đếm")
	while _quest.cutscene.is_processing():
		for mill: BeaconMill in _harbor.mills:
			if mill.lamp.lit:
				flickered[mill] = true
		await get_tree().physics_frame
	_check(flickered.size() == 3, "UC5: đèn cả 3 cối chớp lên trong cảnh quay (%d)" % flickered.size())
	await _wait(0.6)
	_check(_harbor.mills.all(func(mill: BeaconMill) -> bool: return not mill.lamp.lit and not mill.is_active()), "UC5: chớp xong đèn lại tắt, chưa tính là thắp")
	_check(_player.controls_enabled, "UC5: xem xong trả điều khiển")
	_check(_counter_says("0/3"), "UC10: nhận nhiệm vụ xong hiện 0/3")
	TranslationServer.set_locale("en")
	await get_tree().process_frame
	_check(_counter_says("0/3") and not _counter_text().contains("Đèn"), "UC10: đổi sang tiếng Anh thì ô đếm đổi chữ (%s)" % _counter_text())
	TranslationServer.set_locale("vi")

	_check(_npc.pick_dialogue(Npc.CONTEXT_GREETING).resource_path.ends_with("harbor/reminder.tres"), "UC5: quay lại khi chưa xong thì được nhắc")
	await _talk()
	await _wait(1.0)
	_check(not _quest.cutscene.is_processing() and _player.controls_enabled and _jade() == JADE, "UC5: nhắc xong không quay lại cảnh, không đòi ngọc")
	_player.teleport(LIFT_FOOT)
	await _wait(0.8)
	_check(not _counter_shown(), "UC10: rời sân bến thì ô đếm ẩn")
	_player.teleport(_npc.global_position + Vector3(0.0, 0.05, 2.0), Vector3.FORWARD)
	await _wait(0.8)
	_check(_counter_shown(), "UC10: trở lại sân thì ô đếm hiện lại")


func _uc5_light_all() -> void:
	for i: int in _harbor.mills.size():
		_push(_harbor.mills[i])
		await _wait(0.5)
		_check(_counter_says("%d/3" % (i + 1)), "UC10: thắp cối thứ %d thì ô đếm hiện %d/3 (%s)" % [i + 1, i + 1, _counter_text()])
	_check(await _until(func() -> bool: return _visible_souls() == 6, 10.0), "UC4: đã xem ký ức thì đủ 6 người (%d)" % _visible_souls())
	var child: MemoryShade = _harbor.child
	var apart: float = _flat(child.global_position, _harbor.missing.global_position)
	_check(apart > 4.0, "UC12: lúc đầu hai người đứng ở hai đầu hàng (%.1f m)" % apart)
	_check(await _until(func() -> bool: return _flat(child.global_position, _harbor.missing.global_position) < 1.3, 8.0), "UC12: đứa trẻ chạy tới bên người lớn")
	_check(child.visible and child.fade < 0.05 and _harbor.missing.fade < 0.05, "UC12: lúc gặp nhau cả hai còn hiện rõ")
	_check(await _until(_fare.has_called, 25.0) and _jade() == JADE, "UC5: phà tới, không mất ngọc")
	_check(_flat(child.global_position, _harbor.missing.global_position) < 1.3 and absf(child.position.y - _harbor.missing.position.y) < 0.2, "UC12: hai người bay lên cùng nhau")
	await _until(func() -> bool: return _player.controls_enabled and _visible_souls() == 0, 15.0)
	_check(not _counter_shown(), "UC10: đủ đèn thì ô đếm tự ẩn")


func _uc11_after(seen_memory: bool) -> void:
	_check(not _counter_shown(), "UC10: xong việc thì không còn ô đếm")
	_player.teleport(_npc.global_position + Vector3(0.0, 0.05, 2.0), Vector3.FORWARD)
	await _wait(0.4)
	if not seen_memory:
		_check(_npc.pick_dialogue(Npc.CONTEXT_GREETING).resource_path.ends_with("harbor/short.tres"), "UC11: chưa xem ký ức thì vẫn đếm thiếu một")
		await _talk()
		_check(not _npc.pick_dialogue(Npc.CONTEXT_GREETING).resource_path.contains("harbor/"), "UC11: câu thiếu chỉ nói một lần")
		GameState.set_flag(MEMORY_FLAG)
	_check(_npc.pick_dialogue(Npc.CONTEXT_GREETING).resource_path.ends_with("harbor/counted.tres"), "UC11: đã xem ký ức thì đếm đủ")
	await _talk()
	_check(_jade() == JADE, "UC11: nói chuyện sau khi xong cũng không đòi ngọc")
	_check(_npc.pick_dialogue(Npc.CONTEXT_GREETING).resource_path.ends_with("lantern.tres"), "UC11: sau đó ông kể tiếp chuyện chiếc đèn")


## Nói chuyện như người chơi: đọc hết mọi câu bằng nút tương tác cho tới khi hộp thoại đóng
func _talk() -> void:
	_npc.talk_requested.emit(_player)
	await get_tree().process_frame
	for index: int in 14:
		if not _npc.is_busy():
			return
		_npc.get_dialogue_box()._reveal_all()
		await _press(&"interact")
		await _wait(0.12)
	_check(not _npc.is_busy(), "hội thoại đóng được")


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame


func _counter_shown() -> bool:
	return _quest.counter.is_shown()


func _counter_text() -> String:
	return _quest.counter.get_text()


func _counter_says(count: String) -> bool:
	return _counter_shown() and _counter_text().contains(count)


func _uc6_reload_done() -> void:
	_check(_harbor.is_complete(), "UC6: vào lại khu vẫn tính là đã thắp")
	_check(_harbor.mills.all(func(mill: BeaconMill) -> bool: return mill.lamp.lit and mill.get_spin_speed() > 0.5), "UC6: ba đèn sáng sẵn, cối quay sẵn")
	_check(_fare.has_called(), "UC6: phà tự tới")
	await _wait(3.0)
	_check(_visible_souls() == 0 and _player.controls_enabled, "UC6: không diễn lại")
	_check(_jade() == JADE, "UC6: không thêm bớt ngọc")
	_check(not _counter_shown(), "UC10: vào lại khu khi đã xong thì không có ô đếm")


func _uc7_one_lit() -> void:
	_check(_harbor.mills[1].lamp.lit, "UC7: cối đã thắp vẫn sáng")
	_check(not _harbor.mills[0].lamp.lit and not _harbor.mills[2].lamp.lit, "UC7: hai cối kia còn tắt")
	_check(not _harbor.is_complete() and not _fare.has_called(), "UC7: chưa đủ thì phà chưa tới")
	_player.teleport(_harbor.global_position + Vector3(0.0, 0.1, 2.0))
	await _wait(0.6)
	_check(_counter_says("1/3"), "UC10: vào lại sân thì ô đếm nhớ 1/3")


func _uc8_dummy() -> void:
	var dummy: Node3D = _harbor.get_node(^"Dummy") as Node3D
	_check(_has_floor(dummy.global_position), "UC8: hình nộm đứng trên sàn")
	_player.equip_weapon(SWORD)
	_player.energy.set_current(0)
	var direction := Vector3.BACK
	for attempt: int in 6:
		_player.teleport(dummy.global_position - direction * 1.2 + Vector3.UP * 0.05, direction)
		await _wait(0.2)
		await _tap(&"attack")
		await _wait(0.6)
		if _player.energy.current > 0:
			break
		# Đòn chém theo chuột: đọc hướng vừa chém rồi đứng lại cho đúng phía
		direction = _player.get_facing_direction()
	_check(_player.energy.current > 0, "UC8: chém hình nộm thì nạp lại năng lượng")


func _push(mill: BeaconMill) -> void:
	(mill.get_node(^"Windmill/WindReceiver") as WindReceiverComponent).push(Vector3.RIGHT * 12.0)


func _visible_souls() -> int:
	return (_harbor.souls + [_harbor.missing]).filter(func(soul: MemoryShade) -> bool: return soul.visible).size()


func _has_floor(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _until(condition: Callable, limit: float) -> bool:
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
