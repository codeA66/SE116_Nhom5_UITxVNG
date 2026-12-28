extends SoulTrade
## Người tưới cây: được thả thì ngơ ngác nhìn quanh tìm vườn của mình. Ở sảnh thì đi tưới từng chậu, tưới tới đâu hoa nở tới đó.

@export var can: Node3D
@export var drops: CPUParticles3D
## Đứng cách chậu, để mặt quay về phía người chơi
@export var pour_offset: Vector3 = Vector3(0.0, 0.0, -1.15)
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var pour_angle: float = deg_to_rad(38.0)
@export_range(0.1, 5.0, 0.1, "suffix:s") var pour_time: float = 1.0
@export_range(0.2, 20.0, 0.1, "suffix:m/s") var stroll_speed: float = 2.4


func _ready() -> void:
	drops.emitting = false


func add_release(steps: SoulSteps, savior: Vector3) -> void:
	var here: Vector3 = steps.soul.global_position
	var ahead: Vector3 = savior - here
	steps.turn_to(here + ahead.rotated(Vector3.UP, 1.5), 0.4).lean(0.14, 0.2).wait(0.25).lean(0.0, 0.15)
	steps.turn_to(here + ahead.rotated(Vector3.UP, -1.5), 0.55).lean(0.14, 0.2).wait(0.25).lean(0.0, 0.15)
	steps.turn_to(savior, 0.35).tilt(0.2, 0.2).wait(0.25).tilt(0.0, 0.18).hop(0.2, 0.26)


func add_work(steps: SoulSteps, spot: WorkSpot) -> void:
	for i: int in spot.stops.size():
		var pot := spot.stops[i] as FlowerPot
		steps.go(spot.get_stop(i) + pour_offset, stroll_speed).halt().turn_to(spot.get_stop(i), 0.3)
		steps.then(can, ^"rotation:x", pour_angle, 0.3).run(_pour.bind(true))
		if pot != null:
			steps.run(pot.bloom)
		steps.wait(pour_time).run(_pour.bind(false)).then(can, ^"rotation:x", 0.0, 0.3)
	# Về theo đường cũ sau dãy chậu, không cắt ngang qua hoa
	steps.go(spot.get_stop(0) + pour_offset, stroll_speed)
	steps.go(spot.global_position, stroll_speed).halt().wait(1.2)


func rest() -> void:
	_pour(false)
	can.rotation.x = 0.0


func _pour(on: bool) -> void:
	drops.emitting = on
