class_name UpgradeCatalog
extends RefCounted
## Đọc tên resource gốc để phép tra vẫn hoạt động khi Godot remap file ở bản release.

const DIRECTORY: String = "res://resources/player/currency/upgrades/"


static func load_all() -> Array[UpgradeData]:
	var upgrades: Array[UpgradeData] = []
	var seen: Dictionary[StringName, bool] = {}
	var files: PackedStringArray = ResourceLoader.list_directory(DIRECTORY)
	files.sort()
	for filename: String in files:
		if not filename.ends_with(".tres"):
			continue
		var data: UpgradeData = load(DIRECTORY.path_join(filename)) as UpgradeData
		if data == null or not data.is_valid():
			push_warning("Bỏ cấu hình nâng cấp không hợp lệ: %s" % filename)
			continue
		if seen.has(data.id):
			push_warning("Trùng id nâng cấp: %s" % data.id)
			continue
		seen[data.id] = true
		upgrades.append(data)
	upgrades.sort_custom(_before)
	return upgrades


static func _before(a: UpgradeData, b: UpgradeData) -> bool:
	if a.display_order == b.display_order:
		return String(a.id) < String(b.id)
	return a.display_order < b.display_order
