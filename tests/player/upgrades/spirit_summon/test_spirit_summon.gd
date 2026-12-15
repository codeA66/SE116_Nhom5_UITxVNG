extends Node3D
## Gọi Thỏ Ngọc tinh linh ở miếu. Chạy headless hoặc F6; thêm "-- --capture-dir=<thư mục>" để chụp ảnh (cần cửa sổ).
##
## ===== USE CASE =====
## UC1 Đứng ở miếu đang sáng (Gió, Lửa, Băng): gọi được, nói chuyện, mở nâng cấp, đóng thì thỏ tan, gọi lại được.
## UC2 Miếu chưa sáng: không gọi được.
## UC3 Bị đánh giữa lúc nói: thỏ tan, cáo được điều khiển lại.
## UC4 Bãi Tập: lần gọi đầu chỉ hướng dẫn bằng lời riêng rồi mở bài vào Sổ; rời khu thì giữ nâng cấp, xoá tiền thừa.
## UC5 Hub không còn Thỏ Ngọc, gió chỉ đường vẫn chạy.
## TC1-TC3 = UC1 từng miếu, TC4 = UC2, TC5 = UC3, TC6-TC7 = UC4, TC8 = UC5.

const STORAGE: String = "user://test_spirit_summon/"
const PLAYER: PackedScene = preload("res://entities/player/player.tscn")
const SHRINES: Dictionary[String, String] = {
	"wind": "res://objects/core/checkpoint/checkpoint.tscn",
	"fire": "res://objects/core/checkpoint/fire/fire_checkpoint.tscn",
	"ice": "res://objects/core/checkpoint/ice/ice_checkpoint.tscn",
}
const TUTORIAL: String = "res://levels/tutorial/tutorial.tscn"
const HUB: String = "res://levels/temple_center/hub/hub.tscn"
const JADE: StringName = &"soul_jade"
const MAX_HEALTH: UpgradeData = preload("res://resources/player/currency/upgrades/max_health.tres")
const TutorialExit = preload("res://levels/tutorial/tutorial_exit.gd")

var _checks: int = 0
var _fails: int = 0
var _player: Player
var _capture_dir: String


