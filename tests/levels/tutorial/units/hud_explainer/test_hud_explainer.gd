extends Node
## Test màn giải thích HUD (HudExplainer) và phần cho thấy năng lượng tụt / hồi (EnergyFeedback) của khu tutorial.
##
## ===== USE CASE =====
## UC1 Người chơi chọn "Học cách chơi": game dừng, làm nổi thanh máu + giải thích, bấm Đã hiểu thì sang thanh
##     năng lượng, bấm Đã hiểu lần nữa thì chơi tiếp. Hai bài vào sổ hướng dẫn, không bật popup nhỏ.
## UC2 Ở chặng cung: lần đầu năng lượng tụt (bắn) thì thanh sáng lên + chữ "-1"; lần đầu năng lượng hồi
##     (chém trúng) thì thanh sáng + chữ "+". Trước khi nhặt cung thì không hiện.
##
## ===== TEST CASE =====
## TC01 start(): game dừng, màn mở, bài hiện là "health", khung làm nổi chứa trọn HealthPanel.
## TC02 Nút "Đã hiểu" hiện và đang được chọn.
## TC03 Bấm Đã hiểu: sang bài "energy", khung làm nổi chứa trọn EnergyBar.
## TC04 Bấm Đã hiểu lần nữa: màn đóng, hết dừng, phát finished 1 lần, có bài health + energy, popup nhỏ không hiện.
## TC05 Chưa nhặt cung (nguồn còn): năng lượng tụt / hồi không hiện gì.
## TC06 Nhặt cung (nguồn bị xoá): tụt 1 -> hiện "drain" 1 lần, chữ nổi có "-1" và đang hiện.
## TC07 Tụt lần hai: không hiện lại.
## TC08 Hồi (chém trúng): hiện "gain" 1 lần; hồi lần hai không hiện lại.

const DEADLINE_MS: int = 60_000
const EXPLAINER_SCENE: PackedScene = preload("res://levels/tutorial/course/hints/hud_explainer/hud_explainer.tscn")
const FEEDBACK_SCENE: PackedScene = preload("res://levels/tutorial/course/hints/hud_explainer/energy_feedback.tscn")
const TUT_HEALTH: TutorialData = preload("res://resources/tutorials/data/tut_health.tres")
const TUT_ENERGY: TutorialData = preload("res://resources/tutorials/data/tut_energy.tres")

var _fails: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	var deadline := Time.get_ticks_msec() + DEADLINE_MS
	GameState.replace_progress(PlayerProgress.new())
	var zone := _build_zone()
	var explainer := EXPLAINER_SCENE.instantiate() as HudExplainer
	explainer.name = "HudExplainer"
	explainer.steps = [TUT_HEALTH, TUT_ENERGY] as Array[TutorialData]
	zone.add_child(explainer)
	var bow_pickup := Node3D.new()
	bow_pickup.name = "BowPickup"
	zone.add_child(bow_pickup)
	var feedback := FEEDBACK_SCENE.instantiate() as EnergyFeedback
	feedback.name = "EnergyFeedback"
	feedback.arm_source = bow_pickup
	feedback.arm_signal = &"tree_exited"
	zone.add_child(feedback)
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	if not zone.is_combat_ready():
		await zone.combat_ready
	var player := zone.get_node(^"Player") as Player
	var popup := player.get_node(^"HUD/TutorialPopup") as TutorialPopup
	var popped: Array[StringName] = []
	popup.popup_opened.connect(func(t: TutorialData) -> void: popped.append(t.id))
	var finished: Array[int] = [0]
	explainer.finished.connect(func() -> void: finished[0] += 1)
	var health_panel := player.get_node(^"HUD/GameHud/HealthPanel") as Control
	var energy_bar := player.get_node(^"HUD/EnergyBar") as Control

	# TC01
	explainer.start()
	await _frames(3)
	_check(get_tree().paused and explainer.is_open(), "TC01 game dừng, màn mở")
	_check(explainer.get_current() == TUT_HEALTH, "TC01 bài đầu là health")
	_check(explainer.get_focus_rect().encloses(health_panel.get_global_rect()),
		"TC01 khung %s chứa HealthPanel %s" % [explainer.get_focus_rect(), health_panel.get_global_rect()])
	# TC02
	var ok := explainer.get_ok_button()
	_check(ok.is_visible_in_tree() and ok.has_focus(), "TC02 nút Đã hiểu hiện và đang chọn")
	# TC03
	# Vừa mở thì chưa nhận bấm: chờ hết khoảng chặn như người chơi thật
	await get_tree().create_timer(0.7, true, false, true).timeout
	ok.pressed.emit()
	await _frames(3)
	_check(explainer.get_current() == TUT_ENERGY, "TC03 bấm Đã hiểu thì sang energy")
	_check(explainer.get_focus_rect().encloses(energy_bar.get_global_rect()),
		"TC03 khung %s chứa EnergyBar %s" % [explainer.get_focus_rect(), energy_bar.get_global_rect()])
	# TC04
	ok.pressed.emit()
	await _frames(3)
	_check(not explainer.is_open() and not get_tree().paused, "TC04 màn đóng, hết dừng")
	_check(finished[0] == 1, "TC04 finished phát 1 lần (%d)" % finished[0])
	_check(GameState.has_tutorial(&"health") and GameState.has_tutorial(&"energy"), "TC04 hai bài vào sổ")
	_check(not popped.has(&"health") and not popped.has(&"energy"), "TC04 popup nhỏ không hiện (%s)" % [popped])

	# TC05
	var shown: Array[StringName] = []
	feedback.shown.connect(func(kind: StringName, _amount: int) -> void: shown.append(kind))
	player.energy.set_current(player.energy.get_max())
	player.energy.spend(1)
	player.energy.gain_from_hit()
	await _frames(3)
	_check(shown.is_empty() and not feedback.is_armed(), "TC05 chưa nhặt cung thì không hiện (%s)" % [shown])
	# TC06
	bow_pickup.queue_free()
	await _frames(3)
	_check(feedback.is_armed(), "TC06 nhặt cung thì bật")
	player.energy.spend(1)
	await _frames(3)
	_check(shown.size() == 1 and shown[0] == &"drain", "TC06 tụt thì hiện drain 1 lần (%s)" % [shown])
	_check(feedback.get_label().visible and feedback.get_label().text.contains("-1"),
		"TC06 chữ nổi '%s' đang hiện" % feedback.get_label().text)
	# TC07
	player.energy.spend(1)
	await _frames(3)
	_check(shown.count(&"drain") == 1, "TC07 tụt lần hai không hiện lại")
	# TC08
	player.energy.gain_from_hit()
	await _frames(3)
	player.energy.gain_from_hit()
	await _frames(3)
	_check(shown.count(&"gain") == 1, "TC08 hồi thì hiện gain đúng 1 lần (%s)" % [shown])

	if Time.get_ticks_msec() > deadline:
		_check(false, "quá giờ")
	print("HUD_EXPLAINER RESULT fails=%d" % _fails)
	get_tree().paused = false
	get_tree().quit(0 if _fails == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _build_zone() -> ZoneRoot:
	var zone := ZoneRoot.new()
	zone.name = "HudZone"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	zone.add_child(floor_body)
	var start := SpawnPoint.new()
	start.name = "Start"
	start.spawn_id = &"start"
	zone.add_child(start)
	return zone


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
