extends SoulTrade
## Đứa trẻ: được thả thì chạy vòng quanh người cứu mình. Ở sảnh thì chạy từ người này sang người kia khoe chong chóng.

## Số chặng của một vòng tròn
const LAP_POINTS: int = 8

@export_range(0.5, 6.0, 0.1, "suffix:m") var lap_radius: float = 1.9
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var run_speed: float = 6.5
@export_range(0.0, 10.0, 0.1, "suffix:s") var rest_at_home: float = 2.0


func add_release(steps: SoulSteps, savior: Vector3) -> void:
	var way: Vector3 = steps.soul.global_position - savior
	var start: float = atan2(way.z, way.x)
	steps.hop(0.3, 0.26)
	for i: int in LAP_POINTS:
		var angle: float = start + TAU * float(i + 1) / float(LAP_POINTS)
		steps.go(savior + Vector3(cos(angle), 0.0, sin(angle)) * lap_radius, run_speed)
	steps.halt(0.12).turn_to(savior, 0.12).hop(0.5, 0.32).hop(0.35, 0.28)


func add_work(steps: SoulSteps, spot: WorkSpot) -> void:
	for i: int in spot.stops.size():
		steps.go(spot.get_stop(i), run_speed * 0.7).halt(0.12).hop(0.3, 0.28).hop(0.22, 0.24).wait(0.5)
	steps.go(spot.global_position, run_speed * 0.7).halt().tilt(0.1, 0.3).tilt(-0.1, 0.5).tilt(0.0, 0.3).wait(rest_at_home)
