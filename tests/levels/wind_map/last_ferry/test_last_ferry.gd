extends Node3D
## Test ký ức "Chuyến thuyền cuối" trong tầng 1 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Đi qua bến thuyền (có kiếm), hay đang đánh dở trận phòng 4 -> không có linh hồn, không vào ký ức.
## UC2 Hạ con liềm gục sau cùng -> xác nó nứt vỏ, linh hồn hiện ra rồi lướt tới chỗ chờ gần lối ra vườn (con liềm kia chết như
##     thường). Còn Đốm Phép thì chưa bấm được. Dọn xong phòng: KHÔNG tự vào; đứng gần linh hồn mới có gợi ý, bấm thì mực
##     loang từ linh hồn, vào ký ức đầy máu: cáo ở cầu tàu xưa, trời đổi sang đêm, cảnh hiện tại ẩn.
## UC3 Chết trong ký ức -> ký ức dựng lại từ đầu, cáo sống ở cầu tàu xưa, chưa tính là đã xem.
## UC4 Bước vào sân -> 3 người bị gọi thành quái; hạ con nào người đó tỉnh, lên thuyền, đèn của họ sáng.
##     Hết trận: 5 đèn sáng, 1 đèn tối, cổng cung điện đóng.
## UC5 Xong thì về phòng 4: trời, cảnh, máu như lúc vào; không thêm tiền, không thêm Sổ Quái Vật; đã xem không mất khi chết.
## UC6 Bỏ qua từ menu tạm dừng: chỉ được khi đang ở trong ký ức; bỏ qua cũng tính là đã xem.
## UC7 Đã xem -> bước qua lần nữa không vào lại.
## UC8 Thông số cực đoan: mực chạy 0.1 s, người đi 40 m/s -> vẫn đúng trình tự.
## UC9 Con liềm cuối rơi khỏi sàn (gục ở quá thấp) -> linh hồn hiện thẳng ở chỗ chờ, không kẹt dưới vực.
## UC10 Save cũ đã dọn phòng 4 từ trước -> linh hồn đứng chờ sẵn, bấm là vào.
## UC11 Về hiện tại -> linh hồn tan đi, dọn khỏi cảnh. Đã xem rồi vào lại khu -> không còn linh hồn.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const SWORD_FLAG := &"level_1.sword"
const FIGHT_FLAG := &"level_1.enc_guard_fight"
const PORTAL := ^"LastFerryMemory"
const FIGHT := ^"Rooms/Tier1/Room04GuardHall/GuardFight"
const GUIDE := ^"LastFerryGuide"
const DOCK := Vector3(0.0, 0.1, 13.4)
const SCYTHE := &"enemy_1"
const LIMIT := 40.0

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _portal: MemoryPortal
var _fight: Encounter
var _guide: SpiritGuide
var _currency_before: int = 0


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	await _load_zone(false)
	await _uc1_not_yet()
	if await _uc2_enter():
		await _uc3_death()
		await _uc4_fight()
		await _uc5_back()
		await _uc7_seen()
		await _load_zone(false)
		await _uc9_fell()
		await _load_zone(true)
		await _uc6_old_save_skip()
		await _load_zone(true, true)
		await _uc11_seen_reload()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _load_zone(fight_cleared: bool, seen: bool = false) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_flag(SWORD_FLAG)
	if fight_cleared:
		GameState.set_flag(FIGHT_FLAG)
	if seen:
		GameState.set_flag(&"memory.last_ferry")
	_zone = (load(TIER) as PackedScene).instantiate() as ZoneRoot
	add_child(_zone)
	if not _zone.is_combat_ready():
		await _zone.combat_ready
	_player = _zone.get_node(^"Player") as Player
	_portal = _zone.get_node_or_null(PORTAL) as MemoryPortal
	_check(_portal != null, "tầng 1 có cổng ký ức")
	_fight = _zone.get_node(FIGHT) as Encounter
	_guide = _zone.get_node_or_null(GUIDE) as SpiritGuide
	_check(seen or _guide != null, "tầng 1 có linh hồn dẫn đường")
	# UC8: mực chạy nhanh nhất có thể
	_portal.ink.cover_time = 0.1
	_portal.ink.hold_time = 0.0
	_portal.ink.reveal_time = 0.1


