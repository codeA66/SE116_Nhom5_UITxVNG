extends Node3D
## Test kỹ năng Băng Giá (phím V, kiểu chiêu V trái băng). Viết TRƯỚC khi code (TDD). Không ghi save thật.
##
## ===== USE CASE =====
## UC1 Chưa nhận kỹ năng: bấm V không ra chiêu.
## UC2 Đã nhận: bấm V -> Foxy đứng lại ra chiêu (state IceAge), trừ năng lượng, tính hồi chiêu; thiếu năng lượng thì không ra.
## UC3 Vòng băng lan quanh Foxy: quái trong bán kính mất máu đúng 1 lần và bị đóng băng; quái ngoài bán kính không sao.
## UC4 Quái đóng băng đứng im (không di chuyển, không ra đòn); hết freeze_time thì tan băng, quay lại hành vi thường.
## UC5 Quái đang đóng băng bị đánh thêm: vẫn mất máu nhưng không bị khựng ra khỏi băng.
## UC6 Quái có freezable = false chỉ mất máu; freeze_multiplier 0.5 thì băng tan sau nửa thời gian.
## UC7 Thông số cực đoan: bán kính 0.5 / 30 m, spread_time 0, freeze_time 0, active_start lớn hơn duration.
##
## ===== TEST CASE =====
## TC1 (UC1) Chưa có kỹ năng, bấm V -> không vào state IceAge.
## TC2 (UC2) Có kỹ năng, đầy năng lượng, bấm V -> state IceAge, năng lượng giảm energy_cost; bấm lại ngay -> không ra (hồi chiêu).
## TC3 (UC2) Năng lượng 0 -> bấm V không ra.
## TC4 (UC3) Quái cách 3 m (bán kính 6) mất đúng 1 máu, ở state Frozen; quái cách 9 m không mất máu, không Frozen.
## TC5 (UC4) Trong lúc Frozen: vị trí ngang lệch < 0.05 m sau 1 s, hitbox tắt. Sau freeze_time + 0.3 s -> không còn Frozen.
## TC6 (UC5) Đánh quái Frozen 1 máu -> máu giảm, vẫn Frozen.
## TC7 (UC6) freezable = false -> mất máu, không Frozen. freeze_multiplier 0.5 với freeze_time 2 -> sau 1.3 s đã tan.
## TC8 (UC7) Bán kính 0.5: quái cách 3 m không trúng. Bán kính 30: quái cách 25 m trúng. spread_time 0 vẫn trúng.
##           freeze_time 0: mất máu, không Frozen. active_start 3 > duration 0.5: băng vẫn lan, Foxy thoát state đúng lúc.
## TC9 (hình ảnh) Ra chiêu -> IceAgeVfx đang diễn (gai + sóng + hạt) rồi tự tắt hẳn sau khi tan.
## TC10 (hình ảnh) Quái Frozen -> khối băng FrozenShell hiện, bọc vừa model; tan băng -> khối vỡ rồi ẩn.
##           Cực đoan: VFX 0 gai / 64 gai không lỗi; khối băng vừa với quái to (scale 3) và nhỏ (scale 0.4).

const ICE_AGE_PATH := "res://abilities/ice_age/ice_age.tres"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const SNOWMAN: PackedScene = preload("res://entities/enemies/wildlife/ice/snowman/snowman.tscn")
const FROZEN := &"Frozen"

var _failed: bool = false
var _player: Player
var _base: Resource
var _enemies: Array[Enemy] = []


