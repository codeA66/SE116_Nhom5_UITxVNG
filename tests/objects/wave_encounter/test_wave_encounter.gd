extends Node3D
## Test trận đánh theo đợt (WaveEncounter).
##  UC1 Đợt 1 đứng sẵn trong phòng (quái con trực tiếp của Enemies). Quái các đợt sau (Waves/WaveN) KHÔNG có trong cây
##      trước khi tới lượt: không thấy, không va chạm.
##  UC2 Player bước vào → trận bắt đầu; diệt hết đợt 1 thì trận CHƯA dọn. Sau wave_delay giây, đợt 2 được triệu hồi
##      bằng vòng triệu hồi (SummonCircle) đúng chỗ đặt; phát wave_started(1).
##  UC3 Diệt hết đợt cuối → cleared đúng 1 lần, lưu cờ persistent_id.
##  UC4 Vào khu lần sau (đã có cờ): không còn quái nào, kể cả các đợt sau.
##  UC5 Thông số lệch / cực đoan: wave_delay 0, đợt rỗng ở giữa (bỏ qua), chỉ 1 đợt (giống Encounter), 5 đợt.
##  UC6 Quái đợt sau nhắm player ngay khi xuất hiện (aggro_on_start).
## Không ghi save thật.

const WAVE_ENCOUNTER_PATH := "res://objects/core/encounter/wave_encounter/wave_encounter.tscn"
const ENEMY_SCENE: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TICK := 1.0 / 60.0
const FLAG := &"test.wave_encounter"

var _failed: bool = false
var _scene: PackedScene
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	_scene = load(WAVE_ENCOUNTER_PATH) if ResourceLoader.exists(WAVE_ENCOUNTER_PATH) else null
	_check(_scene != null, "scene WaveEncounter tồn tại")
	if _scene != null:
		_build_arena()
		await _t_basic()
		await _t_cleared_flag_persists()
		await _t_zero_delay_and_empty_wave()
		await _t_single_wave()
		await _t_five_waves()
	print("WAVE_ENCOUNTER_CHECK " + ("FAILED" if _failed else "PASSED"))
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


## waves: mảng số quái mỗi đợt (đợt 0 = đứng sẵn). Quái đặt thành hàng cách nhau 3 m
func _make(waves: Array, props: Dictionary = {}) -> Node3D:
	var enc := _scene.instantiate() as Node3D
	enc.set(&"persistent_id", FLAG)
	enc.set(&"trigger_size", Vector3(20, 4, 20))
	enc.set(&"spawn_interval", 0.0)
	for k: String in props:
		enc.set(k, props[k])
	var enemies := enc.get_node("Enemies") as Node3D
	var holder := enc.get_node("Waves") as Node3D
	for w in waves.size():
		var parent := enemies
		if w > 0:
			parent = Node3D.new()
			parent.name = "Wave%d" % (w + 1)
			holder.add_child(parent)
		for i in int(waves[w]):
			var e := ENEMY_SCENE.instantiate() as Enemy
			e.position = Vector3(-6.0 + 3.0 * i, 0.0, -4.0 + 2.0 * w)
			parent.add_child(e)
	add_child(enc)
	return enc


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _enemies_in_tree(enc: Node3D) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for n in enc.find_children("*", "Enemy", true, false):
		var e := n as Enemy
		if e.is_inside_tree() and not e.is_dead():
			out.append(e)
	return out


func _kill_all(enc: Node3D) -> void:
	for e in _enemies_in_tree(enc):
		e.health.take_damage(999999)


## Đợi tới khi có đúng count quái sống trong cây (tối đa max_time s); trả về thời gian đã đợi, -1 nếu không tới
func _wait_alive(enc: Node3D, count: int, max_time: float) -> float:
	var t := 0.0
	while t < max_time:
		if _enemies_in_tree(enc).size() == count:
			return t
		await get_tree().physics_frame
		t += TICK
	return -1.0


func _enter(enc: Node3D) -> void:
	_player.global_position = enc.global_position + Vector3(0, 0.1, 0)
	await _frames(4)


func _leave(enc: Node3D) -> void:
	_player.global_position = Vector3(0, 0.1, 30)
	enc.queue_free()
	await _frames(4)


