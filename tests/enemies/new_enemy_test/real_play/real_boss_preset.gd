class_name RealBossPreset
extends RefCounted
## Cấu hình một boss ở level chính để dịch chuyển vào từ sân thử new_enemy_test
## kèm đúng trang bị theo tiến độ tại vị trí đó (hoặc chế độ đủ đồ).

var id: StringName = &""
var title: String = ""
var subtitle: String = ""
var zone_group: String = ""
var zone_path: String = ""
var spawn_id: StringName = &""
## Nếu khác rỗng, warp tới đúng marker trước phòng boss sau khi zone_ready thay vì đứng ở cửa tầng.
var anchor_node_path: String = ""
var fallback_anchor_path: String = ""
var anchor_offset: Vector3 = Vector3.ZERO
var fallback_offset: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3(0.0, 0.0, -1.0)

## Đường dẫn .tres cho bộ trang bị đúng tiến độ tại thời điểm gặp boss này.
var weapons: Array[String] = []
## { "res://abilities/.../ability.tres": target_level } (99 = nâng tối đa)
var abilities: Dictionary = {}
var charms: Array[String] = []
var set_flags: Array[StringName] = []
var clear_flags: Array[StringName] = []
var boss_hint_path: String = ""
