class_name WindBeastData
extends WildEnemyData
## Cấu hình chung cho các Mini-Boss thú nguyên tố Gió — mọi thông số cân bằng chỉnh trực tiếp trong .tres.

@export_group("Nhịp độ & Cường hóa")
## Ngưỡng tỷ lệ máu kích hoạt cường hóa nhẹ (<50% HP tăng nhẹ tốc độ ra chiêu, không cần đổi phase phức tạp).
@export_range(0.0, 0.9, 0.05) var enrage_hp_ratio: float = 0.5
@export_range(1.0, 1.6, 0.02) var enrage_pace_scale: float = 1.14
@export_range(0.5, 1.0, 0.02) var enrage_cooldown_scale: float = 0.86
## Thời gian đứng thở/xoay mặt tối thiểu giữa 2 chiêu để người chơi kịp đọc đòn.
@export_range(0.1, 4.0, 0.05) var post_skill_pause: float = 0.55
## Thời gian nghỉ đi bộ giữa các đòn (dùng cho nhịp boss húc định kỳ).
@export_range(0.2, 6.0, 0.1) var rest_walk_duration: float = 2.0
## Thời gian giữ xác có collision sau khi chạy hết animation Dead (giây).
@export_range(0.0, 10.0, 0.1) var corpse_solid_duration: float = 3.0
## Thời gian xác mờ dần và tan thành tia sáng bay lên trời (giây).
@export_range(0.2, 5.0, 0.1) var corpse_dissolve_duration: float = 1.6

@export_group("Hiển thị cảnh báo gió")
@export var telegraph_color: Color = Color(0.14, 0.92, 0.88, 1.0)
@export var telegraph_accent_color: Color = Color(0.88, 1.0, 0.98, 1.0)
