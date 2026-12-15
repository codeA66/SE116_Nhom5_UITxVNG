extends Node3D
## Giáp trong lúc ra đòn của quái thường (kiểu Death's Door: chém không ngắt được chiêu đang vung).
## UC1 Quái đang lấy đà / ra đòn bị chém: mất máu, bị đẩy nhẹ nhưng không khựng, đòn vẫn ra và trúng player.
## UC2 Quái đang hồi đòn hoặc đang đi bị chém: khựng như cũ (Hurt), đó là cửa phản công.
## UC3 Thông số attack_armor trong EnemyData tắt được giáp cho từng loại quái.
## TC1 Quái 1 (DashSlash) bị chém lúc lấy đà: vẫn DashSlash, mất 1 máu, hitbox vẫn bật, player vẫn bị trúng.
## TC2 Quái 1 bị chém lúc lấy đà: bị đẩy nhẹ theo hướng đòn, ít hơn hẳn cú đẩy khi khựng thật.
## TC3 Quái 1 bị chém lúc hồi đòn (sau active_end): khựng.
## TC4 Quái 1 bị chém lúc đang đuổi: khựng.
## TC5 Quái 1 tắt attack_armor (giá trị cực đoan): chém lúc lấy đà vẫn khựng, không ra đòn.
## TC6 Sói (WolfBite, state riêng) bị chém lúc lấy đà: vẫn cắn (signal bite) và mất máu.
## TC7 Sói bị chém lúc hồi cú cắn: khựng.
## TC9 Sói cắn chuỗi 3 cú, bị chém lúc hồi sau cú đầu: khựng, chuỗi dừng ở 1 cú.
## TC8 armored_knockback_scale cực đoan: 0 thì đứng im, 1 thì bị đẩy xa hơn hẳn mức mặc định 0.3, vẫn không khựng.
## Đếm thời gian bằng physics frame nên không phụ thuộc tốc độ máy. Không ghi save.

const ENEMY_1: PackedScene = preload("res://entities/enemies/palace/enemy_1/enemy_1.tscn")
const WOLF: PackedScene = preload("res://entities/enemies/volcano/shadow_wolf/shadow_wolf.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const HURT := &"Hurt"
## Lực đẩy của đòn chém thử (m/s), hướng ra xa player
const HIT_PUSH := 8.0
## Đợi tối đa (frame) cho một mốc
const MAX_WAIT := 240

var _fails: int = 0
var _arena: Node3D
var _player: Player
var _player_hurt: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveManager.block_saving()
	await _tc1_tc2_windup_keeps_attack()
	await _tc3_recovery_staggers()
	await _tc4_chase_staggers()
	await _tc5_armor_off()
	await _tc6_wolf_windup()
	await _tc7_wolf_recovery()
	await _tc8_push_scale_extremes()
	await _tc9_wolf_chain_recovery()
	print("ARMOR RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


# ---------- Test case ----------

func _tc1_tc2_windup_keeps_attack() -> void:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 3.0))
	enemy.state_machine.transition_to(&"DashSlash")
	await _frames(10)
	var hp: int = enemy.health.current_health
	var z_before: float = enemy.global_position.z
	_hit(enemy)
	await _frames(1)
	_check(_state(enemy) == &"DashSlash", "TC1 chém lúc lấy đà không ngắt chiêu (state %s)" % _state(enemy))
	_check(enemy.health.current_health == hp - DamageInfo.BASE_HIT, "TC1 vẫn mất 1 máu")
	await _frames(8)
	var pushed: float = z_before - enemy.global_position.z
	_check(pushed > 0.02, "TC2 bị đẩy nhẹ ra sau (%.3f m)" % pushed)
	var hitbox_on: bool = await _wait_until(func() -> bool: return enemy.hitbox.is_active())
	_check(hitbox_on, "TC1 đòn chém vẫn bật hitbox")
	# Chỉ tính trúng trong chính đòn bị chém, không phải đòn sau
	var landed: bool = hitbox_on and await _wait_until(func() -> bool: return _player_hurt > 0, 20)
	_check(landed and _state(enemy) == &"DashSlash", "TC1 đòn đó vẫn trúng player")
	var stagger_push: float = await _stagger_push_distance()
	_check(pushed < stagger_push * 0.6, "TC2 đẩy nhẹ (%.3f m) ít hơn hẳn lúc khựng (%.3f m)" % [pushed, stagger_push])
	_clear()


