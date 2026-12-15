class_name StoryFrameData
extends Resource

@export var layers: Array[StoryLayerData] = []

@export_group("Khung nhìn")
## Giá trị 0 dùng thời lượng chuyển động của cả bộ truyện.
@export_range(0.0, 20.0, 0.05) var motion_duration: float = 0.0
@export_range(1.0, 1.5, 0.005) var start_zoom: float = 1.0
@export_range(1.0, 1.5, 0.005) var zoom: float = 1.0
@export var start_anchor: Vector2 = Vector2(0.5, 0.5)
@export var end_anchor: Vector2 = Vector2(0.5, 0.5)
@export var shade_at_end: Color = Color.WHITE

@export_group("Ánh sáng")
@export var light_position: Vector2 = Vector2(0.5, 0.5)
@export var light_color: Color = Color.TRANSPARENT
@export_range(0.05, 1.0, 0.01) var light_diameter: float = 0.3
@export_range(0.0, 1.0, 0.01) var light_start: float = 1.0
@export_range(0.0, 1.0, 0.01) var light_end: float = 1.0
