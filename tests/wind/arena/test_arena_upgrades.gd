extends Node
## Unit test nâng cấp và Vòng Cổ Thần của Đấu trường gió. Viết TRƯỚC khi code: chưa có code thì FAIL.
##
## ===== USE CASE =====
## UC1 Có đủ 12 nâng cấp, id không trùng, đủ tên, mô tả, biểu tượng và bản tiếng Anh.
## UC2 Nhận nâng cấp chỉ đổi con cáo đó, không đổi cáo khác hay file .tres dùng chung.
## UC3 Từng nâng cấp đổi đúng thứ nó ghi.
## UC4 Nhiều nâng cấp sát thương cộng dồn; giá trị cực đoan không ra sát thương âm.
## UC5 Vòng Cổ Thần: lăn né đúng đòn thì nhát kế +100, hết giờ hoặc chém xong thì tắt; trúng đòn lúc không lăn thì không sáng.
## UC6 Bảng chọn: hết giờ thì tự chọn, chọn đủ người thì báo xong, người thoát giữa chừng không làm cả đội phải chờ.
##
## ===== TEST CASE =====
## TC1 (UC1) đếm, id, chữ, en.po.      TC2 (UC2) hai cáo, một con nhận hết.    TC3 (UC3) đo từng nâng cấp.
## TC4 (UC4) cộng dồn, hệ số -5.        TC5 (UC5) né, chém, chờ hết giờ.        TC6 (UC6) ba tình huống của bảng chọn.

const FOX := "res://modes/wind_arena/fox/arena_fox.tscn"
const POOL := "res://resources/wind_arena/upgrades/upgrade_pool.tres"
const HALO := "res://resources/wind_arena/upgrades/halo.tres"
const PO := "res://resources/localization/en.po"

var _fails: int = 0
var _pool: UpgradePool


func _ready() -> void:
	_pool = load(POOL) as UpgradePool
	_test_catalog()
	await _test_isolation()
	await _test_each()
	await _test_stacking()
	await _test_halo()
	await _test_draft()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	_fails += int(not ok)


func _make_fox(at: Vector3 = Vector3.ZERO) -> ArenaFox:
	var fox := (load(FOX) as PackedScene).instantiate() as ArenaFox
	fox.input = FoxInput.new()
	fox.add_child(fox.input)
	fox.position = at
	add_child(fox)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return fox


func _get_upgrade(id: StringName) -> ArenaUpgrade:
	for upgrade: ArenaUpgrade in _pool.upgrades:
		if upgrade.id == id:
			return upgrade
	_check(false, "Có nâng cấp %s" % id)
	return null


## Sát thương và lực đẩy của một nhát sau khi qua các nâng cấp
func _swing(fox: ArenaFox, strike: int) -> DamageInfo:
	var attack := fox.tuning.strikes[strike]
	fox.hitbox.attack = attack
	var info := DamageInfo.new(attack.damage, DamageInfo.Type.PHYSICAL, Vector3.BACK * attack.knockback, fox)
	info.attack = attack
	fox.hitbox.damage_prepared.emit(null, info)
	return info


func _test_catalog() -> void:
	_check(_pool.upgrades.size() == 12, "Có 12 nâng cấp (%d)" % _pool.upgrades.size())
	var ids: Array[StringName] = []
	var po := FileAccess.get_file_as_string(PO)
	var all: Array[ArenaUpgrade] = _pool.upgrades.duplicate()
	all.append(load(HALO) as ArenaUpgrade)
	for upgrade: ArenaUpgrade in all:
		_check(upgrade.id not in ids and not upgrade.id.is_empty(), "id riêng: %s" % upgrade.id)
		ids.append(upgrade.id)
		_check(upgrade.icon != null and not upgrade.title.is_empty() and not upgrade.description.is_empty(), "Đủ hình, chữ: %s" % upgrade.id)
		_check(po.contains('msgid "%s"' % upgrade.title) and po.contains('msgid "%s"' % upgrade.description), "Có bản tiếng Anh: %s" % upgrade.id)


