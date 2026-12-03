extends Node3D
## Test người tuyết giữ khoảng cách (state SnowmanKite, dữ liệu SnowmanKiteData).
##  UC1 Cáo lại quá gần (dưới min_distance): người tuyết trượt lùi ra.
##  UC2 Cáo ở xa (trên max_distance, còn trong tầm phát hiện): người tuyết trượt lại gần.
##  UC3 Cáo trong khoảng ưa thích: người tuyết trượt ngang vòng quanh cáo, giữ khoảng cách.
##  UC4 Lúc vụt tay (Windup / Throw) thì đứng lại; vẫn ném tuyết được.
##  UC5 Không trượt khỏi mép sàn khi lùi / đi ngang.
##  UC6 Dáng trượt: thân nghiêng theo hướng đi, đứng lại thì thẳng lại.
##  UC7 Thông số lệch / cực đoan: min = max, min rất lớn (lớn hơn tầm ném), không đi ngang (strafe 0),
##      đổi hướng ngang rất nhanh. Không kẹt, không lỗi, không rơi.
## Không ghi save thật. Thời gian đếm bằng physics frame (60/s).

const SNOWMAN_SCENE: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const KITE_SCRIPT := "res://entities/enemies/wildlife/ice/snowman/states/snowman_kite.gd"
const KITE_DATA := "res://resources/enemies/snowman/snowman_kite.tres"
const TICK := 1.0 / 60.0

var _failed: bool = false
var _player: Player
var _arena: Node3D


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	var ok := ResourceLoader.exists(KITE_SCRIPT) and ResourceLoader.exists(KITE_DATA)
	_check(ok, "có state SnowmanKite và dữ liệu snowman_kite.tres")
	if ok:
		await _t_back_off()
		await _t_approach()
		await _t_strafe()
		await _t_stand_when_throwing()
		await _t_ledge()
		await _t_lean()
		await _t_extremes()
	print("SNOWMAN_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


## Sân phẳng size x size, người tuyết ở gốc, cáo ở player_pos. mod: Callable(SnowmanKiteData) chỉnh thông số
func _make(player_pos: Vector3, size: float = 40.0, mod: Callable = Callable()) -> Enemy:
	_arena = Node3D.new()
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 1, size)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	_arena.add_child(floor_body)
	var mob := SNOWMAN_SCENE.instantiate() as Enemy
	var kite := mob.get_node_or_null("StateMachine/SnowmanGuard")
	if kite != null and mod.is_valid():
		var data: Resource = (kite.get(&"data") as Resource).duplicate()
		mod.call(data)
		kite.set(&"data", data)
	_arena.add_child(mob)
	_player = PLAYER_SCENE.instantiate() as Player
	_arena.add_child(_player)
	_player.global_position = player_pos
	_player.get_node("HurtboxComponent").set_invincible(9999.0)
	_player.controls_enabled = false
	await _frames(2)
	mob.target = _player
	mob.state_machine.transition_to(mob.chase_state)
	return mob


func _end() -> void:
	_arena.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _t_back_off() -> void:
	var mob := await _make(Vector3(0, 0.1, 2.0))
	await _frames(int(2.5 / TICK))
	var d := _flat(mob.global_position, _player.global_position)
	_check(d >= 4.0, "back: cáo cách 2 m thì lùi ra (%.2f m)" % d)
	await _end()


func _t_approach() -> void:
	var mob := await _make(Vector3(0, 0.1, 9.5))
	await _frames(int(2.5 / TICK))
	var d := _flat(mob.global_position, _player.global_position)
	_check(d <= 7.5, "approach: cáo cách 9,5 m thì tiến lại (%.2f m)" % d)
	await _end()


