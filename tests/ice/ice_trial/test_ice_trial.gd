extends Node3D
## Test đảo thử thách nhận kỹ năng Băng Giá: tượng giữa đảo + trận triệu hồi liên tục (SummonTrialEncounter).
## Viết TRƯỚC khi code (TDD). Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Lên đảo chưa có quái; đứng trong vùng trận cũng không tự bắt đầu.
## UC2 Tương tác với tượng: trận bắt đầu (started 1 lần), quái được triệu hồi liên tục tại điểm dưới SpawnPoints, nhắm player.
##     Tương tác thêm lúc đang đánh không làm gì; gọi begin() lần 2 không sinh trận đôi.
## UC3 Số quái sống (kể cả đang triệu hồi) không vượt max_alive; tổng số quái triệu hồi đúng total_to_summon.
## UC4 Diệt hết quái đang có khi chưa triệu hồi đủ thì chưa thắng. Diệt hết đủ tổng: cleared 1 lần, lưu cờ, không ra thêm.
## UC5 Thắng xong: tương tác với tượng -> nhận kỹ năng, lưu cờ đã nhận; tượng tắt tương tác.
## UC6 Nạp lại khu khi đã thắng nhưng chưa nhận: không có trận, tượng trao kỹ năng ngay. Đã nhận: tượng tắt.
## UC7 Thông số cực đoan: total 0 (thắng ngay), total 1, max_alive lớn hơn total, summon_interval rất nhỏ,
##     không có SpawnPoints (ra ở gốc trận), danh sách quái rỗng (thắng ngay, không treo trận).

const TRIAL_PATH := "res://objects/core/encounter/survival_encounter/summon_trial_encounter.tscn"
const ALTAR_PATH := "res://levels/zone_3_ice/tier_1/props/ice_trial_altar/ice_trial_altar.tscn"
const ICE_AGE: Resource = preload("res://abilities/ice_age/ice_age.tres")
const SNOWMAN: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TRIAL_FLAG := &"test.ice_trial.won"
const GRANT_FLAG := &"test.ice_trial.granted"

var _failed: bool = false
var _trial_scene: PackedScene
var _altar_scene: PackedScene
var _player: Player