func _ready() -> void:
	for progress_signal: Signal in [GameState.progress_changed, GameState.progress_committed]:
		if progress_signal.is_connected(SaveManager.save_game):
			progress_signal.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_base = load(ICE_AGE_PATH) if ResourceLoader.exists(ICE_AGE_PATH) else null
	_check(_base != null, "có file abilities/ice_age/ice_age.tres")
	_check(InputMap.has_action(&"skill_ice"), "Input Map có action skill_ice")
	if _base != null and InputMap.has_action(&"skill_ice"):
		_build_arena()
		await _frames(5)
		await _t_locked()
		await _t_cast_and_cost()
		await _t_hit_and_freeze()
		await _t_flags()
		await _t_extreme()
		await _t_visual_extreme()
	print("ICE_AGE_CHECK " + ("FAILED" if _failed else "PASSED"))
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
	_player.global_position = Vector3(0, 0.1, 0)
	_player.get_node("HurtboxComponent").set_invincible(9999.0)


## Bản sao kỹ năng với thông số riêng, mở khoá thay cho bản cũ
func _use_skill(props: Dictionary = {}) -> Resource:
	var skill: Resource = _base.duplicate(true)
	for key: String in props:
		skill.set(key, props[key])
	GameState.replace_progress(PlayerProgress.new())
	GameState.unlock_ability(skill as AbilityData)
	_player.energy.set_current(_player.energy.get_max())
	return skill


## Quái đứng yên (ngủ) tại khoảng cách distance về phía +X, máu nhiều để không chết
func _spawn(distance: float, health: int = 2000) -> Enemy:
	var enemy := SNOWMAN.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = Vector3(distance, 0.05, 0)
	enemy.set_dormant(true)
	enemy.health.max_health = health
	enemy.health.heal_full()
	_enemies.append(enemy)
	return enemy


func _clear_enemies() -> void:
	for enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_enemies.clear()
	await _frames(3)


func _reset_player() -> void:
	_player.global_position = Vector3(0, 0.1, 0)
	_player.velocity = Vector3.ZERO
	# Chờ thoát hẳn chiêu cũ và hết hồi chiêu của lần trước (bản sao mới có cùng id nên dùng chung đồng hồ)
	await _wait(0.2)


func _cast() -> void:
	Input.action_press(&"skill_ice")
	await _frames(2)
	Input.action_release(&"skill_ice")
	await _frames(1)


func _state() -> StringName:
	return _player.state_machine.current_state.name


func _enemy_state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name


func _t_locked() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_player.energy.set_current(_player.energy.get_max())
	await _cast()
	await _frames(3)
	_check(_state() != &"IceAge", "TC1 chưa nhận kỹ năng thì bấm V không ra chiêu")


func _t_cast_and_cost() -> void:
	var skill := _use_skill({"cooldown": 5.0})
	await _reset_player()
	var before := _player.energy.current
	await _cast()
	_check(_state() == &"IceAge", "TC2 bấm V vào state IceAge (đang ở %s)" % _state())
	_check(before - _player.energy.current == int(skill.get(&"energy_cost")),
		"TC2 trừ đúng %d năng lượng (trừ %d)" % [int(skill.get(&"energy_cost")), before - _player.energy.current])
	await _wait(float(skill.get(&"duration")) + 0.2)
	_player.energy.set_current(_player.energy.get_max())
	await _cast()
	await _frames(2)
	_check(_state() != &"IceAge", "TC2 đang hồi chiêu thì không ra lại")
	await _wait(_lockout())
	_use_skill({"energy_cost": 1})
	await _reset_player()
	_player.energy.set_current(0)
	await _cast()
	await _frames(2)
	_check(_state() != &"IceAge", "TC3 hết năng lượng thì không ra chiêu")


