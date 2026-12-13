class_name IceAgeData
extends SkillData
## Thông số kỹ năng Băng Giá (phím V): Foxy đập xuống đất, băng lan thành vòng tròn quanh người, gai băng mọc lên.
## Quái trong vòng trúng một đòn rồi bị đóng băng (đứng im, không đánh) trong freeze_time giây.
## Chỉnh trong file .tres, không cần sửa code.

const ID := &"ice_age"

## Đòn gây sát thương của vòng băng (knockback 0: băng giữ quái tại chỗ, không đẩy); mỗi lần dùng một mục tiêu trúng 1 lần
@export var attack: AttackData

@export_group("Area")
## Bán kính vòng băng khi lan hết (m)
@export_range(0.5, 30.0, 0.1) var radius: float = 6.0
## Chiều cao vùng trúng (m), tính từ chân Foxy
@export_range(0.3, 8.0, 0.1) var height: float = 2.0
## Thời gian vòng băng lan từ tâm ra tới hết bán kính (s); 0 = phủ kín ngay
@export_range(0.0, 3.0, 0.01) var spread_time: float = 0.35

@export_group("Freeze")
## Thời gian quái bị đóng băng (s), nhân thêm freeze_multiplier của từng quái; 0 = chỉ gây sát thương
@export_range(0.0, 20.0, 0.1) var freeze_time: float = 2.5

@export_group("Timing")
## Mốc (giây) băng bắt đầu lan, khớp lúc đập xuống trong animation
@export_range(0.0, 3.0, 0.01) var active_start: float = 0.25
## Tổng thời gian đứng ra chiêu (s); nhỏ hơn active_start thì băng lan ngay lúc hết chiêu
@export_range(0.05, 5.0, 0.01) var duration: float = 0.9
## Tính từ lúc ra chiêu xong
@export_range(0.0, 60.0, 0.1) var cooldown: float = 6.0

@export_group("Animation")
## Model cáo chưa có anim đập đất riêng, tạm dùng anim tung chiêu
@export var animation: StringName = &"Attack_Melee"
@export_range(0.1, 4.0, 0.05) var anim_speed: float = 1.0


func get_lockout() -> float:
	return duration + cooldown


## Mốc băng lan thật sự: không trễ hơn lúc hết chiêu
func get_cast_time() -> float:
	return minf(active_start, duration)


## Băng lan thành vòng quanh người, không chọn hướng
func get_aim_shape() -> AimShape:
	var area := AimShapeSelf.new()
	area.radius = radius
	area.show_range = false
	return _tinted(area, radius)
