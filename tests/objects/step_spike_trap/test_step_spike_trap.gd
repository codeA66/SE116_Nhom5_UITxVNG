extends Node3D
## Test bẫy gai dẫm (StepSpikeTrap): player dẫm lên -> báo -> gai trồi đâm -> giữ -> thụt -> nghỉ.
##  UC1 Dẫm lên rồi rời ô trước khi hết trigger_delay: không mất máu.
##  UC2 Đứng yên trên ô: mất máu đúng một lần mỗi lượt trồi (dù gai giữ lâu hơn i-frames).
##  UC3 Đang nghỉ (cooldown) thì dẫm lên không kích hoạt; hết nghỉ mà vẫn đứng trên ô thì kích hoạt lại.
##  UC4 Quái đứng trên ô không tự kích hoạt bẫy, nhưng bị đâm khi gai trồi do player dẫm.
##  UC5 Cực đoan: trigger_delay 0 (đâm ngay), delay rất lớn, ô rất nhỏ / rất lớn / không vuông (va chạm theo size thật).
## Không ghi save thật.

const TRAP_PATH := "res://objects/combat/hazards/step_spike_trap/step_spike_trap.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const SNOWMAN: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const FAR := Vector3(0, 0.1, 40)

var _failed: bool = false
var _scene: PackedScene
var _player: Player
var _hurtbox: HurtboxComponent
var _hits: int = 0


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	_scene = load(TRAP_PATH) if ResourceLoader.exists(TRAP_PATH) else null
	_check(_scene != null, "scene StepSpikeTrap tồn tại")
	if _scene != null:
		await _build_arena()
		await _t_escape()
		await _t_stand()
		await _t_cooldown()
		await _t_enemy()
		await _t_extreme()
	print("STEP_SPIKE_TRAP_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _build_arena() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	add_child(floor_body)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_player.global_position = FAR
	_hurtbox = _player.get_node("HurtboxComponent") as HurtboxComponent
	_player.health.damaged.connect(func(_a: int) -> void: _hits += 1)
	await _frames(10)


func _make(pos: Vector3, props: Dictionary = {}) -> Node3D:
	var trap := _scene.instantiate() as Node3D
	for k: String in props:
		trap.set(k, props[k])
	add_child(trap)
	trap.global_position = pos
	return trap


func _reset_player() -> void:
	_player.health.heal_full()
	_hurtbox.set_invincible(0.0)
	_hits = 0


func _leave(trap: Node3D) -> void:
	_player.global_position = FAR
	trap.queue_free()
	# Chờ hết đà bị hất (knockback) để lần dịch chuyển sau không trượt khỏi ô
	await _secs(0.6)


func _t_escape() -> void:
	var trap := _make(Vector3.ZERO, {"trigger_delay": 0.4})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(0.15)
	_player.global_position = FAR
	await _secs(1.5)
	_check(_hits == 0, "UC1 rời ô trước khi gai trồi thì không mất máu (trúng %d)" % _hits)
	await _leave(trap)


func _t_stand() -> void:
	var trap := _make(Vector3.ZERO, {"trigger_delay": 0.3, "active_duration": 1.5})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(0.15)
	_check(_hits == 0, "UC2 chưa hết trigger_delay thì chưa trúng")
	await _secs(0.6)
	_check(_hits == 1, "UC2 gai trồi thì trúng (trúng %d)" % _hits)
	# Xoá i-frames giữa lúc gai còn giữ: bẫy đánh lặp thì sẽ thấy trúng lần 2
	_hurtbox.set_invincible(0.0)
	await _secs(0.5)
	_check(_hits == 1, "UC2 một lượt trồi chỉ trúng một lần (trúng %d)" % _hits)
	await _leave(trap)


func _t_cooldown() -> void:
	var trap := _make(Vector3.ZERO, {"trigger_delay": 0.1, "active_duration": 0.2, "cooldown": 1.5})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(0.5)
	_check(_hits == 1, "UC3 lượt đầu trúng 1 lần (trúng %d)" % _hits)
	_player.global_position = FAR
	await _secs(0.1)
	_hurtbox.set_invincible(0.0)
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(0.5)
	_check(_hits == 1, "UC3 dẫm lại lúc đang nghỉ không kích hoạt (trúng %d)" % _hits)
	_hurtbox.set_invincible(0.0)
	await _secs(1.5)
	_check(_hits == 2, "UC3 hết nghỉ mà vẫn đứng trên ô thì kích hoạt lại (trúng %d)" % _hits)
	await _leave(trap)


func _t_enemy() -> void:
	var trap := _make(Vector3(10, 0, 0), {"trigger_delay": 0.2, "active_duration": 0.3})
	var enemy := SNOWMAN.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = Vector3(10, 0.1, 0)
	await _secs(1.0)
	var ehp := enemy.health.current_health
	_check(ehp == enemy.health.max_health, "UC4 quái đứng trên ô không tự kích hoạt bẫy (%d/%d)" % [ehp, enemy.health.max_health])
	_reset_player()
	_player.global_position = Vector3(10.5, 0.1, 0.5)
	await _secs(0.6)
	_check(enemy.health.current_health < ehp, "UC4 gai trồi do player dẫm cũng đâm quái trên ô")
	enemy.queue_free()
	await _leave(trap)


func _t_extreme() -> void:
	var t0 := _make(Vector3.ZERO, {"trigger_delay": 0.0, "active_duration": 0.2})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(0.12)
	_check(_hits == 1, "UC5 trigger_delay 0 thì đâm ngay (trúng %d)" % _hits)
	await _leave(t0)

	var t1 := _make(Vector3.ZERO, {"trigger_delay": 100.0})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 0)
	await _secs(1.0)
	_check(_hits == 0, "UC5 trigger_delay rất lớn thì chưa đâm")
	await _leave(t1)

	# Ô không vuông 12 x 1: ngoài cạnh hẹp không kích hoạt, ở đầu dài thì bị đâm
	var t2 := _make(Vector3.ZERO, {"size": Vector2(12, 1), "trigger_delay": 0.1, "active_duration": 0.2})
	await _frames(3)
	_reset_player()
	_player.global_position = Vector3(0, 0.1, 1.8)
	await _secs(0.5)
	_check(_hits == 0, "UC5 ô 12x1: đứng ngoài cạnh hẹp không kích hoạt")
	_player.global_position = Vector3(5, 0.1, 0)
	await _secs(0.5)
	_check(_hits == 1, "UC5 ô 12x1: đứng ở đầu dài bị đâm")
	await _leave(t2)

	for s: float in [0.2, 40.0]:
		var t3 := _make(Vector3.ZERO, {"size": Vector2(s, s), "trigger_delay": 0.1, "active_duration": 0.2})
		await _frames(3)
		_reset_player()
		_player.global_position = Vector3(0, 0.1, 0)
		await _secs(0.5)
		_check(_hits == 1, "UC5 ô %.1f m: đứng giữa bị đâm" % s)
		await _leave(t3)


func _check(ok: bool, label: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_failed = true


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
