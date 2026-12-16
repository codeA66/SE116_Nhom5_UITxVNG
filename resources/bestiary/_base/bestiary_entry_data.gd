class_name BestiaryEntryData
extends Resource
## Một trang của Sổ Quái Vật. Thêm loài mới = thêm file .tres vào khu của nó, rồi điền cùng id vào
## EnemyData.bestiary_id của loài đó; không sửa code.

## Loại hiện ở dòng phụ và quyết định viền ô (boss viền son)
enum Category { NORMAL, LEADER, BEAST, BOSS }

const CATEGORY_NAMES: PackedStringArray = ["Quái thường", "Thủ lĩnh", "Linh thú", "Boss"]

## Khớp EnemyData.bestiary_id của loài này
@export var id: StringName
@export var display_name: String = ""
@export var category: Category = Category.NORMAL
@export_multiline var story: String = ""
## Một câu ngắn của Cáo, hiện cuối trang
@export_multiline var fox_note: String = ""
## Ảnh chụp sẵn từ model; trống thì ô vẽ chữ cái đầu
@export var portrait: Texture2D
## Scene của loài để script chụp ảnh dựng lại; chỉ là đường dẫn nên danh mục không nạp model
@export_file("*.tscn") var model_scene: String = ""
## Góc xoay quanh trục đứng khi chụp ảnh (độ, 0 = nhìn thẳng mặt trước +Z của model)
@export_range(-180.0, 180.0) var portrait_yaw: float = 30.0


func get_category_name() -> String:
	return CATEGORY_NAMES[category] if category < CATEGORY_NAMES.size() else ""
