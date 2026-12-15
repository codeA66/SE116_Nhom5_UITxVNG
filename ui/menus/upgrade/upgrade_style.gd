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

@export_group("Chỉ món phải luyện")
## Một nhịp sáng lên rồi dịu đi (giây)
@export_range(0.2, 3.0, 0.05) var guide_period: float = 1.1
@export_range(1.0, 8.0, 0.5) var guide_width: float = 3.0
## Viền loang ra ngoài tối đa bao nhiêu px lúc sáng nhất
@export_range(0.0, 16.0, 0.5) var guide_spread: float = 6.0
## Viền lúc dịu nhất vẫn còn rõ chừng này
@export_range(0.0, 1.0) var guide_rest: float = 0.45
## Độ rõ của các món chưa được luyện
@export_range(0.0, 1.0) var locked_opacity: float = 0.38

@export_group("Nấc luyện và vòng giữ")
@export_range(12.0, 28.0) var step: float = 19.0
@export_range(2.0, 6.0) var bead: float = 4.5
@export_range(1.0, 4.0) var ring_width: float = 2.5
@export_range(0.0, 1.0) var track_alpha: float = 0.34
@export_range(12, 22) var key_size: int = 16
@export_range(0, 16) var key_gap: int = 8


## Viền sáng nhịp theo pulse (0..1), vẽ lên item quanh rect
func draw_guide(item: CanvasItem, rect: Rect2, pulse: float) -> void:
	var glow: Color = jade.lerp(Color.WHITE, pulse * 0.5)
	item.draw_rect(rect, Color(glow, lerpf(guide_rest, 1.0, pulse)), false, guide_width)
	item.draw_rect(rect.grow(guide_spread * pulse), Color(glow, guide_rest * (1.0 - pulse)), false, guide_width)


func dark_skin() -> UiSkin:
	# Chỉ đổi bảng màu của bản cục bộ, tránh đổi giấy của menu tạm dừng.
	var local: UiSkin = skin.duplicate(false) as UiSkin
	local.use_dark_modal = true
	local.frame_opacity = border
	return local
