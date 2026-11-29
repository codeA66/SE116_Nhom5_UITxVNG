class_name GateVeilStyle
extends Resource
## Kiểu hình màn năng lượng ở cổng hub cho một khu (gán vào ZoneData.gate_style).
## Thêm khu mới = thêm một .tres, không sửa shader hay script.

enum Motif { WIND, FIRE, ICE, THUNDER, PLAIN }

@export var motif: Motif = Motif.PLAIN
@export_group("Màu")
## Màu sâu ở tâm màn
@export var deep_color: Color = Color(0.07, 0.17, 0.23)
@export var veil_color: Color = Color(0.25, 0.59, 0.66)
@export var rim_color: Color = Color(0.62, 0.91, 0.96)
@export var highlight_color: Color = Color(0.85, 0.99, 1.0)
@export_group("Chuyển động")
@export_range(0.0, 2.0, 0.01) var drift_speed: float = 0.25
@export_range(0.0, 1.5, 0.01) var motif_strength: float = 1.0
@export_range(0.0, 1.0, 0.01) var glow_strength: float = 0.30
@export_group("Ánh sáng")
@export var light_color: Color = Color(0.53, 0.84, 0.96)
@export_range(0.0, 4.0, 0.01) var light_energy: float = 0.7
## Độ sáng vũng sáng dưới sàn
@export_range(0.0, 2.0, 0.01) var floor_glow: float = 0.45
