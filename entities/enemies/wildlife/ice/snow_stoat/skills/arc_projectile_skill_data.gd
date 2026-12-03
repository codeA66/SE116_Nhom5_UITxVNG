class_name ArcProjectileSkillData
extends ProjectileSkillData
## Đạn bay theo đường cong Bézier bậc 2 tới chỗ mục tiêu đứng lúc thả đòn (chốt luôn), tới nơi thì tan.

## Tốc độ bay (m/s) dọc theo đường cong, không phụ thuộc tốc độ chạy của mục tiêu
@export var wave_speed: float = 10.0
## Độ phồng của cung so với quãng bay (0 = bay thẳng, 0.25 = lệch 1/4 quãng ở giữa đường)
@export var arc_bulge: float = 0.25
## Phía phồng nhìn theo hướng bay: 1 = bên phải (kiếm vung từ phải sang trái), -1 = bên trái
@export_range(-1.0, 1.0) var arc_side: float = 1.0
## Độ cao điểm đích so với chân mục tiêu (m)
@export var aim_height: float = 0.95
