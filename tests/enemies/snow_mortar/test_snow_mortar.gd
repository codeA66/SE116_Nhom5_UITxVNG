extends Node3D
## Test Pháo Tuyết (SnowMortar): quái đứng yên, bắn cầu tuyết bay cong rơi xuống chỗ cáo đứng lúc bắn,
## nổ gây sát thương vùng rồi làm chậm cáo (FrostSlow).
##  UC1 Không bao giờ di chuyển: cáo chạy vòng quanh, bị chém đẩy lùi... vị trí ngang giữ nguyên.
##  UC2 Chỉ bắn khi cáo trong tầm (attack_range); ngoài tầm thì không bắn.
##  UC3 Cáo đứng sát (1,5 m) vẫn bị bắn.
##  UC4 Cầu rơi đúng chỗ cáo đứng lúc bắn, dù sau đó cáo chạy đi.
##  UC5 Có vòng báo trước ở điểm rơi từ lúc bắn tới lúc nổ.
##  UC6 Nổ trúng: mất máu đúng damage, bị chậm slow_factor trong slow_duration rồi hết. Chạy khỏi vùng thì không trúng.
##  UC7 Làm chậm không cộng dồn: trúng lần 2 chỉ làm mới thời gian, hết thì tốc độ về đúng mức cũ (giữ buff có sẵn).
##  UC8 Bắn liên tục không đẻ node mãi (đạn dùng pool).
##  UC9 Thông số lệch / cực đoan: bán kính rất nhỏ / rất lớn, bay rất nhanh / rất chậm, slow 0 s, slow_factor 1.
## Không ghi save thật. Thời gian đếm bằng physics frame (60/s).

const MORTAR_PATH := "res://entities/enemies/wildlife/ice/snow_mortar/snow_mortar.tscn"
const ATTACK_DATA_PATH := "res://resources/enemies/snow_mortar/mortar_attack.tres"
const SLOW_SCRIPT_PATH := "res://components/elements/cold/frost_slow.gd"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TICK := 1.0 / 60.0

