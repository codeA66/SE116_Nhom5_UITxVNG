class_name ZoneRedirect
extends Resource
## Một scene cũ đã bị tách / đổi chỗ: checkpoint lưu ở from_scene với id nằm trong spawn_ids thì nay ở to_scene.
## Giữ cho save cũ (trước khi tách map theo tier) vẫn vào đúng chỗ. Ghi trong ZoneData.legacy_redirects của khu.

## Đường dẫn scene cũ (file có thể đã xoá nên không dùng chọn file)
@export var from_scene: String = ""
## Scene mới chứa các điểm bên dưới
@export_file("*.tscn") var to_scene: String = ""
## Id điểm xuất hiện / checkpoint nay nằm ở to_scene. Để trống = mọi id không khớp mục nào khác
@export var spawn_ids: PackedStringArray = PackedStringArray()  # Không dùng []: bản export release làm mất giá trị đã lưu