func _t_basic() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var enc := _make([2, 2], {"wave_delay": 0.6})
	await _frames(3)
	_check(enc.get(&"wave_delay") != null, "basic: có thông số wave_delay")
	var log := {"waves": [], "cleared": 0}
	enc.connect(&"wave_started", func(i: int) -> void: (log.waves as Array).append(i))
	enc.connect(&"cleared", func() -> void: log.cleared += 1)
	_check(_enemies_in_tree(enc).size() == 2, "basic: chỉ đợt 1 có mặt trước trận (%d)" % _enemies_in_tree(enc).size())
	await _enter(enc)
	_check(enc.call(&"is_running"), "basic: player vào thì trận bắt đầu")
	_kill_all(enc)
	await _frames(3)
	_check(log.cleared == 0, "basic: diệt đợt 1 thì trận chưa dọn")
	var t := await _wait_alive(enc, 2, 4.0)
	var circle_time := 0.8
	_check(t >= 0.6 + circle_time - 0.1 and t <= 0.6 + circle_time + 0.3,
		"basic: đợt 2 ra sau wave_delay + vòng triệu hồi (%.2f s)" % t)
	_check(log.waves == [1], "basic: phát wave_started(1) (%s)" % str(log.waves))
	# Chỗ đặt trong _make: đợt 2 ở z = -2, x = -6 và -3
	var spots: Array[Vector3] = [enc.global_position + Vector3(-6, 0, -2), enc.global_position + Vector3(-3, 0, -2)]
	var placed := _enemies_in_tree(enc).size() == 2
	for e in _enemies_in_tree(enc):
		var near := false
		for s in spots:
			near = near or Vector2(e.global_position.x - s.x, e.global_position.z - s.z).length() < 0.6
		placed = placed and near
	_check(placed, "basic: đợt 2 ra đúng chỗ đặt")
	var aggro := true
	for e in _enemies_in_tree(enc):
		aggro = aggro and e.target == _player
	_check(aggro, "basic: quái đợt 2 nhắm player ngay")
	_kill_all(enc)
	await _frames(5)
	_check(log.cleared == 1, "basic: diệt đợt cuối thì dọn trận đúng 1 lần (%d)" % log.cleared)
	_check(GameState.has_flag(FLAG), "basic: lưu cờ persistent_id")
	await _leave(enc)


func _t_cleared_flag_persists() -> void:
	# Cờ của test trước vẫn còn: vào lại khu thì không còn quái nào
	var enc := _make([2, 3])
	await _frames(3)
	await _enter(enc)
	await _frames(int(2.0 / TICK))
	_check(_enemies_in_tree(enc).is_empty() and enc.get_node_or_null("Waves") == null,
		"persist: đã dọn thì vào lại không còn đợt nào")
	await _leave(enc)


func _t_zero_delay_and_empty_wave() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var enc := _make([1, 0, 2], {"wave_delay": 0.0})
	var log := {"waves": [], "cleared": 0}
	enc.connect(&"wave_started", func(i: int) -> void: (log.waves as Array).append(i))
	enc.connect(&"cleared", func() -> void: log.cleared += 1)
	await _frames(3)
	await _enter(enc)
	_kill_all(enc)
	var t := await _wait_alive(enc, 2, 3.0)
	_check(t >= 0.0 and t <= 0.8 + 0.2, "extreme: delay 0, đợt rỗng bị bỏ qua, đợt 3 ra ngay sau vòng (%.2f s)" % t)
	_check(log.cleared == 0, "extreme: đợt rỗng không làm dọn trận sớm")
	_kill_all(enc)
	await _frames(5)
	_check(log.cleared == 1, "extreme: dọn trận sau đợt cuối")
	await _leave(enc)


func _t_single_wave() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var enc := _make([3])
	var log := {"waves": [], "cleared": 0}
	enc.connect(&"wave_started", func(i: int) -> void: (log.waves as Array).append(i))
	enc.connect(&"cleared", func() -> void: log.cleared += 1)
	await _frames(3)
	await _enter(enc)
	_kill_all(enc)
	await _frames(5)
	_check(log.cleared == 1 and log.waves.is_empty(), "extreme: 1 đợt thì như Encounter thường")
	await _leave(enc)


func _t_five_waves() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var enc := _make([1, 1, 2, 1, 3], {"wave_delay": 0.1})
	var log := {"waves": [], "cleared": 0}
	enc.connect(&"wave_started", func(i: int) -> void: (log.waves as Array).append(i))
	enc.connect(&"cleared", func() -> void: log.cleared += 1)
	await _frames(3)
	await _enter(enc)
	var counts := [1, 1, 2, 1, 3]
	var ok := true
	for w in counts.size():
		var t := await _wait_alive(enc, counts[w], 3.0)
		ok = ok and t >= 0.0
		_kill_all(enc)
		await _frames(3)
	await _frames(5)
	_check(ok, "extreme: 5 đợt ra đủ số quái từng đợt")
	_check(log.waves == [1, 2, 3, 4] and log.cleared == 1, "extreme: 5 đợt đúng thứ tự rồi dọn (%s, %d)" % [str(log.waves), log.cleared])
	await _leave(enc)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