func _step_into_room() -> void:
	_player.teleport(_fight.global_position + Vector3(0.0, 0.1, 6.0), Vector3.FORWARD)
	await _wait(0.4)


func _enemies() -> Array[Enemy]:
	var list: Array[Enemy] = []
	for child: Node in _fight.get_node(^"Enemies").get_children():
		list.append(child as Enemy)
	return list


func _wait_awake() -> void:
	await _until(_fight.is_running)
	# Đợi đủ quái thức dậy: Encounter gọi từng con cách nhau spawn_interval
	await _wait(1.0)


func _of_kind(scythe: bool) -> Array[Enemy]:
	return _enemies().filter(func(enemy: Enemy) -> bool: return (enemy.data.bestiary_id == SCYTHE) == scythe)


func _kill(enemy: Enemy) -> void:
	enemy.health.take_damage(enemy.health.current_health)


func _release_of(enemy: Enemy) -> Node:
	var found: Array[Node] = enemy.find_children("*", "DeathEffectComponent", true, false)
	return found[0] if found.size() == 1 else null


## Bấm nút tương tác như người chơi: qua Interactor của cáo, không gọi thẳng vào linh hồn
func _press() -> bool:
	return (_player.find_children("*", "InteractorComponent", true, false)[0] as InteractorComponent).try_interact()


func _step_to_spirit() -> void:
	_player.teleport(_guide.global_position + Vector3(-1.4, 0.1, 0.0), Vector3.RIGHT)
	await _wait(0.4)


func _ink_focus() -> Vector3:
	return (_portal.ink.material_override as ShaderMaterial).get_shader_parameter(&"focus_world")


func _uc1_not_yet() -> void:
	_player.teleport(DOCK, Vector3.FORWARD)
	await _wait(1.5)
	_check(not _portal.is_inside_memory() and not _portal.ink.visible, "UC1: có kiếm đi qua bến thuyền thì không vào ký ức")
	await _step_into_room()
	await _wait(0.5)
	_check(not _portal.is_inside_memory() and not _portal.ink.visible, "UC1: chưa dọn xong phòng 4 thì chưa mở")
	_check(not _guide.spirit.visible and not _guide.is_waiting(), "UC1: chưa hạ quái thì chưa có linh hồn")
	_check(not _portal.can_skip(), "UC6: ở hiện tại không có gì để bỏ qua")


