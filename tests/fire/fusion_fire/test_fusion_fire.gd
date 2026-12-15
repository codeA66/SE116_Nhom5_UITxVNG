extends Node
## Unit test Kiếm Lửa (vũ khí riêng mang sẵn Lửa, fire_sword.tres). Cung Lửa không còn test ở đây (không dùng).
## Chạy: mở tests/fire/fusion_fire/test_fusion_fire.tscn rồi F6, hoặc headless. Tự ngắt tự lưu, không ghi save thật.
##
## ===== USE CASE =====
## UC1 Kiếm Lửa: chỉ nhát CUỐI combo làm cháy thứ dễ cháy trong vùng chém; các nhát trước chém thường.
##     Sát thương không đổi (luật 1 máu mỗi nhát); cháy thì thêm tick như thường.
## UC2 Cầm kiếm thường: chém không làm cháy.
## UC3 Cầm Kiếm Lửa không khoá Phun Lửa (Q); Lửa không ghép được vào kiếm (đã có Kiếm Lửa).
## UC4 Kiếm Lửa + Cung Gió cùng lúc: chém cho quái cháy rồi bắn tên gió -> Lốc Lửa đốt quái đứng cạnh.
## UC5 Vùng lửa dùng object pool: chém liên tục không tạo node mới, xong tự trả về pool, không để lại lửa.
## UC6 Thông số cực đoan của vùng chém vẫn đúng.
## UC7 Nhận thêm vũ khí cùng nhóm khi đang cầm vũ khí khác (nhặt, lệnh dev "Mở hết"): vũ khí trên tay và dấu
##     "Đang trang bị" trong Tab luôn khớp, không tự đổi; vũ khí mới vào danh sách đã có. Ô còn trống thì nhận là vào ô.
## UC8 Đổi Kiếm <-> Kiếm Lửa (Tab, hoặc được tặng khi vào khu): HUD nghe fusion_changed được báo nguyên tố mới.
## UC9 Cầm Kiếm Lửa: vùng lửa bén ở nhát cuối dùng hình riêng của Kiếm Lửa (ẩn hình mặc định của FireTouch).
##
## ===== TEST CASE =====
## TC1 (UC1) Cầm Kiếm Lửa, chém Dummy1 đủ combo: sau nhát 1 và 2 chưa cháy; sau nhát cuối cháy; mỗi nhát -1 máu.
## TC2 (UC2) Cầm kiếm thường, chém đủ combo: không cháy.
## TC3 (UC3) fuse(Lửa, kiếm) bị từ chối; cầm Kiếm Lửa: is_ability_fused(flame_breath) sai, bấm Q vào FlameBreath.
## TC7 (UC4) Lửa vào kiếm + Gió vào cung, EnemyRow2 đứng cạnh Enemy 1.5 m: chém Enemy đủ combo (cháy), bắn tên vào Enemy
##           -> EnemyRow2 cháy.
## TC8 (UC6) Vùng chém đẩy xa 6 m -> chém đủ combo không cháy; vùng chém 8 x 4 x 8 m -> Dummy2 (cách ~3 m) cháy.
## TC12 (UC5) Kiếm Lửa chém đủ combo 5 lần liên tiếp: số FireTouch không tăng, xong không cái nào bận.
## TC13 (UC5) Hết mọi lượt: không còn vùng lửa nào của Kiếm Lửa đang hiện (hạt đang phát / mesh hiện) trong sân thử.
## TC14 (UC7) Cầm Kiếm Lửa, add_weapon(kiếm thường): tay và ô kiếm vẫn là Kiếm Lửa, có cả hai kiếm. Cầm kiếm thường,
##            add_weapon(Kiếm Lửa): vẫn kiếm thường. Tiến trình trống, add_weapon(kiếm) và add_weapon(cung): vào đúng ô.
## TC15 (UC8) Đếm fusion_changed: kiếm thường -> Kiếm Lửa (equip_owned_weapon) >= 1 lần, nguyên tố ô kiếm = Lửa;
##            Kiếm Lửa -> kiếm thường >= 1 lần, nguyên tố = không; set_weapon(Kiếm Lửa) (đường tặng vũ khí) >= 1 lần;
##            chọn lại đúng vũ khí đang cầm -> 0 lần.
## TC16 (UC9) Cầm Kiếm Lửa chém đủ combo Dummy1: mọi FireTouch trong pool của buff Kiếm Lửa có Vfx đã ẩn hình mặc định.

