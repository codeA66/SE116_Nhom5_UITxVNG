class_name LampSmith
extends SmithSoul
## Một người thợ trong đêm lò tắt, tay ôm ngọn đèn của riêng mình. Đổ lửa của đèn vào lò chung thì người nguội dần thành than.

@export var look: SoulLook
@export var lamp: StoryEmber


func _enter_tree() -> void:
	# Trước _ready: quầng lửa canh theo dáng
	if look != null:
		look.dress(self)
		lamp.position = Vector3(0.0, look.grip.y + 0.25, look.grip.z + 0.1)


## Ngọn đèn bay sang chỗ to (toạ độ thế giới), người ở lại tối đi
func pour_lamp(to: Vector3, time: float, arc: float) -> void:
	lamp.fly(to, time, arc).tween_callback(lamp.hide)
	cool(time)
