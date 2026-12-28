extends Node3D
## Test "Những người không kịp về" trong tầng 3 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Chưa thắng thử thách nào -> sảnh vắng, sân đấu vắng, chưa thấy bùa và đèn.
## UC2 Thắng một thử thách -> một người hiện ra cạnh phần thưởng, diễn theo nghề, bay đi; chưa có ai trong sảnh. Không thả hai lần.
## UC3 Bước vào sảnh -> người đó hạ xuống chỗ của mình, đèn sáng, sảnh sáng thêm, quà hiện ra và người đó bắt tay làm việc.
## UC4 Thắng hai thử thách rồi mới về sảnh -> hai người lần lượt tới. Thứ tự thử thách nào cũng được. Càng đông càng sáng.
## UC5 Cổng mở -> cả sảnh dừng tay quay về phía cổng. Vào trận -> sảnh trống để họ hiện ra ở sân đấu, quà ở lại.
## UC6 Khỉ Vương còn khoẻ -> chưa ai tới. Còn 35% máu -> sáu người đứng sau lưng cáo cùng nhìn Khỉ Vương, người làm vườn
##     đứng trước nhất, Khỉ Vương khựng lại, đầy linh lực, có dòng nhắc phím; rồi thu thành sáu ngọn đèn bay theo cáo.
## UC7 Cáo thổi -> mọi người cùng thổi: lính bị hất ra xa, lính trên chòi không kẹt, đạn tan, Khỉ Vương mất máu mà không chết.
##     Mọi người lao ra cùng hướng cáo thổi rồi tan. Đang nghỉ thì đèn tắt, thổi không ăn thêm; hết nghỉ thì đủ sáu đèn sáng.
## UC8 Không thổi -> lần đầu họ tự thổi; các lần sau phải chờ cáo.
## UC9 Khỉ Vương gục -> mọi người đứng hai hàng tới cổng, bùa hiện ra.
## UC10 Cổng gió mở -> con khỉ nhỏ ra trả vòng cho người làm vườn, rồi tất cả cùng cúi chào một lần và lần lượt đi về, người làm
##      vườn dắt con khỉ sau cùng; đèn và bùa ở lại.
## UC11 Vào lại khu: đã mở cổng chuối -> đủ năm người và quà; đã thắng mà cổng gió chưa mở -> đứng hai hàng; cổng gió đã mở -> chỉ còn
##      đèn và bùa; đã có bùa -> chỉ còn đèn.
## UC12 Cực đoan: hạ Khỉ Vương từ đầy máu; đội hình rất rộng sát tường; máu Khỉ Vương còn 1.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_3.tscn"
const OFFERINGS := &"level_1.tier3_offerings_completed"
const KING := &"level_1.monkey_king_defeated"
const PORTAL := &"level_1.t3.wind_final_portal_open"
const CHARM := &"threefold_slash_charm"
const LIMIT := 30.0

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _late: Latecomers
var _king: GardenKingEncounter


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


## Chạy từng phần song song cho nhanh: "-- hall", "-- fight", "-- idle", "-- reload"; không ghi gì = chạy hết
func _run() -> void:
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	if parts.is_empty() or parts.has("hall"):
		await _uc1_to_uc5_hall()
	if parts.is_empty() or parts.has("fight"):
		await _uc6_to_uc10_fight()
	if parts.is_empty() or parts.has("idle"):
		await _uc8_idle()
		await _uc12_extreme()
	if parts.is_empty() or parts.has("reload"):
		await _uc11_reload()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _load_zone(flags: Array[StringName], charm: bool = false) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
	GameState.replace_progress(PlayerProgress.new())
	for flag: StringName in flags:
		GameState.set_flag(flag)
	GameState.unlock_ability(load("res://abilities/wind_blast/wind_blast.tres"))
	if charm:
		GameState.add_charm(load("res://resources/player/items/charms/combat/threefold_slash_charm.tres"))
	_zone = (load(TIER) as PackedScene).instantiate() as ZoneRoot
	add_child(_zone)
	if not _zone.is_combat_ready():
		await _zone.combat_ready
	_player = _zone.get_node(^"Player") as Player
	_player.grant_invincibility(900.0, false)
	_late = _zone.get_node(^"Latecomers") as Latecomers
	_king = _late.king
	await _wait(0.3)


