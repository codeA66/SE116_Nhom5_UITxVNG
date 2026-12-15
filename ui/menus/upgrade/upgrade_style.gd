extends Resource
## Nét riêng của Lò Luyện. Giấy, font và chuyển động nút lấy từ bộ mực chung.

@export_group("Mực trên giấy tối")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")
@export var jade: Color = Color("b3d9c4")
@export var warning: Color = Color("ffa88e")
@export var secondary: Color = Color("c1baaa")
@export_range(0.0, 1.0) var shade: float = 0.39
@export_range(0.0, 1.0) var border: float = 0.46
@export_range(0.0, 1.0) var idle_icon: float = 0.80
@export_range(0.0, 1.0) var hover: float = 0.40

@export_group("Chuyển động")
@export_range(0.01, 0.6) var open_time: float = 0.32
@export_range(0.01, 0.5) var turn_time: float = 0.21
@export_range(0.0, 12.0) var recoil: float = 5.0
@export_range(0.0, 1.0) var turn_opacity: float = 0.55

@export_group("Nấc luyện và vòng giữ")
@export_range(12.0, 28.0) var step: float = 19.0
@export_range(2.0, 6.0) var bead: float = 4.5
@export_range(1.0, 4.0) var ring_width: float = 2.5
@export_range(0.0, 1.0) var track_alpha: float = 0.34
@export_range(12, 22) var key_size: int = 16
@export_range(0, 16) var key_gap: int = 8


func dark_skin() -> UiSkin:
	# Chỉ đổi bảng màu của bản cục bộ, tránh đổi giấy của menu tạm dừng.
	var local: UiSkin = skin.duplicate(false) as UiSkin
	local.use_dark_modal = true
	local.frame_opacity = border
	return local
