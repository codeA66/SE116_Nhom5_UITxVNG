class_name DialogueStyle
extends Resource
## Thông số hộp thoại NPC (giấy mực, cỡ chữ, kích thước, tốc độ chữ, hiệu ứng, âm thanh).
## Chỉnh trong resources/ui/dialogue_style.tres (hoặc bản riêng từng NPC), không sửa code.

@export_group("Giấy mực")
## Bộ giấy / nét bút / font dùng chung; bản tối để đỡ chói lúc đang chơi
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
@export var text_color: Color = Color("ece6d6")
@export var name_color: Color = Color("ece6d6")
## Nhân màu nhãn tên (vệt son); trắng = giữ màu son gốc, NPC muốn nhãn riêng thì đổi ở bản style của NPC đó
@export var name_plate_tint: Color = Color.WHITE

@export_group("Cỡ chữ")
@export var text_font: int = 22
@export var name_font: int = 18
@export var choice_font: int = 20

@export_group("Kích thước")
## Bề ngang hộp (px); màn hẹp hơn thì tự thu lại vừa màn
@export var box_width: float = 760.0
## Chiều cao tối thiểu vùng chữ: câu ngắn không làm hộp co giật lên xuống
@export var text_min_height: float = 60.0
## Cách mép dưới màn hình (px)
@export var bottom_margin: float = 64.0
## Lề trong hộp: ngang, dọc
@export var padding: Vector2 = Vector2(48.0, 22.0)
## Lề chữ trong nhãn tên: ngang, dọc
@export var name_padding: Vector2 = Vector2(40.0, 12.0)
## Nhãn tên đè lên mép giấy bấy nhiêu px
@export var name_overlap: float = 14.0
## Nhãn tên nghiêng nhẹ như dấu đóng tay (radian)
@export_range(-0.3, 0.3, 0.005) var name_tilt: float = -0.03
## Bề ngang tối thiểu mỗi nút lựa chọn (cao lấy theo skin)
@export var choice_min_width: float = 240.0
## Dấu đứng trước lựa chọn đang chọn
@export var choice_marker: String = "»"
## Nét "đọc tiếp": bề ngang, bề cao (px)
@export var arrow_size: Vector2 = Vector2(42.0, 9.0)

@export_group("Nhịp")
## Số chữ hiện mỗi giây; 0 = hiện cả câu ngay
@export var chars_per_second: float = 45.0
## Dừng thêm sau dấu câu cho nhịp đọc tự nhiên (giây)
@export var punctuation_pause: float = 0.12
## Mỗi chữ đi từ mờ tới đậm hẳn trong bấy nhiêu giây (lớn = mực thấm chậm hơn)
@export_range(0.0, 2.0, 0.01) var ink_fade_time: float = 0.12
## Ký tự mới hạ xuống bấy nhiêu px
@export var ink_drop: float = 4.0
## Thời gian giấy trải ngang khi mở (s)
@export var open_time: float = 0.28
@export var close_time: float = 0.18
## Bề ngang giấy lúc bắt đầu trải (tỉ lệ so với đủ)
@export_range(0.0, 1.0, 0.01) var unroll_from: float = 0.08
## Giấy cuộn lại tới bề ngang này khi đóng
@export_range(0.0, 1.0, 0.01) var roll_to: float = 0.7
## Chữ trong hộp hiện sau khi giấy trải được bấy nhiêu phần
@export_range(0.0, 1.0, 0.05) var content_delay: float = 0.55
## Các lựa chọn hiện lần lượt, cách nhau bấy nhiêu giây
@export var choice_stagger: float = 0.06
@export var choice_fade_time: float = 0.16
## Hộp trượt lên bấy nhiêu px khi mở
@export var slide: float = 14.0
## Nhãn tên đóng xuống từ cỡ này (dấu son đập xuống giấy)
@export var stamp_scale: float = 1.45
@export var stamp_time: float = 0.16
## Nhịp nhấp nhô dấu "đọc tiếp" (giây cho một lượt xuống)
@export var arrow_pulse_time: float = 0.55
## Dấu "đọc tiếp" nhấp nhô xuống bấy nhiêu px
@export var arrow_bob: float = 4.0

@export_group("Âm thanh")
## Để trống = chưa có file
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_open.ogg")
@export var sound_close: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_cancel_back.ogg")
## Tiếng lách cách khi chữ hiện
@export var sound_blip: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_dialog_blip.ogg")
## Cứ bấy nhiêu chữ thì kêu một lần (không kêu mỗi chữ cho đỡ ồn)
@export_range(1, 20, 1) var blip_interval: int = 3
@export var sound_advance: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_tab_switch.ogg")
@export var sound_choice_move: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
@export var sound_choice_confirm: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_click_confirm.ogg")
