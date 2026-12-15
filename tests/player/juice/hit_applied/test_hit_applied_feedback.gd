extends Node3D
## Hitstop, bật lùi và nạp năng lượng của đòn kiếm chỉ xảy ra khi đòn được nhận thật (hit_applied),
## không xảy ra khi mục tiêu bất tử chặn đòn (hit vẫn phát).
## Headless: godot --headless --path . res://tests/player/juice/hit_applied/test_hit_applied_feedback.tscn
##
## Use case: chém trúng quái đang bất tử (vừa bị đánh / đang lăn) thì không được thưởng gì.
## TC1 mục tiêu thường: máu giảm, có hitstop, có bật lùi, năng lượng +gain_per_hit.
## TC2 mục tiêu bất tử: máu giữ nguyên, không hitstop, không bật lùi, năng lượng giữ nguyên.
## TC3 một nhát trúng 2 mục tiêu: năng lượng chỉ +gain_per_hit một lần, cả hai mất máu.
## TC4 một nhát trúng 1 bất tử + 1 thường: vẫn có hitstop / bật lùi / năng lượng đúng một lần.

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const FLOOR_SIZE := Vector3(120.0, 1.0, 120.0)
## Mục tiêu đặt trước mặt player, lọt hộp hitbox kiếm
const TARGET_DISTANCE := 1.3
const TARGET_SPACING := 0.6
## Mục tiêu bất tử giữ lâu hơn cả đòn
const LONG_INVINCIBLE := 10.0
const ENEMY_HURTBOX_LAYER := 4
const WATCH_PHYSICS_FRAMES := 45

var _failed: bool = false
var _player: Player
var _station: int = 0


func _ready() -> void:
	_build_floor()
	_run.call_deferred()


func _run() -> void:
	GameState.set_weapon(SWORD)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	await _physics(5)
	await _case("TC1 thường", [false], 1, true)
	await _case("TC2 bất tử", [true], 0, false)
	await _case("TC3 hai mục tiêu", [false, false], 1, true)
	await _case("TC4 bất tử + thường", [true, false], 1, true)
	Engine.time_scale = 1.0
	print("HIT_APPLIED_CHECK ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


## invincible: mỗi phần tử là một mục tiêu; expected_gains: số lần nạp năng lượng mong đợi
func _case(label: String, invincible: Array[bool], expected_gains: int, expect_feedback: bool) -> void:
	# Mỗi case một chỗ riêng, không trúng mục tiêu của case trước
	_station += 1
	var origin := Vector3(float(_station) * 12.0 - 30.0, 0.0, -20.0)
	_player.teleport(origin, Vector3.BACK)
	await _physics(4)
	var targets: Array[HurtboxComponent] = []
	for index: int in invincible.size():
		var lateral := (float(index) - float(invincible.size() - 1) * 0.5) * TARGET_SPACING
		var target := _make_target(origin + Vector3(lateral, 0.0, TARGET_DISTANCE))
		if invincible[index]:
			target.set_invincible(LONG_INVINCIBLE)
		targets.append(target)
	await _physics(3)
	_player.energy.set_current(0)
	var gain: int = _player.energy.data.gain_per_hit
	var health_before: Array[int] = []
	for target: HurtboxComponent in targets:
		health_before.append(target.health.current_health)
	Engine.time_scale = 1.0
	var min_scale := 1.0
	var min_forward_speed := INF
	Input.action_press(&"attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack")
	var facing := Vector3.BACK
	for i: int in WATCH_PHYSICS_FRAMES:
		await get_tree().physics_frame
		min_scale = minf(min_scale, Engine.time_scale)
		min_forward_speed = minf(min_forward_speed, Vector3(_player.velocity.x, 0.0, _player.velocity.z).dot(facing))
	Engine.time_scale = 1.0
	for index: int in targets.size():
		var lost := health_before[index] - targets[index].health.current_health
		if invincible[index]:
			_check(lost == 0, "%s: mục tiêu %d bất tử không mất máu (mất %d)" % [label, index, lost])
		else:
			_check(lost > 0, "%s: mục tiêu %d bị trúng thật (mất %d)" % [label, index, lost])
	var gained := _player.energy.current
	_check(gained == gain * expected_gains, "%s: năng lượng +%d (mong %d)" % [label, gained, gain * expected_gains])
	if expect_feedback:
		_check(min_scale < 1.0, "%s: có hitstop (time_scale thấp nhất %.2f)" % [label, min_scale])
		_check(min_forward_speed < -0.01, "%s: có bật lùi (vận tốc hướng trước thấp nhất %.2f)" % [label, min_forward_speed])
	else:
		_check(is_equal_approx(min_scale, 1.0), "%s: không hitstop (time_scale thấp nhất %.2f)" % [label, min_scale])
		_check(min_forward_speed >= -0.01, "%s: không bật lùi (vận tốc hướng trước thấp nhất %.2f)" % [label, min_forward_speed])
	for target: HurtboxComponent in targets:
		target.queue_free()
	await _physics(30)


## Mục tiêu tối giản: hurtbox phe quái + máu, không AI để không đánh trả
func _make_target(at: Vector3) -> HurtboxComponent:
	var target := HurtboxComponent.new()
	target.collision_layer = ENEMY_HURTBOX_LAYER
	target.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 1.6, 0.5)
	shape.shape = box
	shape.position.y = 0.8
	target.add_child(shape)
	var health := HealthComponent.new()
	health.max_health = 2000
	target.add_child(health)
	target.health = health
	add_child(target)
	target.global_position = at
	return target


func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	shape.position.y = -FLOOR_SIZE.y * 0.5
	floor_body.add_child(shape)
	add_child(floor_body)


func _physics(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		print("FAIL ", label)
		_failed = true
