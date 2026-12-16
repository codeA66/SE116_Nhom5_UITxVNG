extends Node
## Unit test cho BossTitleData, BossTitleOverlay (WIND/FIRE/ICE) và kích hoạt từ CameraCutscene / 9 scene boss.
## Chạy headless:
##   godot --headless --path . res://tests/ui/area_title/boss_title/test_boss_title.tscn

const EXPECTED_SPECS: Array[Dictionary] = [
	{
		"res": "res://resources/ui/intro/boss_titles/wind/zephyhorn.tres",
		"scene": "res://entities/bosses/beasts/rhino.tscn",
		"title": "Zephyhorn - The Storm Charger",
		"element": BossTitleData.Element.WIND,
		"intro_node": "Introduction",
		"no_title_nodes": ["DeathFraming"],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/wind/fujinclaw.tres",
		"scene": "res://entities/bosses/beasts/bear.tscn",
		"title": "Fujinclaw - The Howling Warden",
		"element": BossTitleData.Element.WIND,
		"intro_node": "Introduction",
		"no_title_nodes": ["DeathFraming"],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/wind/kongra.tres",
		"scene": "res://entities/enemies/wildlife/monkey_chieftain/monkey_chieftain.tscn",
		"title": "Kongra - The Jungle Tyrant",
		"element": BossTitleData.Element.WIND,
		"intro_node": "",
		"no_title_nodes": [],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/wind/azure_tempest.tres",
		"scene": "res://entities/bosses/dragons/ashwing_drake.tscn",
		"title": "Azure Tempest - The Celestial Gale",
		"element": BossTitleData.Element.WIND,
		"intro_node": "",
		"no_title_nodes": [],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/fire/ignisfang.tres",
		"scene": "res://entities/bosses/fire/fire_sabretooth.tscn",
		"title": "Ignisfang - The Ember Beast",
		"element": BossTitleData.Element.FIRE,
		"intro_node": "",
		"no_title_nodes": ["DeathFraming", "Transformation"],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/fire/magmatusk.tres",
		"scene": "res://entities/bosses/fire/war_elephant.tscn",
		"title": "Magmatusk - The Molten Colossi",
		"element": BossTitleData.Element.FIRE,
		"intro_node": "Introduction",
		"no_title_nodes": ["DeathFraming", "Transformation"],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/fire/pyralon.tres",
		"scene": "res://entities/bosses/fire/pyralon.tscn",
		"title": "Pyralon - The Sky Burner",
		"element": BossTitleData.Element.FIRE,
		"intro_node": "",
		"no_title_nodes": ["DeathFraming", "Transformation"],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/ice/glacieron.tres",
		"scene": "res://entities/bosses/ice/ice_usurper/ice_usurper.tscn",
		"title": "Glacieron - The Frozen Drake",
		"element": BossTitleData.Element.ICE,
		"intro_node": "",
		"no_title_nodes": [],
	},
	{
		"res": "res://resources/ui/intro/boss_titles/ice/bjornfrost.tres",
		"scene": "res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn",
		"title": "Bjornfrost - The Glacial Jarl",
		"element": BossTitleData.Element.ICE,
		"intro_node": "",
		"no_title_nodes": [],
	},
]

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_tc1_resources()
	await _tc2_boss_scenes()
	await _tc3_overlay_lifecycle_elements()
	await _tc4_rapid_replace_and_dismiss()
	await _tc5_camera_cutscene_trigger()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _tc1_resources() -> void:
	for spec: Dictionary in EXPECTED_SPECS:
		var path := String(spec["res"])
		var res := load(path) as BossTitleData
		_check(res != null, "TC1: nạp được %s" % path)
		if res == null:
			continue
		_check(res.get_full_title() == String(spec["title"]), "TC1: đúng tiêu đề '%s' (nhận '%s')" % [spec["title"], res.get_full_title()])
		_check(res.element == int(spec["element"]), "TC1: đúng nguyên tố cho %s" % res.boss_name)
		var palette := res.get_palette()
		_check(palette.has(&"text") and palette.has(&"accent") and palette.has(&"core") and palette.has(&"ash"), "TC1: palette đủ 4 màu cho %s" % res.boss_name)


func _tc2_boss_scenes() -> void:
	for spec: Dictionary in EXPECTED_SPECS:
		var scene_path := String(spec["scene"])
		var packed := load(scene_path) as PackedScene
		_check(packed != null, "TC2: nạp được %s" % scene_path)
		if packed == null:
			continue
		var boss := packed.instantiate()
		add_child(boss)
		await _frames(1)
		var title_data := boss.get(&"boss_title") as BossTitleData
		_check(title_data != null, "TC2: %s có boss_title" % boss.name)
		if title_data != null:
			_check(title_data.get_full_title() == String(spec["title"]), "TC2: %s đúng title '%s'" % [boss.name, title_data.get_full_title()])
			_check(title_data.element == int(spec["element"]), "TC2: %s đúng element %d" % [boss.name, title_data.element])

		var intro_name := String(spec["intro_node"])
		if not intro_name.is_empty():
			var intro_cut := boss.get_node_or_null(intro_name) as CameraCutscene
			_check(intro_cut != null and intro_cut.show_focus_boss_title, "TC2: %s/%s bật show_focus_boss_title" % [boss.name, intro_name])

		for blocked_name: String in spec["no_title_nodes"]:
			var blocked_cut := boss.get_node_or_null(blocked_name) as CameraCutscene
			if blocked_cut != null:
				_check(not blocked_cut.show_focus_boss_title and blocked_cut.boss_title == null, "TC2: %s/%s không tự bật title" % [boss.name, blocked_name])

		boss.queue_free()
		await _frames(1)


