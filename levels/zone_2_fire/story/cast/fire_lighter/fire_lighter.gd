class_name FireLighter
extends MemoryShade
## Người nhóm lò: người đã cho đi mồi lửa cuối cùng, nên bị nhốt lồng dìm xuống dung nham. Lúc nào cũng ôm một đốm lửa;
## chia cho ai đốm lửa trên tay cũng không nhỏ đi. Đó là điều cả khu Lửa muốn nói, nên đừng bao giờ thu nhỏ ember.

@export var ember: StoryEmber
@export_range(0.05, 5.0, 0.05, "suffix:s") var leave_time: float = 1.1


## Tách một mồi ra khỏi đốm lửa đang ôm: gift hiện ngay trên tay, đốm lửa gốc chỉ bùng lên rồi trở lại như cũ
func give(gift: StoryEmber) -> void:
	gift.global_position = ember.global_position
	gift.show()
	ember.flare()


## Gửi đốm lửa lại ở keep_at (toạ độ thế giới) rồi tan đi
func leave(keep_at: Vector3, kept_size: float) -> Tween:
	_restart_tween()
	_tween.tween_property(self, ^"fade", 1.0, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)
	# Thân tan và ẩn đi thì ngọn lửa vẫn phải còn
	ember.reparent(get_parent())
	ember.fly(keep_at, leave_time * 0.8, 0.5)
	return ember.resize(kept_size, leave_time)