func _uc2_enter() -> bool:
	_player.grant_invincibility(90.0, false)
	_player.health.set_current_health(1)
	await _wait_awake()
	var scythes: Array[Enemy] = _of_kind(true)
	_check(scythes.size() == 2, "UC2: phòng 4 có 2 liềm (%d)" % scythes.size())
	_check(not _release_of(scythes[0]) is SpiritRelease and not _release_of(scythes[1]) is SpiritRelease, "UC2: còn 2 con thì chưa con nào mang linh hồn")
	_kill(scythes[0])
	_check(not _guide.spirit.visible, "UC2: con liềm đầu chết như thường, chưa có linh hồn")
	_check(_release_of(scythes[1]) is SpiritRelease, "UC2: con liềm còn lại đổi sang cảnh chết nứt vỏ, chỉ một cảnh chết")
	await _wait(0.1)
	var corpse: Vector3 = scythes[1].global_position
	_kill(scythes[1])
	await _wait(0.1)
	_check(_guide.spirit.visible and _flat(_guide.spirit.global_position, corpse) < 0.5, "UC2: linh hồn hiện ra ngay chỗ con liềm cuối gục")
	_check(await _until(_guide.is_waiting, 15.0), "UC2: linh hồn lướt tới chỗ chờ")
	_check(_guide.spirit.global_position.distance_to(_guide.global_position) < 0.1, "UC2: linh hồn đứng đúng chỗ chờ")
	_check(not is_instance_valid(scythes[1]), "UC2: xác con liềm cuối đã dọn")
	await _step_to_spirit()
	_check(_fight.is_running() and not _press(), "UC2: còn Đốm Phép thì chưa bấm được")
	for enemy: Enemy in _of_kind(false):
		_kill(enemy)
	await _wait(2.0)
	_check(not _fight.is_running(), "UC2: trận phòng 4 đã xong")
	_check(not _portal.ink.visible and not _portal.is_inside_memory(), "UC2: dọn xong phòng cũng không tự vào ký ức")
	_player.teleport(_fight.global_position + Vector3(-9.0, 0.1, 0.0), Vector3.RIGHT)
	await _wait(0.4)
	_check(not _press(), "UC2: đứng xa linh hồn thì không bấm được")
	await _step_to_spirit()
	_check(_press(), "UC2: đứng gần linh hồn thì bấm được")
	_check(not _press(), "UC2: bấm hai lần chỉ tính một")
	if not await _until(func() -> bool: return _portal.ink.visible, 5.0):
		_check(false, "UC2: bấm xong mực loang ra")
		return false
	_check(_flat(_ink_focus(), _guide.global_position) < 0.5, "UC2: mực loang từ linh hồn (lệch %.2f m)" % _flat(_ink_focus(), _guide.global_position))
	_check(await _until(_portal.is_inside_memory), "UC2: vào ký ức")
	_currency_before = GameState.get_currency(GameState.UPGRADE_CURRENCY)
	_check(_currency_before > 0, "UC2: tiền rơi ở phòng 4 đã về túi trước khi vào (%d)" % _currency_before)
	await _until(func() -> bool: return _portal.can_skip())
	var stage := _portal.get_stage()
	_check(stage is LastFerry, "UC2: dựng đúng cảnh Chuyến thuyền cuối")
	_check(_player.health.current_health == _player.health.max_health, "UC2: vào ký ức thì đầy máu")
	_check(_player.global_position.distance_to(stage.entry.global_position) < 1.5, "UC2: cáo ở cầu tàu xưa")
	_check(_flat(_ink_focus(), _player.global_position) < 1.5, "UC2: mực rách ra từ chỗ cáo đứng")
	_check(_portal.world_environment.environment == stage.environment, "UC2: trời đã là đêm xưa")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return not node.visible), "UC2: cảnh hiện tại đã ẩn")
	_check(_player.controls_enabled, "UC2: người chơi điều khiển được ngay")
	_check(await _until(_player.is_on_floor, 2.0), "UC2: cáo đứng trên sàn cầu tàu")
	_check(_portal.can_skip(), "UC6: trong ký ức thì bỏ qua được")
	return true


func _uc3_death() -> void:
	# Giữ id thay vì node: node cũ bị giải phóng thì lambda không bắt được nữa
	var before: int = _portal.get_stage().get_instance_id()
	_player.health.take_damage(_player.health.current_health)
	await _until(func() -> bool: return _portal.is_inside_memory() and _portal.get_stage().get_instance_id() != before)
	await _wait(0.5)
	_check(_portal.is_inside_memory(), "UC3: chết xong vẫn ở trong ký ức")
	_check(_portal.get_stage().get_instance_id() != before and not is_instance_id_valid(before), "UC3: cảnh được dựng lại từ đầu")
	_check(not _player.health.is_dead(), "UC3: cáo sống lại")
	_check(not GameState.has_flag(_portal.persistent_id), "UC3: chưa tính là đã xem")
	await _until(func() -> bool: return _player.controls_enabled and _player.is_on_floor())


func _uc4_fight() -> void:
	var stage := _portal.get_stage() as LastFerry
	_player.grant_invincibility(120.0, false)
	for passenger: MemoryPassenger in stage.early_boarders + stage.called:
		passenger.walk_speed = 40.0
	_check(_lit(stage) <= 1, "UC4: lúc đầu chỉ người ngồi sẵn có đèn")
	_player.teleport(stage.encounter.global_position + Vector3(0.0, 0.1, 1.0))
	for passenger: MemoryPassenger in stage.called:
		var enemy: Enemy = passenger.enemy
		_check(await _until(enemy.is_inside_tree), "UC4: %s thành quái" % passenger.name)
		_check(not passenger.lamp.lit, "UC4: đèn của %s còn tối" % passenger.name)
		enemy.health.take_damage(enemy.health.current_health)
		_check(await _until(func() -> bool: return passenger.lamp.lit), "UC4: %s tỉnh lại, đèn sáng" % passenger.name)
	_check(_lit(stage) == stage.lamps.size() - 1, "UC4: 5 đèn sáng, 1 đèn tối (%d sáng)" % _lit(stage))
	_check(await _until(stage.is_gate_closed), "UC4: cổng cung điện đóng lại")