func _go(local: Vector3) -> void:
	_player.teleport(_late.to_global(local + Vector3.UP * 0.1), Vector3.FORWARD)


func _uc1_to_uc5_hall() -> void:
	await _load_zone([])
	var hall := _late.hall
	_check(_shown() == 0 and hall.get_present_count() == 0, "UC1: chưa ai được thả")
	_check(not _late.farewell.pickup.visible and not _late.farewell.left_lamp.visible, "UC1: chưa thấy bùa và đèn")
	_go(Vector3(0.0, 0.0, 26.0))
	await _wait(0.3)
	_win(0)
	var soul: LatecomerSoul = hall.souls[0]
	_check(await _until(func() -> bool: return soul.visible and soul.fade < 0.1), "UC2: thắng thử thách thì một người hiện ra")
	_check(_flat(soul.global_position, _late.offerings[0].global_position) < 3.0, "UC2: hiện ngay cạnh phần thưởng")
	_check(not soul.lamp.visible, "UC2: lúc vừa được thả chưa có đèn")
	_check(await _until(func() -> bool: return not soul.visible), "UC2: diễn xong thì bay đi")
	_check(hall.get_present_count() == 0, "UC2: chưa về sảnh thì chưa thấy ai trong sảnh")
	_late.offerings[0].set_available(true)
	await _wait(1.0)
	_check(not soul.visible, "UC2: phần thưởng đổi trạng thái không thả thêm lần nữa")
	_go(Vector3(0.0, 0.0, 4.0))
	_check(await _until(func() -> bool: return hall.get_present_count() == 1), "UC3: vào sảnh thì người đó tới")
	_check(_flat(soul.global_position, hall.stands[0].global_position) < 0.05 and soul.lamp.lit and soul.visible, "UC3: đứng đúng chỗ, đèn sáng")
	_check(hall.stands[0].gift.visible and not hall.stands[1].gift.visible, "UC3: chỉ quà của người vừa tới hiện ra")
	_check(is_equal_approx(soul.global_position.y, hall.stands[0].global_position.y), "UC3: chân chạm sàn")
	var lowest: Array[float] = [0.0]
	await _until(func() -> bool:
		lowest[0] = maxf(lowest[0], soul.rotation.x)
		return lowest[0] > 0.4, 3.0)
	_check(lowest[0] > 0.4, "UC3: bắt tay làm việc, cúi xuống rổ (%.2f)" % lowest[0])
	var light: float = hall.warmth.light_energy
	_check(light > 0.0, "UC3: sảnh sáng lên (%.2f)" % light)
	_go(Vector3(0.0, 0.0, 26.0))
	await _wait(0.3)
	_win(3)
	_win(1)
	await _until(func() -> bool: return hall.souls[3].visible)
	_check(await _until(func() -> bool: return not hall.souls[3].visible and not hall.souls[1].visible), "UC4: hai người nữa được thả")
	_go(Vector3(0.0, 0.0, 4.0))
	_check(await _until(func() -> bool: return hall.get_present_count() == 2), "UC4: người thứ hai tới")
	_check(await _until(func() -> bool: return hall.get_present_count() == 3), "UC4: rồi người thứ ba")
	await _wait(1.0)
	_check(hall.warmth.light_energy > light, "UC4: càng đông càng sáng (%.2f)" % hall.warmth.light_energy)
	# Cáo đang đứng trong sảnh lúc có người được thả
	_win(2)
	_win(4)
	_check(await _until(func() -> bool: return hall.get_present_count() == 5), "UC4: cáo đang ở trong sảnh thì họ tới thẳng")
	_check(hall.souls.all(func(s: LatecomerSoul) -> bool: return s.lamp.lit and s.visible), "UC4: đủ năm ngọn đèn")
	_check(hall.stands.all(func(s: WorkSpot) -> bool: return s.gift.visible), "UC4: đủ năm món quà")
	var pot := hall.stands[3].stops[0] as FlowerPot
	_check(await _until(func() -> bool: return pot.flower.scale.x > 0.9), "UC4: người tưới cây làm hoa nở")
	_late.ritual.activated.emit()
	await _wait(1.5)
	_check(hall.souls.all(_faces.bind(hall.gate.global_position)), "UC5: cả sảnh quay về phía cổng")
	_check(hall.souls.all(func(s: LatecomerSoul) -> bool: return absf(s.rotation.x) < 0.01), "UC5: dừng tay, đứng thẳng")
	_king.approached.emit(_player)
	await _wait(0.2)
	_check(_shown() == 0 and not hall.warmth.visible, "UC5: vào trận thì sảnh trống")
	_check(hall.stands.all(func(s: WorkSpot) -> bool: return s.gift.visible), "UC5: quà vẫn ở lại")


