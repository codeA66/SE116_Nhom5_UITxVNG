class_name TouchButtonData
extends Resource
## Một nút cảm ứng: bấm action nào, kiểu bấm, chỗ đặt, khi nào hiện. Thêm nút / kỹ năng mới = thêm một mục dữ liệu
## trong TouchLayoutData, không sửa code nút.

enum Kind {
	TAP,           ## Chạm là bấm một nhịp (lướt, tương tác, túi đồ...)
	AIM_RELEASE,   ## Kiểu Liên Quân: giữ để ngắm, kéo chọn hướng / điểm, thả mới dùng (gió, lửa...)
	AIM_HOLD,      ## Giữ action suốt lúc ngắm, thả là nhả (cung: giữ để kéo dây)
	AIM_TWO_STEP,  ## Chạm bấm action, kéo chọn điểm, thả bấm confirm_action (chiêu cuối charm)
	HOLD,          ## Giữ action chừng nào ngón còn đặt (tương tác: chạm nhanh là bấm, giữ là quay tời)
}
enum Glyph { NONE, DASH, INTERACT, PAUSE, BAG, STAR }
enum ShowWhen {
	ALWAYS,
	CAN_INTERACT,  ## Chỉ khi có vật trong tầm tương tác
	HAS_BOW,       ## Chỉ khi đã có cung
	HAS_SKILL,     ## Chỉ khi đã mở kỹ năng có input_action trùng action
	HAS_ULTIMATE,  ## Chỉ khi đang đeo charm có chiêu cuối
}

## Action trong Input Map mà nút bấm
@export var action: StringName
@export var kind: Kind = Kind.TAP
## AIM_TWO_STEP: action bấm khi thả tay
@export var confirm_action: StringName
## AIM_TWO_STEP: action bấm khi thả vào ô Huỷ
@export var cancel_action: StringName = &"ui_cancel"
@export var show_when: ShowWhen = ShowWhen.ALWAYS
## Vẫn hiện khi menu che màn đang mở (nút Túi đồ để đóng túi: điện thoại không có phím Tab)
@export var show_in_menu: bool = false

@export_group("Hình")
## Biểu tượng; trống thì vẽ glyph
@export var icon: Texture2D
@export var glyph: Glyph = Glyph.NONE
## Khung riêng (nút chính); trống thì dùng button_frame của bố cục
@export var frame: Texture2D
## Chữ ngắn dưới nút khi không có biểu tượng (dịch qua tr)
@export var caption: String = ""

@export_group("Chỗ đặt")
## Điểm neo theo tỉ lệ màn hình (0..1); (1, 1) = góc dưới phải
@export var anchor: Vector2 = Vector2(1, 1)
## Lệch từ điểm neo (px ở độ phân giải gốc 1280x720), đã gồm lề an toàn
@export var offset: Vector2 = Vector2(-120, -120)
@export_range(16.0, 160.0, 1.0) var radius: float = 44.0

@export_group("Ngắm")
## Tầm tối đa (m) khi kéo hết cỡ: vòng tầm dưới đất có bán kính này
@export_range(0.5, 40.0, 0.1) var aim_range: float = 8.0
## Hình chỉ báo dưới chân khi nút không gắn kỹ năng (chiêu cuối charm). Nút kỹ năng lấy hình từ SkillData.
## Trống và không có kỹ năng = không vẽ chỉ báo (đánh thường, lướt, cung)
@export var aim_shape: AimShape
## AIM_HOLD: thả tay sớm hơn bấy nhiêu giây thì vẫn giữ action tới đủ thời gian (cung chạm nhanh vẫn bắn)
@export_range(0.0, 2.0, 0.01) var min_hold_time: float = 0.0
## Giữ điểm ngắm bao lâu sau khi thả; âm = dùng aim_latch_time của bố cục. Chiêu cuối cần lâu hơn (cáo còn đang bay lên)
@export_range(-1.0, 5.0, 0.01) var latch_time: float = -1.0

## Nút có kéo để ngắm (mỗi lần chỉ ngắm một nút)
func is_aimed() -> bool:
	return kind != Kind.TAP and kind != Kind.HOLD