const SANDBOX := "res://tests/fire/sandbox/fire_sandbox.tscn"
const SWORD := WeaponData.Slot.SWORD
const BOW := WeaponData.Slot.BOW
const SWORD_FIRE := "res://resources/combat/fusion/fire/sword_fire.tres"
const FIRE_SWORD := "res://resources/combat/weapons/fire_sword.tres"
## Chờ giữa hai lần bấm chém: đủ để nhát trước ra đòn, còn trong cửa sổ nối combo
const SLASH_GAP := 0.32

var _fails: int = 0
var _lv: Node
var _p: Player
var _home: Dictionary[String, Vector3] = {}
## Kiếm thường có sẵn khi bắt đầu: đổi về nó để tắt Lửa trên kiếm
var _sword: WeaponData


func _ready() -> void:
	# Không để test ghi đè save thật đang chơi dở
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


## Chạy lần lượt mọi test case rồi in RESULT
func _run() -> void:
	await _setup()
	await _tc1_last_hit_only()
	await _tc2_not_fused()
	await _tc3_q_locked()
	await _tc7_fire_sword_wind_bow()
	await _tc8_extremes()
	await _tc14_add_keeps_hand()
	await _tc15_switch_signals_fusion()
	await _tc16_touch_visual()
	await _tc12_combo_repeat()
	_tc13_nothing_left()
	print("RESULT fails=%d" % _fails)
	get_tree().quit()


## Mở sân thử, player bất tử, đứng hình quái (tắt thân + state machine), cho nhiều máu, nhớ vị trí gốc
func _setup() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_lv = (load(SANDBOX) as PackedScene).instantiate()
	get_tree().root.add_child(_lv)
	await _wait(1.0)
	_p = _lv.get_node("Player") as Player
	_p.get_node("HurtboxComponent").set_invincible(9999.0)
	for n: Node in _lv.get_children():
		if n is Enemy:
			n.set_physics_process(false)
			n.get_node("StateMachine").process_mode = Node.PROCESS_MODE_DISABLED
			(n.get_node("HealthComponent") as HealthComponent).current_health = 9900
	for n: String in ["Dummy1", "Dummy2", "Enemy", "EnemyRow2", "CrateA"]:
		_home[n] = (_lv.get_node(n) as Node3D).global_position
	_check(GameState.get_owned_elements().any(func(e: ElementData) -> bool: return e.id == &"fire"), "setup: có nguyên tố Lửa (đã mở Phun Lửa)")
	_check(load(SWORD_FIRE) is FusionData, "setup: có buff Kiếm Lửa")
	_sword = GameState.get_weapon_in_slot(SWORD)
	_check(_sword != null and _sword.built_in_fusion == null, "setup: đang cầm kiếm thường")
	GameState.add_weapon(load(FIRE_SWORD) as WeaponData)


func _tc1_last_hit_only() -> void:
	await _reset()
	_check(_hold_fire_sword(), "TC1: cầm Kiếm Lửa")
	var hp := _hp("Dummy1")
	var lit: Array[bool] = await _combo_on("Dummy1")
	var n := lit.size()
	_check(n >= 2, "TC1: chém đủ combo (%d nhát)" % n)
	var early_ok := true
	for i: int in n - 1:
		early_ok = early_ok and not lit[i]
	_check(early_ok, "TC1: các nhát trước nhát cuối không làm cháy %s" % str(lit))
	_check(lit[n - 1], "TC1: nhát cuối làm cháy")
	_check(_hp("Dummy1") <= hp - n, "TC1: mỗi nhát vẫn -1 máu như thường (%d -> %d sau %d nhát)" % [hp, _hp("Dummy1"), n])
	_hold_sword()


func _tc2_not_fused() -> void:
	await _reset()
	var lit: Array[bool] = await _combo_on("Dummy1")
	_check(not lit.has(true), "TC2: kiếm thường -> chém đủ combo không cháy %s" % str(lit))


func _tc3_q_locked() -> void:
	await _reset()
	_check(not GameState.fuse(&"fire", SWORD), "TC3: Lửa không ghép được vào kiếm thường")
	_check(GameState.get_active_fusion() == null, "TC3: kiếm thường không có buff Lửa")
	_hold_fire_sword()
	_check(not GameState.fuse(&"wind", SWORD), "TC3: Kiếm Lửa không ghép thêm nguyên tố khác")
	_check(not GameState.is_ability_fused(FlameBreathData.ID), "TC3: cầm Kiếm Lửa -> Phun Lửa không bị khoá")
	await _stand_before("Dummy1", 3.0)
	_p.energy.set_current(_p.energy.get_max())
	await _press(&"skill_fire")
	await _f(4)
	_check(String(_p.state_machine.current_state.name) == "FlameBreath", "TC3: cầm Kiếm Lửa bấm Q vẫn phun")
	await _wait(1.5)
	_hold_sword()


func _tc7_fire_sword_wind_bow() -> void:
	await _reset()
	_hold_fire_sword()
	GameState.fuse(&"wind", BOW)
	_move("EnemyRow2", _home["Enemy"] + Vector3(1.5, 0, 0))
	# Chém đủ combo + giữ cung + tên bay mất ~2.6 s, lâu hơn thời gian cháy mặc định 2 s: kéo dài tạm trong test này
	var burn_data := _burn("Enemy").data
	var duration0 := burn_data.duration
	burn_data.duration = 6.0
	var lit: Array[bool] = await _combo_on("Enemy")
	_check(lit.size() > 0 and lit[lit.size() - 1], "TC7: Kiếm Lửa đốt quái ở nhát cuối")
	# Thân quái chạy vật lý để tên trúng và hố kéo thật; xoá lực đẩy dồn (thân đứng hình không tự giảm)
	for n: String in ["Enemy", "EnemyRow2"]:
		var receiver := _lv.get_node(n).get_node("WindReceiverComponent") as WindReceiverComponent
		receiver.set_push_immunity(true)
		receiver.set_push_immunity(false)
	await _shoot_at("Enemy")
	_check(_burn("EnemyRow2").is_burning(), "TC7: + Cung Gió -> Lốc Lửa đốt quái đứng cạnh")
	burn_data.duration = duration0
	_hold_sword()
	GameState.unfuse(BOW)


func _tc8_extremes() -> void:
	var sword := (load(SWORD_FIRE) as FusionData).effects[0] as IgniteOnLastHitEffect
	var size0 := sword.area_size
	var fwd0 := sword.forward
	# Vùng chém đẩy xa 6 m: không trúng hình nộm trước mặt
	await _reset()
	_hold_fire_sword()
	sword.forward = 6.0
	var lit: Array[bool] = await _combo_on("Dummy1")
	_check(not lit.has(true), "TC8: vùng chém đẩy xa 6 m -> không cháy")
	sword.forward = fwd0
	# Vùng chém 8 x 4 x 8 m: hình nộm bên cạnh (~3 m) cũng cháy
	await _reset()
	# _reset() đổi về kiếm thường: cầm lại Kiếm Lửa
	_hold_fire_sword()
	sword.area_size = Vector3(8, 4, 8)
	await _combo_on("Dummy1")
	_check(_burn("Dummy2").is_burning(), "TC8: vùng chém 8 x 4 x 8 m -> Dummy2 cách ~3 m cháy")
	sword.area_size = size0
	_hold_sword()


func _tc12_combo_repeat() -> void:
	await _reset()
	_hold_fire_sword()
	await _combo_on("Dummy1")
	var created := _touches().size()
	for i: int in 4:
		(_lv.get_node("Dummy1/HealthComponent") as HealthComponent).heal_full()
		await _combo_on("Dummy1")
	await _wait(0.5)
	var busy := 0
	for t: FireTouch in _touches():
		busy += 1 if t.is_active() else 0
	_check(_touches().size() == created, "TC12: 5 combo liên tiếp không tạo thêm FireTouch (%d -> %d)" % [created, _touches().size()])
	_check(busy == 0, "TC12: xong mọi combo không FireTouch nào còn bận (%d)" % busy)
	_hold_sword()


func _tc14_add_keeps_hand() -> void:
	await _reset()
	var fire_sword := load(FIRE_SWORD) as WeaponData
	_hold_fire_sword()
	GameState.add_weapon(_sword)
	_check(GameState.get_weapon() == fire_sword and GameState.get_weapon_in_slot(SWORD) == fire_sword,
		"TC14: cầm Kiếm Lửa, nhận thêm kiếm thường -> tay và ô kiếm vẫn là Kiếm Lửa (tay %s, ô %s)"
		% [_weapon_name(GameState.get_weapon()), _weapon_name(GameState.get_weapon_in_slot(SWORD))])
	var owned := GameState.get_owned_weapons(SWORD)
	_check(owned.has(_sword) and owned.has(fire_sword), "TC14: Tab vẫn có cả hai kiếm (%d)" % owned.size())
	_hold_sword()
	GameState.add_weapon(fire_sword)
	_check(GameState.get_weapon() == _sword and GameState.get_weapon_in_slot(SWORD) == _sword,
		"TC14: cầm kiếm thường, nhận lại Kiếm Lửa -> không tự đổi (tay %s, ô %s)"
		% [_weapon_name(GameState.get_weapon()), _weapon_name(GameState.get_weapon_in_slot(SWORD))])
	# Ô còn trống (StarterKit, nhặt cung lần đầu): nhận là vào ô
	var saved := GameState.progress.snapshot()
	var bow := GameState.get_weapon_in_slot(BOW)
	GameState.replace_progress(PlayerProgress.new())
	GameState.add_weapon(_sword)
	if bow:
		GameState.add_weapon(bow)
	_check(GameState.get_weapon_in_slot(SWORD) == _sword and (bow == null or GameState.get_weapon_in_slot(BOW) == bow),
		"TC14: tiến trình trống, nhận kiếm / cung -> vào đúng ô")
	GameState.replace_progress(saved)
	await _f(2)


func _tc15_switch_signals_fusion() -> void:
	await _reset()
	# Mảng để lambda đếm được (lambda chép biến thường theo giá trị)
	var count: Array[int] = [0]
	var counter := func() -> void: count[0] += 1
	GameState.fusion_changed.connect(counter)
	_hold_fire_sword()
	var element := GameState.get_fused_element(SWORD)
	_check(count[0] >= 1 and element != null and element.id == &"fire",
		"TC15: kiếm thường -> Kiếm Lửa: báo fusion_changed (%d lần), nguyên tố ô kiếm = Lửa" % count[0])
	count[0] = 0
	_hold_sword()
	_check(count[0] >= 1 and GameState.get_fused_element(SWORD) == null,
		"TC15: Kiếm Lửa -> kiếm thường: báo fusion_changed (%d lần), ô kiếm hết nguyên tố" % count[0])
	count[0] = 0
	GameState.set_weapon(load(FIRE_SWORD) as WeaponData)
	_check(count[0] >= 1, "TC15: set_weapon(Kiếm Lửa) (đường tặng vũ khí khi vào khu) báo fusion_changed (%d lần)" % count[0])
	_hold_sword()
	count[0] = 0
	GameState.equip_owned_weapon(_sword)
	GameState.set_weapon(_sword)
	_check(count[0] == 0, "TC15: chọn lại đúng kiếm đang cầm -> không báo thừa (%d lần)" % count[0])
	GameState.fusion_changed.disconnect(counter)


func _tc16_touch_visual() -> void:
	await _reset()
	_check(_hold_fire_sword(), "TC16: cầm Kiếm Lửa")
	await _combo_on("Dummy1")
	var ignite := (load(SWORD_FIRE) as FusionData).effects[0] as IgniteOnLastHitEffect
	var pool := _p.get_fusion_pool(ignite, ignite.touch_scene, ignite.pool_size)
	var total := 0
	var shown := 0
	for slot: Node in pool.get_children():
		var vfx := slot.get_node_or_null(^"Vfx") as FireTouchVfx
		if vfx:
			total += 1
			shown += 1 if vfx.visual_enabled else 0
	_check(total > 0 and shown == 0,
		"TC16: vùng lửa bén của Kiếm Lửa ẩn hình mặc định, dùng hình riêng (%d / %d còn hiện hình mặc định)" % [shown, total])
	_hold_sword()


func _tc13_nothing_left() -> void:
	var left: PackedStringArray = []
	for n: Node in _p.find_children("*", "", true, false):
		var owner_scene := n.owner if n.owner else n
		if not (owner_scene is FireTouch or n is FireTouch):
			continue
		if n is GPUParticles3D and (n as GPUParticles3D).emitting:
			left.append(String(_p.get_path_to(n)))
		elif n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
			left.append(String(_p.get_path_to(n)))
	_check(left.is_empty(), "TC13: hết lượt không còn lửa fusion nào đang hiện %s" % str(left))


# ---------- tiện ích ----------

func _hold_fire_sword() -> bool:
	var ok := GameState.equip_owned_weapon(load(FIRE_SWORD) as WeaponData)
	return ok and GameState.get_active_fusion() == load(SWORD_FIRE)


func _hold_sword() -> void:
	GameState.equip_owned_weapon(_sword)


func _weapon_name(weapon: WeaponData) -> String:
	return weapon.display_name if weapon else "không có"


## Bật thân quái chạy vật lý (tên trúng / hố kéo thật); xoá lực đẩy dồn lúc thân đứng hình
func _wake(n: String) -> void:
	var receiver := _lv.get_node(n).get_node("WindReceiverComponent") as WindReceiverComponent
	receiver.set_push_immunity(true)
	receiver.set_push_immunity(false)
	(_lv.get_node(n) as Enemy).set_physics_process(true)


## Đứng hình lại thân quái (state machine vẫn tắt từ setup)
func _sleep(n: String) -> void:
	var e := _lv.get_node_or_null(n) as Enemy
	if e:
		e.set_physics_process(false)

## Đứng trước mục tiêu 1.4 m, chém liên tục tới hết combo; trả về mảng "đang cháy" sau từng nhát
func _combo_on(target: String) -> Array[bool]:
	await _stand_before(target, 1.4)
	var result: Array[bool] = []
	var hp := _hp_any(target)
	for i: int in 6:
		await _press(&"attack")
		await _wait(SLASH_GAP)
		var now_hp := _hp_any(target)
		if now_hp == hp:
			break
		hp = now_hp
		result.append(_burn(target).is_burning())
	await _wait(0.6)
	return result


## Đứng sau mục tiêu 5 m (phía +z), giữ aim rồi thả bắn; chờ tên bay tới
func _shoot_at(target: String) -> void:
	await _stand_before(target, 5.0)
	_p.energy.set_current(_p.energy.get_max())
	Input.action_press(&"aim")
	await _wait(0.9)
	Input.action_release(&"aim")
	await _wait(0.8)


func _stand_before(target: String, dist: float) -> void:
	_p.teleport((_lv.get_node(target) as Node3D).global_position + Vector3(0, 0.2, dist), Vector3.FORWARD)
	await _f(8)
	_p.face_instantly(Vector3.FORWARD)


## Tắt lửa, đưa về chỗ cũ, về kiếm thường, tháo mọi ghép, chờ thùng hiện lại
func _reset() -> void:
	_hold_sword()
	GameState.unfuse(SWORD)
	GameState.unfuse(BOW)
	for n: String in _home:
		_burn(n).extinguish()
		_move(n, _home[n])
	for n: String in ["Dummy1", "Dummy2", "Dummy3"]:
		_burn(n).extinguish()
		# Hình nộm chỉ 5 máu: hồi đầy để nhiều combo liên tiếp không làm nó chết rồi hồi giữa chừng
		(_lv.get_node(n).get_node("HealthComponent") as HealthComponent).heal_full()
	var crate := _lv.get_node("CrateA") as BurnableCrate
	for i: int in 60:
		if crate.is_present():
			break
		await _wait(0.1)
	await _wait(0.5)


func _touches() -> Array[FireTouch]:
	var out: Array[FireTouch] = []
	for n: Node in _p.find_children("*", "FireTouch", true, false):
		out.append(n as FireTouch)
	return out


func _move(n: String, pos: Vector3) -> void:
	var node := _lv.get_node(n) as Node3D
	node.global_position = pos
	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity = Vector3.ZERO


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _f(2)
	Input.action_release(action)


func _burn(n: String) -> BurnableComponent:
	return _lv.get_node(n).get_node("BurnableComponent") as BurnableComponent


func _hp(n: String) -> int:
	return (_lv.get_node(n).get_node("HealthComponent") as HealthComponent).current_health


func _hp_any(n: String) -> int:
	var h := _lv.get_node(n).get_node_or_null("HealthComponent") as HealthComponent
	return h.current_health if h else 0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _f(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
