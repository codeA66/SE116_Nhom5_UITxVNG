class_name WebPackLayout
extends Resource
## Cách chia dữ liệu bản web thành gói chung (tải trước menu) và gói từng khu (tải khi cần).
## split_web_packs.gd đọc file này; thêm khu mới chỉ cần thêm dòng vào zone_folders và prefetch_order.

## Khu -> các thư mục scene của khu. Scene nằm trong thư mục nào thì khu đó phải tải xong mới vào được
@export var zone_folders: Dictionary[StringName, PackedStringArray] = {}
## Khu nặng chia thành nhiều chặng: khu -> scene đầu mỗi chặng, theo thứ tự chơi. Mỗi chặng một gói (wind_1, wind_2...)
## chỉ gồm thứ chặng trước chưa có, nên vào chặng đầu không phải chờ sân boss cuối. Phần của khu không chặng nào dùng
## nằm ở gói mang tên khu. Khu không có dòng ở đây thì một gói như cũ
@export var zone_stages: Dictionary[StringName, PackedStringArray] = {}
## Scene nằm ngoài mọi khu nhưng dùng đồ của khu (chế độ chơi mạng mở từ menu). Tool tự tính nó cần những gói nào; nơi mở
## scene phải chờ WebPackLoader.ensure_for trước
@export var outside_scenes: PackedStringArray = []
## Thứ tự tải ngầm sau khi vào menu: tải xong khu trước mới tải khu sau (khu chia chặng thì lần lượt từng chặng)
@export var prefetch_order: Array[StringName] = []
## Gốc phụ thuộc thêm cho gói chung, ngoài scene chính, autoload và mọi script (tự gom)
@export var core_roots: PackedStringArray = []
## File chỉ nhắc đường dẫn để so tên, không nạp: đường dẫn trong đó không tính là "đang dùng"
@export var name_only_files: PackedStringArray = []
## Thư mục không xét (không xuất ra bản web). .claude chứa bản sao cũ của dự án: quét vào thì asset của các khu bị kéo
## nhầm sang gói chung (25/12/2026: core.pck 219,8 MB thay vì 84,9 MB)
@export var skip_folders: PackedStringArray = ["res://tests/", "res://.godot/", "res://output/", "res://.claude/"]
@export var core_pack_file: String = "core.pck"
## Gói Godot xuất ra (preset Web + Web Extra Pack), tool gom lại rồi chia
@export var source_packs: PackedStringArray = ["index.pck", "extra.pck"]
## itch.io giới hạn mỗi file 200 MB; chừa khoảng trống
@export var max_pack_mb: float = 190.0


## Khu chứa scene này, rỗng nếu thuộc gói chung
func zone_of(path: String) -> StringName:
	for zone: StringName in zone_folders:
		for folder: String in zone_folders[zone]:
			if path.begins_with(folder):
				return zone
	return &""


func stage_pack(zone: StringName, index: int) -> StringName:
	return StringName("%s_%d" % [zone, index + 1])


## Các gói của một khu theo thứ tự tải: từng chặng, rồi phần còn lại của khu
func packs_of(zone: StringName) -> Array[StringName]:
	var packs: Array[StringName] = []
	for i: int in zone_stages.get(zone, PackedStringArray()).size():
		packs.append(stage_pack(zone, i))
	packs.append(zone)
	return packs


## Khu sở hữu gói này, rỗng nếu là gói chung
func zone_of_pack(pack: StringName) -> StringName:
	for zone: StringName in zone_folders:
		if packs_of(zone).has(pack):
			return zone
	return &""


func is_stage_entry(path: String) -> bool:
	for zone: StringName in zone_stages:
		if zone_stages[zone].has(path):
			return true
	return false
