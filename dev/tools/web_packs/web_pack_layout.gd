class_name WebPackLayout
extends Resource
## Cách chia dữ liệu bản web thành gói chung (tải trước menu) và gói từng khu (tải khi cần).
## split_web_packs.gd đọc file này; thêm khu mới chỉ cần thêm dòng vào zone_folders và prefetch_order.

## Khu -> các thư mục scene của khu. Scene nằm trong thư mục nào thì khu đó phải tải xong mới vào được
@export var zone_folders: Dictionary[StringName, PackedStringArray] = {}
## Thứ tự tải ngầm sau khi vào menu: tải xong khu trước mới tải khu sau
@export var prefetch_order: Array[StringName] = []
## Gốc phụ thuộc thêm cho gói chung, ngoài scene chính, autoload và mọi script (tự gom)
@export var core_roots: PackedStringArray = []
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
