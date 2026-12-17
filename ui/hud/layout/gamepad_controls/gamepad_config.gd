class_name GamepadConfig
extends Resource
## Cấu hình thông số tay cầm (vùng chết, ngưỡng đổi chế độ, ngắm kỹ năng, rung tay cầm).
## Tách thành Resource để chỉnh trực tiếp trên Inspector không cần sửa code.

@export_group("Vùng chết & Chuyển chế độ")
## Vùng chết của cần điều khiển (ngắm / lọc nhiễu)
@export_range(0.0, 0.5, 0.01) var stick_deadzone: float = 0.20
## Độ lệch tối thiểu của cần để coi là đang chỉ hướng ngắm chủ động
@export_range(0.05, 0.9, 0.01) var aim_deadzone: float = 0.22
## Độ lệch tối thiểu của cần để tự chuyển sang chế độ tay cầm (tránh trôi cần nhẹ)
@export_range(0.1, 0.9, 0.01) var mode_switch_deadzone: float = 0.35
## Ngưỡng bấm trigger (LT/RT) để ghi nhận nhấn
@export_range(0.05, 0.9, 0.01) var trigger_deadzone: float = 0.30
## Quãng di chuột thật tối thiểu (px) để thoát chế độ tay cầm (tránh rung bàn nhẹ)
@export_range(1.0, 50.0, 0.5) var mouse_return_motion: float = 6.0

@export_group("Ngắm")
## Tầm ngắm mặc định (m) khi kỹ năng không quy định tầm riêng
@export_range(1.0, 40.0, 0.5) var default_aim_range: float = 10.0
## Tỉ lệ tầm dùng cho chiêu chọn điểm khi không đẩy cần
@export_range(0.0, 1.0, 0.01) var tap_distance_ratio: float = 0.60
## Thời gian giữ hướng ngắm sau khi thả nút (s) để state kịp đọc
@export_range(0.0, 2.0, 0.01) var aim_latch_time: float = 0.30
## Nút tay cầm dùng để huỷ khi đang giữ ngắm kỹ năng
@export var cancel_button: JoyButton = JOY_BUTTON_B

@export_group("Rung tay cầm")
## Ngưỡng trauma tối thiểu từ cutscene mới kích hoạt rung tay cầm
@export_range(0.0, 0.5, 0.01) var rumble_min_trauma: float = 0.08
## Độ mạnh rung khi Player bị trúng đòn
@export_range(0.0, 1.0, 0.05) var hurt_rumble_trauma: float = 0.55
## Hệ số mô-tơ rung nhẹ (tần số cao)
@export_range(0.0, 1.0, 0.05) var rumble_weak_scale: float = 0.70
## Hệ số mô-tơ rung mạnh (tần số thấp)
@export_range(0.0, 1.0, 0.05) var rumble_strong_scale: float = 1.00
## Thời gian rung tối thiểu / tối đa (giây)
@export_range(0.02, 1.0, 0.01) var rumble_min_duration: float = 0.08
@export_range(0.05, 2.0, 0.01) var rumble_max_duration: float = 0.35