func _test_isolation() -> void:
	var lucky := await _make_fox()
	var plain := await _make_fox(Vector3(20.0, 0.0, 0.0))
	var speed := plain.movement.max_speed
	var cooldown := plain.tuning.roll_cooldown
	var reach := plain.hitbox.get_reach()
	for upgrade: ArenaUpgrade in _pool.upgrades:
		lucky.upgrades.add(upgrade)
	_check(is_equal_approx(plain.movement.max_speed, speed) and is_equal_approx(plain.tuning.roll_cooldown, cooldown), "Cáo khác giữ tốc độ và nhịp lăn")
	_check(is_equal_approx(plain.hitbox.get_reach(), reach) and plain.health.max_health == 3, "Cáo khác giữ tầm chém và máu")
	_check(_swing(plain, 2).amount == plain.tuning.strikes[2].damage, "Cáo khác giữ sát thương")
	lucky.free()
	plain.free()


func _test_each() -> void:
	var base := await _make_fox()
	var hit := float(base.tuning.strikes[0].damage)
	var speed := base.movement.max_speed
	var cooldown := base.tuning.roll_cooldown
	var reach := base.hitbox.get_reach()
	var push := _swing(base, 2).knockback.length()
	base.free()

	var fox := await _with(&"heavy_blade")
	_check(_swing(fox, 0).amount == roundi(hit * 1.5), "Kiếm nặng: +50%")
	fox.free()
	fox = await _with(&"finisher")
	_check(_swing(fox, 0).amount == roundi(hit) and _swing(fox, 2).amount == roundi(hit * 2.0), "Nhát thứ 3 gấp đôi, nhát đầu giữ nguyên")
	fox.free()
	fox = await _with(&"long_reach")
	_check(is_equal_approx(fox.hitbox.get_reach(), reach * 1.2), "Chém xa hơn 20%")
	fox.free()
	fox = await _with(&"gale_push")
	_check(_swing(fox, 2).knockback.length() > push * 1.5 and is_equal_approx(_swing(fox, 0).knockback.length(), fox.tuning.strikes[0].knockback), "Chỉ nhát thứ 3 đẩy xa")
	fox.free()
	fox = await _with(&"wind_feet")
	_check(is_equal_approx(fox.movement.max_speed, speed * 1.15), "Chạy nhanh hơn 15%")
	fox.free()
	fox = await _with(&"quick_roll")
	_check(is_equal_approx(fox.tuning.roll_cooldown, cooldown * 0.65), "Lăn hồi nhanh hơn 35%")
	fox.free()
	fox = await _with(&"roll_strike")
	_check(_swing(fox, 0).amount == roundi(hit), "Chém thường: chưa gấp đôi")
	fox.state_machine.transition_to(&"Roll")
	fox.state_machine.transition_to(&"Strike")
	_check(_swing(fox, 0).amount == roundi(hit * 2.0), "Chém ngay sau khi lăn: gấp đôi")
	fox.state_machine.transition_to(&"Strike")
	_check(_swing(fox, 1).amount == roundi(hit), "Nhát nối sau đó: bình thường")
	fox.free()
	fox = await _with(&"spare_heart")
	_check(fox.health.max_health == 4 and fox.health.current_health == 4, "Thêm 1 máu tối đa, đầy luôn")
	fox.free()
	fox = await _with(&"wind_breath")
	fox.health.set_current_health(1)
	fox.upgrades.notify_wave_cleared()
	_check(fox.health.current_health == 2, "Hồi 1 máu sau mỗi đợt")
	fox.health.heal_full()
	fox.upgrades.notify_wave_cleared()
	_check(fox.health.current_health == 3, "Đầy máu thì không vượt mức")
	fox.free()
	fox = await _with(&"last_stand")
	_check(_swing(fox, 0).amount == roundi(hit), "Còn đủ máu: bình thường")
	fox.health.set_current_health(1)
	_check(_swing(fox, 0).amount == roundi(hit * 2.0), "Còn 1 máu: gấp đôi")
	fox.free()

	fox = await _with(&"rescuer")
	var friend := await _make_fox(Vector3(1.0, 0.0, 0.0))
	fox.teammates.assign([friend])
	friend.teammates.assign([fox])
	friend.health.set_current_health(0)
	friend.state_machine.transition_to(&"Downed")
	var started := Engine.get_physics_frames()
	while friend.is_downed() and Engine.get_physics_frames() - started < 400:
		await get_tree().physics_frame
	var took := float(Engine.get_physics_frames() - started) / Engine.physics_ticks_per_second
	_check(absf(took - friend.revive_spot.revive_time * 0.5) < 0.15, "Cứu bạn nhanh gấp đôi (%.2f s)" % took)
	_check(friend.health.current_health == 2, "Bạn dậy với 2 máu")
	fox.free()
	fox = await _with(&"side_by_side")
	fox.teammates.assign([friend])
	# Sân thử không có sàn: con tạo trước đã rơi thấp hơn
	friend.global_position = fox.global_position + Vector3.RIGHT
	_check(_swing(fox, 0).amount == roundi(hit * 1.3), "Gần bạn: +30%")
	friend.global_position = Vector3(30.0, 0.0, 0.0)
	_check(_swing(fox, 0).amount == roundi(hit), "Xa bạn: bình thường")
	fox.free()
	friend.free()


