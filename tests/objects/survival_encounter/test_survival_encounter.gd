extends Node3D
## Test trận sinh tồn (SurvivalEncounter): sống sót đủ thời gian thì thắng, quái ra liên tục.
##  UC1 Trước trận chỉ có quái đặt sẵn dưới Enemies; player bước vào thì trận bắt đầu, đồng hồ chạy.
##  UC2 Quái mới ra đều theo spawn_every bằng vòng triệu hồi tại một điểm dưới SpawnPoints, nhắm player ngay.
##  UC3 Số quái sống (kể cả đang triệu hồi) không bao giờ vượt max_alive.
##  UC4 Diệt hết quái trước khi hết giờ KHÔNG thắng trận.
##  UC5 Loại quái theo giai đoạn (SurvivalStage.start_time): sau mốc thì chỉ ra quái của giai đoạn mới.
##  UC6 Hết giờ: cleared đúng 1 lần, lưu cờ, quái còn lại biến mất, không ra thêm quái; time_left_changed đếm lùi.
##  UC7 Thông số cực đoan: survival_time 0 (thắng ngay), spawn_every rất nhỏ, max_alive 0, không có giai đoạn,
##      không có SpawnPoints (ra ở gốc trận). Không lỗi, vẫn thắng khi hết giờ.
## Không ghi save thật.

