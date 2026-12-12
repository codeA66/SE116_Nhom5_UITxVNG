extends Node
## Test gợi ý đúng lúc trong khu tutorial (JustInTimeHints) và làm nổi thanh máu / năng lượng (TutorialPopup).
##
## ===== TEST CASE =====
## TC01 Bị đánh lần đầu -> mở bài "health"; bị đánh lần hai không mở popup lần nữa.
## TC02 Hết năng lượng mà vẫn bắn -> mở bài "energy".
## TC03 Bài "health" hiện thì vùng làm nổi hiện, tâm nằm trong HealthPanel.
## TC04 show_dodge_hint(): mở bài "dodge"; gọi lại khi đã mở thì popup hiện lại bài đó.
## TC05 Popup chờ thao tác mà player đứng yên quá idle_nudge_time -> popup nhắc lại (nudged).

const DEADLINE_MS: int = 20_000

var _fails: int = 0


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	var zone := _build_zone()
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	if not zone.is_combat_ready():
		await zone.combat_ready
	var player := zone.get_node(^"Player") as Player
	player.set_controls_enabled(true)
	var hints := zone.get_node(^"TutorialCourse/JustInTimeHints") as JustInTimeHints
	hints.idle_nudge_time = 1.0
	var popup := player.get_node(^"HUD/TutorialPopup") as TutorialPopup
	var opened: Array[StringName] = []
	popup.popup_opened.connect(func(t: TutorialData) -> void: opened.append(t.id))

	player.health.take_damage(1)
	await _frames(3)
	_check(GameState.has_tutorial(&"health"), "TC01 bị đánh lần đầu mở bài health")
	_check(opened.count(&"health") == 1, "TC01 popup health hiện 1 lần")

	var focus := popup.get_node(^"EnergyFocus") as ColorRect
	var panel := player.get_node(^"HUD/GameHud/HealthPanel") as Control
	await get_tree().create_timer(0.4).timeout
	_check(focus.visible and focus.color.a > 0.05, "TC03 vùng làm nổi đang hiện")
	var center := popup.get_focus_center()
	_check(panel.get_global_rect().has_point(center), "TC03 tâm làm nổi %s nằm trong HealthPanel %s" % [center, panel.get_global_rect()])

	await get_tree().create_timer(1.2).timeout
	player.health.take_damage(1)
	await _frames(3)
	_check(opened.count(&"health") == 1, "TC01 bị đánh lần hai không mở lại (thấy %d)" % opened.count(&"health"))

	player.energy.set_current(0)
	player.energy.spend(1)
	await _frames(3)
	_check(GameState.has_tutorial(&"energy"), "TC02 hết năng lượng mở bài energy")

	popup.dismiss()
	await get_tree().create_timer(0.6).timeout
	popup.dismiss()
	await get_tree().create_timer(0.6).timeout
	hints.show_dodge_hint()
	await _wait_current(popup, &"dodge")
	_check(GameState.has_tutorial(&"dodge"), "TC04 mở bài dodge")
	_check(popup.get_current() != null and popup.get_current().id == &"dodge", "TC04 popup đang hiện dodge")

	var nudged: Array[int] = [0]
	popup.nudged.connect(func() -> void: nudged[0] += 1)
	await get_tree().create_timer(1.6).timeout
	_check(nudged[0] >= 1, "TC05 đứng yên quá lâu thì popup nhắc lại (thấy %d)" % nudged[0])

	popup.dismiss()
	await get_tree().create_timer(0.6).timeout
	var before := opened.count(&"dodge")
	hints.show_dodge_hint()
	await _wait_current(popup, &"dodge")
	_check(opened.count(&"dodge") == before + 1, "TC04 gọi lại khi đã mở thì hiện lại bài dodge")

	print("TUTORIAL_HINTS RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _wait_current(popup: TutorialPopup, id: StringName) -> void:
	var deadline := Time.get_ticks_msec() + DEADLINE_MS
	while Time.get_ticks_msec() < deadline:
		if popup.get_current() != null and popup.get_current().id == id:
			return
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _build_zone() -> ZoneRoot:
	var zone := ZoneRoot.new()
	zone.name = "HintsZone"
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
	var course := TutorialCourse.new()
	course.name = "TutorialCourse"
	zone.add_child(course)
	var hints := JustInTimeHints.new()
	hints.name = "JustInTimeHints"
	course.add_child(hints)
	return zone


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
