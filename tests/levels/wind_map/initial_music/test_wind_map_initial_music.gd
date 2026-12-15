extends Node
## Unit test TDD cho lỗi nhạc nền đầu Map Gió:
## Khi mới vào tier 1 / tier 2 hoặc boss đang ngủ (dormant / chưa có mục tiêu), boss không được bật nhạc boss đè lên nhạc nền khu vực.

const TIER1_SCENE := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const TIER2_SCENE := "res://levels/zone_1_wind/level_1/tiers/tier_2.tscn"
const ELEPHANT_SCENE := "res://entities/bosses/fire/war_elephant.tscn"
const SABRETOOTH_SCENE := "res://entities/bosses/fire/fire_sabretooth.tscn"
const PYRALON_SCENE := "res://entities/bosses/fire/pyralon.tscn"
const ASHWING_SCENE := "res://entities/bosses/dragons/ashwing_drake.tscn"
const PLAYER_SCENE := "res://entities/player/player.tscn"

var _fails: int = 0
var _host: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(90.0, true, true).timeout.connect(func() -> void:
		print("FAIL timeout")
		print("RESULT fails=TIMEOUT")
		get_tree().quit(2))

	_host = Node.new()
	add_child(_host)

	await _tc1_wind_tier1_initial_music_not_overridden_by_rhino()
	await _tc2_rhino_music_starts_on_engage_and_stops_on_death()
	await _tc3_wind_tier2_bear_silent_on_load()
	await _tc4_dormant_bosses_never_start_music()

	_host.queue_free()
	await _frames(3)
	if SceneManager._zone_music != null:
		SceneManager._zone_music._boss_locks.clear()
		SceneManager._zone_music.stop()

	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _tc1_wind_tier1_initial_music_not_overridden_by_rhino() -> void:
	var tier1 := (load(TIER1_SCENE) as PackedScene).instantiate() as Node3D
	_host.add_child(tier1)
	await _frames(6)

	var rhino := _find_by_class(tier1, "WindRhino") as WindRhino
	_check(rhino != null, "TC1: tìm thấy WindRhino trong Map Gió tier 1")
	if rhino != null:
		var has_dormant_api := rhino.has_method(&"is_dormant")
		var dormant_ok := has_dormant_api and bool(rhino.call(&"is_dormant"))
		var no_target := not rhino.has_target()
		var silent := rhino.boss_music == null or not rhino.boss_music.is_playing_music()
		var zone_ok := SceneManager._zone_music == null or not SceneManager._zone_music.is_overridden_by_boss()
		_check(has_dormant_api and dormant_ok and no_target,
			"TC1: WindRhino mới vào map ở trạng thái dormant (has_api=%s, dormant=%s, target=%s)" % [str(has_dormant_api), str(dormant_ok), str(rhino.has_target())])
		_check(silent and zone_ok,
			"TC1: mới vào Map Gió Tê Giác KHÔNG bật nhạc boss đè nhạc nền (rhino_music=%s, zone_overridden=%s)" % [str(not silent), str(not zone_ok)])

	tier1.queue_free()
	await _frames(3)


func _tc2_rhino_music_starts_on_engage_and_stops_on_death() -> void:
	var tier1 := (load(TIER1_SCENE) as PackedScene).instantiate() as Node3D
	_host.add_child(tier1)
	await _frames(4)

	var rhino := _find_by_class(tier1, "WindRhino") as WindRhino
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = rhino.global_position + Vector3(0.0, 0.0, 20.0)
	_host.add_child(player)
	await _frames(2)

	if rhino != null:
		rhino.auto_introduction = false
		rhino.set_dormant(false)
		rhino.target = player
		await _frames(4)
		var playing_after_engage := rhino.boss_music != null and rhino.boss_music.is_playing_music()
		var zone_locked := SceneManager._zone_music != null and SceneManager._zone_music.is_overridden_by_boss()
		_check(playing_after_engage and zone_locked,
			"TC2: khi giao tranh với Player thật, Tê Giác bật nhạc boss đúng lúc (music=%s, lock=%s)" % [str(playing_after_engage), str(zone_locked)])

		rhino.health.take_damage(99999)
		await _frames(4)
		var stopped_after_death := rhino.boss_music == null or not rhino.boss_music.is_playing_music()
		var lock_released := SceneManager._zone_music == null or not SceneManager._zone_music.is_overridden_by_boss()
		_check(stopped_after_death and lock_released,
			"TC2: sau khi Tê Giác chết, nhạc boss tắt và trả nhạc nền Map Gió")

	if rhino != null:
		rhino.forget_target()
		rhino.set_dormant(true)
	player.queue_free()
	tier1.queue_free()
	await _frames(4)


func _tc3_wind_tier2_bear_silent_on_load() -> void:
	var tier2 := (load(TIER2_SCENE) as PackedScene).instantiate() as Node3D
	_host.add_child(tier2)
	await _frames(6)

	var bear := _find_by_class(tier2, "WindBear") as WindBear
	var silent := bear == null or bear.boss_music == null or not bear.boss_music.is_playing_music()
	var zone_ok := SceneManager._zone_music == null or not SceneManager._zone_music.is_overridden_by_boss()
	_check(bear != null and silent and zone_ok,
		"TC3: vào Map Gió tier 2 Gấu Gió KHÔNG tự phát nhạc boss đè nhạc nền")

	tier2.queue_free()
	await _frames(3)


func _tc4_dormant_bosses_never_start_music() -> void:
	for path: String in [ELEPHANT_SCENE, SABRETOOTH_SCENE, PYRALON_SCENE, ASHWING_SCENE]:
		var boss := (load(path) as PackedScene).instantiate() as Enemy
		_host.add_child(boss)
		boss.set_dormant(true)
		boss.target = null
		await _frames(4)
		var music_comp := boss.get_node_or_null(^"BossMusicComponent") as BossMusicComponent
		var silent := music_comp == null or not music_comp.is_playing_music()
		_check(silent, "TC4: boss dormant %s không tự phát nhạc nền" % boss.name)
		boss.queue_free()
		await _frames(2)


func _find_by_class(root: Node, target_script_class: String) -> Node:
	if root.get_script() != null and root.get_script().get_global_name() == target_script_class:
		return root
	for child: Node in root.get_children():
		var found := _find_by_class(child, target_script_class)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