func _enter_tree() -> void:
	SaveManager.use_storage_dir(STORAGE.path_join("%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]))
	SaveManager.select_slot(1)


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_build_floor()
	_player = PLAYER.instantiate() as Player
	add_child(_player)
	_player.teleport(Vector3(0, 0.1, 12), Vector3.FORWARD)
	await _wait(0.6)
	for kind: String in SHRINES:
		await _tc_shrine(kind)
	await _tc5_damaged()
	_player.queue_free()
	for child: Node in get_children():
		child.queue_free()
	await _wait(0.3)
	await _tc6_tutorial()
	await _tc8_hub()
	print("RESULT checks=%d fails=%d" % [_checks, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _tc_shrine(kind: String) -> void:
	var shrine := (load(SHRINES[kind]) as PackedScene).instantiate() as Checkpoint
	shrine.checkpoint_id = StringName("test_" + kind)
	# Đứng xa trước khi miếu xuất hiện, không thì miếu sáng ngay
	_player.teleport(Vector3(0, 0.1, 12), Vector3.FORWARD)
	await _wait(0.2)
	add_child(shrine)
	await _wait(0.2)
	var summon := shrine.get_node("SpiritSummon") as SpiritSummon
	var area := summon.get_node("InteractableComponent") as InteractableComponent
	_check(not area.can_interact(_player), "%s: miếu chưa sáng không gọi được" % kind)
	_player.teleport(shrine.global_position + Vector3(0, 0.4, 0.8), Vector3.FORWARD)
	await _wait(0.6)
	_check(shrine.is_active() and area.can_interact(_player), "%s: chạm miếu thì gọi được" % kind)
	await _shot("%s_prompt" % kind)
	GameState.add_currency(JADE, 60)
	for round_i: int in 2:
		_press()
		await _wait(0.2)
		var spirit := summon.get_spirit()
		_check(spirit != null and spirit.is_busy() and not _player.controls_enabled, "%s lần %d: phím tương tác gọi được thỏ" % [kind, round_i + 1])
		if spirit == null:
			break
		await _wait(1.3)
		_check(SpiritForm.find_on(spirit).is_shown(), "%s lần %d: thỏ hiện" % [kind, round_i + 1])
		if round_i == 0:
			await _shot("%s_spirit" % kind)
		await _talk_until_menu(spirit)
		var menu := _menu(spirit)
		_check(menu != null and menu.visible, "%s lần %d: mở nâng cấp" % [kind, round_i + 1])
		if menu:
			menu.close()
		await _wait(0.3)
		await _finish_talk(spirit)
		await _wait(1.0)
		_check(not summon.is_busy() and not spirit.visible and _player.controls_enabled and not get_tree().paused,
				"%s lần %d: thỏ tan, trả điều khiển" % [kind, round_i + 1])
	_check(_count_spirits(summon) == 1, "%s: gọi lại dùng cùng một thỏ" % kind)
	shrine.queue_free()
	await _wait(0.2)


func _tc5_damaged() -> void:
	var shrine := (load(SHRINES["wind"]) as PackedScene).instantiate() as Checkpoint
	shrine.checkpoint_id = &"test_damage"
	add_child(shrine)
	_player.teleport(Vector3(0, 0.1, 12), Vector3.FORWARD)
	await _wait(0.3)
	_player.teleport(shrine.global_position + Vector3(0, 0.1, 0.8), Vector3.FORWARD)
	await _wait(0.6)
	var summon := shrine.get_node("SpiritSummon") as SpiritSummon
	summon.summon(_player)
	await _wait(0.8)
	_player.health.damaged.emit(1)
	await _wait(1.0)
	_check(not summon.is_busy() and _player.controls_enabled, "TC5: bị đánh thì thỏ tan, cáo chạy được")


func _tc6_tutorial() -> void:
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_flag(&"tutorial.started")
	_add_zone(TUTORIAL)
	await _wait(1.5)
	var zone := get_tree().root.get_node("TestZone")
	var player := _find_player(zone)
	_check(player != null, "TC6: có người chơi trong Bãi Tập")
	if player == null:
		return
	_player = player
	var summon := zone.get_node("Stage6/SpiritSummon") as SpiritSummon
	_player.teleport(summon.global_position + Vector3(1.4, 0.1, 0.6), Vector3.LEFT)
	await _wait(0.5)
	await _close_modals()
	_check(GameState.has_tutorial(&"checkpoint"), "TC6: miếu dạy checkpoint")
	_press()
	await _wait(1.6)
	await _close_modals()
	var spirit := summon.get_spirit()
	_check(spirit != null and spirit.is_busy(), "TC6: gọi được thỏ ở miếu Bãi Tập")
	if spirit == null:
		return
	await _shot("tutorial_spirit")
	await _finish_talk(spirit)
	_check(_menu(spirit) == null, "TC6: lần đầu chỉ hướng dẫn, chưa mở nâng cấp")
	_check(GameState.has_flag(&"tutorial.spirit_met") and not GameState.has_flag(&"hub.story.jade_rabbit_met"), "TC6: dùng lời riêng, chưa dùng lời cốt truyện")
	await _wait(1.0)
	_check(GameState.has_tutorial(&"jade_spirit"), "TC6: thỏ tan thì mở bài Thỏ Ngọc")
	await _shot("tutorial_modal")
	await _close_modals()
	_check(not get_tree().paused, "TC6: game chạy lại")
	await _shot("tutorial_guards")
	await _wait(1.2)
	await _shot("tutorial_guards_2")
	GameState.add_currency(JADE, 50)
	_check(GameState.buy_upgrade(MAX_HEALTH), "TC7: mua được trước khi rời khu")
	# Như người chơi đã nâng cấp từ trước rồi thoát giữa chừng: thắng trận là qua, không bắt mua thêm
	var step := zone.get_node("Stage6/Step") as CourseStep
	_check(not step.is_active(), "TC7: có nâng cấp nhưng chưa thắng trận thì cổng còn đóng")
	for guard: String in ["GuardA", "GuardB"]:
		var enemy := zone.get_node_or_null("Stage6/Encounter/Enemies/" + guard) as Enemy
		if enemy:
			enemy.get_node("HealthComponent").take_damage(9999)
	await _wait(0.5)
	await _close_modals()
	_check(step.is_active(), "TC7: đã có nâng cấp từ trước thì thắng trận là cổng mở, không kẹt")
	# Lính đánh trúng có thể mở bảng hướng dẫn khác làm dừng game: đóng hết trước khi rời khu
	await _close_modals()
	TutorialExit.finish(false)
	_check(GameState.get_currency(JADE) == 0 and GameState.get_upgrade_level(MAX_HEALTH) == 1, "TC7: rời khu giữ nâng cấp, không mang tiền thừa")
	GameState.restore_checkpoint()
	_check(GameState.get_currency(JADE) == 0 and GameState.get_upgrade_level(MAX_HEALTH) == 1, "TC7: chết sau đó vẫn giữ nâng cấp")


func _tc8_hub() -> void:
	for frame: int in 1200:
		var scene := get_tree().current_scene
		if not SceneManager.is_busy() and scene and scene.scene_file_path == HUB:
			break
		await get_tree().process_frame
	var hub := get_tree().current_scene
	_check(hub != null and hub.scene_file_path == HUB, "TC8: vào được Hub")
	if hub == null or hub.scene_file_path != HUB:
		return
	_check(hub.find_children("*", "Npc", true, false).all(func(npc: Node) -> bool: return npc.name != &"JadeRabbit"), "TC8: Hub không còn Thỏ Ngọc")
	var guide: Node = hub.get_node("WindGuide")
	var seen: bool = false
	# Cảnh mở đầu Hub chạy xong gió mới thổi thường xuyên
	for step: int in 400:
		seen = guide.is_processing()
		if seen:
			break
		await _wait(0.1)
	_check(seen, "TC8: gió chỉ đường vẫn chạy")


func _add_zone(path: String) -> void:
	var zone := (load(path) as PackedScene).instantiate()
	zone.name = "TestZone"
	get_tree().root.add_child(zone)
	# SceneManager dọn current_scene khi đổi khu: phải là khu này, không phải node test
	get_tree().current_scene = zone


func _find_player(zone: Node) -> Player:
	for body: Node in zone.find_children("*", "CharacterBody3D", true, false):
		if body is Player:
			return body as Player
	return null


func _menu(spirit: Npc) -> UpgradeMenu:
	var service := spirit.get_node("UpgradeService")
	return service.get_child(0) as UpgradeMenu if service.get_child_count() > 0 else null


func _talk_until_menu(spirit: Npc) -> void:
	for step: int in 20:
		var menu := _menu(spirit)
		if (menu and menu.visible) or not spirit.is_busy():
			return
		_press()
		await _wait(0.2)


func _finish_talk(spirit: Npc) -> void:
	for step: int in 12:
		if not spirit.is_busy():
			return
		_press()
		await _wait(0.2)


func _close_modals() -> void:
	for step: int in 6:
		var open: bool = false
		for modal: Node in get_tree().root.find_children("*", "TutorialModal", true, false):
			if modal.call(&"is_open"):
				open = true
				modal.call(&"close")
		await _wait(0.5)
		if not open:
			return


func _count_spirits(summon: Node) -> int:
	return summon.find_children("*", "Npc", true, false).size()


func _press() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame


func _build_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.45, 0.42)
	mesh.material_override = material
	body.add_child(mesh)
	body.position.y = -0.5
	add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	add_child(sun)


func _shot(label: String) -> void:
	if _capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_capture_dir.path_join(label + ".png"))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])
