class_name StoryLayerData
extends Resource
## Giữ đường dẫn để chỉ tải tranh đang xem và tranh kế tiếp.

@export_file("*.webp") var texture_path: String
## Tọa độ và kích thước theo tỷ lệ khung tranh, có thể tràn ra ngoài.
@export var bounds: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
@export_range(-180.0, 180.0, 0.5) var rotation_degrees: float = 0.0
@export_range(0.0, 1.0, 0.01) var opacity: float = 1.0
@export var start_offset: Vector2 = Vector2.ZERO
@export_range(0.0, 0.05, 0.001) var bob: float = 0.0