func _t_hit_and_freeze() -> void:
	await _wait(_lockout())
	var skill := _use_skill({"radius": 6.0, "freeze_time": 2.0, "spread_time": 0.3})
	await _reset_player()
	var near := _spawn(3.0)
	var far := _spawn(9.0)
	await _frames(5)
	var near_hp := near.health.current_health
	var far_hp := far.health.current_health
	await _cast()
	await _wait(float(skill.get(&"active_start")) + float(skill.get(&"spread_time")) + 0.15)
	_check(near_hp - near.health.current_health == DamageInfo.BASE_HIT, "TC4 quái cách 3 m mất đúng 1 máu (mất %d)" % (near_hp - near.health.current_health))
	_check(_enemy_state(near) == FROZEN, "TC4 quái cách 3 m bị đóng băng (%s)" % _enemy_state(near))
	_check(far.health.current_health == far_hp, "TC4 quái cách 9 m không mất máu")
	_check(_enemy_state(far) != FROZEN, "TC4 quái cách 9 m không bị đóng băng")
	var shell := near.get_node_or_null("FrozenShell") as Node3D
	_check(shell != null and shell.visible, "TC10 quái đóng băng có khối băng hiện")
	var vfx := _player.get_node_or_null("StateMachine/IceAge/IceAgeVfx")
	_check(vfx != null and bool(vfx.call(&"is_playing")), "TC9 ra chiêu thì IceAgeVfx đang diễn")
	var pos := near.global_position
	near.target = _player
	await _wait(1.0)
	var drift := Vector2(near.global_position.x - pos.x, near.global_position.z - pos.z).length()
	_check(drift < 0.05, "TC5 quái đóng băng đứng im (lệch %.3f m)" % drift)
	_check(not near.hitbox.is_active(), "TC5 quái đóng băng không ra đòn")
	# TC6: đánh thêm khi đang đóng băng
	var hp := near.health.current_health
	near.hurtbox.receive_hit(DamageInfo.new(DamageInfo.BASE_HIT, DamageInfo.Type.PHYSICAL, Vector3.ZERO, _player))
	await _frames(2)
	_check(near.health.current_health == hp - DamageInfo.BASE_HIT, "TC6 đánh quái đóng băng vẫn mất máu")
	_check(_enemy_state(near) == FROZEN, "TC6 bị đánh vẫn ở trong băng (%s)" % _enemy_state(near))
	await _wait(1.3)
	_check(_enemy_state(near) != FROZEN, "TC5 hết freeze_time thì tan băng (%s)" % _enemy_state(near))
	await _wait(1.5)
	_check(shell != null and not shell.visible, "TC10 tan băng thì khối băng vỡ rồi ẩn")
	_check(vfx != null and not bool(vfx.call(&"is_playing")), "TC9 VFX tự tắt hẳn sau khi tan")
	await _clear_enemies()


func _t_flags() -> void:
	await _wait(_lockout())
	_use_skill({"radius": 6.0, "freeze_time": 2.0})
	await _reset_player()
	var immune := _spawn(3.0)
	immune.data = immune.data.duplicate()
	immune.data.set(&"freezable", false)
	await _frames(3)
	var hp := immune.health.current_health
	await _cast()
	await _wait(0.9)
	_check(immune.health.current_health < hp, "TC7 freezable = false vẫn mất máu")
	_check(_enemy_state(immune) != FROZEN, "TC7 freezable = false không bị đóng băng")
	await _clear_enemies()
	await _wait(_lockout())
	_use_skill({"radius": 6.0, "freeze_time": 2.0})
	await _reset_player()
	var half := _spawn(3.0)
	half.data = half.data.duplicate()
	half.data.set(&"freeze_multiplier", 0.5)
	await _frames(3)
	await _cast()
	await _wait(0.7)
	_check(_enemy_state(half) == FROZEN, "TC7 freeze_multiplier 0.5 vẫn đóng băng")
	await _wait(1.3)
	_check(_enemy_state(half) != FROZEN, "TC7 freeze_multiplier 0.5 tan sau ~1 s")
	await _clear_enemies()


