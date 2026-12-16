class_name BestiaryCatalog
extends Resource
## Danh mục Sổ Quái Vật: các khu theo thứ tự hiện. GameState tra loài theo id khi quái chết.

@export var regions: Array[BestiaryRegion] = []
## Dòng tiêu đề banner khi hạ một loài lần đầu
@export var discovery_header: String = "SỔ QUÁI VẬT · TRANG MỚI"

## Tra theo id mỗi lần quái chết: dựng một lần thay vì duyệt mọi khu
var _by_id: Dictionary[StringName, BestiaryEntryData] = {}


func get_entry(id: StringName) -> BestiaryEntryData:
	if _by_id.is_empty():
		_build_index()
	var entry: BestiaryEntryData = _by_id.get(id)
	# Danh mục bị thêm khu lúc chạy (test, nội dung tải sau): dựng lại chỉ mục rồi tra lần nữa
	if entry == null:
		_build_index()
		entry = _by_id.get(id)
	return entry


func _build_index() -> void:
	_by_id.clear()
	for region: BestiaryRegion in regions:
		if region == null:
			continue
		for entry: BestiaryEntryData in region.entries:
			if entry and not entry.id.is_empty():
				_by_id[entry.id] = entry
