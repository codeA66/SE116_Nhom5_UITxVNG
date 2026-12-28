class_name SoulTrade
extends Node3D
## Nghề của một linh hồn: đồ mang theo (node con) và hai đoạn diễn, lúc vừa được thả và lúc làm việc trong sảnh.
## Đặt làm con của LatecomerSoul. Thêm nghề mới = thêm một thư mục kế thừa lớp này, không sửa linh hồn hay sảnh.
## Để nguyên lớp này thì chỉ mang đồ, đứng đung đưa.

## Vừa gõ một nhịp: người khác trong sảnh nhún theo
@warning_ignore("unused_signal")
signal beat


## Ghép đoạn diễn lúc vừa được thả, đang quay mặt về savior. Kết thúc phải đứng thẳng
func add_release(steps: SoulSteps, savior: Vector3) -> void:
	steps.turn_to(savior).hop(0.35, 0.32)


## Ghép một vòng việc ở sảnh, lặp mãi: kết thúc phải đứng thẳng, đúng chỗ của spot
func add_work(steps: SoulSteps, _spot: WorkSpot) -> void:
	steps.tilt(0.06, 1.2).tilt(-0.06, 2.0).tilt(0.0, 0.8)


## Bỏ dở việc đang làm: đồ mang theo về như cũ
func rest() -> void:
	pass