func _uc6_to_uc10_fight() -> void:
	await _start_fight()
	var wind := _late.wind
	var health: HealthComponent = _king.leader.health
	_hold_king()
	health.set_current_health(int(health.max_health * 0.5))
	await _wait(0.6)
	_check(_shown() == 0 and not wind.has_gathered(), "UC6: Khỉ Vương còn khoẻ thì chưa ai tới")
	_player.energy.set_current(0)
	_player.wind_blast_cooldown_started.emit(1.0)
	health.set_current_health(int(health.max_health * 0.4))
	health.take_damage(int(health.max_health * 0.06))
	_check(await _until(wind.has_gathered), "UC6: Khỉ Vương yếu thì mọi người tới")
	_check(_shown() == 6 and _all_lit(), "UC6: đủ sáu người, đèn sáng")
	var to_king: Vector3 = _king.leader.global_position - _player.global_position
	to_king.y = 0.0
	to_king = to_king.normalized()
	var ahead: Array[float] = []
	for soul: LatecomerSoul in wind.souls:
		ahead.append((soul.global_position - _player.global_position).dot(to_king))
	_check(ahead.slice(0, -1).all(func(a: float) -> bool: return a < 0.0) and ahead[-1] == ahead.max(), "UC6: năm người sau lưng cáo, người làm vườn đứng trước nhất")
	_check(wind.souls.all(func(s: LatecomerSoul) -> bool: return s.global_basis.z.normalized().dot(to_king) > 0.95), "UC6: cùng nhìn về Khỉ Vương")
	_check(_king.leader.state_machine.current_state.name == &"Recognize", "UC6: Khỉ Vương khựng lại vì nhận ra người cũ")
	_check(wind.hint.is_offered(), "UC6: có dòng nhắc phím thổi")
	_check(_player.energy.current == _player.energy.get_max(), "UC6: trả đầy linh lực")
	_check(await _until(func() -> bool: return _shown() == 0 and wind.lights.visible, wind.stay_time + 2.0), "UC6: rồi thu thành đèn, trả sân trống")
	_check(wind.lights.count_lit() == 6 and _flat(wind.lights.global_position, _player.global_position) < 1.0, "UC6: sáu ngọn đèn sáng bay quanh cáo")
	# UC7
	var guard: Enemy = _ground_guard()
	guard.global_position = _player.global_position + Vector3(3.0, 0.0, 0.0)
	guard.reset_physics_interpolation()
	var roof: Enemy = _roof_guard()
	var shot: EnemyProjectile = _throw(roof)
	await get_tree().physics_frame
	var before: int = health.current_health
	var away: float = _flat(guard.global_position, _player.global_position)
	var gusts: Array[bool] = []
	wind.gusted.connect(func(with_player: bool) -> void: gusts.append(with_player))
	_player.energy.set_current(1)
	_player.start_wind_blast()
	_check(gusts == [true], "UC7: cáo thổi là tất cả cùng thổi")
	_check(health.current_health == before - wind.king_damage, "UC7: Khỉ Vương mất %d máu" % (before - health.current_health))
	_check(_player.energy.current == 1, "UC7: được trả lại linh lực vừa dùng (%d)" % _player.energy.current)
	_check(not shot.visible, "UC7: đạn đang bay tan hết")
	_check(not wind.hint.is_offered(), "UC7: đã biết thổi thì thôi nhắc")
	_check(wind.lights.count_lit() == 0, "UC7: thổi xong đèn tắt hết")
	await _wait(0.3)
	var facing: Vector3 = _player.get_facing_direction()
	_check(_shown() == 6 and wind.souls.all(func(s: LatecomerSoul) -> bool:
		var toward: Vector3 = s.global_basis.z
		toward.y = 0.0
		return toward.normalized().dot(facing) > 0.95), "UC7: cả sáu lao ra cùng hướng cáo thổi")
	await _wait(0.8)
	_check(_shown() == 0, "UC7: thổi xong thì tan, không đứng giữa sân")
	_check(_flat(guard.global_position, _player.global_position) > away + 2.0, "UC7: lính dưới đất bị hất ra (%.1f -> %.1f m)" % [away, _flat(guard.global_position, _player.global_position)])
	_check(roof.state_machine.current_state.name != &"Blown", "UC7: lính trên chòi không kẹt")
	_player.wind_blast_cooldown_started.emit(1.0)
	_check(gusts.size() == 1, "UC7: đang nghỉ thì chưa thổi tiếp")
	_go(Vector3(12.0, 0.0, -26.0))
	_check(await _until(wind.is_ready_to_blow, wind.rest_time + 2.0), "UC7: nghỉ xong lại sẵn sàng")
	_check(wind.lights.count_lit() == 6, "UC7: đủ sáu đèn là thổi được")
	_check(_flat(wind.lights.global_position, _player.global_position) < 1.0, "UC7: đèn bay theo chỗ cáo đang đứng")
	await _wait(wind.lead_wait + 1.0)
	_check(gusts.size() == 1, "UC8: các lần sau không tự thổi")
	health.set_current_health(1)
	_player.wind_blast_cooldown_started.emit(1.0)
	_check(gusts.size() == 2 and health.current_health == 1 and not _king.leader.is_dead(), "UC12: Khỉ Vương còn 1 máu thì gió không cướp đòn cuối")
	# UC9
	_king.leader.on_lethal_zone_entered()
	_check(await _until(func() -> bool: return _late.farewell.pickup.visible), "UC9: Khỉ Vương gục thì bùa hiện ra")
	_check(_on_posts() and _all_lit(), "UC9: đứng thành hai hàng, đèn sáng")
	await _wait(1.2)
	_check(not wind.warmth.visible and not wind.is_ready_to_blow(), "UC9: gió đồng lòng đã xong")
	_check(not _late.farewell.left_lamp.visible, "UC9: người làm vườn vẫn còn giữ đèn")
	# UC10
	var order: Array[int] = []
	_late.farewell.open_way()
	_late.farewell.open_way()
	_check(await _until(func() -> bool: return _late.farewell.little_king.visible, 2.0), "UC10: con khỉ nhỏ chạy ra từ cổng")
	await _late.farewell.bowing
	await _wait(_late.farewell.bow_time + _late.farewell.bow_hold * 0.5)
	_check(wind.souls.all(func(s: LatecomerSoul) -> bool: return s.rotation.x > s.bow_angle * 0.9), "UC10: tất cả cùng cúi chào một lượt")
	var done: Array[bool] = [false]
	_late.farewell.all_home.connect(func() -> void: done[0] = true)
	await _until(func() -> bool:
		for i: int in wind.souls.size():
			if not wind.souls[i].visible and i not in order:
				order.append(i)
		return done[0])
	_check(done[0] and _shown() == 0, "UC10: mọi người về hết")
	_check(await _until(func() -> bool: return not _late.farewell.little_king.visible, 2.0), "UC10: con khỉ nhỏ về cùng")
	_check(not order.is_empty() and order[-1] == wind.souls.size() - 1, "UC10: người làm vườn về sau cùng %s" % [order])
	_check(_late.farewell.left_lamp.visible and _late.farewell.pickup.visible, "UC10: đèn và bùa ở lại")
	_check(_player.controls_enabled, "UC10: không giữ điều khiển của người chơi")


