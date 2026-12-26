extends Node3D
## Test màn "Thắp lại bến phà" ở sân trên thang gió, trong tầng 1 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Thang gió đưa cáo lên tới nơi -> năng lượng đầy.
## UC2 Mỗi cối: có chỗ đứng vững để thổi tới; thổi MỘT lần bằng nút thật -> đèn sáng, quay mãi, đợi lâu không tắt.
##     Thổi hụt thì không có gì xảy ra. Thổi lại cối đã sáng không đổi gì.
## UC3 Đủ 3 cối (thứ tự bất kỳ) -> linh hồn hiện ở mép bến, phà tới mà không trừ ngọc, linh hồn tan hết, trả điều khiển.
## UC4 Chưa xem ký ức -> 5 người, trống một chỗ. Đã xem -> đủ 6.
## UC5 Không thắp đèn vẫn trả phí gọi phà như cũ. Trả rồi mới thắp đủ -> hoàn lại phí, chỉ một lần.
## UC6 Vào lại khu khi đã thắp đủ -> đèn sáng sẵn, phà tới sẵn, không diễn lại, không thêm ngọc.
## UC7 Vào lại khu khi mới thắp 1 cối -> cối đó vẫn sáng, hai cối kia tắt.
## UC9 Đủ 3 cối -> cả sân đổi sang màu ảo mộng, xong thì nắng, môi trường, biển mây trở lại y như cũ.
## UC8 Hết năng lượng -> chém hình nộm trên sân thì nạp lại được.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BLAST: AbilityData = preload("res://abilities/wind_blast/wind_blast.tres")
const HARBOR := ^"HarborLights"
const LIFT := ^"Rooms/Tier1/Room07SailStorage/RoyalWindLift"
const KEEPER := ^"Rooms/Tier1/Room10Tier2Gate/FerryAttendant/FerryFareService"
const FERRY := ^"Rooms/Tier1/Room10Tier2Gate/SkyFerry"
const TOWER_FLAG := &"level_1.enc_tower_fight"
const MEMORY_FLAG := &"memory.last_ferry"
const JADE := 10

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _harbor: HarborLights
var _fare: FerryFareService
var _ferry: SkyFerry
var _day_environment: Environment
var _day_backdrop: Array
var _day_sun: Color
var _day_energy: float


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	await _load_zone()
	if _harbor != null:
		await _uc1_lift()
		await _uc2_mills()
		await _uc3_complete(5)
		await _load_zone([MEMORY_FLAG], false)
		await _uc6_reload_done()
		await _load_zone([MEMORY_FLAG])
		await _uc5_paid_first()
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
	_fare = _zone.get_node(KEEPER) as FerryFareService
	_ferry = _zone.get_node(FERRY) as SkyFerry
	_check(_harbor != null, "tầng 1 có màn thắp đèn bến phà")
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
	_check(await _until(_fare.has_called, 15.0), "UC3: phà được gọi")
	_check(_jade() == JADE, "UC3: không trừ ngọc (%d)" % _jade())
	_check(_fare.try_pay_fare() == FerryFareService.FareResult.ALREADY_CALLED, "UC3: nói chuyện với Người Giữ Bến cũng không bị thu nữa")
	_check(await _until(func() -> bool: return _visible_souls() == 0 and _player.controls_enabled, 15.0), "UC3: linh hồn tan hết, trả điều khiển")
	_check(await _until(func() -> bool: return not dream.is_playing(), 10.0), "UC9: ảo mộng kết thúc")
	_check(dream.world_environment.environment == _day_environment, "UC9: môi trường như cũ")
	_check(dream.backdrop.map(func(item: GeometryInstance3D) -> Material: return item.material_override) == _day_backdrop, "UC9: biển mây và tàn tích như cũ")
	_check(dream.sun.light_color.is_equal_approx(_day_sun) and is_equal_approx(dream.sun.light_energy, _day_energy), "UC9: nắng như cũ")
	_check(await _until(func() -> bool: return _ferry.state_machine.current_state.name == SkyFerryState.WAITING, 60.0), "UC3: phà cập bến")


func _uc5_paid_first() -> void:
	_check(_fare.try_pay_fare() == FerryFareService.FareResult.PAID, "UC5: không thắp đèn vẫn trả phí gọi phà được")
	_check(_jade() == JADE - _fare.price, "UC5: trả phí thì trừ ngọc")
	for mill: BeaconMill in _harbor.mills:
		_push(mill)
	_check(await _until(func() -> bool: return _visible_souls() == 6, 10.0), "UC4: đã xem ký ức thì đủ 6 người (%d)" % _visible_souls())
	_check(await _until(func() -> bool: return _jade() == JADE, 15.0), "UC5: trả rồi mới thắp đủ thì được hoàn phí")
	_fare.waive_fare()
	_check(_jade() == JADE, "UC5: chỉ hoàn một lần")
	await _until(func() -> bool: return _player.controls_enabled and _visible_souls() == 0, 15.0)


func _uc6_reload_done() -> void:
	_check(_harbor.is_complete(), "UC6: vào lại khu vẫn tính là đã thắp")
	_check(_harbor.mills.all(func(mill: BeaconMill) -> bool: return mill.lamp.lit and mill.get_spin_speed() > 0.5), "UC6: ba đèn sáng sẵn, cối quay sẵn")
	_check(_fare.has_called(), "UC6: phà tự tới")
	await _wait(3.0)
	_check(_visible_souls() == 0 and _player.controls_enabled, "UC6: không diễn lại")
	_check(_jade() == JADE, "UC6: không thêm bớt ngọc")


func _uc7_one_lit() -> void:
	_check(_harbor.mills[1].lamp.lit, "UC7: cối đã thắp vẫn sáng")
	_check(not _harbor.mills[0].lamp.lit and not _harbor.mills[2].lamp.lit, "UC7: hai cối kia còn tắt")
	_check(not _harbor.is_complete() and not _fare.has_called(), "UC7: chưa đủ thì phà chưa tới")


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