func _tc3_overlay_lifecycle_elements() -> void:
	for spec: Dictionary in [
		EXPECTED_SPECS[3], # Azure Tempest (WIND)
		EXPECTED_SPECS[6], # Pyralon (FIRE)
		EXPECTED_SPECS[8], # Bjornfrost (ICE)
	]:
		var base_res := load(String(spec["res"])) as BossTitleData
		var data := base_res.duplicate() as BossTitleData
		data.start_delay = 0.0
		data.reveal_duration = 0.16
		data.hold_duration = 0.16
		data.dissolve_duration = 0.16

		var started_titles: Array[String] = []
		var finished_titles: Array[String] = []
		var overlay := BossTitleOverlay.present(self, data)
		_check(overlay != null, "TC3: present() tạo/trả BossTitleOverlay cho %s" % data.boss_name)
		if overlay == null:
			continue
		var on_started := func(d: BossTitleData) -> void: started_titles.append(d.get_full_title())
		var on_finished := func(d: BossTitleData) -> void: finished_titles.append(d.get_full_title())
		overlay.title_started.connect(on_started)
		overlay.title_finished.connect(on_finished)

		# Kích hoạt lại để bắt tín hiệu từ đầu và kiểm tra toàn bộ vòng đời.
		overlay.show_title(data)
		var mat := overlay.get_shader_material()
		_check(started_titles.size() == 1, "TC3: phát title_started cho %s" % data.boss_name)
		_check(int(mat.get_shader_parameter(&"element_kind")) == int(data.element), "TC3: uniform element_kind=%d cho %s" % [int(data.element), data.boss_name])

		# Giữa pha hold: reveal phải đạt 1.0, dissolve vẫn 0.0.
		await _wait(0.24)
		var hold_reveal := float(mat.get_shader_parameter(&"reveal"))
		var hold_dissolve := float(mat.get_shader_parameter(&"dissolve"))
		_check(hold_reveal >= 0.98 and hold_dissolve <= 0.05, "TC3: %s giữ tên (reveal=%.2f, dissolve=%.2f)" % [data.boss_name, hold_reveal, hold_dissolve])

		# Chờ chạy hết dissolve (tổng 0.48s -> sau 0.24s chờ thêm 0.36s = 0.60s).
		await _wait(0.36)
		var end_dissolve := float(mat.get_shader_parameter(&"dissolve"))
		var root := overlay.get_node("Root") as Control
		_check(finished_titles.size() == 1 and finished_titles[0] == data.get_full_title(), "TC3: phát title_finished đúng tên %s" % data.get_full_title())
		_check(end_dissolve >= 0.98, "TC3: %s tan hết (dissolve=%.2f)" % [data.boss_name, end_dissolve])
		_check(not root.visible and not overlay.is_processing(), "TC3: %s ẩn sạch và tắt _process sau khi xong" % data.boss_name)

		overlay.title_started.disconnect(on_started)
		overlay.title_finished.disconnect(on_finished)


func _tc4_rapid_replace_and_dismiss() -> void:
	var a := (load(String(EXPECTED_SPECS[0]["res"])) as BossTitleData).duplicate() as BossTitleData
	var b := (load(String(EXPECTED_SPECS[4]["res"])) as BossTitleData).duplicate() as BossTitleData
	a.start_delay = 0.0
	b.start_delay = 0.0

	var overlay_a := BossTitleOverlay.present(self, a)
	var overlay_b := BossTitleOverlay.present(self, b)
	_check(overlay_a == overlay_b, "TC4: present() tái sử dụng cùng BossTitleOverlay singleton")
	_check(overlay_b.get_current_data() == b, "TC4: present(B) thay thế ngay A")
	_check(overlay_b.is_showing(), "TC4: overlay đang chạy cho B")

	BossTitleOverlay.dismiss_active(self)
	await _frames(1)
	var root := overlay_b.get_node("Root") as Control
	_check(not overlay_b.is_showing() and not root.visible and not overlay_b.is_processing(), "TC4: dismiss_active() dọn sạch ngay")


func _tc5_camera_cutscene_trigger() -> void:
	var rhino_packed := load(String(EXPECTED_SPECS[0]["scene"])) as PackedScene
	var rhino := rhino_packed.instantiate()
	add_child(rhino)
	await _frames(1)

	# 1. Cutscene không bật cờ (giống DeathFraming): không bật BossTitleOverlay.
	var death_cut := rhino.get_node("DeathFraming") as CameraCutscene
	BossTitleOverlay.dismiss_active(self)
	death_cut.notify_shot_reached()
	await _frames(1)
	var overlay := get_tree().root.get_node_or_null(NodePath(BossTitleOverlay.NODE_NAME)) as BossTitleOverlay
	_check(overlay == null or not overlay.is_showing(), "TC5: DeathFraming không kích hoạt BossTitleOverlay")

	# 2. Cutscene Introduction bật show_focus_boss_title: phải bật đúng Zephyhorn.
	var intro_cut := rhino.get_node("Introduction") as CameraCutscene
	intro_cut.notify_shot_reached()
	await _frames(1)
	overlay = get_tree().root.get_node_or_null(NodePath(BossTitleOverlay.NODE_NAME)) as BossTitleOverlay
	_check(overlay != null and overlay.is_showing(), "TC5: Introduction.notify_shot_reached() bật BossTitleOverlay")
	if overlay != null and overlay.get_current_data() != null:
		_check(overlay.get_current_data().get_full_title() == "Zephyhorn - The Storm Charger", "TC5: hiện đúng Zephyhorn - The Storm Charger")

	BossTitleOverlay.dismiss_active(self)
	rhino.queue_free()
	await _frames(1)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)
