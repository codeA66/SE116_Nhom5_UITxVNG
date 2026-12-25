class_name EnemySummonEffect
extends Node3D
## Lớp chung cho hiệu ứng đưa quái vào trận (vòng triệu hồi, mực tụ...).
## Chủ (Encounter / WaveEncounter) lấy hiệu ứng từ ObjectPool rồi gọi play(). Hiệu ứng tự đưa quái vào cây đúng lúc
## (phát summoned), chạy xong hẳn thì phát finished để chủ nhả về pool.
## Thêm kiểu xuất hiện mới = thêm scene có script kế thừa lớp này, không sửa Encounter.

## Quái vừa vào cây: từ lúc này mới đánh và bị đánh
@warning_ignore("unused_signal")
signal summoned(enemy: Enemy)
## Hiệu ứng tắt hẳn, chủ nhả về pool
@warning_ignore("unused_signal")
signal finished


## Bắt đầu đưa enemy (chưa nằm trong cây) làm con của parent, tại at (toạ độ thế giới)
func play(_enemy: Enemy, _parent: Node, _at: Vector3) -> void:
	push_error("%s: lớp con EnemySummonEffect phải ghi đè play()" % get_path())


## Đang chạy (chưa phát finished)
func is_playing() -> bool:
	return is_processing()