func _t_strafe() -> void:
	var mob := await _make(Vector3(0, 0.1, 5.8))
	var start := mob.global_position
	var min_d := INF
	var max_d := 0.0
	var moved := 0.0
	var last := start
	for i in int(3.0 / TICK):
		await get_tree().physics_frame
		var d := _flat(mob.global_position, _player.global_position)
		min_d = minf(min_d, d)
		max_d = maxf(max_d, d)
		moved += _flat(mob.global_position, last)
		last = mob.global_position
	_check(moved > 1.5, "strafe: trong khoảng ưa thích vẫn trượt ngang (%.2f m)" % moved)
	_check(min_d > 3.8 and max_d < 7.8, "strafe: giữ khoảng cách (%.2f ~ %.2f m)" % [min_d, max_d])
	await _end()


func _t_stand_when_throwing() -> void:
	var mob := await _make(Vector3(0, 0.1, 5.8))
	var anim := mob.get_node("AnimationPlayer") as AnimationPlayer
	# Mỗi lần vụt tay: bỏ 6 frame đầu (đang hãm từ tốc độ trượt), phần còn lại phải gần như đứng yên
	var late_max := -1.0
	var throws := 0
	var in_throw := 0
	for i in int(6.0 / TICK):
		await get_tree().physics_frame
		var clip := anim.current_animation
		if clip == &"Windup" or clip == &"Throw":
			in_throw += 1
			if in_throw > 6:
				late_max = maxf(late_max, Vector2(mob.velocity.x, mob.velocity.z).length())
		else:
			if in_throw > 0:
				throws += 1
			in_throw = 0
	_check(throws >= 2, "throw: vẫn ném tuyết khi trượt (%d lần)" % throws)
	_check(late_max >= 0.0 and late_max < 0.3, "throw: đứng lại lúc vụt tay (%.2f m/s)" % late_max)
	await _end()


func _t_ledge() -> void:
	# Sân 7 x 7: cáo đứng sát người tuyết, người tuyết lùi về phía mép
	var mob := await _make(Vector3(0, 0.1, 1.5), 7.0)
	var lowest := INF
	for i in int(4.0 / TICK):
		await get_tree().physics_frame
		lowest = minf(lowest, mob.global_position.y)
	_check(lowest > -0.3, "ledge: không trượt khỏi mép (y thấp nhất %.2f)" % lowest)
	await _end()


func _t_lean() -> void:
	var mob := await _make(Vector3(0, 0.1, 2.0))
	var skin := mob.get_node("Model/Visual/SnowmanSkin") as Node3D
	var leaned := 0.0
	# Vừa thấy cáo người tuyết ném ngay (đứng ~0,9 s) rồi mới lùi: đo cả quãng sau đó
	for i in int(2.5 / TICK):
		await get_tree().physics_frame
		leaned = maxf(leaned, absf(skin.rotation.x) + absf(skin.rotation.z))
	_check(leaned > deg_to_rad(4.0), "lean: thân nghiêng khi trượt (%.1f°)" % rad_to_deg(leaned))
	mob.forget_target()
	mob.state_machine.transition_to(&"Idle")
	await _frames(int(1.0 / TICK))
	_check(absf(skin.rotation.x) + absf(skin.rotation.z) < deg_to_rad(1.0), "lean: đứng lại thì thẳng lại")
	await _end()


func _t_extremes() -> void:
	var cases: Array = [
		["min = max = 5", func(d: Resource) -> void:
			d.set(&"min_distance", 5.0)
			d.set(&"max_distance", 5.0)],
		["min 20 (xa hơn tầm ném)", func(d: Resource) -> void:
			d.set(&"min_distance", 20.0)
			d.set(&"max_distance", 25.0)],
		["không đi ngang", func(d: Resource) -> void: d.set(&"strafe_factor", 0.0)],
		["đổi hướng ngang rất nhanh", func(d: Resource) -> void: d.set(&"strafe_switch_time", Vector2(0.02, 0.03))],
	]
	for c: Array in cases:
		var mob := await _make(Vector3(0, 0.1, 5.0), 14.0, c[1])
		var lowest := INF
		var finite := true
		for i in int(3.0 / TICK):
			await get_tree().physics_frame
			lowest = minf(lowest, mob.global_position.y)
			finite = finite and mob.global_position.is_finite()
		_check(finite and lowest > -0.3 and not mob.is_dead(), "extreme %s: không lỗi, không rơi" % c[0])
		await _end()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
