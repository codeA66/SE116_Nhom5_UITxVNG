extends SoulTrade
## Người gánh hàng: được thả thì loạng choạng vì gánh nặng rồi mới đứng vững. Ở sảnh thì đặt gánh xuống, ngồi nghỉ, vươn vai.

@export var load_model: Node3D
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var sway_angle: float = deg_to_rad(17.0)
@export_range(0.0, 1.5, 0.05, "suffix:m") var sit_depth: float = 0.5


func add_release(steps: SoulSteps, savior: Vector3) -> void:
	var angle: float = sway_angle
	for time: float in [0.24, 0.28, 0.24]:
		# Gánh đung đưa ngược chiều người, mỗi nhịp một nhẹ dần
		steps.tilt(angle, time).also(load_model, ^"rotation:z", -angle * 1.3, time)
		angle *= -0.65
	steps.tilt(0.0, 0.2).also(load_model, ^"rotation:z", 0.0, 0.2)
	steps.lean(-0.16, 0.25).wait(0.15).lean(0.0, 0.18).turn_to(savior, 0.15).hop(0.18, 0.24)


func add_work(steps: SoulSteps, spot: WorkSpot) -> void:
	# Gánh đang nằm dưới đất (quà của chỗ này)
	load_model.hide()
	steps.turn_to(spot.get_stop(0), 0.4).sink(sit_depth, 0.6).wait(1.4)
	steps.tilt(0.1, 0.9).tilt(-0.1, 1.4).tilt(0.0, 0.7).wait(0.8)
	steps.sink(0.0, 0.5).lean(-0.24, 0.45).wait(0.4).lean(0.0, 0.35).turn_to(spot.get_stop(1), 0.5).wait(1.0)


func rest() -> void:
	load_model.show()
	load_model.rotation.z = 0.0
