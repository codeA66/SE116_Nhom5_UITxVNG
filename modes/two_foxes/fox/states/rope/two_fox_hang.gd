extends TwoFoxState
## Treo lủng lẳng ở vách. Bạn ghì thì được kéo lên; bạn không ghì thì kéo cả bạn ra mép.

const MOVE_SPEED := 16.0
const SWAY := 0.18
const SWAY_RATE := 5.0
## Kéo dở mà thả ra thì tụt xuống chậm, đỡ phải làm lại từ đầu
const SLIP_RATIO := 0.35

var _ledge: Vector3
var _normal: Vector3
var _progress: float = 0.0
var _climb_time: float = -1.0
var _climb_from: Vector3
var _climb_to: Vector3
var _time: float = 0.0
var _mask: int = 0


func enter(_previous: StringName) -> void:
	var ledge := fox.link.find_ledge(fox)
	_ledge = ledge.point
	_normal = ledge.normal
	_progress = 0.0
	_climb_time = -1.0
	_time = 0.0
	# Tắt va chạm: đang bị kéo sát vách, để va chạm thì kẹt vào cạnh đảo
	_mask = fox.collision_mask
	fox.collision_mask = 0
	fox.external_forces_enabled = false
	fox.wind_receiver.clear_push()
	fox.face_instantly(-_normal)
	fox.visual.play_hang()
	fox.sfx.play(&"yelp")
	fox.hang_started.emit()


func exit() -> void:
	fox.collision_mask = _mask
	fox.external_forces_enabled = true


func takes_rope_pull() -> bool:
	return false


func is_off_ground() -> bool:
	return true


## Chỗ dây vắt qua mép, để vẽ dây và kéo bạn về phía đó
func get_ledge() -> Vector3:
	return _ledge


## Điểm ngoài mép: bạn không ghì thì bị lôi hẳn qua mép chứ không dừng ở rìa
func get_drag_point() -> Vector3:
	return _ledge + _normal * 1.5


func get_progress() -> float:
	return 1.0 if _climb_time >= 0.0 else _progress


func physics_update(delta: float) -> void:
	_time += delta
	if _climb_time >= 0.0:
		_climb(delta)
		return
	var partner := fox.link.get_partner(fox)
	if partner.is_off_ground() and not partner.state().lands_soon():
		state_machine.transition_to(&"Plunge")
		return
	var rate := 1.0 if partner.is_anchored() else -SLIP_RATIO
	_progress = clampf(_progress + rate * delta / fox.tuning.hoist_time, 0.0, 1.0)
	var side := Vector3.UP.cross(_normal)
	var target := _ledge + _normal * 0.55 + side * sin(_time * SWAY_RATE) * SWAY
	target.y = _ledge.y - fox.tuning.hang_depth * (1.0 - _progress * 0.55)
	fox.velocity = ((target - fox.global_position) / delta).limit_length(MOVE_SPEED)
	if _progress >= 1.0:
		_start_climb()


func _start_climb() -> void:
	_climb_time = 0.0
	_climb_from = fox.global_position
	_climb_to = fox.link.find_climb_spot(_ledge, _normal)
	fox.sfx.play(&"climb")


func _climb(delta: float) -> void:
	_climb_time += delta
	var t := minf(_climb_time / fox.tuning.climb_time, 1.0)
	var target := _climb_from.lerp(_climb_to, t)
	# Lên trước rồi mới vào trong: không xuyên qua góc đảo
	target.y = lerpf(_climb_from.y, _climb_to.y, minf(t * 1.6, 1.0)) + sin(t * PI) * 0.5
	fox.velocity = (target - fox.global_position) / delta
	if t >= 1.0:
		fox.global_position = _climb_to
		fox.velocity = Vector3.ZERO
		fox.climbed_up.emit()
		state_machine.transition_to(&"Idle")