func _ready() -> void:
	for progress_signal: Signal in [GameState.progress_changed, GameState.progress_committed]:
		if progress_signal.is_connected(SaveManager.save_game):
			progress_signal.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	_trial_scene = load(TRIAL_PATH) if ResourceLoader.exists(TRIAL_PATH) else null
	_altar_scene = load(ALTAR_PATH) if ResourceLoader.exists(ALTAR_PATH) else null
	_check(_trial_scene != null, "có scene SummonTrialEncounter")
	_check(_altar_scene != null, "có scene tượng thử thách")
	if _trial_scene != null and _altar_scene != null:
		_build_arena()
		await _t_full_flow()
		await _t_cap_and_total()
		await _t_reload_states()
		await _t_extreme()
	print("ICE_TRIAL_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _build_arena() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	add_child(floor_body)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_player.global_position = Vector3(0, 0.1, 30)
	_player.get_node("HurtboxComponent").set_invincible(9999.0)


## Dựng trận + tượng; points rỗng = xoá SpawnPoints
func _make(points: Array[Vector3], props: Dictionary) -> Array[Node3D]:
	var trial := _trial_scene.instantiate() as Node3D
	trial.set(&"persistent_id", TRIAL_FLAG)
	trial.set(&"trigger_size", Vector3(20, 4, 20))
	var scenes: Array[PackedScene] = [SNOWMAN]
	trial.set(&"enemy_scenes", scenes)
	for key: String in props:
		trial.set(key, props[key])
	var holder := trial.get_node_or_null("SpawnPoints") as Node3D
	_check(holder != null, "trận có node SpawnPoints")
	if holder != null:
		if points.is_empty():
			holder.free()
		else:
			for p in points:
				var marker := Marker3D.new()
				marker.position = p
				holder.add_child(marker)
	add_child(trial)
	var altar := _altar_scene.instantiate() as Node3D
	altar.set(&"ability", ICE_AGE)
	altar.set(&"persistent_id", GRANT_FLAG)
	altar.set(&"trial", trial)
	add_child(altar)
	altar.global_position = Vector3(0, 0, 0)
	return [trial, altar]


func _interactable(altar: Node3D) -> InteractableComponent:
	return altar.get_node("InteractableComponent") as InteractableComponent


func _alive(trial: Node3D) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for n in trial.find_children("*", "Enemy", true, false):
		var e := n as Enemy
		if e.is_inside_tree() and not e.is_dead() and not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all(trial: Node3D) -> void:
	for e in _alive(trial):
		e.health.take_damage(999999)


func _log(trial: Node3D) -> Dictionary:
	var log := {"started": 0, "cleared": 0}
	trial.connect(&"started", func() -> void: log.started += 1)
	trial.connect(&"cleared", func() -> void: log.cleared += 1)
	return log


func _remove(nodes: Array[Node3D]) -> void:
	_player.global_position = Vector3(0, 0.1, 30)
	for n in nodes:
		n.queue_free()
	await _frames(4)


## Diệt quái liên tục cho tới khi trận thắng hoặc hết giờ chờ
func _grind(trial: Node3D, log: Dictionary, timeout: float) -> void:
	var t := 0.0
	while log.cleared == 0 and t < timeout:
		_kill_all(trial)
		await _wait(0.2)
		t += 0.2


func _t_full_flow() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(5, 0, 5), Vector3(-5, 0, 5)]
	var made := _make(points, {"total_to_summon": 5, "max_alive": 2, "summon_interval": 0.3})
	var trial := made[0]
	var altar := made[1]
	var log := _log(trial)
	# UC1: đứng trong vùng trận, chưa tương tác
	_player.global_position = Vector3(2, 0.1, 0)
	await _wait(1.0)
	_check(not trial.call(&"is_running"), "UC1 đứng trên đảo chưa tương tác thì trận chưa bắt đầu")
	_check(_alive(trial).is_empty(), "UC1 chưa có quái")
	_check(_interactable(altar).can_interact(_player), "UC1 tượng tương tác được")
	# UC2
	_interactable(altar).interact(_player)
	await _frames(3)
	_check(trial.call(&"is_running"), "UC2 tương tác thì trận bắt đầu")
	_check(log.started == 1, "UC2 started phát 1 lần")
	_check(not _interactable(altar).can_interact(_player), "UC2 đang đánh thì tượng không tương tác được")
	trial.call(&"begin", _player)
	_interactable(altar).interact(_player)
	await _wait(1.5)
	_check(log.started == 1, "UC2 begin lần 2 / tương tác thêm không sinh trận đôi")
	var spawned := _alive(trial)
	_check(not spawned.is_empty(), "UC2 quái được triệu hồi (%d)" % spawned.size())
	var ok := not spawned.is_empty()
	for e in spawned:
		var near := false
		for p in points:
			var w := trial.global_position + p
			near = near or Vector2(e.global_position.x - w.x, e.global_position.z - w.z).length() < 1.5
		ok = ok and near and e.target == _player
	_check(ok, "UC2 quái ra tại SpawnPoints và nhắm player")
	# UC4: diệt hết lứa đầu, chưa đủ tổng thì chưa thắng
	_kill_all(trial)
	await _frames(5)
	_check(log.cleared == 0, "UC4 diệt hết khi chưa đủ tổng thì chưa thắng")
	await _grind(trial, log, 15.0)
	_check(log.cleared == 1, "UC4 diệt đủ tổng thì thắng 1 lần")
	_check(int(trial.call(&"get_summoned_count")) == 5, "UC3 tổng triệu hồi đúng 5 (%d)" % int(trial.call(&"get_summoned_count")))
	_check(GameState.has_flag(TRIAL_FLAG), "UC4 lưu cờ thắng trận")
	await _wait(1.5)
	_check(_alive(trial).is_empty(), "UC4 thắng rồi không ra thêm quái")
	# UC5
	_check(not GameState.has_ability(&"ice_age"), "UC5 chưa tương tác thì chưa có kỹ năng")
	_check(_interactable(altar).can_interact(_player), "UC5 thắng xong tượng tương tác được")
	await _claim(altar)
	_check(GameState.has_ability(&"ice_age"), "UC5 tương tác thì nhận Băng Giá")
	_check(GameState.has_flag(GRANT_FLAG), "UC5 lưu cờ đã nhận")
	_check(not _interactable(altar).can_interact(_player), "UC5 nhận xong tượng tắt tương tác")
	await _remove(made)


