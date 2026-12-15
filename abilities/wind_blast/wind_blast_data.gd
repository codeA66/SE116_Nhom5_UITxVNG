class_name WindBlastData
extends SkillData
## Thông số kỹ năng thổi gió: đẩy mọi vật nhận gió, và gây `damage` cho thứ có máu trúng gió (mỗi lần thổi một lần).
## Chỉnh trong file .tres, không cần sửa code.

const ID := &"wind_blast"

@export_group("Push")
## Vận tốc đẩy ban đầu (m/s), giảm dần theo push_decay của vật nhận gió
@export var push_speed: float = 12.0
## Kích thước vùng thổi trước mặt nhân vật (m)
@export var reach: float = 5.0
@export var width: float = 2.5
@export var height: float = 2.0

@export_group("Damage")
## Sát thương cho mỗi mục tiêu có máu trúng gió (luật game: 1); 0 = chỉ đẩy
@export var damage: int = 100

@export_group("Timing")
## Mốc (giây) bắt đầu thổi, khớp với lúc vung tay trong animation
@export var active_start: float = 0.12
## Vùng thổi bật trong khoảng này; vật đi vào vùng lúc đang thổi vẫn bị đẩy
@export var active_time: float = 0.12
@export var duration: float = 0.45
## Tính từ lúc kết thúc thổi
@export var cooldown: float = 0.5

@export_group("Animation")
## Model cáo chưa có anim thổi riêng, tạm dùng anim chém ngang
@export var animation: StringName = &"Rig_Medium_CombatMelee/Melee_1H_Attack_Slice_Horizontal"
@export var anim_speed: float = 1.3


func get_lockout() -> float:
	return duration + cooldown


## Vùng thổi là hộp reach x width ngay trước mặt
func get_aim_shape() -> AimShape:
	var band := AimShapeBand.new()
	band.length = reach
	band.width_start = width
	band.width_end = width
	return _tinted(band, reach)