func _uc8_idle() -> void:
	await _start_fight()
	_hold_king()
	var gusts: Array[bool] = []
	_late.wind.gusted.connect(func(with_player: bool) -> void: gusts.append(with_player))
	_king.leader.health.take_damage(int(_king.leader.health.max_health * 0.7))
	await _until(_late.wind.has_gathered)
	_check(await _until(func() -> bool: return not gusts.is_empty(), _late.wind.lead_wait + 1.5) and gusts == [false], "UC8: không thổi thì họ thổi trước")


func _uc12_extreme() -> void:
	await _start_fight()
	_hold_king()
	_late.wind.formation_scale = 10.0
	_go(Vector3(40.0, 0.0, -14.0))
	await _wait(0.2)
	_king.leader.health.take_damage(int(_king.leader.health.max_health * 0.7))
	await _until(_late.wind.has_gathered)
	var half: Vector2 = _late.wind.arena_half_size
	_check(_late.wind.souls.all(func(s: LatecomerSoul) -> bool:
		var at: Vector3 = _late.wind.to_local(s.global_position)
		return absf(at.x) <= half.x + 0.01 and absf(at.z) <= half.y + 0.01), "UC12: đội hình rất rộng vẫn đứng trong sân")
	await _start_fight()
	_king.leader.on_lethal_zone_entered()
	_check(await _until(func() -> bool: return _late.farewell.pickup.visible), "UC12: hạ Khỉ Vương từ đầy máu vẫn có bùa")
	_check(_on_posts() and _all_lit() and _shown() == 6, "UC12: và mọi người vẫn đứng hai hàng")