func _t_cap_and_total() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(4, 0, 4), Vector3(-4, 0, 4), Vector3(0, 0, -4)]
	var made := _make(points, {"total_to_summon": 6, "max_alive": 3, "summon_interval": 0.01})
	var trial := made[0]
	_interactable(made[1]).interact(_player)
	var peak := 0
	var cap_ok := true
	var t := 0.0
	while t < 2.0:
		peak = maxi(peak, _alive(trial).size())
		cap_ok = cap_ok and int(trial.call(&"get_alive_count")) <= 3
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_check(peak == 3, "UC3 summon_interval 0.01 vẫn không vượt max_alive 3 (đỉnh %d)" % peak)
	_check(cap_ok, "UC3 đếm cả quái đang triệu hồi")
	await _remove(made)


func _t_reload_states() -> void:
	# Đã thắng, chưa nhận
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_flag(TRIAL_FLAG)
	var points: Array[Vector3] = [Vector3(4, 0, 4)]
	var made := _make(points, {"total_to_summon": 3})
	var log := _log(made[0])
	await _frames(3)
	_check(_interactable(made[1]).can_interact(_player), "UC6 đã thắng: tượng trao kỹ năng được ngay")
	await _claim(made[1])
	_check(log.started == 0 and _alive(made[0]).is_empty(), "UC6 đã thắng: không mở lại trận")
	_check(GameState.has_ability(&"ice_age"), "UC6 đã thắng: tương tác nhận kỹ năng")
	await _remove(made)
	# Đã nhận
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_flag(TRIAL_FLAG)
	GameState.set_flag(GRANT_FLAG)
	made = _make(points, {"total_to_summon": 3})
	await _frames(3)
	_check(not _interactable(made[1]).can_interact(_player), "UC6 đã nhận: tượng tắt tương tác")
	await _remove(made)


func _t_extreme() -> void:
	var none: Array[Vector3] = []
	var points: Array[Vector3] = [Vector3(4, 0, 4)]
	# total 0
	GameState.replace_progress(PlayerProgress.new())
	var made := _make(points, {"total_to_summon": 0})
	var log := _log(made[0])
	_interactable(made[1]).interact(_player)
	await _frames(5)
	_check(log.cleared == 1, "UC7 total 0 thì thắng ngay")
	await _remove(made)
	# total 1, max_alive lớn hơn total
	GameState.replace_progress(PlayerProgress.new())
	made = _make(points, {"total_to_summon": 1, "max_alive": 10, "summon_interval": 0.1})
	log = _log(made[0])
	_interactable(made[1]).interact(_player)
	await _wait(1.5)
	_check(_alive(made[0]).size() == 1, "UC7 total 1 / max_alive 10: chỉ 1 quái (%d)" % _alive(made[0]).size())
	await _grind(made[0], log, 5.0)
	_check(log.cleared == 1 and int(made[0].call(&"get_summoned_count")) == 1, "UC7 total 1 thắng sau 1 quái")
	await _remove(made)
	# Không có SpawnPoints: ra ở gốc trận
	GameState.replace_progress(PlayerProgress.new())
	made = _make(none, {"total_to_summon": 2, "max_alive": 2, "summon_interval": 0.1})
	made[0].position = Vector3(10, 0, 0)
	await _frames(2)
	_interactable(made[1]).interact(_player)
	await _wait(1.5)
	var origin_ok := not _alive(made[0]).is_empty()
	for e in _alive(made[0]):
		origin_ok = origin_ok and Vector2(e.global_position.x - 10.0, e.global_position.z).length() < 1.5
	_check(origin_ok, "UC7 không có SpawnPoints thì quái ra ở gốc trận")
	await _remove(made)
	# Danh sách quái rỗng: không treo trận
	GameState.replace_progress(PlayerProgress.new())
	made = _make(points, {"total_to_summon": 5})
	var empty: Array[PackedScene] = []
	made[0].set(&"enemy_scenes", empty)
	log = _log(made[0])
	_interactable(made[1]).interact(_player)
	await _frames(5)
	_check(log.cleared == 1, "UC7 không có loại quái nào thì thắng ngay, không treo trận")
	await _remove(made)


## Tương tác nhận kỹ năng, chờ màn trình diễn tới đỉnh (trao kỹ năng) rồi đóng bảng
func _claim(altar: Node3D) -> void:
	_interactable(altar).interact(_player)
	var acquire := altar.get_node_or_null("AbilityAcquireVfx")
	var t := 0.0
	while not GameState.has_ability(&"ice_age") and t < 10.0:
		await get_tree().create_timer(0.1, true, true).timeout
		t += 0.1
	if acquire != null:
		while not bool(acquire.call(&"is_idle")) and t < 15.0:
			acquire.call(&"close_reveal")
			await get_tree().create_timer(0.1, true, true).timeout
			t += 0.1
	get_tree().paused = false
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
