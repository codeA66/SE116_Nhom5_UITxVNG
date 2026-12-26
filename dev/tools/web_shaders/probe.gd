extends Node
## Chạy trong bản web tạm của capture_web_shaders.mjs: từ menu vào lần lượt các khu ghi trên URL rồi báo mốc thời gian
## cho trang (window.foxyMark). Không nằm trong bản phát hành.
## ?zones=<khu>,<khu>  &resume=1 (hồ sơ "Tiếp tục" đang dở ở khu đầu danh sách, như người chơi quay lại)
## &wait=<giây chờ ở menu>  &stay=<giây ở lại mỗi khu>  &powers=1 (mở hết kỹ năng, vũ khí, bùa rồi nạp lại khu)

const MENU := "res://ui/menus/main/main_menu.tscn"
const POWER_FOLDERS: PackedStringArray = ["res://abilities/", "res://resources/combat/weapons/", "res://resources/player/items/charms/"]


func _ready() -> void:
	# Hoãn: SaveManager nạp sau node này, nhưng phải xong trước khi menu đọc hồ sơ
	if _param("resume") == "1":
		_write_resume_profile.call_deferred()
	_run()


func _run() -> void:
	var tree := get_tree()
	while tree.current_scene == null or tree.current_scene.scene_file_path != MENU:
		await tree.process_frame
	await tree.process_frame
	# Không chiếu lại phim mở đầu của Hub và không bị đẩy về khu hướng dẫn
	GameState.set_flag(&"hub.intro_seen")
	GameState.set_flag(&"tutorial.done")
	_mark("menu")
	await tree.create_timer(float(_param("wait"))).timeout
	for zone_path: String in _param("zones").split(",", false):
		await _enter(zone_path, "")
		if _param("powers") == "1":
			_unlock_everything()
			await tree.create_timer(1.0).timeout
			await _enter(zone_path, "+")
	_mark("end")


func _write_resume_profile() -> void:
	var progress := PlayerProgress.new()
	progress.checkpoint_zone = _param("zones").get_slice(",", 0)
	GameState.replace_progress(progress)
	SaveManager.select_slot(1)
	SaveManager.save_game()


func _enter(zone_path: String, suffix: String) -> void:
	_mark("go " + zone_path + suffix)
	SceneManager.change_zone(zone_path)
	await SceneManager.zone_changed
	_mark("done " + zone_path + suffix)
	await get_tree().create_timer(float(_param("stay"))).timeout
	_mark("stay " + zone_path + suffix)


func _unlock_everything() -> void:
	for folder: String in POWER_FOLDERS:
		_unlock_folder(folder)


func _unlock_folder(folder: String) -> void:
	for entry: String in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_unlock_folder(folder + entry)
		elif entry.ends_with(".tres"):
			var resource := load(folder + entry)
			if resource is AbilityData:
				GameState.unlock_ability(resource as AbilityData)
			elif resource is WeaponData:
				GameState.add_weapon(resource as WeaponData)
			elif resource is CharmData:
				GameState.add_charm(resource as CharmData)


func _mark(text: String) -> void:
	JavaScriptBridge.eval("window.foxyMark(%s)" % JSON.stringify(text), true)


func _param(key: String) -> String:
	return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''" % key, true))
