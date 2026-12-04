class_name BellySlideData
extends Resource
## Thông số đòn "lấy đà -> trượt bụng -> đứng dậy" của state BellySlide. Quái khác muốn trượt húc chỉ cần .tres mới.

@export_group("Windup")
## Thời gian lấy đà (s) trước khi bắt đầu trượt
@export var windup_time: float = 0.7
## Bám hướng theo mục tiêu tới mốc này (s), sau đó khoá hướng để người chơi né. Bị kẹp trong [0, windup_time]
@export var track_time: float = 0.45

@export_group("Slide")
@export var slide_speed: float = 9.0
## Tổng quãng trượt tối đa (m), tính cả đoạn sau khi dội tường
@export var slide_max_distance: float = 6.0
## Lưới an toàn: thời gian trượt tối đa = slide_max_distance / slide_speed + giá trị này (s), phòng kẹt góc
@export var slide_timeout_extra: float = 0.3
## Tầm hộp sát thương (m, từ gốc quái về phía trước) trong lúc trượt
@export var hit_reach: float = 0.9

@export_group("Bounce")
## Số lần được dội tường; đụng tường khi đã dội đủ thì dừng trượt
@export var max_bounces: int = 1
## Nhân tốc độ sau mỗi lần dội (1 = giữ nguyên)
@export_range(0.0, 1.0) var bounce_speed_scale: float = 0.8

@export_group("Recover")
## Thời gian đứng dậy (s): cửa sổ phản công của người chơi
@export var recover_time: float = 0.9

@export_group("Safety")
## Dừng trượt khi phía trước hết sàn
@export var stop_at_ledge: bool = true

@export_group("Animation")
@export var windup_animation: StringName = &"Windup"
@export var slide_animation: StringName = &"Slide"
@export var recover_animation: StringName = &"Recover"
