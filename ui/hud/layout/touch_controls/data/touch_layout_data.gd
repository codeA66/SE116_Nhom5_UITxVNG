class_name TouchLayoutData
extends Resource
## Bố cục và thông số của lớp điều khiển cảm ứng. Mọi vị trí tính ở độ phân giải gốc (1280x720, co giãn canvas_items).

@export var buttons: Array[TouchButtonData] = []

@export_group("Cần điều khiển")
## Vùng chạm nhận cần điều khiển: phần trái màn hình theo tỉ lệ bề ngang
@export_range(0.1, 0.7, 0.01) var joystick_area_width: float = 0.45
## Vùng chạm bỏ phần trên cùng (thanh máu, tên khu) theo tỉ lệ bề cao
@export_range(0.0, 0.6, 0.01) var joystick_area_top: float = 0.25
## Chỗ nghỉ của cần khi không chạm (neo + lệch như nút)
@export var joystick_anchor: Vector2 = Vector2(0, 1)
@export var joystick_offset: Vector2 = Vector2(170, -150)
## Kéo xa bấy nhiêu px là lực tối đa
@export_range(20.0, 300.0, 1.0) var joystick_radius: float = 90.0
@export_range(8.0, 120.0, 1.0) var knob_radius: float = 36.0

@export_group("Ngắm")
## Kéo nút kỹ năng xa bấy nhiêu px là đủ tầm
@export_range(20.0, 400.0, 1.0) var aim_drag_radius: float = 120.0
## Kéo dưới tỉ lệ này coi như chạm nhanh (tự chọn mục tiêu / trước mặt)
@export_range(0.0, 0.9, 0.01) var aim_deadzone: float = 0.18
## Chạm nhanh: điểm đích cách cáo bấy nhiêu phần tầm
@export_range(0.0, 1.0, 0.01) var tap_distance_ratio: float = 0.6
## Giữ điểm ngắm thêm bấy nhiêu giây sau khi thả để state kịp đọc
@export_range(0.0, 2.0, 0.01) var aim_latch_time: float = 0.3
@export var cancel_anchor: Vector2 = Vector2(1, 0)
@export var cancel_offset: Vector2 = Vector2(-150, 110)
@export_range(16.0, 160.0, 1.0) var cancel_radius: float = 50.0

@export_group("Nhịp bấm")
## Nút chạm nhanh giữ action bấy nhiêu physics frame rồi nhả (đủ để state đọc just_pressed)
@export_range(1, 10, 1) var pulse_frames: int = 2
## Nút hai bước (chiêu cuối): bấm xác nhận cách lần bấm đầu ít nhất bấy nhiêu physics frame, kẻo chạm nhanh tới trước
## khi chiêu kịp bắt đầu
@export_range(1, 30, 1) var two_step_min_frames: int = 4

@export_group("Hình")
@export_range(0.05, 1.0, 0.01) var opacity: float = 0.6
@export var fill_color: Color = Color(0.08, 0.1, 0.13, 0.55)
@export var ring_color: Color = Color(0.94, 0.93, 0.89, 0.8)
@export var accent_color: Color = Color(0.94, 0.6, 0.25, 1.0)
@export var cancel_color: Color = Color(0.86, 0.38, 0.34, 1.0)

@export_subgroup("Khung ảnh")
## Khung chung của nút; trống thì vẽ hình tròn bằng màu ở trên. Nút có frame riêng (TouchButtonData.frame) thì dùng
## khung riêng
@export var button_frame: Texture2D
@export var joystick_base_frame: Texture2D
@export var joystick_knob_frame: Texture2D
## Ô Huỷ (ảnh đã có dấu X)
@export var cancel_frame: Texture2D
## Khung ảnh vẽ to hơn vòng bấm bấy nhiêu lần: ô vẽ chừa lề cho họa tiết tràn ra ngoài (tai, đuôi, cánh). Vùng bấm
## không đổi
@export_range(1.0, 2.0, 0.01) var frame_scale: float = 1.25
## Lúc giữ nút: khung và biểu tượng thu nhỏ còn bấy nhiêu và sáng lên theo màu này (giá trị > 1 là sáng hơn)
@export_range(0.5, 1.0, 0.01) var held_scale: float = 0.93
@export var held_tint: Color = Color(1.25, 1.2, 1.1, 1.0)
## Độ trong của cần điều khiển lúc không chạm
@export_range(0.0, 1.0, 0.01) var joystick_idle_alpha: float = 0.6

@export_group("Chạm giả thành chuột")
## Godot đổi chạm thành chuột trái giả để menu bấm được; các action này bị gỡ phím chuột lúc chơi cảm ứng,
## kẻo chạm cần điều khiển cũng thành đánh
@export var blocked_mouse_actions: Array[StringName] = [&"attack", &"aim", &"charm_ultimate_confirm"]
## Chuột thật chỉ đưa về chế độ máy tính khi đã qua bấy nhiêu giây từ lần chạm cuối: trình duyệt điện thoại có thể
## tự phát thêm sự kiện chuột ngay sau mỗi cú chạm
@export_range(0.0, 5.0, 0.05) var mouse_return_delay: float = 1.0


## Nút bấm action này (null nếu bố cục không có). Gợi ý hướng dẫn dùng để vẽ đúng nút người chơi thấy trên màn
func find_button(action: StringName) -> TouchButtonData:
	for button: TouchButtonData in buttons:
		if button != null and button.action == action:
			return button
	return null
