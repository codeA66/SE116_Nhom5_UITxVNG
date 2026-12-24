class_name TwoFoxTossed
extends TwoFoxState
## Bị quăng: bay theo đường cong tới khi chạm đất. Hụt đất thì hỏi dây như lúc hụt chân.

const MIN_AIR_TIME := 0.12
## Thấp hơn chỗ cất cánh bấy nhiêu mà chưa chạm đất thì coi như hụt
const MISS_DEPTH := 0.6

var _elapsed: float = 0.0
var _start_y: float = 0.0


## Món đồ trong màn gọi hàm này để quăng một con cáo
static func launch(target: TwoFox, launch_velocity: Vector3) -> void:
	if not target.is_local:
		return
	target.knockback = launch_velocity
	target.state_machine.transition_to(&"Tossed")


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	_start_y = fox.global_position.y
	fox.velocity = fox.knockback
	fox.external_forces_enabled = false
	fox.wind_receiver.clear_push()
	fox.face_instantly(Vector3(fox.velocity.x, 0.0, fox.velocity.z))
	fox.visual.play_roll(fox.tuning.toss_spin_time)
	fox.sfx.play(&"yelp")


func exit() -> void:
	fox.external_forces_enabled = true
	fox.visual.stop_roll()


func is_off_ground() -> bool:
	return true


func lands_soon() -> bool:
	return true


## Rơi theo đường cong, không chui qua mặt đất
func extrapolate(from: Vector3, velocity: Vector3, ahead: float) -> Vector3:
	var guess := from + velocity * ahead + Vector3.DOWN * 0.5 * fox.tuning.toss_gravity * ahead * ahead
	var ground := fox.link.find_ground(guess, _start_y)
	if ground.is_finite():
		guess.y = maxf(guess.y, ground.y)
	return guess


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.velocity.y -= fox.tuning.toss_gravity * delta
	fox.velocity += fox.get_move_direction() * fox.tuning.toss_steer * delta
	if _elapsed < MIN_AIR_TIME or fox.velocity.y > 0.0:
		return
	if fox.is_on_floor() or _is_touching_ground():
		_land()
	elif fox.global_position.y < _start_y - MISS_DEPTH:
		fox.leave_ground()


func _is_touching_ground() -> bool:
	var ground := fox.link.find_ground(fox.global_position, _start_y)
	return ground.is_finite() and fox.global_position.y <= ground.y + 0.1


func _land() -> void:
	fox.velocity = Vector3(fox.velocity.x, 0.0, fox.velocity.z) * 0.35
	fox.sfx.play(&"land")
	ScreenShake.add_trauma(0.25)
	state_machine.transition_to(&"Run")