var _failed: bool = false
var _player: Player
var _arena: Node3D
var _mortar_scene: PackedScene


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	var ok := ResourceLoader.exists(MORTAR_PATH) and ResourceLoader.exists(ATTACK_DATA_PATH) \
		and ResourceLoader.exists(SLOW_SCRIPT_PATH)
	_check(ok, "có scene snow_mortar, mortar_attack.tres và FrostSlow")
	if ok:
		_mortar_scene = load(MORTAR_PATH) as PackedScene
		var probe := _mortar_scene.instantiate()
		_check(probe.has_signal(&"shell_fired") and probe.has_signal(&"shell_landed"), "SnowMortar có signal shell_fired / shell_landed")
		probe.free()
		if not _failed:
			await _t_never_moves()
			await _t_range()
			await _t_close()
			await _t_lands_on_mark()
			await _t_damage_and_slow()
			await _t_slow_no_stack()
			await _t_pool()
			await _t_extremes()
	print("SNOW_MORTAR_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


## mod: Callable(MortarAttackData) chỉnh thông số trên bản sao
func _make(player_pos: Vector3, invincible: bool = true, mod: Callable = Callable()) -> Enemy:
	_arena = Node3D.new()
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	_arena.add_child(floor_body)
	var mob := _mortar_scene.instantiate() as Enemy
	var state := mob.get_node("StateMachine/MortarAttack")
	if mod.is_valid():
		var data: Resource = (state.get(&"data") as Resource).duplicate()
		mod.call(data)
		state.set(&"data", data)
	_arena.add_child(mob)
	_player = PLAYER_SCENE.instantiate() as Player
	_arena.add_child(_player)
	_player.global_position = player_pos
	if invincible:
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


func _t_never_moves() -> void:
	var mob := await _make(Vector3(0, 0.1, 6))
	var start := mob.global_position
	var worst := 0.0
	for i in int(5.0 / TICK):
		var a := float(i) * TICK * 1.5
		_player.global_position = Vector3(sin(a) * 6.0, 0.1, cos(a) * 6.0)
		if i % 40 == 0:
			mob.hurtbox.receive_hit(DamageInfo.new(0, DamageInfo.Type.PHYSICAL, Vector3(8, 0, 8), _player))
		await get_tree().physics_frame
		worst = maxf(worst, _flat(mob.global_position, start))
	_check(worst < 0.05, "never_moves: đứng yên khi cáo chạy vòng và bị đẩy (lệch %.3f m)" % worst)
	await _end()


func _t_range() -> void:
	var mob := await _make(Vector3(0, 0.1, 40))
	var fired := [0]
	mob.connect(&"shell_fired", func(_p: Vector3) -> void: fired[0] += 1)
	await _frames(int(4.0 / TICK))
	_check(fired[0] == 0, "range: cáo xa 40 m thì không bắn (%d)" % fired[0])
	_player.global_position = Vector3(0, 0.1, 8)
	mob.target = _player
	mob.state_machine.transition_to(mob.chase_state)
	await _frames(int(4.0 / TICK))
	_check(fired[0] >= 1, "range: cáo cách 8 m thì bắn (%d)" % fired[0])
	await _end()


func _t_close() -> void:
	var mob := await _make(Vector3(0, 0.1, 1.5))
	var fired := [0]
	mob.connect(&"shell_fired", func(_p: Vector3) -> void: fired[0] += 1)
	await _frames(int(4.0 / TICK))
	_check(fired[0] >= 1, "close: cáo đứng sát 1,5 m vẫn bị bắn (%d)" % fired[0])
	await _end()


func _t_lands_on_mark() -> void:
	var mob := await _make(Vector3(2, 0.1, 7))
	var marks: Array[Vector3] = []
	var lands: Array[Vector3] = []
	var rings := [0, 0]
	mob.connect(&"shell_fired", func(p: Vector3) -> void:
		marks.append(p)
		# Cáo chạy đi ngay sau khi bắn: cầu vẫn rơi chỗ cũ
		_player.global_position += Vector3(3, 0, 0))
	mob.connect(&"shell_landed", func(p: Vector3) -> void: lands.append(p))
	for i in int(6.0 / TICK):
		await get_tree().physics_frame
		for s: Node in _arena.find_children("*", "MortarShell", true, false):
			if not (s as Node3D).visible:
				continue
			rings[0] += 1
			var ring := s.get_node_or_null(^"Telegraph") as Node3D
			if ring != null and ring.visible:
				rings[1] += 1
	_check(not lands.is_empty(), "mark: có cầu rơi (%d)" % lands.size())
	var worst := 0.0
	for k in mini(marks.size(), lands.size()):
		worst = maxf(worst, _flat(marks[k], lands[k]))
	_check(not lands.is_empty() and worst < 0.3, "mark: rơi đúng chỗ cáo đứng lúc bắn (lệch %.2f m)" % worst)
	_check(rings[0] > 0 and rings[1] == rings[0], "telegraph: vòng báo trước hiện suốt lúc cầu bay (%d/%d)" % [rings[1], rings[0]])
	await _end()


func _t_damage_and_slow() -> void:
	var mob := await _make(Vector3(0, 0.1, 7), false)
	var data: Resource = mob.get_node("StateMachine/MortarAttack").get(&"data")
	var hp0 := _player.health.current_health
	var landed := [false]
	mob.connect(&"shell_landed", func(_p: Vector3) -> void: landed[0] = true)
	for i in int(6.0 / TICK):
		if landed[0]:
			break
		await get_tree().physics_frame
	await _frames(2)
	var dmg: int = (_player.get_node(^"HurtboxComponent") as HurtboxComponent).fixed_damage_per_hit
	_check(landed[0] and _player.health.current_health == hp0 - dmg, "hit: mất %d máu (%d -> %d)" % [dmg, hp0, _player.health.current_health])
	var factor: float = data.get(&"slow_factor")
	_check(is_equal_approx(_player.move_speed_scale, factor), "slow: chậm còn %.2f (đang %.2f)" % [factor, _player.move_speed_scale])
	# Đưa cáo ra ngoài tầm để không bị bắn tiếp, chờ hết chậm
	_player.global_position = Vector3(0, 0.1, 50)
	mob.forget_target()
	mob.state_machine.transition_to(&"Idle")
	await _frames(int((float(data.get(&"slow_duration")) + 0.3) / TICK))
	_check(is_equal_approx(_player.move_speed_scale, 1.0), "slow: hết giờ thì tốc độ về 1 (%.2f)" % _player.move_speed_scale)
	await _end()
	# Chạy khỏi vùng nổ: không trúng, không chậm
	mob = await _make(Vector3(0, 0.1, 7), false)
	hp0 = _player.health.current_health
	landed[0] = false
	mob.connect(&"shell_fired", func(_p: Vector3) -> void: _player.global_position = Vector3(8, 0.1, 7))
	mob.connect(&"shell_landed", func(_p: Vector3) -> void: landed[0] = true)
	for i in int(6.0 / TICK):
		if landed[0]:
			break
		await get_tree().physics_frame
	await _frames(2)
	_check(landed[0] and _player.health.current_health == hp0 and is_equal_approx(_player.move_speed_scale, 1.0),
		"dodge: chạy khỏi vùng nổ thì không mất máu, không chậm")
	await _end()


func _t_slow_no_stack() -> void:
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_player.controls_enabled = false
	await _frames(2)
	var slow_script: GDScript = load(SLOW_SCRIPT_PATH)
	slow_script.call(&"apply", _player, 0.5, 1.0)
	await _frames(30)
	slow_script.call(&"apply", _player, 0.5, 1.0)
	_check(is_equal_approx(_player.move_speed_scale, 0.5), "stack: trúng 2 lần vẫn chỉ 0,5 (%.2f)" % _player.move_speed_scale)
	await _frames(int(0.8 / TICK))
	_check(is_equal_approx(_player.move_speed_scale, 0.5), "stack: lần 2 làm mới thời gian (%.2f)" % _player.move_speed_scale)
	await _frames(int(0.4 / TICK))
	_check(is_equal_approx(_player.move_speed_scale, 1.0), "stack: hết thì về đúng 1 (%.2f)" % _player.move_speed_scale)
	# Buff tốc độ có sẵn (1,5) không bị xoá khi hết chậm
	_player.move_speed_scale = 1.5
	slow_script.call(&"apply", _player, 0.5, 0.2)
	_check(is_equal_approx(_player.move_speed_scale, 0.75), "stack: chậm nhân lên buff có sẵn (%.2f)" % _player.move_speed_scale)
	await _frames(int(0.4 / TICK))
	_check(is_equal_approx(_player.move_speed_scale, 1.5), "stack: hết chậm giữ buff có sẵn (%.2f)" % _player.move_speed_scale)
	_player.queue_free()
	await _frames(3)


func _t_pool() -> void:
	var mob := await _make(Vector3(0, 0.1, 6), true, func(d: Resource) -> void: d.set(&"flight_time", 0.6))
	mob.data = mob.data.duplicate()
	mob.data.attack_cooldown = 0.1
	var peak := 0
	for i in int(8.0 / TICK):
		await get_tree().physics_frame
		peak = maxi(peak, _arena.find_children("*", "MortarShell", true, false).size())
	_check(peak > 0 and peak <= 6, "pool: bắn liên tục chỉ dùng tối đa %d viên" % peak)
	await _end()


func _t_extremes() -> void:
	var cases: Array = [
		["bán kính 0,1", func(d: Resource) -> void: d.set(&"blast_radius", 0.1)],
		["bán kính 10", func(d: Resource) -> void: d.set(&"blast_radius", 10.0)],
		["bay 0,05 s", func(d: Resource) -> void: d.set(&"flight_time", 0.05)],
		["bay 5 s", func(d: Resource) -> void: d.set(&"flight_time", 5.0)],
		["chậm 0 s", func(d: Resource) -> void: d.set(&"slow_duration", 0.0)],
		["slow_factor 1", func(d: Resource) -> void: d.set(&"slow_factor", 1.0)],
		["vòng cung cao 30 m", func(d: Resource) -> void: d.set(&"arc_height", 30.0)],
	]
	for c: Array in cases:
		var mob := await _make(Vector3(0, 0.1, 6), true, c[1])
		var landed := [0]
		mob.connect(&"shell_landed", func(p: Vector3) -> void:
			if p.is_finite():
				landed[0] += 1)
		await _frames(int(9.0 / TICK))
		var scale_ok := _player.move_speed_scale > 0.0 and _player.move_speed_scale <= 1.0
		_check(landed[0] >= 1 and scale_ok and not mob.is_dead(), "extreme %s: vẫn bắn, rơi, không lỗi (%d viên)" % [c[0], landed[0]])
		await _end()


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