func _tc3_recovery_staggers() -> void:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 3.0), true)
	enemy.state_machine.transition_to(&"DashSlash")
	await _wait_until(func() -> bool: return enemy.hitbox.is_active())
	await _wait_until(func() -> bool: return not enemy.hitbox.is_active())
	await _frames(3)
	_check(_state(enemy) == &"DashSlash", "TC3 còn trong pha hồi của DashSlash trước khi chém")
	_hit(enemy)
	await _frames(1)
	_check(_state(enemy) == HURT, "TC3 chém lúc hồi đòn thì khựng (state %s)" % _state(enemy))
	_clear()


func _tc4_chase_staggers() -> void:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 8.0), true)
	enemy.state_machine.transition_to(enemy.chase_state)
	await _frames(3)
	_hit(enemy)
	await _frames(1)
	_check(_state(enemy) == HURT, "TC4 chém lúc đang đuổi thì khựng (state %s)" % _state(enemy))
	_clear()


func _tc5_armor_off() -> void:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 3.0), true, false)
	enemy.state_machine.transition_to(&"DashSlash")
	await _frames(10)
	_hit(enemy)
	await _frames(1)
	_check(_state(enemy) == HURT, "TC5 tắt attack_armor: chém lúc lấy đà vẫn khựng (state %s)" % _state(enemy))
	var hitbox_on: bool = await _wait_until(func() -> bool: return enemy.hitbox.is_active(), 30)
	_check(not hitbox_on, "TC5 tắt attack_armor: đòn bị huỷ, hitbox không bật")
	_clear()


func _tc6_wolf_windup() -> void:
	var wolf: Enemy = await _spawn(WOLF, Vector3(0.0, 0.0, 1.5))
	var bite_state: Node = wolf.state_machine.get_node(^"WolfBite")
	var bites: Array[int] = []
	bite_state.connect(&"bite", func(index: int) -> void: bites.append(index))
	wolf.state_machine.transition_to(&"WolfBite")
	await _frames(4)
	var hp: int = wolf.health.current_health
	_hit(wolf)
	await _frames(1)
	_check(_state(wolf) == &"WolfBite", "TC6 sói bị chém lúc lấy đà không ngắt cắn (state %s)" % _state(wolf))
	_check(wolf.health.current_health == hp - DamageInfo.BASE_HIT, "TC6 sói vẫn mất 1 máu")
	await _wait_until(func() -> bool: return not bites.is_empty(), 30)
	_check(not bites.is_empty(), "TC6 cú cắn vẫn ra")
	_clear()


func _tc7_wolf_recovery() -> void:
	var wolf: Enemy = await _spawn(WOLF, Vector3(0.0, 0.0, 1.5), true)
	var bite_state: Node = wolf.state_machine.get_node(^"WolfBite")
	var bites: Array[int] = []
	bite_state.connect(&"bite", func(index: int) -> void: bites.append(index))
	wolf.state_machine.transition_to(&"WolfBite")
	await _wait_until(func() -> bool: return not bites.is_empty(), 30)
	# Qua active_end (0.27 s) nhưng chưa hết duration (0.45 s) của cú cắn: đang hồi
	await _frames(9)
	_check(_state(wolf) == &"WolfBite", "TC7 còn trong pha hồi của cú cắn trước khi chém")
	_hit(wolf)
	await _frames(1)
	_check(_state(wolf) == HURT, "TC7 sói bị chém lúc hồi đòn thì khựng (state %s)" % _state(wolf))
	_clear()


func _tc8_push_scale_extremes() -> void:
	var still: float = await _armored_push(0.0)
	var normal: float = await _armored_push(0.3)
	var full: float = await _armored_push(1.0)
	_check(absf(still) < 0.005, "TC8 hệ số 0: không bị đẩy (%.3f m)" % still)
	_check(full > normal * 2.0, "TC8 hệ số 1 đẩy xa hơn hẳn 0.3 (%.3f m so với %.3f m)" % [full, normal])


