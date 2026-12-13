class_name StoryPageData
extends Resource
## Chỉ lưu đường dẫn để menu không giữ texture của cả bộ truyện.

@export_file("*.webp") var artwork: String
@export_multiline var caption: String

@export_group("Chuyển động")
@export_range(1.0, 1.5, 0.005) var start_zoom: float = 1.0
@export_range(1.0, 1.5, 0.005) var zoom: float = 1.0
## Vị trí khung nhìn trong phần tranh dư, từ góc trên trái đến góc dưới phải.
@export var start_anchor: Vector2 = Vector2(0.5, 0.5)
@export var end_anchor: Vector2 = Vector2(0.5, 0.5)
@export_group("Ánh sáng")
@export var light_position: Vector2 = Vector2(0.5, 0.5)
@export var light_color: Color = Color.TRANSPARENT
@export_range(0.05, 1.0) var light_diameter: float = 0.3
@export_group("Lớp chuyển động")
@export_file("*.webp") var boat: String
@export_range(0.0, 12.0, 0.5) var boat_bob: float = 0.0