const SURVIVAL_PATH := "res://objects/core/encounter/survival_encounter/survival_encounter.tscn"
const STAGE_SCRIPT_PATH := "res://objects/core/encounter/survival_encounter/survival_stage.gd"
const SNOWMAN: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const PENGUIN: PackedScene = preload("res://entities/enemies/wildlife/ice/ice_penguin/ice_penguin.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const FLAG := &"test.survival_encounter"

var _failed: bool = false
var _scene: PackedScene
var _stage_script: Script
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	_scene = load(SURVIVAL_PATH) if ResourceLoader.exists(SURVIVAL_PATH) else null
	_stage_script = load(STAGE_SCRIPT_PATH) if ResourceLoader.exists(STAGE_SCRIPT_PATH) else null
	_check(_scene != null, "scene SurvivalEncounter tồn tại")
	_check(_stage_script != null, "script SurvivalStage tồn tại")
	if _scene != null and _stage_script != null:
		_build_arena()
		await _t_basic()
		await _t_cap()
		await _t_stages()
		await _t_zero_time()
		await _t_extreme()
	print("SURVIVAL_ENCOUNTER_CHECK " + ("FAILED" if _failed else "PASSED"))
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


func _stage(start: float, scenes: Array[PackedScene]) -> Resource:
	var s: Resource = _stage_script.new()
	s.set(&"start_time", start)
	s.set(&"enemies", scenes)
	return s


## initial: số quái đặt sẵn; points: chỗ đặt điểm xuất hiện (local); stages: mảng SurvivalStage
func _make(initial: int, points: Array[Vector3], stages: Array, props: Dictionary = {}) -> Node3D:
	var enc := _scene.instantiate() as Node3D
	enc.set(&"persistent_id", FLAG)
	enc.set(&"trigger_size", Vector3(20, 4, 20))
	enc.set(&"spawn_interval", 0.0)
	# Mảng phải đúng kiểu Array[SurvivalStage], sai kiểu thì set() bỏ qua không báo
	var typed := Array([], TYPE_OBJECT, &"Resource", _stage_script)
	typed.assign(stages)
	enc.set(&"stages", typed)
	for k: String in props:
		enc.set(k, props[k])
	var enemies := enc.get_node("Enemies") as Node3D
	for i in initial:
		var e := SNOWMAN.instantiate() as Enemy
		e.position = Vector3(-6.0 + 3.0 * i, 0.0, -4.0)
		enemies.add_child(e)
	var holder := enc.get_node_or_null("SpawnPoints") as Node3D
	_check(holder != null, "có node SpawnPoints")
	if holder != null:
		if points.is_empty():
			holder.free()
		else:
			for p in points:
				var m := Marker3D.new()
				m.position = p
				holder.add_child(m)
	add_child(enc)
	return enc


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


func _alive(enc: Node3D) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for n in enc.find_children("*", "Enemy", true, false):
		var e := n as Enemy
		if e.is_inside_tree() and not e.is_dead() and not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all(enc: Node3D) -> void:
	for e in _alive(enc):
		e.health.take_damage(999999)


func _enter(enc: Node3D) -> void:
	_player.global_position = enc.global_position + Vector3(0, 0.1, 0)
	await _frames(4)


func _leave(enc: Node3D) -> void:
	_player.global_position = Vector3(0, 0.1, 30)
	enc.queue_free()
	await _frames(4)


func _log(enc: Node3D) -> Dictionary:
	var log := {"cleared": 0, "ticks": []}
	enc.connect(&"cleared", func() -> void: log.cleared += 1)
	enc.connect(&"time_left_changed", func(s: int) -> void: (log.ticks as Array).append(s))
	return log


func _t_basic() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(5, 0, 5), Vector3(-5, 0, 5)]
	var enc := _make(2, points, [_stage(0.0, [SNOWMAN])],
		{"survival_time": 4.0, "spawn_every": 0.5, "max_alive": 6})
	var log := _log(enc)
	await _frames(3)
	_check(_alive(enc).size() == 2, "basic: trước trận chỉ có 2 quái đặt sẵn (%d)" % _alive(enc).size())
	await _enter(enc)
	_check(enc.call(&"is_running"), "basic: player vào thì trận bắt đầu")
	# Diệt hết quái đặt sẵn: chưa hết giờ thì chưa thắng
	_kill_all(enc)
	await _frames(5)
	_check(log.cleared == 0, "basic: diệt hết quái trước giờ thì chưa thắng")
	await _wait(1.6)
	var spawned := _alive(enc)
	_check(spawned.size() >= 1, "basic: quái mới ra liên tục (%d con sau 1.6 s)" % spawned.size())
	var at_points := not spawned.is_empty()
	var aggro := not spawned.is_empty()
	for e in spawned:
		var near := false
		for p in points:
			var w := enc.global_position + p
			near = near or Vector2(e.global_position.x - w.x, e.global_position.z - w.z).length() < 1.0
		at_points = at_points and near
		aggro = aggro and e.target == _player
	_check(at_points, "basic: quái ra tại điểm dưới SpawnPoints")
	_check(aggro, "basic: quái mới nhắm player ngay")
	_check(enc.call(&"get_time_left") < 4.0 and enc.call(&"get_time_left") > 0.0, "basic: đồng hồ đang đếm lùi")
	await _wait(3.0)
	await _frames(5)
	_check(log.cleared == 1, "basic: hết giờ thì thắng đúng 1 lần (%d)" % log.cleared)
	_check(GameState.has_flag(FLAG), "basic: lưu cờ persistent_id")
	_check(_alive(enc).is_empty(), "basic: hết giờ thì quái còn lại biến mất (%d)" % _alive(enc).size())
	_check(not enc.call(&"is_running"), "basic: trận dừng sau khi thắng")
	var ticks: Array = log.ticks
	_check(ticks.size() >= 4 and ticks[-1] == 0, "basic: time_left_changed đếm lùi về 0 (%s)" % str(ticks))
	await _wait(1.2)
	_check(_alive(enc).is_empty(), "basic: thắng rồi không ra thêm quái (kể cả vòng đang triệu hồi dở)")
	await _frames(3)
	_check(log.cleared == 1, "basic: không phát cleared lần 2")
	await _leave(enc)


