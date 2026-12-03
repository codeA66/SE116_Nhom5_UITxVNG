class_name SnowmanKiteData
extends Resource
## Thông số giữ khoảng cách của người tuyết (quái ném xa): lùi khi cáo lại gần, tiến khi cáo ra xa,
## trượt ngang vòng quanh cáo khi đang ở khoảng ưa thích.

## Cáo gần hơn mức này (m) thì trượt lùi ra
@export_range(0.0, 30.0, 0.1) var min_distance: float = 4.5
## Cáo xa hơn mức này (m) thì trượt lại gần (nên nhỏ hơn attack_range để vẫn ném được)
@export_range(0.0, 30.0, 0.1) var max_distance: float = 7.0
## Tốc độ trượt ngang so với tốc độ tối đa (0 = không đi ngang)
@export_range(0.0, 1.0, 0.05) var strafe_factor: float = 0.55
## Đổi chiều trượt ngang sau một khoảng ngẫu nhiên trong [x, y] giây: khó đoán hướng né
@export var strafe_switch_time: Vector2 = Vector2(1.2, 2.4)

@export_group("Ledge")
## Dò sàn phía trước hướng trượt bao xa (m)
@export_range(0.1, 5.0, 0.05) var ledge_probe_ahead: float = 0.8
## Dò xuống sâu bao nhiêu (m); không chạm sàn = mép, không trượt tiếp
@export_range(0.1, 10.0, 0.1) var ledge_probe_depth: float = 1.5
@export_flags_3d_physics var ground_mask: int = 1
