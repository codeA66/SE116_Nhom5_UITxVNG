class_name GateWave
extends Node3D
## Một đợt người chạy về cổng. Đợt sau đông hơn, gió to hơn, cổng khép nhanh hơn: thêm đợt = thêm một node, không sửa
## ClosingGate. Người bị gọi (called) chạy tới giữa sân thì hoá quái; hạ quái thì họ tỉnh lại và chạy tiếp.

## Người chạy thẳng tới cổng
@export var free: Array[GateSoul] = []
## Người bị gọi, xếp cùng thứ tự với quái trong encounter
@export var called: Array[GateSoul] = []
@export var encounter: Encounter

@export_group("Cổng")
@export_range(0.2, 60.0, 0.1, "suffix:s") var close_time: float = 9.0
@export_range(0.0, 1.0, 0.01) var blow_gain: float = 0.6

@export_group("Bão")
@export_range(0.0, 1.0, 0.05) var wind_density: float = 0.4
@export_range(0.0, 60.0, 0.5, "suffix:m/s") var wind_speed: float = 9.0
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var wind_volume: float = -20.0

## Hai người liền nhau xuất phát cách nhau bấy lâu
@export_range(0.0, 10.0, 0.05, "suffix:s") var spacing: float = 0.7

var _savior: Node3D


func _ready() -> void:
	if encounter != null:
		encounter.enemy_died.connect(_on_enemy_died)


func size() -> int:
	return free.size() + called.size()


func souls() -> Array[GateSoul]:
	return free + called


## storm = nơi tiếng gọi phát ra, người bị gọi quay về phía đó
func send(savior: Node3D, storm: Vector3) -> void:
	_savior = savior
	for soul: GateSoul in souls():
		soul.run_in()
		await _pause(spacing)
	if called.is_empty():
		return
	for soul: GateSoul in called:
		if soul.global_position.distance_to(soul.caught_at.global_position) > 0.1:
			await _reach(soul)
	var lead: float = called[0].called_time
	for i: int in called.size():
		called[i].answer_call(storm, lead + i * encounter.spawn_interval)
	await _pause(lead)
	encounter.start()


func _reach(soul: GateSoul) -> void:
	await _pause(soul.global_position.distance_to(soul.caught_at.global_position) / soul.walk_speed + soul.turn_time)


func _on_enemy_died(enemy: Enemy) -> void:
	for soul: GateSoul in called:
		if soul.enemy == enemy:
			var fell: bool = enemy.global_position.y < global_position.y - 0.5
			soul.wake(soul.caught_at.global_position if fell else enemy.global_position, _savior)
			return


func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished
