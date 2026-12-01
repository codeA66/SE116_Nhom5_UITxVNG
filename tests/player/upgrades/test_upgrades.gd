extends Node3D
## UC1: Dùng ngọc hồn mua nâng cấp trước khi rời đền, kể cả khi đang thiếu tiền hoặc đã tối đa.
## UC2: Hiệu ứng đi theo player, đúng nguồn đòn đánh và cộng dồn với bùa.
## UC3: Lưu một giao dịch trọn vẹn và khôi phục khi đọc hồ sơ hoặc hồi sinh.
## UC4: Mở trạm từ luồng tương tác của Hub và xác nhận giao dịch bằng giao diện.
## TC1–3: Thiếu tiền, đúng giá từng cấp, đạt trần. TC4: Ô máu mới và bùa. TC5: Kiếm và tên va chạm thật.
## TC6: Đeo được thêm bùa. TC7: Đọc lại hồ sơ cũ/mới. TC8: Giá 0, cấu hình sai và lỗi ghi file.
## TC9: Trạm gần quả cầu, huỷ và xác nhận mua, khoá/khôi phục điều khiển. F6 mở sân đo sát thương với 10.000 ngọc.
## TC10: Tab Vũ khí báo cùng sát thương với đòn thật trước và sau khi mua, kể cả lúc hiệu ứng bùa bật/tắt.
## TC11: Cheat trong F1 chặn ghi hồ sơ nhưng vẫn mua và áp được nâng cấp trong phiên.
## TC12: Ưng Nhãn chỉ bắn số tên linh lực còn trả được và trừ đúng phí mỗi tên.

const UPGRADES: String = "res://resources/player/currency/upgrades/"
const HUB: String = "res://levels/temple_center/hub/hub.tscn"
const PLAYER: PackedScene = preload("res://entities/player/player.tscn")
const DUMMY: PackedScene = preload("res://objects/combat/training_dummy/training_dummy.tscn")
const HEART: CharmData = preload("res://resources/player/items/charms/heart_charm.tres")
const KEEN_EYE: CharmData = preload("res://resources/player/items/charms/combat/keen_eye_charm.tres")
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const BOW: BowData = preload("res://resources/combat/weapons/bow.tres")
const DEV_UNLOCK_ALL: Script = preload("res://dev/cheats/unlock_all.gd")
const CURRENCY: StringName = &"soul_jade"
const TEST_JADE: int = 10000
const DEMO_TARGET_HEALTH: int = 100
const DEMO_CHARMS: Array[CharmData] = [
	HEART,
	preload("res://resources/player/items/charms/swift_slash_charm.tres"),
	preload("res://resources/player/items/charms/combat/wrath_charm.tres"),
	KEEN_EYE,
	preload("res://resources/player/items/charms/utility/light_step_charm.tres"),
	preload("res://resources/player/items/charms/utility/spirit_charm.tres"),
]
const STORAGE: String = "user://test_soul_jade_upgrades/"
const IDS: Array[String] = ["max_health", "sword_damage", "bow_damage", "charm_notches"]
const LONG_COSTS: Array[int] = [50, 90, 130, 170, 220]
const SHORT_COSTS: Array[int] = [70, 136, 200]

var _checks: int = 0
var _fails: int = 0
var _shots_fired: int = 0
var _data: Array[Resource] = []
var _combat_fixture: Node3D
var _player: Player
var _dummy: Node3D
var _target_health: HealthComponent
var _capture_dir: String
var _demo_last_hit: int = 0
var _demo_sword_damage: String = "–"
var _demo_bow_damage: String = "–"

@onready var _manual_arena: Node3D = $ManualArena
@onready var _demo_target: TrainingDummy = $ManualArena/TrainingDummy
@onready var _demo_damage_label: Label3D = $ManualArena/TrainingDummy/DamageReadout


func _enter_tree() -> void:
	var suffix: String = str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec())
	SaveManager.use_storage_dir(STORAGE.path_join(suffix))
	SaveManager.select_slot(1)


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "headless" and not "--unit" in OS.get_cmdline_user_args():
		_demo.call_deferred()
	else:
		_run.call_deferred()


func _demo() -> void:
	_new_progress(TEST_JADE)
	GameState.set_weapon(SWORD)
	GameState.add_weapon(BOW)
	for charm: CharmData in DEMO_CHARMS:
		GameState.add_charm(charm)
	_manual_arena.show()
	_manual_arena.process_mode = Node.PROCESS_MODE_INHERIT
	var player: Player = PLAYER.instantiate() as Player
	var start: Marker3D = $ManualArena/Start
	player.position = start.position
	_manual_arena.add_child(player)
	player.teleport(start.global_position, Vector3.FORWARD)
	var health: HealthComponent = _demo_target.get_node(^"HealthComponent") as HealthComponent
	health.set_max_health(DEMO_TARGET_HEALTH, true)
	var hurtbox: HurtboxComponent = _demo_target.get_node(^"HurtboxComponent") as HurtboxComponent
	hurtbox.hurt.connect(_on_demo_hurt.bind(player))
	player.bow_enemy_hit_contact.connect(_on_demo_bow_hit.bind(hurtbox))
	_refresh_demo_damage()
	await _capture("damage-test.png")


func _on_demo_hurt(info: DamageInfo, amount: int, player: Player) -> void:
	if info.source != player or amount <= 0:
		return
	_demo_last_hit = amount
	if SWORD.combo.has(info.attack):
		_demo_sword_damage = str(amount)
		_refresh_demo_damage()


func _on_demo_bow_hit(target: HurtboxComponent, _position: Vector3, _direction: Vector3,
		practice_target: HurtboxComponent) -> void:
	if target == practice_target:
		_demo_bow_damage = str(_demo_last_hit)
		_refresh_demo_damage()


func _refresh_demo_damage() -> void:
	_demo_damage_label.text = "Kiếm %s   ·   Cung %s" % [_demo_sword_damage, _demo_bow_damage]


func _run() -> void:
	_manual_arena.queue_free()
	# Nạp hồ sơ là thao tác đang kiểm, nên tránh lần ghi phụ từ cập nhật hướng dẫn.
	if GameState.tutorials_changed.is_connected(SaveManager.save_game):
		GameState.tutorials_changed.disconnect(SaveManager.save_game)
	_check(GameState.has_method(&"buy_upgrade") and GameState.has_method(&"get_upgrade_level")
		and GameState.has_method(&"get_next_cost") and GameState.has_method(&"can_buy_upgrade"),
		"UC1: GameState có API mua nâng cấp")
	for id: String in IDS:
		var path: String = UPGRADES.path_join(id + ".tres")
		_check(ResourceLoader.exists(path), "Có cấu hình %s" % id)
		if ResourceLoader.exists(path):
			_data.append(load(path) as Resource)
	if _fails > 0:
		_finish()
		return
	_check_prices()
	await _spawn_combat_fixture()
	await _check_weapon_detail(1, 2)
	_check_hp()
	await _check_hits()
	await _check_keen_eye()
	await _check_weapon_detail(2, 3, true)
	_check_notches()
	_check_save()
	_check_bad_data()
	await _check_hub()
	_finish()


func _check_prices() -> void:
	_new_progress(49)
	_check(not _buy(_data[0]) and _level(_data[0]) == 0 and _balance() == 49,
		"TC1: thiếu 1 ngọc, không đổi tiền hay cấp")
	_new_progress(TEST_JADE)
	for index: int in range(_data.size()):
		var data: Resource = _data[index]
		var costs: Array[int] = LONG_COSTS if index == 0 else SHORT_COSTS
		for step: int in range(costs.size()):
			var before: int = _balance()
			_check(int(GameState.call(&"get_next_cost", data)) == costs[step]
				and _buy(data) and _level(data) == step + 1 and _balance() == before - costs[step],
				"TC2: %s cấp %d tốn đúng %d ngọc" % [IDS[index], step + 1, costs[step]])
		var total: int = _balance()
		_check(not bool(GameState.call(&"can_buy_upgrade", data)) and not _buy(data)
			and _balance() == total and _level(data) == costs.size(), "TC3: %s dừng ở cấp tối đa" % IDS[index])


func _spawn_combat_fixture() -> void:
	_new_progress(TEST_JADE)
	GameState.set_checkpoint(HUB, &"start")
	GameState.set_weapon(SWORD)
	GameState.add_weapon(BOW)
	_combat_fixture = Node3D.new()
	add_child(_combat_fixture)
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(24.0, 1.0, 24.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -0.5
	_combat_fixture.add_child(floor_body)
	_player = PLAYER.instantiate() as Player
	_combat_fixture.add_child(_player)
	_player.bow_projectile_fired.connect(func(_primary: bool) -> void: _shots_fired += 1)
	_dummy = DUMMY.instantiate() as Node3D
	_dummy.position = Vector3(8.0, 0.0, 8.0)
	_combat_fixture.add_child(_dummy)
	_target_health = _dummy.get_node(^"HealthComponent") as HealthComponent
	_target_health.set_max_health(100, true)
	await _frames(4)


func _check_hp() -> void:
	var base: int = _player.health.max_health
	GameState.enter_charm_station()
	GameState.add_charm(HEART)
	_check(GameState.equip_charm(HEART.id) and _player.health.max_health == base + 2, "TC4: bùa Tâm Cáo cộng 2 HP")
	_player.health.set_current_health(1)
	_check(_buy(_data[0]) and _player.health.max_health == base + 3 and _player.health.current_health == 2,
		"TC4: mua một ô, chỉ đổ đầy ô mới, cộng được với bùa")
	_check(GameState.unequip_charm(HEART.id) and _player.health.max_health == base + 1, "TC4: tháo bùa vẫn còn cấp nâng")
	GameState.exit_charm_station()


func _check_hits() -> void:
	var sword_base: int = await _strike()
	var bow_cancelled: int = await _shoot(4)
	_check(_shots_fired == 0 and bow_cancelled == 0, "TC5: thả sớm không phóng tên")
	var bow_base: int = await _shoot()
	_check(_shots_fired == 1 and sword_base == 1 and bow_base == 2,
		"TC5: đòn gốc chém/bắn đủ dây trúng thật, HP mất %d/%d" % [sword_base, bow_base])
	_check(_buy(_data[1]), "TC5: mua một cấp kiếm")
	var sword_up: int = await _strike()
	var bow_unchanged: int = await _shoot()
	_check(sword_up == sword_base + 1 and bow_unchanged == bow_base,
		"TC5: nâng kiếm chỉ tăng chém, HP mất %d/%d" % [sword_up, bow_unchanged])
	_check(_buy(_data[2]), "TC5: mua một cấp cung")
	var bow_up: int = await _shoot()
	var sword_unchanged: int = await _strike()
	_check(bow_up == bow_base + 1 and sword_unchanged == sword_up,
		"TC5: nâng cung chỉ tăng tên, HP mất %d/%d" % [sword_unchanged, bow_up])
	_player.stats.set_bonus(&"weapon_damage_bonus", &"test_wrath", 1.0)
	var sword_generic: int = await _strike()
	var bow_generic: int = await _shoot()
	_check(sword_generic == sword_up + 1 and bow_generic == bow_up + 1, "TC5: bonus chung vẫn cộng vào cả kiếm và cung")
	_player.stats.remove_bonus(&"weapon_damage_bonus", &"test_wrath")


func _strike() -> int:
	_player.teleport(Vector3.ZERO, Vector3.BACK)
	await _frames(2)
	var shape: CollisionShape3D = _player.hitbox.get_node(^"CollisionShape3D") as CollisionShape3D
	_dummy.global_position = shape.global_position - Vector3.UP * 0.9
	var before: int = _target_health.current_health
	_player.hitbox.activate(SWORD.combo[0])
	await _frames(8)
	_player.hitbox.deactivate()
	await _frames(3)
	return before - _target_health.current_health


func _shoot(hold_frames: int = 0, energy_budget: int = -1) -> int:
	_player.teleport(Vector3.ZERO, Vector3.BACK)
	_dummy.global_position = Vector3(8.0, 0.0, 8.0)
	await _frames(4)
	var before: int = _target_health.current_health
	_player.energy.set_current(_player.energy.get_max() if energy_budget < 0 else energy_budget)
	Input.action_press(&"aim")
	var full_draw: int = ceili(BOW.draw_time * Engine.physics_ticks_per_second) + 6
	await _frames(hold_frames if hold_frames > 0 else full_draw)
	# Đưa hình nộm vào đường ngắm hiện tại để ca chạy cửa sổ dùng được với mọi vị trí trỏ chuột.
	var aim: Vector3 = _player.get_bow_aim_direction()
	_dummy.global_position = Vector3(aim.x, 0.0, aim.z) * 5.0
	await _frames(2)
	Input.action_release(&"aim")
	await _frames(ceili(BOW.shot_cooldown * Engine.physics_ticks_per_second) + 5)
	return before - _target_health.current_health


func _check_keen_eye() -> void:
	GameState.enter_charm_station()
	GameState.add_charm(KEEN_EYE)
	_check(GameState.equip_charm(KEEN_EYE.id), "TC12: đeo được Ưng Nhãn")
	for budget: int in [2, 1, 0]:
		var before: int = _shots_fired
		var damage: int = await _shoot(0, budget)
		var arrows: int = _shots_fired - before
		var paid: int = budget - _player.energy.current
		_check(arrows == budget and paid == budget and damage == budget * (BOW.full_damage + 1),
			"TC12: có %d linh lực, phóng %d tên, trừ %d, bia mất %d HP" % [budget, arrows, paid, damage])
	GameState.unequip_charm(KEEN_EYE.id)
	GameState.exit_charm_station()


func _check_weapon_detail(sword_damage: int, bow_damage: int, check_charm: bool = false) -> void:
	var inventory: InventoryMenu = get_tree().get_first_node_in_group(InventoryMenu.GROUP) as InventoryMenu
	inventory.open_to_page_type(WeaponsPage)
	await _frames(2)
	var page: WeaponsPage = inventory.get_current_page() as WeaponsPage
	var sword: WeaponTile = page.get_group_tiles(WeaponData.Slot.SWORD)[0]
	var bow: WeaponTile = page.get_group_tiles(WeaponData.Slot.BOW)[0]
	_check(sword.get_detail().stats[0]["value"] == str(sword_damage), "TC10: Tab hiện sát thương kiếm %d" % sword_damage)
	_check(bow.get_detail().stats[0]["value"] == str(bow_damage), "TC10: Tab hiện sát thương cung %d" % bow_damage)
	if check_charm:
		bow.grab_focus()
		var displayed_damage: Label = inventory.get_node(^"Body/Columns/Detail/Featured/Overview/Value") as Label
		_player.stats.set_bonus(&"weapon_damage_bonus", &"test_inventory_wrath", 1.0)
		_check(sword.get_detail().stats[0]["value"] == str(sword_damage + 1)
			and displayed_damage.text == str(bow_damage + 1), "TC10: buff đang có cập nhật cả hai vũ khí và dòng đang hiện")
		_player.stats.remove_bonus(&"weapon_damage_bonus", &"test_inventory_wrath")
		_check(displayed_damage.text == str(bow_damage), "TC10: dòng đang hiện cập nhật khi buff hết")
	inventory.close()
	await get_tree().create_timer(0.4).timeout


func _check_notches() -> void:
	GameState.enter_charm_station()
	GameState.progress.charm_notches = 0
	GameState.add_charm(HEART)
	_check(not GameState.equip_charm(HEART.id), "TC6: thiếu ô khắc thì không đeo được")
	_check(_buy(_data[3]) and GameState.get_charm_notches() == 1 and GameState.equip_charm(HEART.id),
		"TC6: mua thêm một ô thì đeo được bùa")
	GameState.exit_charm_station()


func _check_save() -> void:
	var jade: int = _balance()
	var saved: PlayerProgress = SaveManager.peek_slot(1)
	_check(saved != null and saved.currencies.get(CURRENCY, 0) == jade, "TC7: số dư lúc mua có trên đĩa")
	GameState.add_currency(CURRENCY, 99)
	GameState.restore_checkpoint()
	_check(_balance() == jade and _level(_data[0]) == 1, "TC7: hồi sinh giữ giao dịch đã chốt")
	var max_hp: int = _player.health.max_health
	GameState.replace_progress(PlayerProgress.new())
	_check(SaveManager.load_game(), "TC7: đọc được file save đã ghi")
	_check(_balance() == jade, "TC7: nạp số dư %d, kỳ vọng %d" % [_balance(), jade])
	for data: Resource in _data:
		_check(_level(data) == 1, "TC7: nạp %s ở cấp %d" % [data.get(&"id"), _level(data)])
	_check(GameState.get_charm_notches() == 1 and _player.health.max_health == max_hp,
		"TC7: nạp stat, %d ô khắc và %d/%d HP tối đa" % [GameState.get_charm_notches(), _player.health.max_health, max_hp])
	_check(GameState.get_checkpoint_zone() == HUB and GameState.get_checkpoint_spawn_id() == &"start",
		"TC7: mua nâng cấp giữ nguyên checkpoint")
	var path: String = SaveManager.get_slot_path(1)
	var interrupted: Error = DirAccess.rename_absolute(path, path + ".bak")
	_check(interrupted == OK and SaveManager.has_save() and SaveManager.load_game() and _balance() == jade,
		"TC7: đọc lại giao dịch khi chỉ còn bản dự phòng")
	var legacy: PlayerProgress = SaveManager.from_dict({"version": 6, "soul_jade": 70})
	GameState.replace_progress(legacy)
	_check(_balance() == 70 and _level(_data[0]) == 0 and _level(_data[3]) == 0, "TC7: save v6 thiếu trường mới bắt đầu ở cấp 0")


func _check_bad_data() -> void:
	var probe: Resource = _data[0].duplicate()
	probe.set(&"id", &"test_free_upgrade")
	probe.set(&"costs", [0] as Array[int])
	var before: int = _balance()
	_check(_buy(probe) and _level(probe) == 1 and _balance() == before, "TC8: giá 0 hợp lệ, không trừ ngọc")
	probe.set(&"id", &"test_bad_upgrade")
	probe.set(&"costs", [] as Array[int])
	_check(not _buy(probe), "TC8: danh sách giá rỗng bị từ chối")
	probe.set(&"costs", [-1] as Array[int])
	_check(not _buy(probe), "TC8: giá âm bị từ chối")
	probe.set(&"costs", [0] as Array[int])
	probe.set(&"effect", null)
	_check(not _buy(probe) and _balance() == before, "TC8: thiếu effect bị từ chối")
	var temp: String = SaveManager.get_slot_path(SaveManager.current_slot) + ".tmp"
	var previous: String = FileAccess.get_file_as_string(SaveManager.get_slot_path(SaveManager.current_slot))
	DirAccess.make_dir_absolute(temp)
	_check(not _buy(_data[0]) and _level(_data[0]) == 0 and _balance() == before
		and FileAccess.get_file_as_string(SaveManager.get_slot_path(SaveManager.current_slot)) == previous,
		"TC8: lỗi ghi file giữ cấp, tiền và bản save hiện có")
	DirAccess.remove_absolute(temp)


func _check_hub() -> void:
	_combat_fixture.queue_free()
	await _frames(3)
	_new_progress(TEST_JADE)
	GameState.set_flag(&"hub.intro_seen")
	var hub: ZoneRoot = (load(HUB) as PackedScene).instantiate() as ZoneRoot
	hub.shader_warmup = null
	add_child(hub)
	var player: Player = hub.get_node(^"Player") as Player
	var station: Node3D = hub.get_node_or_null(^"UpgradeStation") as Node3D
	_check(station != null, "TC9: Hub có trạm nâng cấp")
	if station == null:
		return
	await _frames(3)
	player.teleport(station.global_position + Vector3.BACK, Vector3.FORWARD)
	await _frames(10)
	_check(player.is_on_floor(), "TC9: có sàn va chạm tại trạm")
	var interact: InteractableComponent = station.get_node(^"InteractableComponent") as InteractableComponent
	_check(player.interactor.current == interact, "TC9: điểm tương tác được chọn qua va chạm")
	if not _capture_dir.is_empty():
		await _frames(36)
		while AreaTitle.is_showing():
			await get_tree().process_frame
		var visual: Node3D = station.get_node(^"PlaceholderVisual") as Node3D
		visual.hide()
		interact.enabled = false
		await _frames(2)
		await _capture("hub-before.png")
		visual.show()
		interact.enabled = true
		await _frames(2)
		await _capture("hub-station.png")
	Input.action_press(&"interact")
	await _frames(2)
	Input.action_release(&"interact")
	var menu: CanvasLayer = station.get_node_or_null(^"Upgrade") as CanvasLayer
	_check(menu != null and menu.visible and not player.controls_enabled and get_tree().paused,
		"TC9: tương tác mở giao diện và dừng game (state %s)" % player.state_machine.current_state.name)
	if menu == null:
		return
	await _capture("upgrades.png")
	menu.call(&"request_purchase", _data[0])
	_check(_balance() == TEST_JADE and _level(_data[0]) == 0, "TC9: hiện xác nhận, chưa trừ tiền")
	await _capture("confirmation.png")
	await _press_key(KEY_ESCAPE)
	_check(_balance() == TEST_JADE and _level(_data[0]) == 0, "TC9: huỷ không trừ ngọc")
	menu.call(&"request_purchase", _data[0])
	menu.call(&"confirm_purchase")
	_check(_balance() == TEST_JADE - 50 and _level(_data[0]) == 1, "TC9: xác nhận mua một cấp")
	await _press_key(KEY_ESCAPE)
	_check(not menu.visible and player.controls_enabled and not get_tree().paused, "TC9: đóng xong, chơi lại bình thường")
	if OS.is_debug_build():
		await _check_dev_purchase(menu, player)


func _check_dev_purchase(menu: CanvasLayer, player: Player) -> void:
	var profile_path: String = SaveManager.get_slot_path(SaveManager.current_slot)
	var previous_save: String = FileAccess.get_file_as_string(profile_path)
	await _press_key(KEY_F1)
	_check(get_tree().paused and not SaveManager.is_saving_blocked(), "TC11: chỉ mở F1 thì chưa chặn lưu")
	Dev.run(DEV_UNLOCK_ALL.new() as DevCheat)
	_check(SaveManager.is_saving_blocked() and not get_tree().paused, "TC11: dùng cheat bật DEV không lưu")
	var previous_balance: int = _balance()
	var previous_hp: int = player.health.max_health
	_check(bool(menu.call(&"open", player)) and bool(GameState.call(&"can_buy_upgrade", _data[0])),
		"TC11: phiên DEV mở được menu và mua được khi đủ ngọc")
	menu.call(&"request_purchase", _data[0])
	menu.call(&"confirm_purchase")
	_check(_level(_data[0]) == 2 and _balance() == previous_balance - 90 and player.health.max_health == previous_hp + 1,
		"TC11: DEV trừ 90 ngọc và cộng 1 HP ngay trong phiên")
	_check(SaveManager.is_saving_blocked() and not previous_save.is_empty()
		and FileAccess.get_file_as_string(profile_path) == previous_save, "TC11: giao dịch DEV giữ nguyên hồ sơ trên đĩa")
	menu.call(&"close")


func _capture(filename: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_check(image.save_png(_capture_dir.path_join(filename)) == OK, "Chụp ảnh %s" % filename)


func _press_key(key_code: Key) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = key_code
	key.physical_keycode = key_code
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	var released: InputEventKey = key.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)
	await get_tree().process_frame


func _new_progress(jade: int) -> void:
	GameState.replace_progress(PlayerProgress.new())
	GameState.add_currency(CURRENCY, jade)


func _buy(data: Resource) -> bool:
	return bool(GameState.call(&"buy_upgrade", data))


func _level(data: Resource) -> int:
	return int(GameState.call(&"get_upgrade_level", data))


func _balance() -> int:
	return GameState.get_currency(CURRENCY)


func _frames(count: int) -> void:
	for index: int in range(count):
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fails += 1
	print("PASS " if condition else "FAIL ", label)


func _finish() -> void:
	print("UPGRADES RESULT checks=%d failures=%d" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
