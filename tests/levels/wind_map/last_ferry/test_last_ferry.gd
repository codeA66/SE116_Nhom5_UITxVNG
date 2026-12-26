extends Node3D
## Test ký ức "Chuyến thuyền cuối" trong tầng 1 Map Gió thật. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Chưa nhặt kiếm mà bước qua chân cầu thang -> không vào ký ức.
## UC2 Có kiếm -> vào ký ức: cáo đứng ở cầu tàu xưa, trời đổi sang đêm, cảnh hiện tại ẩn, trả điều khiển.
## UC3 Chết trong ký ức -> ký ức dựng lại từ đầu, cáo sống ở cầu tàu xưa, chưa tính là đã xem.
## UC4 Bước vào sân -> 3 người bị gọi thành quái; hạ con nào người đó tỉnh, lên thuyền, đèn của họ sáng.
##     Hết trận: 5 đèn sáng, 1 đèn tối, cổng cung điện đóng.
## UC5 Xong thì về hiện tại: trời, cảnh, máu như lúc vào; không thêm tiền, không thêm Sổ Quái Vật; đã xem không mất khi chết.
## UC6 Bỏ qua từ menu tạm dừng: chỉ được khi đang ở trong ký ức; bỏ qua cũng tính là đã xem.
## UC7 Đã xem -> bước qua lần nữa không vào lại.
## UC8 Thông số cực đoan: mực chạy 0.1 s, người đi 40 m/s -> vẫn đúng trình tự.

const TIER := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const SWORD_FLAG := &"level_1.sword"
const PORTAL := ^"LastFerryMemory"
const LIMIT := 40.0

var _fails: int = 0
var _zone: ZoneRoot
var _player: Player
var _portal: MemoryPortal


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	await _load_zone(false)
	await _uc1_no_sword()
	await _uc2_enter()
	await _uc3_death()
	await _uc4_fight()
	await _uc5_back()
	await _uc7_seen()
	await _load_zone(true)
	await _uc6_skip()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _load_zone(with_sword: bool) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
	GameState.replace_progress(PlayerProgress.new())
	if with_sword:
		GameState.set_flag(SWORD_FLAG)
	_zone = (load(TIER) as PackedScene).instantiate() as ZoneRoot
	add_child(_zone)
	if not _zone.is_combat_ready():
		await _zone.combat_ready
	_player = _zone.get_node(^"Player") as Player
	_portal = _zone.get_node_or_null(PORTAL) as MemoryPortal
	_check(_portal != null, "tầng 1 có cổng ký ức")
	# UC8: mực chạy nhanh nhất có thể
	_portal.ink.cover_time = 0.1
	_portal.ink.hold_time = 0.0
	_portal.ink.reveal_time = 0.1


func _cross_portal() -> void:
	_player.teleport(_portal.global_position + Vector3(0.0, 0.1, 0.0), Vector3.FORWARD)
	await _wait(1.0)


func _uc1_no_sword() -> void:
	await _cross_portal()
	_check(not _portal.is_inside_memory(), "UC1: chưa có kiếm thì không vào ký ức")
	_check(not _portal.can_skip(), "UC6: ở hiện tại không có gì để bỏ qua")
	_player.teleport(_portal.return_point.global_position)
	await _wait(0.2)


func _uc2_enter() -> void:
	GameState.set_flag(SWORD_FLAG)
	_player.health.set_current_health(maxi(_player.health.max_health - 1, 1))
	await _cross_portal()
	_check(await _until(_portal.is_inside_memory), "UC2: có kiếm thì vào ký ức")
	var stage := _portal.get_stage()
	_check(stage is LastFerry, "UC2: dựng đúng cảnh Chuyến thuyền cuối")
	_check(_player.global_position.distance_to(stage.entry.global_position) < 1.5, "UC2: cáo ở cầu tàu xưa")
	_check(_portal.world_environment.environment == stage.environment, "UC2: trời đã là đêm xưa")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return not node.visible), "UC2: cảnh hiện tại đã ẩn")
	_check(_player.controls_enabled, "UC2: người chơi điều khiển được ngay")
	_check(_player.is_on_floor(), "UC2: cáo đứng trên sàn cầu tàu")
	_check(_portal.can_skip(), "UC6: trong ký ức thì bỏ qua được")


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
	_check(_player.global_position.distance_to(_portal.return_point.global_position) < 1.5, "UC5: cáo cạnh thuyền cũ")
	_check(_portal.world_environment.environment != night, "UC5: trời trở lại hiện tại")
	_check(_portal.hide_in_past.all(func(node: Node3D) -> bool: return node.visible), "UC5: cảnh hiện tại hiện lại")
	_check(_player.health.current_health == maxi(_player.health.max_health - 1, 1), "UC5: máu như lúc vào")
	_check(GameState.get_currency(GameState.UPGRADE_CURRENCY) == 0, "UC5: không thưởng tiền")
	_check(GameState.get_kill_count(&"enemy_1") == 0, "UC5: không ghi Sổ Quái Vật")
	GameState.restore_checkpoint()
	_check(GameState.has_flag(_portal.persistent_id), "UC5: chết sau đó vẫn tính là đã xem")


func _uc7_seen() -> void:
	GameState.set_flag(SWORD_FLAG)
	await _cross_portal()
	_check(not _portal.is_inside_memory(), "UC7: đã xem thì không vào lại")


func _uc6_skip() -> void:
	await _cross_portal()
	_check(await _until(_portal.can_skip), "UC6: vào lại ký ức ở lượt chơi mới")
	_portal.skip()
	_check(not _portal.can_skip(), "UC6: bấm hai lần chỉ tính một")
	_check(await _until(func() -> bool: return not _portal.is_inside_memory() and _player.controls_enabled), "UC6: bỏ qua thì về hiện tại")
	_check(GameState.has_flag(_portal.persistent_id), "UC6: bỏ qua cũng tính là đã xem")
	_check(_player.global_position.distance_to(_portal.return_point.global_position) < 1.5, "UC6: cáo cạnh thuyền cũ")


func _lit(stage: LastFerry) -> int:
	return stage.lamps.filter(func(lamp: BoatLamp) -> bool: return lamp.lit).size()


func _until(condition: Callable) -> bool:
	var left := LIMIT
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