func _uc5_back() -> void:
	var stage := _portal.get_stage()
	var night: Environment = stage.environment
	_check(await _until(func() -> bool: return not _portal.is_inside_memory() and _player.controls_enabled), "UC5: về hiện tại")
	await _wait(0.5)
	_check(not is_instance_valid(stage), "UC5: cảnh xưa đã dọn")
	_check(_player.global_position.distance_to(_portal.return_point.global_position) < 1.5, "UC5: cáo ở phòng 4")
	_check(_player.is_on_floor() and _in_room(_player.global_position), "UC5: cáo đứng vững trong phòng 4")
	_check(_portal.world_environment.environment != night, "UC5: trời trở lại hiện tại")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return node.visible), "UC5: cảnh hiện tại hiện lại")
	_check(_player.health.current_health == 1, "UC5: máu như lúc vào")
	_check(GameState.get_currency(GameState.UPGRADE_CURRENCY) == _currency_before, "UC5: ký ức không thưởng tiền")
	_check(GameState.get_kill_count(SCYTHE) == 2, "UC5: Sổ Quái Vật chỉ có 2 con ở phòng 4")
	_check(await _until(func() -> bool: return not is_instance_valid(_guide), 6.0), "UC11: linh hồn tan đi rồi dọn khỏi cảnh")
	GameState.restore_checkpoint()
	_check(GameState.has_flag(_portal.persistent_id), "UC5: chết sau đó vẫn tính là đã xem")


func _uc7_seen() -> void:
	GameState.set_flag(FIGHT_FLAG)
	_player.teleport(DOCK)
	await _wait(0.3)
	await _step_into_room()
	await _wait(2.0)
	_check(not _portal.is_inside_memory() and not _portal.ink.visible, "UC7: đã xem thì không vào lại")


func _uc9_fell() -> void:
	await _step_into_room()
	_player.grant_invincibility(30.0, false)
	await _wait_awake()
	var scythes: Array[Enemy] = _of_kind(true)
	_kill(scythes[0])
	scythes[1].global_position += Vector3.DOWN * 12.0
	_kill(scythes[1])
	_check(_guide.is_waiting() and _guide.spirit.visible, "UC9: con cuối rơi xuống vực thì linh hồn hiện thẳng ở chỗ chờ")
	_check(_guide.spirit.global_position.distance_to(_guide.global_position) < 0.1, "UC9: linh hồn không kẹt dưới vực")
	for enemy: Enemy in _of_kind(false):
		_kill(enemy)
	await _step_to_spirit()
	_check(_press(), "UC9: vẫn bấm vào được")
	await _until(_portal.can_skip)


func _uc6_old_save_skip() -> void:
	_check(_guide.is_waiting() and _guide.spirit.visible, "UC10: save cũ đã dọn phòng 4 thì linh hồn đứng chờ sẵn")
	await _step_into_room()
	await _wait(1.0)
	_check(not _portal.is_inside_memory() and not _portal.ink.visible, "UC10: bước vào phòng không tự mở")
	await _step_to_spirit()
	_check(_press(), "UC10: bấm là vào")
	_check(await _until(_portal.can_skip), "UC10: đã ở trong ký ức")
	_portal.skip()
	_check(not _portal.can_skip(), "UC6: bấm hai lần chỉ tính một")
	_check(await _until(func() -> bool: return not _portal.is_inside_memory() and _player.controls_enabled), "UC6: bỏ qua thì về hiện tại")
	_check(GameState.has_flag(_portal.persistent_id), "UC6: bỏ qua cũng tính là đã xem")
	_check(_player.global_position.distance_to(_portal.return_point.global_position) < 1.5, "UC6: cáo ở phòng 4")


func _uc11_seen_reload() -> void:
	await _wait(0.3)
	_check(not is_instance_valid(_guide), "UC11: đã xem rồi vào lại khu thì không còn linh hồn")
	await _step_into_room()
	await _wait(1.0)
	_check(not _portal.is_inside_memory() and not _portal.ink.visible, "UC11: không vào lại ký ức")


func _in_room(at: Vector3) -> bool:
	return absf(at.x - _fight.global_position.x) < 14.0 and absf(at.z - _fight.global_position.z) < 11.0


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _lit(stage: LastFerry) -> int:
	return stage.lamps.filter(func(lamp: BoatLamp) -> bool: return lamp.lit).size()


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