func _uc11_reload() -> void:
	await _load_zone([OFFERINGS])
	_check(_late.hall.get_present_count() == 5 and _shown() == 5 and not _late.wind.souls[-1].visible, "UC11: cổng chuối đã mở thì đủ năm người trong sảnh")
	_check(_late.hall.stands.all(func(s: WorkSpot) -> bool: return s.gift.visible), "UC11: và đủ năm món quà")
	await _load_zone([OFFERINGS, KING])
	_check(_shown() == 6 and _on_posts() and _late.farewell.pickup.visible, "UC11: thắng mà cổng gió chưa mở thì họ còn đợi")
	_check(not _late.farewell.left_lamp.visible, "UC11: đèn chưa để lại")
	_zone.get_node(^"WindSoulSequence").emit_signal(&"portal_opened")
	_check(await _until(func() -> bool: return _shown() == 0), "UC11: cổng mở thì họ đi về")
	await _load_zone([OFFERINGS, KING, PORTAL])
	_check(_shown() == 0 and _late.farewell.left_lamp.visible and _late.farewell.pickup.visible, "UC11: cổng đã mở thì chỉ còn đèn và bùa")
	await _load_zone([OFFERINGS, KING, PORTAL], true)
	_check(GameState.owns_charm(CHARM) and not is_instance_valid(_late.farewell.pickup) and _late.farewell.left_lamp.visible, "UC11: đã có bùa thì chỉ còn đèn")
	await _load_zone([OFFERINGS, KING], true)
	_check(_shown() == 6, "UC11: có bùa rồi mà cổng chưa mở thì họ vẫn đợi")
	_late.farewell.open_way()
	_check(await _until(func() -> bool: return _shown() == 0), "UC11: và vẫn về được")


func _start_fight() -> void:
	await _load_zone([OFFERINGS])
	if _king.introduction:
		_king.introduction = null
	_go(Vector3(0.0, 0.0, -34.0))
	_check(await _until(func() -> bool: return _king.fighting), "vào trận Khỉ Vương")
	_check(_shown() == 0, "UC5: sảnh trống khi vào trận")


## Giữ Khỉ Vương đứng yên để đo khoảng cách không bị nhiễu
func _hold_king() -> void:
	_king.leader.set_physics_process(false)


func _win(index: int) -> void:
	GardenRewards.offering(_late.offerings[index])


func _ground_guard() -> Enemy:
	for guard: Enemy in _king.guards:
		if is_instance_valid(guard) and guard != _king.leader and not guard is RoofBananaGrunt and not guard.is_dead():
			return guard
	return null


func _roof_guard() -> Enemy:
	for guard: Enemy in _king.guards:
		if is_instance_valid(guard) and guard is RoofBananaGrunt:
			return guard
	return null


func _throw(guard: Enemy) -> EnemyProjectile:
	var emitter := guard.get_node(^"ProjectileEmitter") as EnemyProjectileEmitter
	return emitter.launch((guard as WildEnemy).wildlife.skills[-1] as ProjectileSkillData, Vector3.RIGHT)


func _shown() -> int:
	return _late.wind.souls.filter(func(s: LatecomerSoul) -> bool: return s.visible).size()


func _all_lit() -> bool:
	return _late.wind.souls.all(func(s: LatecomerSoul) -> bool: return s.lamp.visible and s.lamp.lit and s.fade < 0.05)


func _on_posts() -> bool:
	for i: int in _late.farewell.souls.size():
		if _flat(_late.farewell.souls[i].global_position, _late.farewell.posts[i].global_position) > 0.1:
			return false
	return true


func _faces(soul: LatecomerSoul, point: Vector3) -> bool:
	var way: Vector3 = point - soul.global_position
	return absf(angle_difference(soul.global_rotation.y, atan2(way.x, way.z))) < 0.1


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