func _with(id: StringName) -> ArenaFox:
	var fox := await _make_fox()
	fox.upgrades.add(_get_upgrade(id))
	return fox


func _test_stacking() -> void:
	var fox := await _with(&"heavy_blade")
	fox.upgrades.add(_get_upgrade(&"finisher"))
	var hit := float(fox.tuning.strikes[2].damage)
	_check(_swing(fox, 2).amount == roundi(hit * 2.5), "+50% và gấp đôi cộng thành 2.5 lần")
	var curse := DamageUpgrade.new()
	curse.id = &"curse"
	curse.bonus = -5.0
	fox.upgrades.add(curse)
	_check(_swing(fox, 0).amount >= 0, "Hệ số âm không ra sát thương âm")
	fox.free()


func _test_halo() -> void:
	var fox := await _make_fox()
	(load(HALO) as ArenaUpgrade).on_added(fox)
	await get_tree().process_frame
	_check(fox.halo != null and fox.halo.get_node(^"AncientHaloVfx").visible, "Vòng hiện sau lưng")
	var hit := fox.tuning.strikes[0].damage
	fox.hurtbox.set_invincible(0.3)
	fox.hurtbox.receive_hit(DamageInfo.new())
	_check(not fox.halo.is_charged(), "Bất tử mà không lăn thì vòng không sáng")
	await get_tree().create_timer(0.35).timeout
	fox.state_machine.transition_to(&"Roll")
	fox.hurtbox.receive_hit(DamageInfo.new())
	_check(fox.halo.is_charged() and fox.health.current_health == 3, "Lăn xuyên đòn: vòng sáng, không mất máu")
	_check(_swing(fox, 0).amount == hit + 100, "Nhát kế tiếp +100")
	fox.hitbox.activated.emit(fox.tuning.strikes[0])
	_swing(fox, 0)
	fox.hitbox.hit_applied.emit(null)
	_check(_swing(fox, 0).amount == hit + 100, "Con thứ hai trong cùng nhát cũng +100")
	fox.hitbox.activated.emit(fox.tuning.strikes[1])
	_check(_swing(fox, 1).amount == fox.tuning.strikes[1].damage and not fox.halo.is_charged(), "Nhát sau nữa: bình thường")
	await get_tree().create_timer(0.6).timeout
	fox.state_machine.transition_to(&"Roll")
	fox.hurtbox.receive_hit(DamageInfo.new())
	await get_tree().create_timer(2.3).timeout
	_check(not fox.halo.is_charged() and _swing(fox, 0).amount == hit, "Quá 2 giây thì tắt")
	fox.free()


func _test_draft() -> void:
	var a := await _make_fox()
	var b := await _make_fox(Vector3(4.0, 0.0, 0.0))
	b.is_local = false
	var draft := UpgradeDraft.new()
	draft.pool = _pool
	draft.time_limit = 0.4
	draft.grace = 0.4
	add_child(draft)
	var done: Array[int] = [0]
	draft.finished.connect(func() -> void: done[0] += 1)
	draft.open([a, b])
	_check(draft.get_offers().size() == 3, "Đưa ra 3 lựa chọn")
	draft.choose(0)
	_check(a.upgrades.list.size() == 1 and done[0] == 0, "Chọn xong thì nhận ngay, còn chờ bạn")
	draft.accept_pick(b, _pool.upgrades[0])
	_check(done[0] == 1 and b.upgrades.has(_pool.upgrades[0]), "Đủ người chọn thì xong ngay")
	draft.close()

	draft.open([a, b])
	await get_tree().create_timer(0.55).timeout
	_check(a.upgrades.list.size() == 2, "Hết giờ thì máy tự chọn")
	draft.remove(b)
	_check(done[0] == 2, "Người còn lại thoát thì không phải chờ")
	draft.close()

	draft.open([a, b])
	await get_tree().create_timer(1.1).timeout
	_check(done[0] == 3, "Bạn mất mạng: quá giờ thì đi tiếp")
	draft.close()
	a.free()
	b.free()
	draft.free()