func _t_cap() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(4, 0, 4), Vector3(-4, 0, 4), Vector3(0, 0, -4)]
	var enc := _make(1, points, [_stage(0.0, [SNOWMAN])],
		{"survival_time": 3.0, "spawn_every": 0.01, "max_alive": 3})
	await _frames(3)
	await _enter(enc)
	var peak := 0
	var pending_ok := true
	var t := 0.0
	while t < 2.5:
		peak = maxi(peak, _alive(enc).size())
		pending_ok = pending_ok and int(enc.call(&"get_alive_count")) <= 3
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_check(peak == 3, "cap: spawn_every 0.01 vẫn không vượt max_alive 3 (đỉnh %d)" % peak)
	_check(pending_ok, "cap: đếm cả quái đang triệu hồi, không vượt max_alive")
	await _leave(enc)


func _t_stages() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(4, 0, 4)]
	var enc := _make(0, points, [_stage(0.0, [SNOWMAN]), _stage(1.5, [PENGUIN])],
		{"survival_time": 5.0, "spawn_every": 0.3, "max_alive": 30})
	await _frames(3)
	# Không có quái đặt sẵn vẫn bắt đầu được
	await _enter(enc)
	_check(enc.call(&"is_running"), "stages: không có quái đặt sẵn vẫn bắt đầu")
	await _wait(1.2)
	var early_ok := not _alive(enc).is_empty()
	for e in _alive(enc):
		early_ok = early_ok and e.scene_file_path == SNOWMAN.resource_path
	_check(early_ok, "stages: trước 1.5 s chỉ ra Người tuyết")
	# Vòng triệu hồi mất ~0.8 s: Người tuyết gọi ngay trước mốc 1.5 s vẫn hiện tới ~2.3 s, đợi qua rồi mới dọn
	await _wait(1.2)
	_kill_all(enc)
	await _wait(1.0)
	var late_ok := not _alive(enc).is_empty()
	for e in _alive(enc):
		late_ok = late_ok and e.scene_file_path == PENGUIN.resource_path
	_check(late_ok, "stages: sau 1.5 s chỉ ra Chim cánh cụt")
	await _leave(enc)


func _t_zero_time() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var points: Array[Vector3] = [Vector3(4, 0, 4)]
	var enc := _make(2, points, [_stage(0.0, [SNOWMAN])], {"survival_time": 0.0})
	var log := _log(enc)
	await _frames(3)
	await _enter(enc)
	await _frames(5)
	_check(log.cleared == 1, "extreme: survival_time 0 thì thắng ngay (%d)" % log.cleared)
	_check(_alive(enc).is_empty(), "extreme: survival_time 0 thì quái đặt sẵn biến mất")
	await _leave(enc)


func _t_extreme() -> void:
	# max_alive 0, không giai đoạn, không SpawnPoints: không ra quái nào, vẫn thắng khi hết giờ
	GameState.replace_progress(PlayerProgress.new())
	var none: Array[Vector3] = []
	var enc := _make(1, none, [], {"survival_time": 1.0, "spawn_every": 0.1, "max_alive": 0})
	var log := _log(enc)
	await _frames(3)
	await _enter(enc)
	_kill_all(enc)
	await _wait(0.6)
	_check(_alive(enc).is_empty(), "extreme: max_alive 0 / không giai đoạn thì không ra quái")
	await _wait(0.8)
	await _frames(5)
	_check(log.cleared == 1, "extreme: vẫn thắng khi hết giờ")
	await _leave(enc)
	# Không có SpawnPoints nhưng có giai đoạn: quái ra ở gốc trận
	GameState.replace_progress(PlayerProgress.new())
	var enc2 := _make(0, none, [_stage(0.0, [SNOWMAN])], {"survival_time": 2.0, "spawn_every": 0.2, "max_alive": 2})
	enc2.position = Vector3(10, 0, 0)
	await _frames(3)
	await _enter(enc2)
	await _wait(1.2)
	var origin_ok := not _alive(enc2).is_empty()
	for e in _alive(enc2):
		origin_ok = origin_ok and Vector2(e.global_position.x - 10.0, e.global_position.z).length() < 1.0
	_check(origin_ok, "extreme: không có SpawnPoints thì quái ra ở gốc trận")
	await _leave(enc2)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
