extends Node
## Test an toàn trong khu tutorial (TutorialCourse): sàn máu, hồi sinh tại chỗ, lưu lặng lẽ.
##
## ===== TEST CASE =====
## TC01 Sàn máu bật: trúng 99 sát thương -> còn 1 máu, không vào state Dead.
## TC02 Sàn máu tắt: chết -> hồi sinh ở marker Revive, máu đầy, không tải lại khu, player_revived phát 1 lần.
## TC03 save_quietly(): file lưu có kiếm, chưa có checkpoint.

const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const DEADLINE_MS: int = 30_000

var _fails: int = 0


func _ready() -> void:
	SaveManager.use_storage_dir("user://tutorial_tests")
	_run.call_deferred()


func _run() -> void:
	SaveManager.delete_slot(SaveManager.current_slot)
	GameState.replace_progress(PlayerProgress.new())
	var zone := _build_zone()
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	if not zone.is_combat_ready():
		await zone.combat_ready
	var course := zone.get_node(^"TutorialCourse") as TutorialCourse
	var player := zone.get_node(^"Player") as Player
	player.set_controls_enabled(true)

	player.health.take_damage(99)
	await get_tree().physics_frame
	_check(player.health.current_health == 1, "TC01 sàn máu: còn 1 máu (thấy %d)" % player.health.current_health)
	_check(player.state_machine.current_state.name != &"Dead", "TC01 sàn máu: không chết")

	var revived: Array[int] = [0]
	course.player_revived.connect(func() -> void: revived[0] += 1)
	course.set_health_floor(false)
	await get_tree().create_timer(1.5).timeout  # hết bất tử sau khi trúng đòn
	player.health.take_damage(99)
	var deadline := Time.get_ticks_msec() + DEADLINE_MS
	while revived[0] == 0 and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.1).timeout
	var revive := zone.get_node(^"Revive") as Marker3D
	var d := player.global_position.distance_to(revive.global_position)
	_check(revived[0] == 1, "TC02 player_revived phát 1 lần (thấy %d)" % revived[0])
	_check(d < 0.5, "TC02 hồi sinh ở Revive (lệch %.2f m)" % d)
	_check(player.health.current_health == player.health.max_health, "TC02 máu đầy")
	_check(get_tree().current_scene == zone and is_instance_valid(zone), "TC02 không tải lại khu")

	GameState.add_weapon(SWORD)
	course.save_quietly()
	var path := SaveManager.get_slot_path(SaveManager.current_slot)
	var saved: PlayerProgress = SaveManager.from_dict(SaveManager.call(&"_read_dict", path))
	GameState.replace_progress(saved)
	_check(GameState.get_weapon_in_slot(WeaponData.Slot.SWORD) == SWORD, "TC03 file lưu còn kiếm")
	_check(not GameState.has_checkpoint(), "TC03 lưu lặng lẽ không đặt checkpoint")

	print("COURSE_SAFETY RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _build_zone() -> ZoneRoot:
	var zone := ZoneRoot.new()
	zone.name = "SafetyZone"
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
	var revive := Marker3D.new()
	revive.name = "Revive"
	revive.position = Vector3(6, 0, -4)
	zone.add_child(revive)
	var course := TutorialCourse.new()
	course.name = "TutorialCourse"
	course.respawn_point = revive
	zone.add_child(course)
	return zone


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