func _tc9_wolf_chain_recovery() -> void:
	var wolf: Enemy = await _spawn(WOLF, Vector3(0.0, 0.0, 1.5), true, true, 3)
	var bite_state: Node = wolf.state_machine.get_node(^"WolfBite")
	var bites: Array[int] = []
	bite_state.connect(&"bite", func(index: int) -> void: bites.append(index))
	wolf.state_machine.transition_to(&"WolfBite")
	await _wait_until(func() -> bool: return not bites.is_empty(), 30)
	await _frames(9)
	_hit(wolf)
	await _frames(1)
	_check(_state(wolf) == HURT, "TC9 chém lúc hồi giữa chuỗi thì khựng (state %s)" % _state(wolf))
	await _frames(40)
	_check(bites.size() == 1, "TC9 chuỗi cắn dừng ở %d / 3 cú" % bites.size())
	_clear()


## Quãng bị đẩy khi chém Quái 1 lúc lấy đà với hệ số đẩy cho trước; kiểm luôn là không khựng
func _armored_push(scale: float) -> float:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 3.0), true)
	enemy.data.armored_knockback_scale = scale
	enemy.state_machine.transition_to(&"DashSlash")
	await _frames(10)
	var z_before: float = enemy.global_position.z
	_hit(enemy)
	await _frames(8)
	_check(_state(enemy) == &"DashSlash", "TC8 hệ số %.1f vẫn không khựng (state %s)" % [scale, _state(enemy)])
	var distance: float = z_before - enemy.global_position.z
	await _clear()
	return distance


# ---------- Đo phụ ----------

## Quãng bị đẩy khi khựng thật (đang đuổi, cùng lực đẩy) để so với đẩy nhẹ của giáp
func _stagger_push_distance() -> float:
	var enemy: Enemy = await _spawn(ENEMY_1, Vector3(0.0, 0.0, 8.0), true)
	enemy.state_machine.transition_to(enemy.chase_state)
	await _frames(2)
	enemy.velocity = Vector3.ZERO
	var z_before: float = enemy.global_position.z
	_hit(enemy)
	await _frames(9)
	var distance: float = z_before - enemy.global_position.z
	enemy.queue_free()
	await _frames(1)
	return distance


# ---------- Dựng sân ----------

## Sân phẳng + quái ở gốc quay về +Z + player trước mặt. Mỗi lần tách bản dữ liệu riêng, không đổi .tres dùng chung
func _spawn(scene: PackedScene, player_pos: Vector3, player_ghost: bool = false, armor: bool = true, bite_combo: int = 1) -> Enemy:
	if _arena == null:
		_arena = Node3D.new()
		add_child(_arena)
		_add_floor()
	var enemy := scene.instantiate() as Enemy
	enemy.data = enemy.data.duplicate()
	enemy.data.max_health = 5000
	enemy.data.attack_cooldown = 5.0
	enemy.data.set(&"attack_armor", armor)
	if enemy.data.get(&"bite_combo") != null:
		enemy.data.set(&"bite_combo", bite_combo)
		enemy.data.set(&"fears_light", false)
	_arena.add_child(enemy)
	enemy.face_instantly(Vector3.BACK)
	if _player == null:
		_player = PLAYER_SCENE.instantiate() as Player
		_arena.add_child(_player)
		var hurt := _player.get_node(^"HurtboxComponent") as HurtboxComponent
		hurt.hurt.connect(func(_info: DamageInfo, _damage: int) -> void: _player_hurt += 1)
	_player.teleport(player_pos, Vector3.FORWARD)
	_player.health.heal_full()
	_player_hurt = 0
	var player_hurt := _player.get_node(^"HurtboxComponent") as HurtboxComponent
	player_hurt.set_invincible(100000.0 if player_ghost else 0.0)
	enemy.target = _player
	await _frames(2)
	return enemy


func _add_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -0.5, 0.0)
	_arena.add_child(body)


## Đòn chém của player: 1 máu, đẩy ra xa player (về -Z), nguồn là player để quái biết ai đánh
func _hit(enemy: Enemy) -> void:
	var info := DamageInfo.new(DamageInfo.BASE_HIT, DamageInfo.Type.PHYSICAL, Vector3(0.0, 0.0, -HIT_PUSH), _player)
	enemy.hurtbox.receive_hit(info)


func _clear() -> void:
	for child: Node in _arena.get_children():
		if child is Enemy:
			child.queue_free()
	await _frames(2)


func _state(enemy: Enemy) -> StringName:
	var current: Node = enemy.state_machine.current_state
	return current.name if current else &""


func _wait_until(condition: Callable, max_frames: int = MAX_WAIT) -> bool:
	for i: int in max_frames:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	if not ok:
		_fails += 1
	print("ARMOR %s %s" % ["PASS" if ok else "FAIL", label])