func _t_extreme() -> void:
	await _wait(_lockout())
	_use_skill({"radius": 0.5})
	await _reset_player()
	var near := _spawn(3.0)
	await _frames(3)
	var hp := near.health.current_health
	await _cast()
	await _wait(0.9)
	_check(near.health.current_health == hp, "TC8 bán kính 0.5 không trúng quái cách 3 m")
	await _clear_enemies()

	await _wait(_lockout())
	_use_skill({"radius": 30.0, "spread_time": 0.6})
	await _reset_player()
	var far := _spawn(25.0)
	await _frames(3)
	hp = far.health.current_health
	await _cast()
	await _wait(1.3)
	_check(far.health.current_health == hp - DamageInfo.BASE_HIT, "TC8 bán kính 30 trúng quái cách 25 m")
	_check(_enemy_state(far) == FROZEN, "TC8 bán kính 30 đóng băng quái cách 25 m")
	await _clear_enemies()

	await _wait(_lockout())
	_use_skill({"spread_time": 0.0})
	await _reset_player()
	var instant := _spawn(3.0)
	await _frames(3)
	hp = instant.health.current_health
	await _cast()
	await _wait(0.6)
	_check(instant.health.current_health == hp - DamageInfo.BASE_HIT, "TC8 spread_time 0 vẫn trúng")
	await _clear_enemies()

	await _wait(_lockout())
	_use_skill({"freeze_time": 0.0})
	await _reset_player()
	var no_freeze := _spawn(3.0)
	await _frames(3)
	hp = no_freeze.health.current_health
	await _cast()
	await _wait(0.8)
	_check(no_freeze.health.current_health == hp - DamageInfo.BASE_HIT, "TC8 freeze_time 0 vẫn gây sát thương")
	_check(_enemy_state(no_freeze) != FROZEN, "TC8 freeze_time 0 không đóng băng")
	await _clear_enemies()

	await _wait(_lockout())
	_use_skill({"active_start": 3.0, "duration": 0.5})
	await _reset_player()
	var late := _spawn(3.0)
	await _frames(3)
	hp = late.health.current_health
	await _cast()
	await _wait(0.9)
	_check(_state() != &"IceAge", "TC8 active_start > duration: thoát chiêu sau duration (%s)" % _state())
	_check(late.health.current_health == hp - DamageInfo.BASE_HIT, "TC8 active_start > duration: băng vẫn lan lúc hết chiêu")
	await _clear_enemies()


func _t_visual_extreme() -> void:
	var vfx := _player.get_node_or_null("StateMachine/IceAge/IceAgeVfx")
	_check(vfx != null, "TC10 có IceAgeVfx")
	if vfx == null:
		return
	for count: int in [0, 64]:
		vfx.set(&"spike_count", count)
		vfx.call(&"rebuild")
		await _wait(_lockout())
		_use_skill()
		await _reset_player()
		await _cast()
		await _wait(0.8)
		_check(int(vfx.call(&"get_spike_count")) == count, "TC10 VFX %d gai chạy không lỗi" % count)
	vfx.set(&"spike_count", 18)
	vfx.call(&"rebuild")
	for size: float in [3.0, 0.4]:
		await _wait(_lockout())
		_use_skill({"freeze_time": 3.0})
		await _reset_player()
		var enemy := _spawn(3.0)
		enemy.scale = Vector3.ONE * size
		await _frames(3)
		await _cast()
		await _wait(0.9)
		var shell := enemy.get_node_or_null("FrozenShell") as Node3D
		var model_box: AABB = enemy.call(&"get_model_aabb")
		var shell_box: AABB = shell.call(&"get_world_aabb") if shell else AABB()
		var fits := shell != null and shell.visible and shell_box.encloses(model_box.grow(-0.05)) 			and shell_box.size.y < model_box.size.y * 1.8 + 0.2
		_check(fits, "TC10 khối băng bọc vừa quái scale %.1f (model %s, khối %s)" % [size, model_box.size, shell_box.size])
		await _clear_enemies()


## Chờ hết hồi chiêu của lần dùng trước (mỗi bản sao chung id nên chung đồng hồ)
func _lockout() -> float:
	return float(_base.get(&"duration")) + float(_base.get(&"cooldown")) + 0.2


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
