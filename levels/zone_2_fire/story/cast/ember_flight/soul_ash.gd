class_name SoulAsh
extends CPUParticles3D
## Tàn lửa bốc lên khi một linh hồn hiện ra hoặc tan đi. Một đợt rồi tắt hẳn, không đèn, không bóng đổ.
## Đứng yên một chỗ thì gọi burst(); hạt nằm lại ở thế giới nên linh hồn đi tiếp vẫn không kéo hạt theo.


func burst() -> void:
	restart()
